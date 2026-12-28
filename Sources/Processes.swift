import AppKit
import Darwin

/// macOS keeps the processes of other users (most of macOS itself) closed without admin
/// rights, so they are not in the list.
final class ProcessTimes {
    private var closed: Set<pid_t> = []

    /// The memory is what Activity Monitor shows for each process.
    func read() -> (all: [pid_t], times: [pid_t: UInt64], memory: [pid_t: Double]) {
        var buffer = [pid_t](repeating: 0, count: 8192)
        let count = Int(proc_listallpids(&buffer, Int32(buffer.count * MemoryLayout<pid_t>.size)))
        let pids = buffer.prefix(max(count, 0)).filter { $0 > 0 }
        closed.formIntersection(pids)  // a refused id that ended can come back as another process
        var times: [pid_t: UInt64] = [:]
        var memory: [pid_t: Double] = [:]
        for pid in pids where !closed.contains(pid) {
            var info = rusage_info_v4()
            let result = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            guard result == 0 else {
                closed.insert(pid)
                continue
            }
            // The times come in ticks of the Mac's clock; the timebase turns them into nanoseconds.
            times[pid] = (info.ri_user_time + info.ri_system_time) * timebase.numer / timebase.denom
            memory[pid] = Double(info.ri_phys_footprint) / gigabyte
        }
        return (pids, times, memory)
    }
}

private let timebase: (numer: UInt64, denom: UInt64) = {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    return (UInt64(info.numer), UInt64(info.denom))
}()

final class TimeRates {
    private var last: [pid_t: UInt64] = [:]
    private var lastTime: UInt64 = 0

    func rates(_ totals: [pid_t: UInt64]) -> [pid_t: Double] {
        let now = DispatchTime.now().uptimeNanoseconds
        defer {
            last = totals
            lastTime = now
        }
        guard lastTime > 0, now > lastTime else { return [:] }
        let elapsed = Double(now - lastTime)
        var rates: [pid_t: Double] = [:]
        for (pid, total) in totals {
            if let before = last[pid], total > before { rates[pid] = Double(total - before) / elapsed }
        }
        return rates
    }

    func forget() {
        last = [:]
        lastTime = 0
    }
}

final class StuckWatch {
    private var fullSince: [pid_t: Date] = [:]

    func update(_ rates: [pid_t: Double]) -> (pid: pid_t, since: Date)? {
        let now = Date()
        fullSince = fullSince.filter { (rates[$0.key] ?? 0) >= 0.9 }
        for (pid, rate) in rates where rate >= 0.9 && fullSince[pid] == nil { fullSince[pid] = now }
        return fullSince.min { $0.value < $1.value }.map { ($0.key, $0.value) }
    }
}

struct AppUse {
    var app: String
    var amount: Double  // a share of one core or of the GPU, or GB of memory
}

@MainActor
final class AppFinder {
    private var apps: [pid_t: String] = [:]
    private var icons: [String: NSImage] = [:]

    func app(of pid: pid_t) -> String? {
        if let known = apps[pid] { return known }
        // macOS knows where an app lives, even when it runs from a copy: Chrome
        // runs from a copy in a temporary folder while it updates itself.
        guard let path = NSRunningApplication(processIdentifier: pid)?.bundleURL?.path ?? program(pid)
        else { return nil }
        // The outermost app: a helper inside Chrome.app counts as Chrome.
        let folder = path + "/"
        let app = folder.range(of: ".app/").map { String(folder[..<$0.lowerBound]) + ".app" } ?? path
        apps[pid] = app
        return app
    }

    private func program(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = Int(proc_pidpath(pid, &buffer, UInt32(buffer.count)))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(length).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    func byApp(_ rates: [pid_t: Double]) -> [AppUse] {
        var shares: [String: Double] = [:]
        for (pid, rate) in rates {
            if let app = app(of: pid) { shares[app, default: 0] += rate }
        }
        return shares.map { AppUse(app: $0.key, amount: $0.value) }.sorted { $0.amount > $1.amount }
    }

    /// The ids of ended processes can come back as other programs.
    func forget(keeping alive: [pid_t]) {
        let alive = Set(alive)
        apps = apps.filter { alive.contains($0.key) }
    }

    func name(_ app: String) -> String {
        let name = FileManager.default.displayName(atPath: app)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    func icon(_ app: String) -> NSImage {
        if let icon = icons[app] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: app).copy() as! NSImage
        icon.size = NSSize(width: 16, height: 16)
        icons[app] = icon
        return icon
    }

    func isBrowser(_ app: String) -> Bool {
        let browsers = ["Google Chrome", "Safari", "Firefox", "Arc", "Microsoft Edge", "Brave Browser", "Opera"]
        return browsers.contains { name(app).hasPrefix($0) }
    }
}
