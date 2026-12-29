import AppKit

func memoryNumber(_ stats: MemoryStats?) -> String {
    stats.map { $0.free.formatted(.number.precision(.fractionLength(1))) } ?? "–"
}

private func numberFont(_ scale: CGFloat) -> NSFont {
    let probe = NSFont.monospacedSystemFont(ofSize: 100, weight: .regular)
    return .monospacedSystemFont(ofSize: 9.5 / (probe.capHeight / 100) * scale, weight: .regular)
}

/// The icon keeps the width of its widest number, so it never jumps.
func renderMemoryNumber(_ stats: MemoryStats?, height: CGFloat) -> NSImage {
    let color = stats.map { $0.pressure == .normal ? .labelColor : $0.pressure.color } ?? .tertiaryLabelColor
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

private var systemColor: NSColor { .systemBlue }
private var appColor: NSColor { .systemTeal }

/// Names in Activity Monitor's words where it has them. The case order is the order of the bar.
private enum MemoryKind: CaseIterable {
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

    private var color: NSColor {
        switch self {
        case .apps: appColor
        case .compressed: appColor.withAlphaComponent(0.45)
        case .system: systemColor
        case .gpu: gpuColor
        case .hardware: systemColor.withAlphaComponent(0.4)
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
        if self == .unused { drawOutline(rect) }
    }
}

/// All the memory of the Mac. What macOS has moved to the disk follows after a gap, because it didn't fit.
func drawMemoryBar(_ stats: MemoryStats, in rect: NSRect) {
    let gap: CGFloat = 1
    let diskGap: CGFloat = 5
    let parts = MemoryKind.allCases.map { ($0, $0.size(stats)) }.filter { $0.1 > 0 }
    let disk = stats.swapUsed >= 0.05 ? stats.swapUsed : 0
    let room = rect.width - gap * CGFloat(parts.count - 1) - (disk > 0 ? diskGap : 0)
    let unit = room / max(stats.total + disk, 1)
    let line = NSRect(x: rect.minX, y: rect.minY + 6, width: rect.width, height: 14)
    var x = line.minX
    for (kind, size) in parts {
        let width = CGFloat(size) * unit
        kind.fill(NSRect(x: x, y: line.minY, width: width, height: line.height))
        x += width + gap
    }
    if disk > 0 {
        x += diskGap - gap
        drawDisk(NSRect(x: x, y: line.minY, width: line.maxX - x, height: line.height))
    }
}

private let rowHeight: CGFloat = 17
let memoryPartsHeight = 6 * rowHeight + 8

/// The parts of the bar, with their sizes.
func drawMemoryParts(_ stats: MemoryStats, in rect: NSRect) {
    let small = NSFont.systemFont(ofSize: 10.5)
    let bold = NSFont.systemFont(ofSize: 10.5, weight: .semibold)
    let middle = rect.minX + (rect.width * 0.51).rounded()
    let columns = [(start: rect.minX, end: middle - 7), (start: middle + 7, end: rect.maxX)]
    func midY(_ row: Int) -> CGFloat { rect.maxY - 2 - rowHeight * (CGFloat(row) + 0.5) }
    func header(_ title: String, _ size: Double, column: Int, row: Int, indent: CGFloat = 0) {
        write(title, x: columns[column].start + indent, midY: midY(row), font: bold, color: .labelColor)
        write(gb(size), x: columns[column].end, midY: midY(row), font: bold, color: .labelColor, right: true)
    }
    func square(column: Int, row: Int) -> NSRect {
        NSRect(x: columns[column].start, y: (midY(row) - 4).rounded(), width: 8, height: 8)
    }
    func part(_ kind: MemoryKind, column: Int, row: Int) {
        kind.fill(square(column: column, row: row))
        write(kind.name, x: columns[column].start + 12, midY: midY(row), font: small, color: .labelColor)
        write(
            gb(kind.size(stats)), x: columns[column].end, midY: midY(row), font: small,
            color: .secondaryLabelColor, right: true)
    }

    header("Memory Used", stats.used, column: 0, row: 0)
    for (index, kind) in MemoryKind.allCases.filter({ !$0.isFree }).enumerated() {
        part(kind, column: 0, row: index + 1)
    }
    header("Free", stats.free, column: 1, row: 0)
    for (index, kind) in MemoryKind.allCases.filter(\.isFree).enumerated() {
        part(kind, column: 1, row: index + 1)
    }
    if stats.swapUsed >= 0.05 {
        drawDisk(square(column: 1, row: 4))
        header("On the disk", stats.swapUsed, column: 1, row: 4, indent: 12)
        let now = stats.swappedNow >= 0.05
        write(
            now ? "\(gb(stats.swappedNow)) in the last min" : "to make room (swap)", x: columns[1].start + 12,
            midY: midY(5), font: small, color: .secondaryLabelColor)
    }

    NSColor.labelColor.withAlphaComponent(0.2).setFill()
    NSRect(x: middle, y: rect.minY + 6, width: 1, height: rect.height - 8).fill(using: .sourceOver)
}

/// Striped, because it isn't in the memory.
private func drawDisk(_ rect: NSRect) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: rect).addClip()
    let stripes = NSBezierPath()
    for x in stride(from: rect.minX - rect.height, to: rect.maxX, by: 4) {
        stripes.move(to: NSPoint(x: x, y: rect.minY))
        stripes.line(to: NSPoint(x: x + rect.height, y: rect.maxY))
    }
    NSColor.labelColor.withAlphaComponent(0.5).setStroke()
    stripes.stroke()
    NSGraphicsContext.restoreGraphicsState()
    drawOutline(rect)
}

private func drawOutline(_ rect: NSRect) {
    let outline = NSBezierPath(rect: rect.insetBy(dx: 0.25, dy: 0.25))
    outline.lineWidth = 0.5
    NSColor.labelColor.withAlphaComponent(0.35).setStroke()
    outline.stroke()
}
