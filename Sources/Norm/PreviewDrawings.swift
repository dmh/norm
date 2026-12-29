// The README pictures without a menu or a window: the icons, larger than in the menu bar, and the drawings that explain
// the rules. The app's own code draws the icons. Only in debug builds.

#if DEBUG

import AppKit
import NormCore

/// A piece of the menu bar, and the color of the desktop behind it.
@MainActor
enum MenuBar {
    static let height: CGFloat = 32
    static let iconHeight: CGFloat = 22
    private static let clock = "Mon 28 Dec  10:42"
    private static var isDark: Bool {
        NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    static func xs(_ icons: [NSImage], from start: CGFloat) -> [CGFloat] {
        var xs = [start]
        for icon in icons.dropLast() { xs.append(xs[xs.count - 1] + icon.size.width + 16) }
        return xs
    }

    static func drawDesktop(in rect: NSRect) {
        let hex = isDark ? 0x173A52 : 0xB9D9E3
        NSColor(
            srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1
        ).setFill()
        rect.fill()
    }

    /// Where an icon is nil, its place stays empty.
    static func draw(_ icons: [NSImage?], xs: [CGFloat], open: Int? = nil, clockEnd: CGFloat? = nil, in bar: NSRect) {
        (isDark ? NSColor.black.withAlphaComponent(0.25) : .white.withAlphaComponent(0.45)).setFill()
        bar.fill(using: .sourceOver)
        for (index, (x, icon)) in zip(xs, icons).enumerated() {
            guard let icon else { continue }
            if index == open {
                NSColor.labelColor.withAlphaComponent(0.15).setFill()
                NSBezierPath(
                    roundedRect: NSRect(
                        x: x - 8, y: bar.minY + 4, width: icon.size.width + 16, height: bar.height - 8),
                    xRadius: 6, yRadius: 6
                ).fill()
            }
            icon.draw(in: NSRect(origin: NSPoint(x: x, y: bar.midY - icon.size.height / 2), size: icon.size))
        }
        if let clockEnd {
            write(
                clock, x: clockEnd, midY: bar.midY, font: .menuBarFont(ofSize: 0), color: .labelColor, right: true)
        }
    }
}

extension Pictures {
    func saveDrawings() throws {
        for (name, busyness) in [("normal", Busyness.normal), ("busy", .busy), ("very-busy", .veryBusy)] {
            try saveIcon("cpu-\(name)", ExampleIcon.cpu(busyness))
            try saveIcon("gpu-\(name)", ExampleIcon.gpu(busyness))
        }
        for (name, pressure) in [("normal", MemoryPressure.normal), ("tight", .warning), ("full", .critical)] {
            try saveIcon("memory-\(name)", ExampleIcon.memory(pressure))
        }
        try saveIcon("cpu-three-cores", ExampleIcon.cpu([0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0]))

        let icons = [ExampleIcon.cpu(.normal), ExampleIcon.gpu(.normal), ExampleIcon.memory(.normal)]
        try draw("rules/closed", NSSize(width: 330, height: MenuBar.height), scale: 4, corners: 8) { rect in
            MenuBar.drawDesktop(in: rect)
            MenuBar.draw(icons, xs: MenuBar.xs(icons, from: 18), clockEnd: rect.maxX - 16, in: rect)
        }
        try drawCard("rules/usual-level", NSSize(width: 434, height: 160), drawTenMinutes)
        try drawCard("rules/colors", NSSize(width: 560, height: 180), drawColors)
    }

    private func saveIcon(_ name: String, _ icon: NSImage) throws {
        try draw("icons/\(name)", NSSize(width: 72, height: MenuBar.height), scale: 6, corners: 6) { rect in
            MenuBar.drawDesktop(in: rect)
            MenuBar.draw([icon], xs: [(rect.width - icon.size.width) / 2], in: rect)
        }
    }

    /// With a background of its own, because the page behind the picture can be light or dark.
    private func drawCard(_ name: String, _ size: NSSize, _ drawing: (NSRect) -> Void) throws {
        let pad: CGFloat = 18
        try draw(name, NSSize(width: size.width + 2 * pad, height: size.height + 2 * pad), scale: 3, corners: 12) {
            NSColor.windowBackgroundColor.setFill()
            $0.fill()
            drawing($0.insetBy(dx: pad, dy: pad))
        }
    }

    private func draw(
        _ name: String, _ size: NSSize, scale: CGFloat, corners: CGFloat = 0, _ drawing: (NSRect) -> Void
    ) throws {
        let rect = NSRect(origin: .zero, size: size)
        let bitmap = drawBitmap(size: size, scale: scale) {
            NSAppearance(named: look)!.performAsCurrentDrawingAppearance {
                NSBezierPath(roundedRect: rect, xRadius: corners, yRadius: corners).addClip()
                drawing(rect)
            }
        }
        try write(bitmap?.cgImage, to: name)
    }
}

@MainActor private let bigFont = NSFont.systemFont(ofSize: 13)
@MainActor private let boldFont = NSFont.systemFont(ofSize: 13, weight: .semibold)

private func drawDashedLine(from start: NSPoint, to end: NSPoint) {
    let line = NSBezierPath()
    line.move(to: start)
    line.line(to: end)
    line.setLineDash([4, 3], count: 2, phase: 0)
    NSColor.labelColor.setStroke()
    line.stroke()
}

/// Why one busy minute doesn't change the usual level.
@MainActor
private func drawTenMinutes(in rect: NSRect) {
    let minutes = [0.08, 0.05, 0.12, 0.2, 0.06, 0.95, 0.1, 0.18, 0.09, 0.15]
    let usual = 0.2
    let bar: CGFloat = 20
    let step: CGFloat = 28
    let plot = NSRect(x: rect.minX + 4, y: rect.minY + 26, width: step * 10 - (step - bar), height: 130)
    for (index, load) in minutes.enumerated() {
        (load > usual ? NSColor.tertiaryLabelColor : .systemBlue).setFill()
        NSBezierPath(
            roundedRect: NSRect(
                x: plot.minX + CGFloat(index) * step, y: plot.minY, width: bar, height: plot.height * load),
            xRadius: 2, yRadius: 2
        ).fill()
    }
    let usualY = plot.minY + plot.height * usual
    drawDashedLine(from: NSPoint(x: plot.minX - 4, y: usualY), to: NSPoint(x: plot.maxX + 14, y: usualY))
    write("your usual level: 20%", x: plot.maxX + 20, midY: usualY, font: boldFont, color: .labelColor)
    let busy = plot.minX + 5 * step
    write("1 busy minute: 95%", x: busy + bar + 8, midY: plot.maxY - 12, font: bigFont, color: .secondaryLabelColor)
    write("10 minutes", x: plot.minX, midY: rect.minY + 10, font: bigFont, color: .secondaryLabelColor)
}

/// Where the colors start, for three usual levels.
@MainActor
private func drawColors(in rect: NSRect) {
    let zones: [(name: String, color: NSColor)] = [
        ("Normal", .systemGreen), ("A little busier", .systemGreen.withAlphaComponent(0.45)),
        ("Busier", .systemOrange), ("Much busier", .systemRed),
    ]
    let bar = NSRect(x: rect.minX + 132, y: 0, width: rect.width - 132 - 20, height: 18)
    var x = bar.minX
    for zone in zones {
        zone.color.setFill()
        NSBezierPath(ovalIn: NSRect(x: x, y: rect.maxY - 15, width: 9, height: 9)).fill()
        write(zone.name, x: x + 14, midY: rect.maxY - 10, font: bigFont, color: .labelColor)
        x += 14 + (zone.name as NSString).size(withAttributes: [.font: bigFont]).width + 18
    }
    for (row, usual) in [0.1, 0.2, 0.5].enumerated() {
        let y = rect.maxY - 58 - CGFloat(row) * 56
        let ends = [usual, usual + (1 - usual) / 4, usual + (1 - usual) * 3 / 4, 1]
        var start = 0.0
        for (zone, end) in zip(zones, ends) {
            zone.color.setFill()
            NSRect(
                x: bar.minX + bar.width * start, y: y, width: bar.width * (end - start) - (end < 1 ? 2 : 0),
                height: bar.height
            ).fill(using: .sourceOver)
            let label = percent(end)
            let width = (label as NSString).size(withAttributes: [.font: bigFont]).width
            write(
                label, x: bar.minX + bar.width * end - width / 2 - 1, midY: y - 11, font: end == usual ? boldFont : bigFont,
                color: end == usual ? .labelColor : .secondaryLabelColor)
            start = end
        }
        let usualX = bar.minX + bar.width * usual - 1
        drawDashedLine(from: NSPoint(x: usualX, y: y - 3), to: NSPoint(x: usualX, y: y + bar.height + 5))
        write("Usual level \(percent(usual))", x: rect.minX, midY: y + bar.height / 2, font: boldFont, color: .labelColor)
    }
}

#endif
