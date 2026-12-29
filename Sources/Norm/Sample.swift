// `make sample`: prints three readings, one a second, to compare with `top` and Activity Monitor, and then the lists of
// apps as in the menus. Only in debug builds.

#if DEBUG

import Foundation
import NormCore

@MainActor
func printSample() -> Bool {
    let cpu = CPUSampler()
    let gpu = GPUSampler()
    let memory = MemorySampler()
    let finder = AppFinder()
    let apps = AppReader(finder: finder, gpu: gpu)
    let watches = [LoadWatch(usual: UsualLevel(key: "sampleCPU")), LoadWatch(usual: UsualLevel(key: "sampleGPU"))]
    _ = cpu.sample()
    _ = memory.sample(gpuMemory: 0)
    _ = apps.read()
    for second in 1...3 {
        Thread.sleep(forTimeInterval: 1)
        guard let load = cpu.sample() else { return false }
        let stats = gpu.sample()
        watches[0].add(load.total, seconds: 1)
        watches[1].add(stats?.load ?? 0, seconds: 1)
        print(
            "cpu \(percent(load.total)) user \(percent(load.user))",
            "system \(percent(load.system)) | cores \(load.cores.map(percent).joined(separator: " "))",
            "| gpu \(stats.map { percent($0.load) } ?? "none")",
            "memory \(Int((stats?.memory ?? 0) / 1_048_576)) MB")
        if let m = memory.sample(gpuMemory: stats?.memory ?? 0) {
            print(
                "memory: used \(gb(m.used)) (apps \(gb(m.apps)), compressed",
                "\(gb(m.compressed)), macOS \(gb(m.system)), GPU \(gb(m.gpu)), hardware",
                "\(gb(m.hardware))), free \(gb(m.free)) (cached \(gb(m.cached)), unused",
                "\(gb(m.unused))) | pressure \(m.pressure)",
                "| to disk \(gb(m.swappedNow)) in \(second) s, on disk \(gb(m.swapUsed))",
                "| menu bar \(memoryNumber(m))")
        }
    }
    let reading = apps.read()
    watches[0].add(reading.cpu ?? [], seconds: 3)
    watches[1].add(reading.gpu ?? [], seconds: 3)
    func show(_ name: String, _ apps: [AppUse], _ number: (Double) -> String) {
        print("\(name):")
        for use in apps.prefix(InfoMenu.shownApps) {
            let parts = use.parts.map { "\($0.name) \(number($0.amount))" }.joined(separator: ", ")
            print("  \(finder.name(use.app)) \(number(use.amount))\(parts.isEmpty ? "" : " (\(parts))")")
        }
    }
    for (name, watch) in zip(["cpu", "gpu"], watches) {
        let found = watch.apps.reduce(0) { $0 + $1.amount }
        show("\(name), \(share(watch.load)), all apps together \(share(found))", watch.apps, share)
    }
    show("memory", apps.memory, gb)
    return true
}

#endif
