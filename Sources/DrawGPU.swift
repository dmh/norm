import AppKit

let graphSize = NSSize(width: 30, height: 16)
private let window = 30

var gpuColor: NSColor { .systemPurple }
// Colors that come from the system follow the menu bar: light or dark.
private var floorColor: NSColor { .labelColor.withAlphaComponent(0.3) }

/// `load` holds the last readings, oldest first, from 0 to 1.
func renderGPU(_ load: [Double], usual: Double, height: CGFloat) -> NSImage {
    usualGraph(load, usual: usual, color: gpuColor, height: height)
}

func usualGraph(_ load: [Double], usual: Double, color: NSColor, height: CGFloat) -> NSImage {
    NSImage(size: NSSize(width: graphSize.width, height: height), flipped: false) { _ in
        let graph = NSRect(
            x: 0, y: ((height - graphSize.height) / 2).rounded(),
            width: graphSize.width, height: graphSize.height)
        drawUsualGraph(load, usual: usual, color: color, in: graph)
        return true
    }
}

/// The graph in Retina pixels: it is drawn again only when one of these numbers changes.
func graphLook(_ load: [Double], usual: Double) -> [Int] {
    let pixels = Double(graphSize.height) * 2
    let load = load.suffix(Int(graphSize.width) + 1).map { min(max($0, 0), 1) }
    let ratio = average(load.suffix(window)) / max(usual, 0.01)
    return load.map { Int(($0 * pixels).rounded()) } + [
        ratio >= 4 ? 2 : ratio >= 2 ? 1 : 0, Int((min(usual, 1) * pixels).rounded()),
    ]
}

func drawUsualGraph(_ load: [Double], usual: Double, color: NSColor, in rect: NSRect) {
    let load = load.map { min(max($0, 0), 1) }
    let fill = timesColor(average(load.suffix(window)) / max(usual, 0.01), base: color)
    drawArea(load, in: rect, color: fill)
    drawUsualLine(usual, in: rect)
}

func drawHistory(_ values: [Double], usual: Double, base: NSColor, in rect: NSRect) {
    let levels = values.indices.map { index in
        let ratio = average(values[max(0, index - window + 1)...index]) / max(usual, 0.01)
        return ratio >= 4 ? 2 : ratio >= 2 ? 1 : 0
    }
    drawLevels(values, levels: levels, base: base, in: rect)
    drawUsualLine(usual, in: rect)
}

func drawLevels(_ values: [Double], levels: [Int], base: NSColor, in rect: NSRect) {
    let count = min(Int(rect.width) + 1, values.count, levels.count)
    let shown = Array(values.suffix(count))
    let levels = Array(levels.suffix(count))
    drawArea(shown, in: rect, color: base)
    var start = 0
    while start < levels.count {
        var end = start
        while end + 1 < levels.count && levels[end + 1] == levels[start] { end += 1 }
        if levels[start] > 0 {
            let left = rect.maxX - CGFloat(shown.count - 1 - start) - 0.5
            let right = rect.maxX - CGFloat(shown.count - 1 - end) + 0.5
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: left, y: rect.minY, width: right - left, height: rect.height))
                .addClip()
            drawArea(shown, in: rect, color: levels[start] == 2 ? .systemRed : .systemOrange)
            NSGraphicsContext.restoreGraphicsState()
        }
        start = end + 1
    }
}

func timesColor(_ ratio: Double, base: NSColor) -> NSColor {
    ratio >= 4 ? .systemRed : ratio >= 2 ? .systemOrange : base
}

func average(_ values: ArraySlice<Double>) -> Double {
    values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
}

/// The one-pixel line at the bottom shows where the graph is when it is empty.
func drawArea(_ values: [Double], in rect: NSRect, color: NSColor) {
    floorColor.setFill()
    NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: 0.5).fill(using: .sourceOver)
    let shown = values.suffix(Int(rect.width) + 1)
    let points = shown.enumerated().map { index, value in
        NSPoint(
            x: rect.maxX - CGFloat(shown.count - 1 - index),
            y: rect.minY + rect.height * min(max(value, 0), 1))
    }
    guard let first = points.first, let last = points.last, points.count > 1 else { return }
    let path = NSBezierPath()
    path.move(to: NSPoint(x: first.x, y: rect.minY))
    points.forEach { path.line(to: $0) }
    path.line(to: NSPoint(x: last.x, y: rect.minY))
    path.close()
    color.setFill()
    path.fill()
}

func drawUsualLine(_ usual: Double, in rect: NSRect) {
    let y = rect.minY + rect.height * min(usual, 1)
    let path = NSBezierPath()
    path.move(to: NSPoint(x: rect.minX, y: y + 0.25))
    path.line(to: NSPoint(x: rect.maxX, y: y + 0.25))
    path.lineWidth = 0.5
    path.setLineDash([1.5, 1.5], count: 2, phase: 0)
    NSColor.labelColor.withAlphaComponent(0.85).setStroke()
    path.stroke()
}
