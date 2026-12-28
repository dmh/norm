import Darwin

struct CPULoad {
    var user: Double
    var system: Double
    var cores: [Double]

    var total: Double { user + system }
}

final class CPUSampler {
    private let host = mach_host_self()
    private var last: [UInt32] = []

    /// Efficiency cores come first in the core order on Apple Silicon.
    let efficiencyCores = sysctlInt("hw.perflevel1.logicalcpu") ?? 0

    func sample() -> CPULoad? {
        guard let now = readTicks() else { return nil }
        defer { last = now }
        guard last.count == now.count else { return nil }

        let perCore = Int(CPU_STATE_MAX)
        var user = 0.0
        var system = 0.0
        var all = 0.0
        var cores: [Double] = []
        for start in stride(from: 0, to: now.count, by: perCore) {
            // The counters are 32 bits and wrap, so subtract with wrapping.
            func delta(_ state: Int32) -> Double {
                Double(now[start + Int(state)] &- last[start + Int(state)])
            }
            let coreUser = delta(CPU_STATE_USER) + delta(CPU_STATE_NICE)
            let coreSystem = delta(CPU_STATE_SYSTEM)
            let coreAll = coreUser + coreSystem + delta(CPU_STATE_IDLE)
            user += coreUser
            system += coreSystem
            all += coreAll
            cores.append(coreAll > 0 ? (coreUser + coreSystem) / coreAll : 0)
        }
        guard all > 0 else { return CPULoad(user: 0, system: 0, cores: cores) }
        return CPULoad(user: user / all, system: system / all, cores: cores)
    }

    private func readTicks() -> [UInt32]? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var count: mach_msg_type_number_t = 0
        let result = host_processor_info(
            host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &count)
        guard result == KERN_SUCCESS, let info else { return nil }
        defer {
            let bytes = Int(count) * MemoryLayout<integer_t>.stride
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), vm_size_t(bytes))
        }
        return (0..<Int(count)).map { UInt32(bitPattern: info[$0]) }
    }
}

func sysctlInt(_ name: String) -> Int? {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
}

func percent(_ share: Double) -> String {
    "\(Int((share * 100).rounded()))%"
}
