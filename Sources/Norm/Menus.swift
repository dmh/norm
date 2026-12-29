// The menus. Each starts with a status, and all its numbers are measured: Norm names no cause that it doesn't know.

import AppKit
import NormCore

@MainActor
class InfoMenu: NSObject, NSMenuDelegate {
    static let shownApps = 5

    let menu = NSMenu()
    let finder: AppFinder
    let status = StatusView()
    let caption = RowView(caption: true)
    private var appRows: [(item: NSMenuItem, row: RowView)] = []
    private(set) var isOpen = false
    var onOpen: (() -> Void)?

    init(finder: AppFinder) {
        self.finder = finder
        super.init()
        menu.delegate = self
        add(status)
    }

    @discardableResult
    func add(_ view: NSView) -> NSMenuItem {
        let item = NSMenuItem()
        item.view = view
        menu.addItem(item)
        return item
    }

    func addAppRows() {
        menu.addItem(.separator())
        add(caption)
        appRows = (0..<Self.shownApps).map { _ in
            let row = RowView()
            return (add(row), row)
        }
    }

    func showApps(_ apps: [AppUse], number: (Double) -> String) {
        for (index, (item, row)) in appRows.enumerated() {
            item.isHidden = index >= apps.count
            guard index < apps.count else { continue }
            let use = apps[index]
            row.icon = finder.icon(use.app)
            row.text = finder.name(use.app)
            row.parts = use.parts.map { "\($0.name) \(number($0.amount))" }
            row.detail = number(use.amount)
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        isOpen = true
        onOpen?()
        refresh()
    }

    func menuDidClose(_ menu: NSMenu) { isOpen = false }

    func refresh() {}
}

struct LoadState {
    var load = 0.0
    var busyness = Busyness.normal
    var busySince: Date?
    var history: [Double] = []
    var usual = 0.2
    /// In the first hour, the usual level is a guess.
    var isLearned = true
    var apps: [AppUse] = []
    // Only for the CPU:
    var thermal = ProcessInfo.ThermalState.nominal
    var stuck: StuckApp?
}

/// A process that has kept a full core busy. `program` is its name, when it isn't the app itself.
struct StuckApp {
    var app: String
    var program: String?
    var since: Date
}

/// The menu of the CPU and the one of the GPU.
final class LoadMenu: InfoMenu {
    var state = LoadState() { didSet { if isOpen { refresh() } } }
    private let part: String
    private let color: NSColor
    private let graph = DrawingView(height: loadGraphHeight)
    private let others = RowView(gray: true)

    /// `part` is "CPU" or "GPU".
    init(_ part: String, color: NSColor, finder: AppFinder) {
        self.part = part
        self.color = color
        super.init(finder: finder)
        add(graph)
        addAppRows()
        caption.text = "Apps, last \(LoadWatch.window) s"
        caption.detail = "whole \(part) = 100%"
        add(others)
        AppItems.shared.add(to: menu)
    }

    override func refresh() {
        let state = state
        status.show(status(state))
        graph.drawing = { [color] in
            drawLoadGraph(state.history, usual: state.usual, isLearned: state.isLearned, color: color, in: $0)
        }
        // Smaller ones would be "0.0%".
        let apps = state.apps.prefix(Self.shownApps).filter { $0.amount >= 0.0005 }
        showApps(apps, number: share)
        let rest = state.load - apps.reduce(0) { $0 + $1.amount }
        others.text = apps.isEmpty ? "No app uses the \(part) now" : "All others"
        others.detail = apps.isEmpty ? "" : share(max(rest, 0))
    }

    func status(_ state: LoadState) -> Status {
        var status = Status(number: percent(state.load))
        let usual = "Usually below \(percent(state.usual))"
        if state.thermal == .serious || state.thermal == .critical {
            status.color = state.thermal == .critical || state.busyness == .veryBusy ? .systemRed : .systemOrange
            status.title = "Your Mac is hot"
            status.note = "macOS slows the CPU down to cool it. Fewer heavy apps help."
        } else if state.history.count < LoadWatch.window {
            status.color = .secondaryLabelColor
            status.title = "Measuring"
            status.note = "After a start or a wake, it takes \(LoadWatch.window) s."
        } else if let since = state.busySince {
            status.color = state.busyness.color(normal: .systemGreen)
            let isVery = state.busyness == .veryBusy
            if state.isLearned {
                status.title = isVery ? "Much busier than usual" : "Busier than usual"
                status.note = "For \(duration(since: since)). \(usual)"
            } else {
                status.title = isVery ? "Very busy" : "Busy"
                status.note = "For \(duration(since: since)). Norm is still learning what is usual."
            }
        } else if let stuck = state.stuck {
            status.color = .systemOrange
            (status.title, status.note) = text(stuck)
        } else if state.isLearned {
            status.title = state.load > state.usual ? "A little busier than usual" : "Normal"
            status.note = usual
        } else {
            status.title = "Not busy"
            status.note = "In the first hour, Norm learns what is usual."
        }
        return status
    }

    private func text(_ stuck: StuckApp) -> (title: String, note: String) {
        let name = finder.name(stuck.app)
        let isBusy = "keeps a full core busy"
        let time = "For \(duration(since: stuck.since))"
        guard let program = stuck.program else {
            return (
                "\(name) \(isBusy)",
                "\(time). If you didn't start long work in it, it may be stuck: quit it and open it again."
            )
        }
        if stuck.app == AppFinder.macOS {
            return ("\(name) \(isBusy)", "\(time), for \(program). If it doesn't end, restart your Mac.")
        }
        return (
            "\(program) \(isBusy)",
            "\(time), in \(name). If you didn't start long work with it, it may be stuck: stop it."
        )
    }
}

func duration(since date: Date) -> String {
    let seconds = max(Int(Date().timeIntervalSince(date)), 0)
    if seconds < 60 { return "\(seconds) s" }
    let minutes = seconds / 60
    return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
}

func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }

/// With one more digit, as in Activity Monitor: most apps use less than 1% of the whole CPU.
func share(_ amount: Double) -> String {
    (amount * 100).formatted(.number.precision(.fractionLength(1))) + "%"
}
