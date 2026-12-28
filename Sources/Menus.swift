import AppKit

struct CPUMenuState {
    var load: CPULoad?
    var efficiencyCores = 0
    var history: [Double] = []
    var usual = 0.2
    var learning = true
    var tint: NSColor?
    var busySince: Date?
    var thermal = ProcessInfo.ThermalState.nominal
    var apps: [AppUse] = []
    var stuck: (app: String, since: Date)?
}

struct GPUMenuState {
    var stats: GPUStats?
    var history: [Double] = []
    var usual = 0.2
    var learning = true
    var busySince: Date?
    var restartsSinceStart = 0
    var firstRestart: Date?
    var apps: [AppUse] = []
}

@MainActor
class InfoMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    let finder: AppFinder
    let sentence = SentenceView()
    let caption = RowView(caption: true)
    let graph = DrawingView(height: 46)
    private var appRows: [(item: NSMenuItem, row: RowView)] = []
    private(set) var isOpen = false
    private let reset: () -> Void

    init(finder: AppFinder, reset: @escaping () -> Void) {
        self.finder = finder
        self.reset = reset
        super.init()
        menu.delegate = self
    }

    @discardableResult
    func add(_ view: NSView) -> NSMenuItem {
        let item = NSMenuItem()
        item.view = view
        menu.addItem(item)
        return item
    }

    func addAppRows(caption text: String) {
        let caption = RowView(caption: true)
        caption.text = text
        add(caption)
        appRows = (0..<3).map { _ in
            let row = RowView()
            return (add(row), row)
        }
    }

    /// An app below `smallest` is left out, so no row says "0%".
    func showApps(
        _ apps: [AppUse], detail: (Double) -> String = percent, smallest: Double = 0.005,
        warn: (Double) -> Bool
    ) {
        let apps = apps.filter { $0.amount >= smallest }
        for (index, (item, row)) in appRows.enumerated() {
            item.isHidden = index >= apps.count
            guard index < apps.count else { continue }
            let use = apps[index]
            row.icon = finder.icon(use.app)
            row.text = finder.name(use.app)
            row.detail = detail(use.amount)
            row.detailColor = warn(use.amount) ? .systemOrange : .secondaryLabelColor
        }
    }

    func addActions(relearn: Bool = true) {
        menu.addItem(.separator())
        let monitor = NSMenuItem(
            title: "Open Activity Monitor", action: #selector(openActivityMonitor), keyEquivalent: "")
        monitor.target = self
        menu.addItem(monitor)
        if relearn {
            let relearn = NSMenuItem(
                title: "Learn the usual level again", action: #selector(relearnUsual),
                keyEquivalent: "")
            relearn.target = self
            menu.addItem(relearn)
        }
        let quit = NSMenuItem(
            title: "Quit Norm", action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    func showCaption(usual: Double, learning: Bool) {
        caption.text =
            "Last 4 min; dashed line: your usual level, \(percent(usual))"
            + (learning ? " (first guess)" : "")
    }

    @objc private func openActivityMonitor() {
        NSWorkspace.shared.openApplication(
            at: URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"),
            configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func relearnUsual() { reset() }

    var onOpen: (() -> Void)?

    func menuWillOpen(_ menu: NSMenu) {
        isOpen = true
        onOpen?()
        refresh()
    }

    func menuDidClose(_ menu: NSMenu) { isOpen = false }

    func refresh() {}
}

@MainActor
final class CPUMenu: InfoMenu {
    var state = CPUMenuState() { didSet { if isOpen { refresh() } } }
    private let cores = DrawingView(height: 50)
    private let temperature = RowView()

    override init(finder: AppFinder, reset: @escaping () -> Void) {
        super.init(finder: finder, reset: reset)
        add(sentence)
        add(caption)
        add(graph)
        let coresCaption = RowView(caption: true)
        coresCaption.text = "Cores now: efficiency, then performance"
        add(coresCaption)
        add(cores)
        temperature.text = "Temperature"
        add(temperature)
        menu.addItem(.separator())
        addAppRows(caption: "Apps by CPU; 100% is one full core")
        addActions()
    }

    override func refresh() {
        let state = state
        let (text, color) = story(state)
        sentence.show(text, color)
        showCaption(usual: state.usual, learning: state.learning)
        graph.drawing = { drawHistory(state.history, usual: state.usual, base: .systemBlue, in: $0) }
        cores.drawing = { rect in
            let image = renderCPU(
                state.load, efficiencyCores: state.efficiencyCores, height: 22, tint: state.tint)
            image.draw(
                in: NSRect(
                    x: rect.minX, y: rect.minY, width: image.size.width * 2,
                    height: image.size.height * 2))
        }
        switch state.thermal {
        case .nominal: (temperature.detail, temperature.detailColor) = ("Normal", .secondaryLabelColor)
        case .fair: (temperature.detail, temperature.detailColor) = ("Warm", .secondaryLabelColor)
        case .serious: (temperature.detail, temperature.detailColor) = ("Hot, CPU slowed down", .systemOrange)
        default: (temperature.detail, temperature.detailColor) = ("Very hot, CPU slowed down", .systemRed)
        }
        showApps(state.apps) { $0 >= 0.9 }
    }

    private func story(_ state: CPUMenuState) -> (String, NSColor) {
        if let stuck = state.stuck {
            return (
                "\(finder.name(stuck.app)) has kept a full core busy for \(duration(since: stuck.since)). "
                    + "If you didn't start long work in it, it may be stuck: quit it and open it again.",
                .systemOrange
            )
        }
        if state.thermal == .serious || state.thermal == .critical {
            return (
                "Your Mac is hot, so macOS slows the CPU down to cool it. Fewer heavy apps help.",
                state.thermal == .critical ? .systemRed : .systemOrange
            )
        }
        let now = average(state.history.suffix(30))
        if let since = state.busySince {
            let times = Int((now / state.usual).rounded())
            let apps = state.apps.reduce(0) { $0 + $1.amount } / Double(max(state.load?.cores.count ?? 1, 1))
            let who =
                apps < now / 2
                ? "Most of it is macOS work in the background, like Spotlight or a backup."
                : "\(state.apps.first.map { finder.name($0.app) } ?? "An app") uses the most."
            return (
                "The CPU has been \(times) times busier than usual for \(duration(since: since)). \(who)",
                times >= 4 ? .systemRed : .systemOrange
            )
        }
        return ("All normal: the CPU is at \(percent(now)), about as busy as usual.", .systemGreen)
    }
}

@MainActor
final class GPUMenu: InfoMenu {
    var state = GPUMenuState() { didSet { if isOpen { refresh() } } }
    private let memory = RowView()
    private let restarts = RowView()

    override init(finder: AppFinder, reset: @escaping () -> Void) {
        super.init(finder: finder, reset: reset)
        add(sentence)
        add(caption)
        add(graph)
        menu.addItem(.separator())
        addAppRows(caption: "Apps by GPU time")
        menu.addItem(.separator())
        memory.text = "GPU memory"
        add(memory)
        restarts.text = "GPU restarts since the Mac started"
        add(restarts)
        addActions()
    }

    override func refresh() {
        let state = state
        let (text, color) = story(state)
        sentence.show(text, color)
        showCaption(usual: state.usual, learning: state.learning)
        graph.drawing = { drawHistory(state.history, usual: state.usual, base: gpuColor, in: $0) }
        showApps(state.apps) { $0 >= 0.5 }
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        let used = state.stats?.memory ?? 0
        memory.detail =
            (used / gigabyte).formatted(.number.precision(.fractionLength(1))) + " of "
            + Int((total / gigabyte).rounded()).formatted() + " GB"
        restarts.detail = "\(state.stats?.restarts ?? 0)"
        restarts.detailColor = state.restartsSinceStart > 0 ? .systemRed : .secondaryLabelColor
    }

    private func story(_ state: GPUMenuState) -> (String, NSColor) {
        if state.restartsSinceStart > 0, let first = state.firstRestart {
            let times = state.restartsSinceStart == 1 ? "once" : "\(state.restartsSinceStart) times"
            return (
                "macOS had to restart the GPU \(times) in the last \(duration(since: first)). "
                    + "An app or the GPU driver may have a bug; the screen may have frozen or flickered.",
                .systemRed
            )
        }
        let now = average(state.history.suffix(30))
        if let since = state.busySince {
            let times = Int((now / state.usual).rounded())
            var who = "."
            if let top = state.apps.first {
                who = ". \(finder.name(top.app)) uses most of it"
                who += finder.isBrowser(top.app) ? ": probably a tab with video, 3D or heavy animation." : "."
            }
            return (
                "The GPU has been \(times) times busier than usual for \(duration(since: since))\(who)",
                times >= 4 ? .systemRed : .systemOrange
            )
        }
        return ("All normal: the GPU is at \(percent(now)), about as busy as usual.", .systemGreen)
    }
}

func duration(since date: Date) -> String {
    let seconds = max(Int(Date().timeIntervalSince(date)), 0)
    if seconds < 60 { return "\(seconds) s" }
    let minutes = seconds / 60
    return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
}
