import AppKit

@MainActor
func writePreview(to folder: String) -> Bool {
    var levels: [Column<Double>] = []
    for (name, look) in [("Dark", NSAppearance.Name.darkAqua), ("Light", .aqua)] {
        for level in [0.25, 0.62, 0.91] {
            levels.append(Column(title: "\(name), \(percent(level))", look: look, value: level))
        }
    }
    let cpu = [("CPU", nil), ("2× usual", NSColor.systemOrange), ("4× usual", .systemRed)].map {
        title, tint in
        Row<Double>(title: title) {
            [renderCPU(madeUpLoad($0), efficiencyCores: 4, height: imageHeight, tint: tint)]
        }
    }
    let gpu = Row<GPUSituation>(title: "GPU") {
        [renderGPU($0.load, usual: $0.usual, height: imageHeight)]
    }
    let memory = Row<MemoryStats>(title: "Memory") { [renderMemoryNumber($0, height: imageHeight)] }
    let menuBar = Row<MenuBarSituation>(title: "All three") {
        [
            renderCPU(madeUpLoad($0.cpu), efficiencyCores: 4, height: imageHeight),
            renderGPU($0.gpu.load, usual: $0.gpu.usual, height: imageHeight),
            renderMemoryNumber($0.memory, height: imageHeight),
        ]
    }
    let all = memorySituations()
    let situations = all.map { ($0.name, $0.stats) }
    func dark<Value>(_ situations: [(String, Value)]) -> [Column<Value>] {
        situations.map { Column(title: $0.0, look: .darkAqua, value: $0.1) }
    }
    let light = [("Slow, light", "Slow"), ("Now, light", "Your Mac now")].compactMap {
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
        writeTrueSize(
            rows: all.map { situation in
                let pressure =
                    switch situation.stats.pressure {
                    case .fine: "normal"
                    case .tight: "warning"
                    case .slow: "critical"
                    }
                return (situation.name, "Memory pressure \(pressure)")
            }, columns: ["Your menu bar, real size"], cpu: true, to: folder + "/menu-bar-real.png"
        ) { row, _ in
            (renderMemoryNumber(all[row].stats, height: imageHeight), all[row].stats)
        },
        writeMenuPreview(to: folder + "/menus.png"),
        writeMemoryMenuPreview(to: folder + "/memory-menus.png"),
    ].allSatisfy { $0 }
}

/// Real size, 2 pixels a point. The bar color is what the wallpaper gives the menu bar;
/// the items are 16 points apart, as measured on a screenshot of the app.
@MainActor
private func writeTrueSize(
    rows: [(String, String)], columns: [String], cpu showCPU: Bool, to path: String,
    cell: (Int, Int) -> (NSImage, MemoryStats)
) -> Bool {
    let barColor = NSColor(srgbRed: 0x12 / 255, green: 0x32 / 255, blue: 0x51 / 255, alpha: 1)
    let pad: CGFloat = 12
    let nameWidth: CGFloat = 275
    let barWidth: CGFloat = showCPU ? 300 : 270
    let header: CGFloat = 20
    let size = NSSize(
        width: pad + nameWidth + CGFloat(columns.count) * (barWidth + pad),
        height: pad + header + CGFloat(rows.count) * (stripHeight + pad))
    let title: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor(white: 0.9, alpha: 1),
    ]
    let note: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor(white: 0.6, alpha: 1),
    ]
    let gpu = gpuSituations()[0].1
    return writePNG(size: size, scale: 2, to: path) {
        for (index, column) in columns.enumerated() {
            (column as NSString).draw(
                at: NSPoint(x: pad + nameWidth + CGFloat(index) * (barWidth + pad), y: size.height - pad - 14),
                withAttributes: title)
        }
        for (rowIndex, row) in rows.enumerated() {
            let y = size.height - pad - header - CGFloat(rowIndex + 1) * (stripHeight + pad) + pad
            (row.0 as NSString).draw(at: NSPoint(x: pad, y: y + 17), withAttributes: title)
            (row.1 as NSString).draw(at: NSPoint(x: pad, y: y + 4), withAttributes: note)
            for index in columns.indices {
                let strip = NSRect(
                    x: pad + nameWidth + CGFloat(index) * (barWidth + pad), y: y, width: barWidth,
                    height: stripHeight)
                barColor.setFill()
                strip.fill()
                NSAppearance(named: .darkAqua)!.performAsCurrentDrawingAppearance {
                    var x = strip.minX + 10
                    let (block, memory) = cell(rowIndex, index)
                    var images = [renderGPU(gpu.load, usual: gpu.usual, height: imageHeight), block]
                    if showCPU {
                        let load = memory.status == .fine ? 0.15 : 0.62
                        images.insert(
                            renderCPU(madeUpLoad(load), efficiencyCores: 4, height: imageHeight),
                            at: 0)
                    }
                    for image in images {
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
    guard
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
            bitsPerPixel: 0)
    else { return false }
    bitmap.size = size  // set before the context, so the context draws at the scale
    guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return false }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    NSColor(white: 0.08, alpha: 1).setFill()
    NSRect(origin: .zero, size: size).fill()
    draw()
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { return false }
    return (try? png.write(to: URL(fileURLWithPath: path))) != nil
}

private func madeUpLoad(_ total: Double) -> CPULoad {
    let spread = [1.3, 1.2, 1.1, 1.0, 1.4, 0.6, 1.1, 0.8, 1.2, 0.7, 0.9, 0.7]
    return CPULoad(
        user: total * 0.7, system: total * 0.3, cores: spread.map { min(1, total * $0) })
}

private struct GPUSituation {
    var load: [Double]
    var usual = 0.2
}

func memorySituations() -> [(name: String, stats: MemoryStats, apps: [AppUse])] {
    func stats(
        _ apps: Double, packed: Double, gpu: Double, _ pressure: MemoryStatus = .fine,
        toDisk: Double = 0, onDisk: Double = 0
    ) -> MemoryStats {
        let unused = 0.3
        let cached = max(24 - apps - packed - 2.6 - gpu - 0.6 - unused, 0)
        let level =
            switch pressure {
            case .fine: 0.3
            case .tight: 0.65
            case .slow: 0.85
            }
        return MemoryStats(
            total: 24, apps: apps, compressed: packed, system: 2.6, gpu: gpu, hardware: 0.6,
            cached: cached, unused: unused, pressure: pressure, pressureLevel: level,
            swappedNow: toDisk, swapUsed: onDisk)
    }
    func apps(_ top: (String, Double)) -> [AppUse] {
        [
            AppUse(app: top.0, amount: top.1), AppUse(app: "/Applications/Rex.app", amount: 0.8),
            AppUse(app: "/Applications/Slack.app", amount: 0.6),
        ]
    }
    let chrome = "/Applications/Google Chrome.app"
    return [
        ("Lots of room", stats(7, packed: 0.8, gpu: 1.2), apps((chrome, 3))),
        ("Full, but fine", stats(13, packed: 4.5, gpu: 1.5, onDisk: 0.5), apps((chrome, 8))),
        (
            "Tight", stats(6, packed: 2.5, gpu: 12, .tight, toDisk: 0.2, onDisk: 2.5),
            apps(("/System/Applications/Utilities/Terminal.app", 12))
        ),
        (
            "Slow", stats(13.4, packed: 5.5, gpu: 1.5, .slow, toDisk: 1.5, onDisk: 7),
            apps((chrome, 9))
        ),
        (
            "Your Mac now", stats(9.3, packed: 4.5, gpu: 0.7, onDisk: 2.8),
            apps(("/Applications/Google Chrome.app", 4.5))
        ),
    ]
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
        for (title, situation, cpu) in [("Now", "Your Mac now", 0.15), ("Slow", "Slow", 0.62)] {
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
