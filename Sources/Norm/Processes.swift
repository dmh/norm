// Reads what all processes have used so far. AppFinder.swift says which app that was.

import Darwin

/// macOS puts an app, its helpers and every program that they start into one group (a "coalition"). Only the numbers
/// of a group are complete: a process that has ended has none, and those of other users (most of macOS) are closed
/// without admin rights. Without the groups, a build in Terminal looks like work of macOS.
struct ProcessReading {
    /// The group of each running process.
    var groups: [pid_t: UInt64] = [:]
    /// Of each group, in nanoseconds.
    var cpu: [UInt64: UInt64] = [:]
    /// Of the user's own processes: nanoseconds, and GB as in Activity Monitor.
    var ownCPU: [pid_t: UInt64] = [:]
    var ownMemory: [pid_t: Double] = [:]
}

final class ProcessReader {
    private typealias ListGroups = @convention(c) (Int32, Int32, UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias GroupUse = @convention(c) (UInt64, UnsafeMutableRawPointer, Int) -> Int32

    // Not in Apple's headers. The kernel sources of macOS 14 to 26 have both, the same and open to every user.
    private let listGroups = systemFunction("proc_listcoalitions").map { unsafeBitCast($0, to: ListGroups.self) }
    private let groupUse = systemFunction("coalition_info_resource_usage").map {
        unsafeBitCast($0, to: GroupUse.self)
    }
    private var groups: [pid_t: UInt64] = [:]
    private var closed: Set<pid_t> = []

    func read() -> ProcessReading {
        var buffer = [pid_t](repeating: 0, count: 8192)
        let count = Int(proc_listallpids(&buffer, Int32(buffer.count * MemoryLayout<pid_t>.size)))
        let pids = buffer.prefix(max(count, 0)).filter { $0 > 0 }
        closed.formIntersection(pids)  // a refused id that ended can come back as another process
        var reading = ProcessReading()
        for pid in pids {
            reading.groups[pid] = groups[pid] ?? group(of: pid)
            guard !closed.contains(pid) else { continue }
            guard let use = use(of: pid) else {
                closed.insert(pid)
                continue
            }
            reading.ownCPU[pid] = nanoseconds(use.ri_user_time + use.ri_system_time)
            reading.ownMemory[pid] = Double(use.ri_phys_footprint) / gigabyte
        }
        groups = reading.groups
        readGroups(into: &reading)
        if reading.cpu.isEmpty {
            for (pid, time) in reading.ownCPU { reading.cpu[reading.groups[pid] ?? 0, default: 0] += time }
        }
        return reading
    }

    private func readGroups(into reading: inout ProcessReading) {
        guard let listGroups, let groupUse else { return }
        // 2, 0: all resource coalitions, two numbers each, the ID first. Also those without a running process: a
        // service keeps its group, and the time in it, for its next run.
        var list = [UInt64](repeating: 0, count: Int(listGroups(2, 0, nil, 0)) / 8 + 64)
        let size = Int(listGroups(2, 0, &list, Int32(list.count * 8)))
        // The start of `struct coalition_resource_usage`. The kernel copies no more than it is asked for.
        var use = [UInt64](repeating: 0, count: 4)
        for index in stride(from: 0, to: size / 8, by: 2) where groupUse(list[index], &use, use.count * 8) == 0 {
            reading.cpu[list[index]] = nanoseconds(use[3])
        }
    }

    private func group(of pid: pid_t) -> UInt64 {
        var info = [UInt64](repeating: 0, count: 5)
        let size = Int32(info.count * 8)
        let done = proc_pidinfo(pid, 20, 0, &info, size) == size  // 20: PROC_PIDCOALITIONINFO
        // A process without a group is a group of its own.
        return done && info[0] > 0 ? info[0] : 1 << 63 | UInt64(pid)
    }

    private func use(of pid: pid_t) -> rusage_info_v4? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        return result == 0 ? info : nil
    }
}

private func systemFunction(_ name: String) -> UnsafeMutableRawPointer? {
    dlsym(UnsafeMutableRawPointer(bitPattern: -2), name)  // -2: RTLD_DEFAULT
}

/// macOS counts CPU time in ticks of the Mac's clock.
private func nanoseconds(_ ticks: UInt64) -> UInt64 { ticks * timebase.numer / timebase.denom }

private let timebase: (numer: UInt64, denom: UInt64) = {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    return (UInt64(info.numer), UInt64(info.denom))
}()
