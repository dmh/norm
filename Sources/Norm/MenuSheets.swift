// The menus for `make sheets`, in all their states. Only their frame and the last items are drawn by hand; the lines are
// the app's own views.

#if DEBUG

import AppKit
import NormCore

private let pad: CGFloat = 20
private let menusInARow = 4

@MainActor
func writeMenuSheets(to folder: String) -> Bool {
    let finder = AppFinder()
    let cpu = CPUExample.allCases.map { example in
        let menu = LoadMenu("CPU", color: .systemBlue, finder: finder)
        menu.state = example.state
        return (example.title, menu)
    }
    let gpu = GPUExample.allCases.map { example in
        let menu = LoadMenu("GPU", color: gpuColor, finder: finder)
        menu.state = example.state
        return (example.title, menu)
    }
    let memory = MemoryExample.allCases.map { example in
        let menu = MemoryMenu(finder: finder)
        menu.state = example.state
        return (example.title, menu)
    }
    return writeMenus(cpu, to: folder + "/menus-cpu.png") && writeMenus(gpu, to: folder + "/menus-gpu.png")
        && writeMenus(memory, to: folder + "/menus-memory.png")
}

@MainActor
private func writeMenus(_ menus: [(String, InfoMenu)], to path: String) -> Bool {
    for (_, menu) in menus { menu.refresh() }
    let rows = stride(from: 0, to: menus.count, by: menusInARow).map {
        Array(menus[$0..<min($0 + menusInARow, menus.count)])
    }
    let heights = rows.map { row in 26 + (row.map { menuHeight($0.1.menu) }.max() ?? 0) + pad }
    let size = NSSize(
        width: pad + CGFloat(min(menus.count, menusInARow)) * (MenuSize.width + pad),
        height: pad + heights.reduce(0, +))
    let title: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
        .foregroundColor: NSColor(white: 0.92, alpha: 1),
    ]
    return writePNG(size: size, scale: 2, to: path) {
        var top = size.height - pad
        for (row, height) in zip(rows, heights) {
            for (index, (name, menu)) in row.enumerated() {
                let x = pad + CGFloat(index) * (MenuSize.width + pad)
                (name as NSString).draw(at: NSPoint(x: x, y: top - 18), withAttributes: title)
                drawMenu(menu.menu, x: x, top: top - 26)
            }
            top -= height
        }
    }
}

@MainActor
private func itemHeight(_ item: NSMenuItem) -> CGFloat {
    item.isSeparatorItem ? 11 : item.view?.frame.height ?? 22
}

@MainActor
private func menuHeight(_ menu: NSMenu) -> CGFloat {
    10 + menu.items.filter { !$0.isHidden }.map(itemHeight).reduce(0, +)
}

@MainActor
private func drawMenu(_ menu: NSMenu, x: CGFloat, top: CGFloat) {
    let frame = NSRect(x: x, y: top - menuHeight(menu), width: MenuSize.width, height: menuHeight(menu))
    let shape = NSBezierPath(roundedRect: frame, xRadius: 10, yRadius: 10)
    NSColor(white: 0.17, alpha: 1).setFill()
    shape.fill()
    NSColor(white: 1, alpha: 0.2).setStroke()
    shape.lineWidth = 0.5
    shape.stroke()

    let text: [NSAttributedString.Key: Any] = [
        .font: MenuSize.font, .foregroundColor: NSColor(white: 0.92, alpha: 1),
    ]
    let left = x + MenuSize.left
    var y = top - 5
    for item in menu.items where !item.isHidden {
        let height = itemHeight(item)
        y -= height
        if let view = item.view {
            NSAppearance(named: .darkAqua)!.performAsCurrentDrawingAppearance {
                NSGraphicsContext.saveGraphicsState()
                let move = NSAffineTransform()
                move.translateX(by: x, yBy: y)
                move.concat()
                view.draw(view.bounds)
                NSGraphicsContext.restoreGraphicsState()
            }
        } else if item.isSeparatorItem {
            NSColor(white: 1, alpha: 0.15).setFill()
            NSRect(x: left, y: y + height / 2, width: MenuSize.content, height: 1).fill()
        } else {
            // The only item with a check mark, as after the installation.
            if item.offStateImage != nil {
                ("✓" as NSString).draw(at: NSPoint(x: left - 17, y: y + 3), withAttributes: text)
            }
            (item.title as NSString).draw(at: NSPoint(x: left, y: y + 3), withAttributes: text)
            let key = item.keyEquivalent.isEmpty ? "" : "⌘" + item.keyEquivalent.uppercased()
            let width = (key as NSString).size(withAttributes: text).width
            (key as NSString).draw(at: NSPoint(x: left + MenuSize.content - width, y: y + 3), withAttributes: text)
        }
    }
}

#endif
