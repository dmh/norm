import AppKit
import NormCore

struct MemoryState {
    var stats: MemoryStats?
    var apps: [AppUse] = []
}

final class MemoryMenu: InfoMenu {
    var state = MemoryState() { didSet { if isOpen { refresh() } } }
    private let bar = DrawingView(height: 26)
    private let parts = DrawingView(height: memoryPartsHeight)

    override init(finder: AppFinder) {
        super.init(finder: finder)
        add(bar)
        add(parts)
        addAppRows()
        caption.text = "Apps by memory"
        AppItems.shared.add(to: menu)
    }

    override func refresh() {
        guard let stats = state.stats else { return }
        // Nobody can quit macOS, and only its programs that belong to the user are known: it is only worth a line when
        // one part has grown.
        let apps = state.apps.filter {
            $0.app != AppFinder.macOS || $0.parts.first.map { $0.amount >= 1 } ?? false
        }
        status.show(status(stats, biggest: apps.first { $0.app != AppFinder.macOS }))
        bar.drawing = { drawMemoryBar(stats, in: $0) }
        parts.drawing = { drawMemoryParts(stats, in: $0) }
        // Smaller ones would be "0.0 GB".
        showApps(apps.prefix(Self.shownApps).filter { $0.amount >= 0.05 }, number: gb)
    }

    func status(_ stats: MemoryStats, biggest: AppUse?) -> Status {
        let advice = biggest.map { "Quit \(finder.name($0.app)) (\(gb($0.amount))) to help." } ?? "Quit an app to help."
        var status = Status(color: stats.pressure.color, number: "\(gb(stats.free)) free")
        switch stats.pressure {
        case .normal where stats.free < 4:
            status.title = "Normal"
            status.note = "Little is free, but that is fine: macOS makes room when an app needs it."
        case .normal:
            status.title = "Normal"
            status.note = "Enough memory for all apps"
        case .warning:
            status.title = "Memory is tight"
            status.note = "macOS works hard to make room. \(advice)"
        case .critical:
            status.title = "Memory is full"
            status.note = "Your Mac can get slow. \(advice)"
        }
        return status
    }
}

func gb(_ size: Double) -> String {
    size.formatted(.number.precision(.fractionLength(1))) + " GB"
}
