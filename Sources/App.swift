import AppKit
import IOKit.ps
import notify

/// To save battery: it draws an item only when it looks different, reads less often on
/// battery while no menu is open, and stops while the screens sleep or another user is in.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var cpuItem: NSStatusItem!
    private var gpuItem: NSStatusItem!
    private var memoryItem: NSStatusItem!
    private let cpu = CPUSampler()
    private let gpu = GPUSampler()
    private let memory = MemorySampler()
    private let cpuUsual = UsualLevel(key: "cpuUsual", start: 0.2, lowest: 0.1)
    private let gpuUsual = UsualLevel(key: "gpuUsual", start: 0.2, lowest: 0.1)
    private let finder = AppFinder()
    private lazy var cpuMenu = CPUMenu(finder: finder) { [weak self] in self?.cpuUsual.reset() }
    private lazy var gpuMenu = GPUMenu(finder: finder) { [weak self] in self?.gpuUsual.reset() }
    private lazy var memoryMenu = MemoryMenu(finder: finder)
    private let processTimes = ProcessTimes()
    private let cpuTimes = TimeRates()
    private let gpuTimes = TimeRates()
    private let stuckWatch = StuckWatch()

    private var cpuLoad: CPULoad?
    private var gpuStats: GPUStats?
    private var memoryStats: MemoryStats?
    private var cpuHistory: [Double] = []
    private var gpuHistory: [Double] = []
    private var pressureHistory: [(level: Double, status: MemoryStatus)] = []
    private var cpuBusySince: Date?
    private var gpuBusySince: Date?
    private var cpuTint: NSColor?
    private var cpuRates: [pid_t: Double] = [:]
    private var gpuRates: [pid_t: Double] = [:]
    private var memoryUse: [pid_t: Double] = [:]
    private var appsRead = 0
    private var appsForgotten = 0
    private var stuck: (app: String, since: Date)?
    private var firstRestarts: Int?
    private var seenRestarts: Int?
    private var firstRestart: Date?
    private var lastRestart: Date?

    private var drawnCPU: (steps: [Int], tint: NSColor?)?
    private var drawnGPU: [Int]?
    private var drawnMemory: (number: String, status: MemoryStatus?)?
    private var memoryDrawn = 0
    private var onBattery = false
    private var powerToken: Int32 = 0

    private var ticks = 0
    private var timer: Timer?
    private var timerStep = 0
    private var stopSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `kill` and `make run` stop the app with SIGTERM. Quit the normal way
        // instead, so the usual levels are saved.
        signal(SIGTERM, SIG_IGN)
        let stopSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        stopSignal.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        stopSignal.resume()
        self.stopSignal = stopSignal

        // macOS puts a new item left of the older ones: this order shows CPU, GPU, memory.
        // The autosave names keep the places the user drags them to.
        memoryItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        memoryItem.autosaveName = "memory"
        memoryItem.menu = memoryMenu.menu
        gpuItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        gpuItem.autosaveName = "gpu"
        gpuItem.menu = gpuMenu.menu
        cpuItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        cpuItem.autosaveName = "cpu"
        cpuItem.menu = cpuMenu.menu
        for menu in [cpuMenu, gpuMenu, memoryMenu] as [InfoMenu] {
            menu.onOpen = { [weak self] in self?.menuOpened() }
        }

        watchPower()
        let workspace = NSWorkspace.shared.notificationCenter
        for (name, running) in [
            (NSWorkspace.screensDidSleepNotification, false),
            (NSWorkspace.sessionDidResignActiveNotification, false),
            (NSWorkspace.screensDidWakeNotification, true),
            (NSWorkspace.sessionDidBecomeActiveNotification, true),
        ] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { running ? self?.start() : self?.stop() }
            }
        }
        start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        cpuUsual.save()
        gpuUsual.save()
    }

    private func start() {
        guard timer == nil else { return }
        _ = cpu.sample()  // sets the starting point
        // "busy for" and "stuck for" must not count the hours asleep.
        cpuHistory = []
        gpuHistory = []
        pressureHistory = []
        cpuBusySince = nil
        gpuBusySince = nil
        cpuTimes.forget()
        _ = stuckWatch.update([:])
        stuck = nil
        drawnCPU = nil
        drawnGPU = nil
        drawnMemory = nil
        drawItems()
        schedule()
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
    }

    private var step: Int {
        if anyMenuOpen { return 1 }
        return ProcessInfo.processInfo.isLowPowerModeEnabled ? 4 : onBattery ? 2 : 1
    }

    private func schedule() {
        let step = step
        guard timer == nil || step != timerStep else { return }
        timer?.invalidate()
        let timer = Timer(timeInterval: TimeInterval(step), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // Lets macOS fire it together with other timers, so the Mac wakes less.
        timer.tolerance = 0.3 * Double(step)
        // The common modes keep it running while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        timerStep = step
    }

    private func watchPower() {
        readPower()
        notify_register_dispatch(kIOPSNotifyPowerSource, &powerToken, .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.readPower() }
        }
    }

    private func readPower() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue()
        else { return }
        onBattery = (source as String) == kIOPSBatteryPowerValue
    }

    private var anyMenuOpen: Bool { cpuMenu.isOpen || gpuMenu.isOpen || memoryMenu.isOpen }

    private func tick() {
        // One reading stands for the seconds since the one before: the
        // histories and the usual levels count a value for each second.
        let seconds = timerStep
        ticks += seconds
        if let load = cpu.sample() {
            cpuLoad = load
            for _ in 0..<seconds {
                keep(&cpuHistory, load.total)
                cpuUsual.add(load.total)
            }
        }
        if let stats = gpu.sample() {
            gpuStats = stats
            for _ in 0..<seconds {
                keep(&gpuHistory, stats.load)
                gpuUsual.add(stats.load)
            }
            noteRestarts(stats.restarts)
        }
        if let stats = memory.sample(gpuMemory: gpuStats?.memory ?? 0) {
            memoryStats = stats
            for _ in 0..<seconds { keep(&pressureHistory, (stats.pressureLevel, stats.pressure)) }
        }
        cpuBusySince = busySince(cpuBusySince, history: cpuHistory, usual: cpuUsual.value)
        gpuBusySince = busySince(gpuBusySince, history: gpuHistory, usual: gpuUsual.value)
        let ratio = average(cpuHistory.suffix(30)) / cpuUsual.value
        cpuTint = cpuBusySince != nil ? timesColor(ratio, base: .clear) : nil
        // Reading all processes costs the most, so it runs less often.
        if ticks - appsRead >= (anyMenuOpen ? 2 : 10) { readApps() }
        drawItems()
        fillMenus()
        schedule()  // the power source may have changed, or a menu closed
    }

    private func noteRestarts(_ restarts: Int) {
        if firstRestarts == nil { firstRestarts = restarts }
        if restarts > seenRestarts ?? restarts {
            lastRestart = Date()
            if firstRestart == nil { firstRestart = lastRestart }
        }
        seenRestarts = restarts
        if let last = lastRestart, Date().timeIntervalSince(last) >= 3600 {
            firstRestarts = restarts
            firstRestart = nil
            lastRestart = nil
        }
    }

    private func menuOpened() {
        schedule()  // a reading each second while the menu is open
        // GPU times are read only while the GPU menu is open: this reading is the starting
        // point, and the shares show with the next one, a second or two later.
        if gpuMenu.isOpen { gpuTimes.forget() }
        if ticks > appsRead {
            readApps()
        } else if gpuMenu.isOpen {
            readGPUApps()
        }
        groupApps()
        fillMenus()
    }

    private func readGPUApps() {
        gpuRates = gpuTimes.rates(gpu.appTimes())
    }

    private func readApps() {
        appsRead = ticks
        let processes = processTimes.read()
        cpuRates = cpuTimes.rates(processes.times)
        if gpuMenu.isOpen { readGPUApps() }
        memoryUse = processes.memory
        if ticks - appsForgotten >= 60 {
            appsForgotten = ticks
            finder.forget(keeping: processes.all)
        }
        if let full = stuckWatch.update(cpuRates), Date().timeIntervalSince(full.since) >= 120,
            let app = finder.app(of: full.pid)
        {
            stuck = (app, full.since)
        } else {
            stuck = nil
        }
        groupApps()
    }

    private var cpuApps: [AppUse] = []
    private var gpuApps: [AppUse] = []
    private var memoryApps: [AppUse] = []

    private func groupApps() {
        if cpuMenu.isOpen { cpuApps = finder.byApp(cpuRates) }
        if gpuMenu.isOpen { gpuApps = finder.byApp(gpuRates) }
        if memoryMenu.isOpen { memoryApps = finder.byApp(memoryUse) }
    }

    private func drawItems() {
        let height = NSStatusBar.system.thickness
        let steps = cpuSteps(cpuLoad)
        if drawnCPU?.steps != steps || drawnCPU?.tint != cpuTint {
            cpuItem.button?.image = renderCPU(
                cpuLoad, efficiencyCores: cpu.efficiencyCores, height: height, tint: cpuTint)
            drawnCPU = (steps, cpuTint)
        }
        let graph = Array(gpuHistory.suffix(Int(graphSize.width) + 1))
        let look = graphLook(graph, usual: gpuUsual.value)
        if drawnGPU != look {
            gpuItem.button?.image = renderGPU(graph, usual: gpuUsual.value, height: height)
            drawnGPU = look
        }
        // Free memory moves by a tenth every few seconds. The number follows
        // it every 5 seconds, so it doesn't flicker; a new color shows at once.
        let number = memoryNumber(memoryStats)
        let statusChanged = drawnMemory?.status != memoryStats?.status
        if statusChanged || (drawnMemory?.number != number && ticks - memoryDrawn >= 5) {
            memoryItem.button?.image = renderMemoryNumber(memoryStats, height: height)
            drawnMemory = (number, memoryStats?.status)
            memoryDrawn = ticks
        }
    }

    private func fillMenus() {
        if cpuMenu.isOpen {
            cpuMenu.state = CPUMenuState(
                load: cpuLoad, efficiencyCores: cpu.efficiencyCores, history: cpuHistory,
                usual: cpuUsual.value, learning: cpuUsual.learnedMinutes < UsualLevel.needed,
                tint: cpuTint, busySince: cpuBusySince,
                thermal: ProcessInfo.processInfo.thermalState, apps: cpuApps, stuck: stuck)
        }
        if gpuMenu.isOpen {
            gpuMenu.state = GPUMenuState(
                stats: gpuStats, history: gpuHistory, usual: gpuUsual.value,
                learning: gpuUsual.learnedMinutes < UsualLevel.needed, busySince: gpuBusySince,
                restartsSinceStart: (gpuStats?.restarts ?? 0) - (firstRestarts ?? 0),
                firstRestart: firstRestart, apps: gpuApps)
        }
        if memoryMenu.isOpen {
            memoryMenu.state = MemoryMenuState(
                stats: memoryStats, pressure: pressureHistory, apps: memoryApps)
        }
    }
}

/// Adds a value and keeps the last 5 minutes: enough for the 4 minute graph
/// and the 30 second average before it.
private func keep<Value>(_ history: inout [Value], _ value: Value) {
    history.append(value)
    if history.count > 300 { history.removeFirst(history.count - 300) }
}

/// Not before 30 seconds of readings: the first ones after a start or a wake are a burst.
private func busySince(_ since: Date?, history: [Double], usual: Double) -> Date? {
    history.count >= 30 && average(history.suffix(30)) / usual >= 2 ? since ?? Date() : nil
}
