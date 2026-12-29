// How busy each process or group is, from its total time in two readings, and which process keeps a full core busy.

import Foundation

public final class TimeRates<ID: Hashable> {
    private var last: [ID: UInt64] = [:]
    private var lastTime: UInt64 = 0

    public init() {}

    /// Takes the nanoseconds that each one has used so far. 1 is one full core, or the whole GPU, since the reading
    /// before. nil for the first reading. `totals` must hold every one that exists: one that wasn't in the reading
    /// before counts as new, with all its time.
    public func rates(
        _ totals: [ID: UInt64], now: UInt64 = DispatchTime.now().uptimeNanoseconds
    ) -> [ID: Double]? {
        defer {
            last = totals
            lastTime = now
        }
        guard lastTime > 0, now > lastTime else { return nil }
        let elapsed = Double(now - lastTime)
        var rates: [ID: Double] = [:]
        for (id, total) in totals {
            let before = last[id] ?? 0
            if total > before { rates[id] = Double(total - before) / elapsed }
        }
        return rates
    }

    public func forget() {
        last = [:]
        lastTime = 0
    }
}

public final class StuckWatch {
    private var fullSince: [pid_t: Date] = [:]

    public init() {}

    /// The process that has kept a full core busy for the longest time.
    public func update(_ rates: [pid_t: Double], now: Date = Date()) -> (pid: pid_t, since: Date)? {
        fullSince = fullSince.filter { (rates[$0.key] ?? 0) >= 0.9 }
        for (pid, rate) in rates where rate >= 0.9 && fullSince[pid] == nil { fullSince[pid] = now }
        return fullSince.min { $0.value < $1.value }.map { ($0.key, $0.value) }
    }
}
