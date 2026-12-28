import AppKit

func memoryNumber(_ stats: MemoryStats?) -> String {
    stats.map { $0.free.formatted(.number.precision(.fractionLength(1))) } ?? "–"
}

private func numberFont(_ scale: CGFloat) -> NSFont {
    let probe = NSFont.monospacedSystemFont(ofSize: 100, weight: .regular)
    return .monospacedSystemFont(ofSize: 9.5 / (probe.capHeight / 100) * scale, weight: .regular)
}

/// The block keeps the width of its widest number, so it never jumps.
func renderMemoryNumber(_ stats: MemoryStats?, height: CGFloat) -> NSImage {
    let color = stats.map(freeColor) ?? .tertiaryLabelColor
    let big = numberFont(1)
    let small = numberFont(0.72)
    let separator = Locale.current.decimalSeparator ?? "."
    let parts = memoryNumber(stats).components(separatedBy: separator)
    let whole = NSMutableAttributedString(
        string: parts[0], attributes: [.font: big, .foregroundColor: color])
    let tenths = NSMutableAttributedString(
        string: parts.count > 1 ? separator + parts[1] : "",
        attributes: [.font: small, .foregroundColor: color])
    // Mono fonts give the comma a whole digit's room: pull the comma closer
    // to the whole GB, and the tenth closer to the comma.
    let digit = NSAttributedString(string: "8", attributes: [.font: big]).size().width
    let squeeze = digit * 0.15
    let smallSqueeze = NSAttributedString(string: "8", attributes: [.font: small]).size().width * 0.3
    if tenths.length > 0 {
        whole.addAttribute(.kern, value: -squeeze, range: NSRange(location: whole.length - 1, length: 1))
        tenths.addAttribute(.kern, value: -smallSqueeze, range: NSRange(location: 0, length: 1))
    }
    let total = stats?.total ?? Double(ProcessInfo.processInfo.physicalMemory) / gigabyte
    let digits = CGFloat(max(String(Int(total)).count, 2))
    let widestTenths = NSAttributedString(string: separator + "8", attributes: [.font: small])
    let width = ceil(digit * digits - squeeze + widestTenths.size().width - smallSqueeze)
    return NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
        let baseline = (rect.height / 2 - big.capHeight / 2).rounded()
        let left = width - whole.size().width - tenths.size().width
        whole.draw(at: NSPoint(x: left, y: baseline + big.descender))
        tenths.draw(at: NSPoint(x: left + whole.size().width, y: baseline + small.descender))
        return true
    }
}

func freeColor(_ stats: MemoryStats) -> NSColor {
    stats.status == .fine ? .labelColor : stats.status.color
}

var memorySystemColor: NSColor { .systemBlue }
var memoryAppColor: NSColor { .systemTeal }

/// Names in Activity Monitor's words where it has them. The case order is the order of the bar.
enum MemoryKind: CaseIterable {
    case apps, compressed, system, gpu, hardware, cached, unused

    var name: String {
        switch self {
        case .apps: "App Memory"
        case .compressed: "Compressed"
        case .system: "Wired: macOS"
        case .gpu: "Wired: GPU"
        case .hardware: "Hardware"
        case .cached: "Cached Files"
        case .unused: "Unused"
        }
    }

    var color: NSColor {
        switch self {
        case .apps: memoryAppColor
        case .compressed: memoryAppColor.withAlphaComponent(0.45)
        case .system: memorySystemColor
        case .gpu: gpuColor
        case .hardware: memorySystemColor.withAlphaComponent(0.4)
        case .cached: .labelColor.withAlphaComponent(0.32)
        case .unused: .labelColor.withAlphaComponent(0.08)
        }
    }

    var isFree: Bool { self == .cached || self == .unused }

    func size(_ stats: MemoryStats) -> Double {
        switch self {
        case .apps: stats.apps
        case .compressed: stats.compressed
        case .system: stats.system
        case .gpu: stats.gpu
        case .hardware: stats.hardware
        case .cached: stats.cached
        case .unused: stats.unused
        }
    }

    func fill(_ rect: NSRect) {
        color.setFill()
        rect.fill(using: .sourceOver)
        if self == .unused {
            NSColor.labelColor.withAlphaComponent(0.35).setStroke()
            let outline = NSBezierPath(rect: rect.insetBy(dx: 0.25, dy: 0.25))
            outline.lineWidth = 0.5
            outline.stroke()
        }
    }
}

func drawPressure(_ history: [(level: Double, status: MemoryStatus)], in rect: NSRect) {
    drawLevels(
        history.map(\.level),
        levels: history.map {
            switch $0.status {
            case .fine: 0
            case .tight: 1
            case .slow: 2
            }
        }, base: .systemGreen, in: rect)
}

func drawMemoryBar(_ stats: MemoryStats, in rect: NSRect) {
    let gap: CGFloat = 1
    let barHeight: CGFloat = 14
    let parts = MemoryKind.allCases.map { ($0, $0.size(stats)) }.filter { $0.1 > 0 }
    let unit = (rect.width - gap * CGFloat(parts.count - 1)) / max(stats.total, 1)
    let bottom = rect.minY + 2
    var x = rect.minX
    var usedEnd = x
    for (kind, size) in parts {
        let width = CGFloat(size) * unit
        kind.fill(NSRect(x: x, y: bottom, width: width, height: barHeight))
        x += width + gap
        if !kind.isFree { usedEnd = x - gap }
    }
    let lineY = bottom + barHeight + 5
    bracket(from: rect.minX, to: usedEnd, y: lineY)
    bracket(from: usedEnd + gap, to: rect.maxX, y: lineY)
    let font = NSFont.systemFont(ofSize: 11)
    write("Memory Used \(gb(stats.used))", x: rect.minX, midY: lineY + 10, font: font, color: .labelColor)
    write(
        "Free \(gb(stats.free))", x: rect.maxX, midY: lineY + 10, font: font,
        color: freeColor(stats), right: true)
}

func drawMemoryColumns(_ stats: MemoryStats, rowHeight: CGFloat, in rect: NSRect) {
    let small = NSFont.systemFont(ofSize: 10.5)
    let bold = NSFont.systemFont(ofSize: 10.5, weight: .semibold)
    let middle = rect.minX + 134
    let columns = [(start: rect.minX, end: middle - 7), (start: middle + 7, end: rect.maxX)]
    func midY(_ row: Int) -> CGFloat { rect.maxY - rowHeight * (CGFloat(row) + 0.5) }
    func header(_ title: String, _ size: Double, column: Int, row: Int, color: NSColor = .labelColor) {
        write(title, x: columns[column].start, midY: midY(row), font: bold, color: .labelColor)
        write(gb(size), x: columns[column].end, midY: midY(row), font: bold, color: color, right: true)
    }
    func part(_ kind: MemoryKind, column: Int, row: Int) {
        let y = midY(row)
        kind.fill(NSRect(x: columns[column].start, y: (y - 4).rounded(), width: 8, height: 8))
        write(kind.name, x: columns[column].start + 12, midY: y, font: small, color: .labelColor)
        write(
            gb(kind.size(stats)), x: columns[column].end, midY: y, font: small,
            color: .secondaryLabelColor, right: true)
    }

    header("Memory Used", stats.used, column: 0, row: 0)
    for (index, kind) in MemoryKind.allCases.filter({ !$0.isFree }).enumerated() {
        part(kind, column: 0, row: index + 1)
    }
    header("Free", stats.free, column: 1, row: 0, color: freeColor(stats))
    for (index, kind) in MemoryKind.allCases.filter(\.isFree).enumerated() {
        part(kind, column: 1, row: index + 1)
    }
    // macOS counts swap in its pressure already: these lines only inform.
    header("Swap Used", stats.swapUsed, column: 1, row: 4)
    let swapNote = stats.swappedNow >= 0.05 ? "Now \(gb(stats.swappedNow)) a min" : "On the disk"
    write(swapNote, x: columns[1].start, midY: midY(5), font: small, color: .secondaryLabelColor)

    NSColor.labelColor.withAlphaComponent(0.2).setFill()
    NSRect(x: middle, y: rect.minY + 2, width: 1, height: rect.height - 4).fill(using: .sourceOver)
}

private func bracket(from start: CGFloat, to end: CGFloat, y: CGFloat) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: start + 0.5, y: y - 3))
    path.line(to: NSPoint(x: start + 0.5, y: y))
    path.line(to: NSPoint(x: end - 0.5, y: y))
    path.line(to: NSPoint(x: end - 0.5, y: y - 3))
    path.lineWidth = 1
    NSColor.secondaryLabelColor.setStroke()
    path.stroke()
}

private func write(
    _ text: String, x: CGFloat, midY: CGFloat, font: NSFont, color: NSColor, right: Bool = false
) {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let size = (text as NSString).size(withAttributes: attributes)
    (text as NSString).draw(
        at: NSPoint(x: right ? x - size.width : x, y: (midY - size.height / 2).rounded()),
        withAttributes: attributes)
}
