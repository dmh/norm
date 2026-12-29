// The graph of a load over time: the icon of the GPU in the menu bar, and the larger one in the menus of the CPU and the
// GPU. All values are from 0 to 1, one for each second, the oldest first.

import AppKit
import NormCore

private let iconSize = NSSize(width: 30, height: 16)
private let iconSeconds = 30

var gpuColor: NSColor { .systemPurple }

extension Busyness {
    func color(normal: NSColor) -> NSColor {
        switch self {
        case .normal: normal
        case .busy: .systemOrange
        case .veryBusy: .systemRed
        }
    }
}

func renderGPU(_ history: [Double], usual: Double, busyness: Busyness, height: CGFloat) -> NSImage {
    let history = history.suffix(iconSeconds + 1)
    return NSImage(size: NSSize(width: iconSize.width, height: height), flipped: false) { _ in
        let rect = NSRect(
            origin: NSPoint(x: 0, y: ((height - iconSize.height) / 2).rounded()), size: iconSize)
        drawArea(history, step: 1, color: busyness.color(normal: gpuColor), in: rect)
        drawUsualLine(usual, in: rect)
        return true
    }
}

/// The heights in the icon, in Retina pixels: it is drawn again only when one of them changes.
func gpuPixels(_ history: [Double], usual: Double) -> [Int] {
    (history.suffix(iconSeconds + 1) + [usual]).map { Int((min(max($0, 0), 1) * iconSize.height * 2).rounded()) }
}

let loadGraphHeight: CGFloat = 64

/// The last 5 minutes. Its labels are next to it, so they never cover it.
func drawLoadGraph(_ history: [Double], usual: Double, isLearned: Bool, color: NSColor, in rect: NSRect) {
    let plot = NSRect(x: rect.minX, y: rect.minY + 19, width: rect.width - 38, height: 40)
    let step = plot.width / CGFloat(LoadWatch.shown - 1)
    let shown = history.suffix(LoadWatch.shown)
    drawArea(shown, step: step, color: color, in: plot)
    let levels = busyness(history, usual: usual).suffix(LoadWatch.shown)
    var start = levels.startIndex
    while start < levels.endIndex {
        let end = levels[start...].firstIndex { $0 != levels[start] } ?? levels.endIndex
        if levels[start] != .normal {
            let left = plot.maxX - CGFloat(levels.endIndex - start) * step
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(
                rect: NSRect(x: left, y: plot.minY, width: CGFloat(end - start) * step, height: plot.height)
            ).addClip()
            drawArea(shown, step: step, color: levels[start].color(normal: color), in: plot)
            NSGraphicsContext.restoreGraphicsState()
        }
        start = end
    }
    let usualY = drawUsualLine(usual, in: plot)

    let font = NSFont.systemFont(ofSize: 10)
    func label(_ text: String, x: CGFloat, midY: CGFloat, right: Bool = false) {
        write(text, x: x, midY: midY, font: font, color: .secondaryLabelColor, right: right)
    }
    label(isLearned ? "usual" : "guess", x: rect.maxX, midY: max(usualY, plot.minY + 4), right: true)
    if plot.maxY - usualY > 14 { label("100%", x: rect.maxX, midY: plot.maxY - 3, right: true) }
    label("\(LoadWatch.shown / 60) min ago", x: plot.minX, midY: plot.minY - 9)
    label("now", x: plot.maxX, midY: plot.minY - 9, right: true)
}

/// The thin line at the bottom shows where the graph is when it is empty.
private func drawArea(_ values: ArraySlice<Double>, step: CGFloat, color: NSColor, in rect: NSRect) {
    // Colors that come from the system follow the menu bar: light or dark.
    NSColor.labelColor.withAlphaComponent(0.3).setFill()
    NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: 0.5).fill(using: .sourceOver)
    guard values.count > 1 else { return }
    let start = rect.maxX - CGFloat(values.count - 1) * step
    let path = NSBezierPath()
    path.move(to: NSPoint(x: start, y: rect.minY))
    for (index, value) in values.enumerated() {
        path.line(
            to: NSPoint(x: start + CGFloat(index) * step, y: rect.minY + rect.height * min(max(value, 0), 1)))
    }
    path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
    path.close()
    color.setFill()
    path.fill()
}

@discardableResult
private func drawUsualLine(_ usual: Double, in rect: NSRect) -> CGFloat {
    let y = rect.minY + rect.height * min(usual, 1)
    let path = NSBezierPath()
    path.move(to: NSPoint(x: rect.minX, y: y + 0.25))
    path.line(to: NSPoint(x: rect.maxX, y: y + 0.25))
    path.lineWidth = 0.5
    path.setLineDash([1.5, 1.5], count: 2, phase: 0)
    NSColor.labelColor.withAlphaComponent(0.85).setStroke()
    path.stroke()
    return y
}
