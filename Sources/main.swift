import AppKit

let arguments = CommandLine.arguments

if let index = arguments.firstIndex(of: "--preview"), index + 1 < arguments.count {
    exit(writePreview(to: arguments[index + 1]) ? 0 : 1)
}

if arguments.contains("--sample") {
    let sampler = CPUSampler()
    let gpu = GPUSampler()
    let finder = AppFinder()
    let processes = ProcessTimes()
    let cpuTimes = TimeRates()
    let gpuTimes = TimeRates()
    let memory = MemorySampler()
    var memorySeconds = 0
    _ = sampler.sample()
    _ = memory.sample(gpuMemory: 0)
    _ = cpuTimes.rates(processes.read().times)
    _ = gpuTimes.rates(gpu.appTimes())
    for _ in 0..<3 {
        Thread.sleep(forTimeInterval: 1)
        guard let load = sampler.sample() else { exit(1) }
        let cores = load.cores.map { percent($0) }.joined(separator: " ")
        let stats = gpu.sample()
        print(
            "cpu \(percent(load.total)) user \(percent(load.user))",
            "system \(percent(load.system)) | cores \(cores)",
            "| gpu \(stats.map { percent($0.load) } ?? "none")",
            "memory \(Int((stats?.memory ?? 0) / 1_048_576)) MB restarts \(stats?.restarts ?? 0)")
        memorySeconds += 1
        if let m = memory.sample(gpuMemory: stats?.memory ?? 0) {
            print(
                "memory: used \(gb(m.used)) (apps \(gb(m.apps)), compressed",
                "\(gb(m.compressed)), macOS \(gb(m.system)), GPU \(gb(m.gpu)), hardware",
                "\(gb(m.hardware))), free \(gb(m.free)) (cached \(gb(m.cached)), unused",
                "\(gb(m.unused))) | pressure \(m.pressure.word), level \(percent(m.pressureLevel))",
                "| to disk \(gb(m.swappedNow)) in \(memorySeconds) s, on disk \(gb(m.swapUsed))",
                "| menu bar \(memoryNumber(m))")
        }
    }
    let read = processes.read()
    for (name, rates) in [
        ("cpu apps", cpuTimes.rates(read.times)),
        ("gpu apps", gpuTimes.rates(gpu.appTimes())),
    ] {
        let top = finder.byApp(rates).prefix(3).map { "\(finder.name($0.app)) \(percent($0.amount))" }
        print(name + ":", top.joined(separator: ", "))
    }
    let top = finder.byApp(read.memory).prefix(3).map { "\(finder.name($0.app)) \(gb($0.amount))" }
    print("memory apps:", top.joined(separator: ", "))
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
