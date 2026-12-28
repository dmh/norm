import AppKit
import Darwin

/// The GB of Activity Monitor and About This Mac.
let gigabyte = 1_073_741_824.0

/// The pressure macOS reports already counts free memory, the swap rate, wired memory and
/// cached files, so swap needs no rule of its own.
enum MemoryStatus {
    case fine
    case tight
    case slow

    var color: NSColor {
        switch self {
        case .fine: .systemGreen
        case .tight: .systemOrange
        case .slow: .systemRed
        }
    }

    /// Activity Monitor's word for it.
    var word: String {
        switch self {
        case .fine: "Normal"
        case .tight: "Warning"
        case .slow: "Critical"
        }
    }
}

/// Sizes are in GB. The kinds don't overlap, and together they are all the memory of the Mac.
struct MemoryStats {
    var total: Double
    var apps: Double
    var compressed: Double
    var system: Double
    var gpu: Double
    var hardware: Double
    var cached: Double
    var unused: Double
    var pressure: MemoryStatus
    var pressureLevel: Double
    // macOS packs memory before it swaps, so the disk wrote less than this.
    var swappedNow: Double
    var swapUsed: Double

    /// Activity Monitor's "Memory Used".
    var used: Double { apps + compressed + system + gpu + hardware }
    var free: Double { cached + unused }

    var status: MemoryStatus { pressure }
}

final class MemorySampler {
    private let host = mach_host_self()
    private let page: Double = {
        var size: vm_size_t = 0
        host_page_size(mach_host_self(), &size)
        return Double(size > 0 ? size : 16384)
    }()
    private let total = Double(ProcessInfo.processInfo.physicalMemory) / gigabyte
    private let hardware: Double = {
        var usable: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        guard sysctlbyname("hw.memsize_usable", &usable, &size, nil, 0) == 0, usable > 0 else {
            return 0
        }
        return max(Double(ProcessInfo.processInfo.physicalMemory) - Double(usable), 0) / gigabyte
    }()
    private var swapouts: [(at: UInt64, count: UInt64)] = []

    /// `gpuMemory` is in bytes. The GPU holds it as wired memory, so it comes out of that part.
    func sample(gpuMemory: Double) -> MemoryStats? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let gb = { (pages: UInt32) in Double(pages) * self.page / gigabyte }

        // After a pause (the screens slept) the old counters are gone, so the pause never counts.
        let now = DispatchTime.now().uptimeNanoseconds
        swapouts.append((now, info.swapouts))
        swapouts.removeAll { now - $0.at > 60_000_000_000 }
        let swapped =
            Double((swapouts.last?.count ?? 0) &- (swapouts.first?.count ?? 0)) * page / gigabyte

        let gpu = min(gpuMemory / gigabyte, gb(info.wire_count))
        let apps = max(gb(info.internal_page_count) - gb(info.purgeable_count), 0)
        let compressed = gb(info.compressor_page_count)
        // Activity Monitor's Cached Files: file and purgeable pages. The free count holds the
        // speculative pages, which are file pages too.
        let cached = gb(info.external_page_count) + gb(info.purgeable_count)
        let unused = max(gb(info.free_count) - gb(info.speculative_count), 0)
        let system = max(total - hardware - apps - compressed - gpu - cached - unused, 0)
        // Apple doesn't say how Activity Monitor gets the height of its pressure
        // graph: this level can differ from it. The color is the same pressure.
        let available = Double(sysctlInt("kern.memorystatus_level") ?? 100) / 100
        return MemoryStats(
            total: total, apps: apps, compressed: compressed, system: system, gpu: gpu,
            hardware: hardware, cached: cached, unused: unused, pressure: pressure(),
            pressureLevel: min(max(1 - available, 0), 1), swappedNow: swapped, swapUsed: swapUsed())
    }

    private func pressure() -> MemoryStatus {
        switch sysctlInt("kern.memorystatus_vm_pressure_level") ?? 1 {
        case 4...: .slow
        case 2...: .tight
        default: .fine
        }
    }

    private func swapUsed() -> Double {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return 0 }
        return Double(usage.xsu_used) / gigabyte
    }
}
