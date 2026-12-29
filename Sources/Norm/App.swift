import AppKit
import IOKit.ps
import NormCore
import OSLog
import notify

let log = Logger(subsystem: AppInfo.id, category: "app")

/// To save battery: it draws an icon only when it looks different, reads less often on
/// battery while no menu is open, and stops while the screens sleep or another user is in.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var cpuItem: NSStatusItem!
    private var gpuItem: NSStatusItem!
    private var memoryItem: NSStatusItem!
    private let finder = AppFinder()
    private lazy var cpuMenu = LoadMenu("CPU", color: .systemBlue, finder: finder)
    private lazy var gpuMenu = LoadMenu("GPU", color: gpuColor, finder: finder)
    private lazy var memoryMenu = MemoryMenu(finder: finder)

    private let cpu = CPUSampler()
    private let gpu = GPUSampler()
    private let memory = MemorySampler()
    private let cpuWatch = LoadWatch(usual: UsualLevel(key: "cpuUsual"))
    private let gpuWatch = LoadWatch(usual: UsualLevel(key: "gpuUsual"))
    private lazy var apps = AppReader(finder: finder, gpu: gpu)
    private var cpuLoad: CPULoad?
    private var gpuMemory = 0.0
    private var memoryStats: MemoryStats?
    private var stuck: StuckApp?
    private var appsRead = 0

    private var drawnCPU: (steps: [Int], busyness: Busyness)?
    private var drawnGPU: (pixels: [Int], busyness: Busyness)?
    private var drawnMemory: (number: String, pressure: MemoryPressure?)?
    private var memoryDrawn = 0
    private var onBattery = false
    private var powerToken: Int32 = 0

    /// In seconds.
    private var ticks = 0
    private var timer: Timer?
    private var timerStep = 0
    private var stopSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        OtherNorm.quit()

        // `make dev` and `install.sh` stop the app with SIGTERM. Quit the normal way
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
        for (item, name) in [(cpuItem, "CPU"), (gpuItem, "GPU"), (memoryItem, "Free memory")] {
            item?.button?.setAccessibilityLabel("\(AppInfo.name): \(name)")
        }
        // Not an orange icon: orange has a meaning in all three.
        if AppInfo.isDev {
            cpuItem.button?.imagePosition = .imageTrailing
            cpuItem.button?.attributedTitle = NSAttributedString(
                string: "dev",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 9, weight: .semibold),
                    .foregroundColor: NSColor.systemOrange,
                ])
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

        if CommandLine.arguments.contains("--start-at-login") { StartAtLogin.set(true) }
        let login = StartAtLogin.isOn
        log.notice("started version \(AppInfo.version, privacy: .public), start at login: \(login)")
        AppItems.shared.updater.finish()
    }

    func applicationWillTerminate(_ notification: Notification) {
        cpuWatch.usual.save()
        gpuWatch.usual.save()
    }

    private func start() {
        guard timer == nil else { return }
        _ = cpu.sample()  // sets the starting point
        cpuWatch.forget()
        gpuWatch.forget()
        apps.forget()
        readApps()  // the same for the apps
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
        ticks += timerStep
        if let load = cpu.sample() {
            cpuLoad = load
            cpuWatch.add(load.total, seconds: timerStep)
        }
        if let stats = gpu.sample() {
            gpuMemory = stats.memory
            gpuWatch.add(stats.load, seconds: timerStep)
        }
        if let stats = memory.sample(gpuMemory: gpuMemory) { memoryStats = stats }
        // Reading all processes costs the most, so it runs less often.
        if ticks - appsRead >= (anyMenuOpen ? 1 : 10) { readApps() }
        drawItems()
        fillMenus()
        schedule()  // the power source may have changed, or a menu closed
    }

    private func menuOpened() {
        schedule()  // a reading each second while the menu is open
        if ticks > appsRead { readApps() }
        fillMenus()
    }

    private func readApps() {
        let seconds = ticks - appsRead
        appsRead = ticks
        let reading = apps.read()
        if let cpu = reading.cpu { cpuWatch.add(cpu, seconds: seconds) }
        if let gpu = reading.gpu { gpuWatch.add(gpu, seconds: seconds) }
        stuck = reading.stuck
    }

    private func drawItems() {
        let height = NSStatusBar.system.thickness
        let steps = cpuSteps(cpuLoad)
        if drawnCPU?.steps != steps || drawnCPU?.busyness != cpuWatch.busyness {
            cpuItem.button?.image = renderCPU(
                cpuLoad, efficiencyCores: cpu.efficiencyCores, busyness: cpuWatch.busyness, height: height)
            drawnCPU = (steps, cpuWatch.busyness)
        }
        let usual = gpuWatch.usual.value
        let pixels = gpuPixels(gpuWatch.history, usual: usual)
        if drawnGPU?.pixels != pixels || drawnGPU?.busyness != gpuWatch.busyness {
            gpuItem.button?.image = renderGPU(
                gpuWatch.history, usual: usual, busyness: gpuWatch.busyness, height: height)
            drawnGPU = (pixels, gpuWatch.busyness)
        }
        // Free memory moves by a tenth every few seconds. The number follows
        // it every 5 seconds, so it doesn't flicker; a new color shows at once.
        let number = memoryNumber(memoryStats)
        let newColor = drawnMemory?.pressure != memoryStats?.pressure
        if newColor || (drawnMemory?.number != number && ticks - memoryDrawn >= 5) {
            memoryItem.button?.image = renderMemoryNumber(memoryStats, height: height)
            drawnMemory = (number, memoryStats?.pressure)
            memoryDrawn = ticks
        }
    }

    private func fillMenus() {
        if cpuMenu.isOpen {
            var state = LoadState(cpuWatch)
            state.thermal = ProcessInfo.processInfo.thermalState
            state.stuck = stuck
            cpuMenu.state = state
        }
        if gpuMenu.isOpen { gpuMenu.state = LoadState(gpuWatch) }
        if memoryMenu.isOpen { memoryMenu.state = MemoryState(stats: memoryStats, apps: apps.memory) }
    }
}

extension LoadState {
    init(_ watch: LoadWatch) {
        self.init(
            load: watch.load, busyness: watch.busyness, busySince: watch.busySince, history: watch.history,
            usual: watch.usual.value, isLearned: watch.usual.isLearned, apps: watch.apps)
    }
}
