// `make sheets`: draws the icons and menus in many made-up situations next to each other, to judge a change in
// the drawing. Only in debug builds. The README pictures come from Preview.swift.

#if DEBUG

import AppKit
import NormCore

@MainActor
func writeSheets(to folder: String) -> Bool {
    var levels: [Column<Double>] = []
    for (name, look) in [("Dark", NSAppearance.Name.darkAqua), ("Light", .aqua)] {
        for level in [0.25, 0.62, 0.91] {
            levels.append(Column(title: "\(name), \(percent(level))", look: look, value: level))
        }
    }
    let cpu = [("CPU", Busyness.normal), ("Orange", .busy), ("Red", .veryBusy)].map { title, busyness in
        Row<Double>(title: title) {
            [renderCPU(madeUpLoad($0), efficiencyCores: 4, busyness: busyness, height: imageHeight)]
        }
    }
    let gpu = Row<GPUSituation>(title: "GPU") { [$0.icon] }
    let memory = Row<MemoryStats>(title: "Memory") { [renderMemoryNumber($0, height: imageHeight)] }
    let menuBar = Row<MenuBarSituation>(title: "All three") {
        [
            renderCPU(madeUpLoad($0.cpu), efficiencyCores: 4, height: imageHeight), $0.gpu.icon,
            renderMemoryNumber($0.memory, height: imageHeight),
        ]
    }
    let situations = MemoryExample.allCases.map { ($0.title, $0.stats) }
    func dark<Value>(_ situations: [(String, Value)]) -> [Column<Value>] {
        situations.map { Column(title: $0.0, look: .darkAqua, value: $0.1) }
    }
    let light = [("Full, light", "Full"), ("Normal, light", "Normal")].compactMap {
        title, name in
        situations.first { $0.0 == name }.map { Column(title: title, look: .aqua, value: $0.1) }
    }
    return [
        writeGrid(rows: cpu, columns: levels, to: folder + "/cpu.png"),
        writeGrid(rows: [gpu], columns: dark(gpuSituations()), to: folder + "/gpu.png"),
        writeGrid(rows: [memory], columns: dark(situations) + light, to: folder + "/memory.png"),
        writeGrid(
            rows: [menuBar], columns: menuBarColumns(situations), stripWidth: 140,
            to: folder + "/menu-bar.png"),
        writeTrueSize(situations, to: folder + "/menu-bar-real.png"),
        writeMenuSheets(to: folder),
    ].allSatisfy { $0 }
}

/// The menu bar in real size, 2 pixels a point. Its color is what the wallpaper gives it; the icons are 16 points apart,
/// as measured on a screenshot of the app.
@MainActor
private func writeTrueSize(_ situations: [(name: String, stats: MemoryStats)], to path: String) -> Bool {
    let barColor = NSColor(srgbRed: 0x12 / 255, green: 0x32 / 255, blue: 0x51 / 255, alpha: 1)
    let pad: CGFloat = 12
    let nameWidth: CGFloat = 150
    let barWidth: CGFloat = 300
    let size = NSSize(
        width: pad + nameWidth + barWidth + pad, height: pad + CGFloat(situations.count) * (stripHeight + pad))
    let title: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor(white: 0.9, alpha: 1),
    ]
    return writePNG(size: size, scale: 2, to: path) {
        for (index, situation) in situations.enumerated() {
            let y = size.height - CGFloat(index + 1) * (stripHeight + pad)
            (situation.name as NSString).draw(at: NSPoint(x: pad, y: y + 10), withAttributes: title)
            barColor.setFill()
            NSRect(x: pad + nameWidth, y: y, width: barWidth, height: stripHeight).fill()
            NSAppearance(named: .darkAqua)!.performAsCurrentDrawingAppearance {
                var x = pad + nameWidth + 10
                let load = situation.stats.pressure == .normal ? 0.15 : 0.62
                for image in [
                    renderCPU(madeUpLoad(load), efficiencyCores: 4, height: imageHeight), gpuSituations()[0].1.icon,
                    renderMemoryNumber(situation.stats, height: imageHeight),
                ] {
                    let origin = NSPoint(x: x, y: y + (stripHeight - imageHeight) / 2)
                    image.draw(in: NSRect(origin: origin, size: image.size))
                    x += image.size.width + 16
                }
                let clock = NSAttributedString(
                    string: "Sun 13 Dec  10:42",
                    attributes: [.font: NSFont.menuBarFont(ofSize: 0), .foregroundColor: NSColor.labelColor])
                clock.draw(at: NSPoint(x: x, y: y + (stripHeight - clock.size().height) / 2))
            }
        }
    }
}

private let imageHeight: CGFloat = 22  // the height the status bar gives an item
private let stripHeight: CGFloat = 34  // the menu bar of a MacBook with a notch

private struct Row<Value> {
    var title: String
    var subtitle: String? = nil
    var images: (Value) -> [NSImage]
}

private struct Column<Value> {
    var title: String
    var look: NSAppearance.Name
    var value: Value
}

@MainActor
private func writeGrid<Value>(
    rows: [Row<Value>], columns: [Column<Value>], stripWidth: CGFloat = 80, to path: String
) -> Bool {
    let pad: CGFloat = 10
    let nameWidth: CGFloat = rows.contains { $0.subtitle != nil } ? 250 : 60
    let header: CGFloat = 18
    let size = NSSize(
        width: pad + nameWidth + CGFloat(columns.count) * (stripWidth + pad),
        height: pad + header + CGFloat(rows.count) * (stripHeight + pad))
    let caption: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11),
        .foregroundColor: NSColor(white: 0.85, alpha: 1),
    ]
    let note: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 9.5),
        .foregroundColor: NSColor(white: 0.6, alpha: 1),
    ]
    func columnX(_ index: Int) -> CGFloat {
        pad + nameWidth + CGFloat(index) * (stripWidth + pad)
    }

    return writePNG(size: size, scale: 3, to: path) {
        for (index, column) in columns.enumerated() {
            (column.title as NSString).draw(
                at: NSPoint(x: columnX(index), y: size.height - pad - 14), withAttributes: caption)
        }
        for (rowIndex, row) in rows.enumerated() {
            let y = size.height - pad - header - CGFloat(rowIndex + 1) * (stripHeight + pad) + pad
            if let subtitle = row.subtitle {
                (row.title as NSString).draw(
                    at: NSPoint(x: pad, y: y + stripHeight / 2), withAttributes: caption)
                (subtitle as NSString).draw(
                    at: NSPoint(x: pad, y: y + stripHeight / 2 - 13), withAttributes: note)
            } else {
                (row.title as NSString).draw(
                    at: NSPoint(x: pad, y: y + (stripHeight - 14) / 2), withAttributes: caption)
            }
            for (index, column) in columns.enumerated() {
                let strip = NSRect(x: columnX(index), y: y, width: stripWidth, height: stripHeight)
                NSColor(white: column.look == .darkAqua ? 0.16 : 0.93, alpha: 1).setFill()
                strip.fill()
                NSAppearance(named: column.look)!.performAsCurrentDrawingAppearance {
                    var x = strip.minX + 8
                    for image in row.images(column.value) {
                        let origin = NSPoint(x: x, y: y + (stripHeight - image.size.height) / 2)
                        image.draw(in: NSRect(origin: origin, size: image.size))
                        x += image.size.width + 8
                    }
                }
            }
        }
    }
}

@MainActor
func writePNG(size: NSSize, scale: CGFloat, to path: String, draw: () -> Void) -> Bool {
    let bitmap = drawBitmap(size: size, scale: scale) {
        NSColor(white: 0.08, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        draw()
    }
    guard let png = bitmap?.representation(using: .png, properties: [:]) else { return false }
    return (try? png.write(to: URL(fileURLWithPath: path))) != nil
}

/// `scale` is in pixels a point.
@MainActor
func drawBitmap(size: NSSize, scale: CGFloat, draw: () -> Void) -> NSBitmapImageRep? {
    guard
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
            bitsPerPixel: 0)
    else { return nil }
    bitmap.size = size  // set before the context, so the context draws at the scale
    guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap
}

private struct GPUSituation {
    var load: [Double]
    var usual = 0.2

    var icon: NSImage {
        renderGPU(
            load, usual: usual, busyness: busyness(load, usual: usual).last ?? .normal, height: imageHeight)
    }
}

private struct MenuBarSituation {
    var cpu: Double
    var gpu: GPUSituation
    var memory: MemoryStats
}

private func menuBarColumns(_ memory: [(String, MemoryStats)]) -> [Column<MenuBarSituation>] {
    let gpu = gpuSituations()[0].1
    var columns: [Column<MenuBarSituation>] = []
    for (name, look) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
        for (title, situation, cpu) in [("Normal", "Normal", 0.15), ("Full", "Full", 0.62)] {
            guard let s = memory.first(where: { $0.0 == situation })?.1 else { continue }
            columns.append(
                Column(
                    title: "\(title), \(name)", look: look,
                    value: MenuBarSituation(cpu: cpu, gpu: gpu, memory: s)))
        }
    }
    return columns
}

private func gpuSituations() -> [(String, GPUSituation)] {
    let seconds = Array(0..<40)
    let normal = seconds.map { second in
        switch second % 11 {
        case 3: 0.4
        case 4: 0.22
        default: 0.07 + 0.03 * sin(Double(second))
        }
    }
    let stuck = seconds.map { $0 < 20 ? normal[$0] : 0.88 + 0.06 * sin(Double($0)) }
    return [
        ("Normal", GPUSituation(load: normal)),
        ("Video call", GPUSituation(load: seconds.map { 0.33 + 0.05 * sin(Double($0) / 2) })),
        ("Stuck tab", GPUSituation(load: stuck)),
        ("AI model idle", GPUSituation(load: normal)),
        ("AI model busy", GPUSituation(load: seconds.map { 0.93 + 0.05 * sin(Double($0) / 3) })),
        ("Tab, usual 50%", GPUSituation(load: stuck, usual: 0.5)),
    ]
}

#endif
