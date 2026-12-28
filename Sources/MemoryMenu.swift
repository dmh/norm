import AppKit

struct MemoryMenuState {
    var stats: MemoryStats?
    var pressure: [(level: Double, status: MemoryStatus)] = []
    var apps: [AppUse] = []
}

@MainActor
final class MemoryMenu: InfoMenu {
    var state = MemoryMenuState() { didSet { if isOpen { refresh() } } }
    private let pressureCaption = RowView(caption: true)
    private let bar = DrawingView(height: 48)
    private static let rowHeight: CGFloat = 17
    private let columns = DrawingView(height: 6 * rowHeight + 10)

    init(finder: AppFinder) {
        super.init(finder: finder) {}
        add(sentence)
        pressureCaption.text = "Memory pressure, last 4 min"
        add(pressureCaption)
        add(graph)
        add(bar)
        add(columns)
        menu.addItem(.separator())
        addAppRows(caption: "Apps by memory")
        addActions(relearn: false)
    }

    override func refresh() {
        let state = state
        let (text, color) = story(state)
        sentence.show(text, color)
        graph.drawing = { drawPressure(state.pressure, in: $0) }
        guard let stats = state.stats else { return }
        pressureCaption.detail = stats.pressure.word
        pressureCaption.detailColor = stats.pressure == .fine ? .secondaryLabelColor : stats.pressure.color
        bar.drawing = { drawMemoryBar(stats, in: $0) }
        columns.drawing = { drawMemoryColumns(stats, rowHeight: Self.rowHeight, in: $0) }
        showApps(state.apps, detail: gb, smallest: 0.05) { _ in false }
    }

    private func story(_ state: MemoryMenuState) -> (String, NSColor) {
        guard let stats = state.stats else { return ("Reading memory…", .secondaryLabelColor) }
        let app =
            state.apps.first.map { "\(finder.name($0.app)) (\(gb($0.amount)))" } ?? "the biggest app"
        switch stats.status {
        case .slow:
            return (
                "Your Mac is slow because of memory: macOS works very hard to make room. "
                    + "Quit \(app) to help.", .systemRed
            )
        case .tight:
            return (
                "Memory is tight: macOS works hard to make room. Quitting \(app) would help.",
                .systemOrange
            )
        case .fine where stats.free < 4:
            return (
                "Memory looks full, but it is fine: macOS packs app memory and keeps "
                    + "\(gb(stats.free)) free. Nothing is slow.", .systemGreen
            )
        case .fine:
            return ("All normal: \(gb(stats.free)) free, and nothing is slow.", .systemGreen)
        }
    }
}

func gb(_ size: Double) -> String {
    size.formatted(.number.precision(.fractionLength(1))) + " GB"
}
