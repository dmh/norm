import Foundation
import IOKit

/// Without admin rights, macOS gives one load for all GPU cores, not one per core.
struct GPUStats {
    var load: Double
    var memory: Double  // bytes of memory the GPU holds
    var restarts: Int  // how often macOS restarted the GPU after a hang, since the Mac started
}

final class GPUSampler {
    func sample() -> GPUStats? {
        var busiest: GPUStats?
        forEachAccelerator { service in
            guard let stats = property(service, "PerformanceStatistics") as? [String: Any],
                let busy = stats["Device Utilization %"] as? NSNumber
            else { return }
            let reading = GPUStats(
                load: busy.doubleValue / 100,
                memory: (stats["In use system memory"] as? NSNumber)?.doubleValue ?? 0,
                restarts: (stats["recoveryCount"] as? NSNumber)?.intValue ?? 0)
            if reading.load >= busiest?.load ?? 0 { busiest = reading }
        }
        return busiest
    }

    /// The GPU time of each process, in nanoseconds.
    func appTimes() -> [pid_t: UInt64] {
        var times: [pid_t: UInt64] = [:]
        forEachAccelerator { service in
            var children: io_iterator_t = 0
            guard IORegistryEntryGetChildIterator(service, kIOServicePlane, &children) == KERN_SUCCESS
            else { return }
            defer { IOObjectRelease(children) }
            while case let child = IOIteratorNext(children), child != 0 {
                defer { IOObjectRelease(child) }
                // The creator reads like "pid 408, WindowServer".
                guard let creator = property(child, "IOUserClientCreator") as? String,
                    let pid = pid_t(creator.dropFirst(4).prefix { $0.isNumber }),
                    let usage = property(child, "AppUsage") as? [[String: Any]]
                else { continue }
                let time = usage.compactMap { ($0["accumulatedGPUTime"] as? NSNumber)?.uint64Value }
                times[pid, default: 0] += time.reduce(0, +)
            }
        }
        return times
    }
}

private func forEachAccelerator(_ body: (io_object_t) -> Void) {
    var iterator: io_iterator_t = 0
    guard
        IOServiceGetMatchingServices(
            kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS
    else { return }
    defer { IOObjectRelease(iterator) }
    while case let service = IOIteratorNext(iterator), service != 0 {
        defer { IOObjectRelease(service) }
        body(service)
    }
}

private func property(_ entry: io_object_t, _ key: String) -> Any? {
    IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?
        .takeRetainedValue()
}
