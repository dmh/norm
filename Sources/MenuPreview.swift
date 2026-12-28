import AppKit

// Only the menu's frame is drawn by hand; the lines are the app's own views.

private let pad: CGFloat = 20

@MainActor
func writeMenuPreview(to path: String) -> Bool {
    let finder = AppFinder()
    return writeMenus(
        [
            ("CPU, all normal", cpuMenu(finder, problem: false)),
            ("CPU, a stuck app", cpuMenu(finder, problem: true)),
            ("GPU, all normal", gpuMenu(finder, problem: false)),
            ("GPU, a busy tab", gpuMenu(finder, problem: true)),
        ], to: path)
}

@MainActor
func writeMemoryMenuPreview(to path: String) -> Bool {
    let finder = AppFinder()
    let menus = memorySituations().filter { $0.name != "Lots of room" }.map { situation in
        let menu = MemoryMenu(finder: finder)
        menu.state = MemoryMenuState(
            stats: situation.stats, pressure: madeUpPressure(situation.stats), apps: situation.apps)
        menu.refresh()
        return (situation.name, menu.menu)
    }
    return writeMenus(menus, to: path)
}

private func madeUpPressure(_ stats: MemoryStats) -> [(level: Double, status: MemoryStatus)] {
    (0..<300).map { second in
        let share = stats.pressure == .fine ? 0 : min(max(Double(second - 210) / 30, 0), 1)
        let calm = min(stats.pressureLevel, 0.32)
        let level = calm + share * (stats.pressureLevel - calm) + 0.02 * sin(Double(second) / 7)
        return (level, second >= 225 ? stats.pressure : .fine)
    }
}

@MainActor
func writeMenus(_ menus: [(String, NSMenu)], to path: String) -> Bool {
    let height = menus.map { menuHeight($0.1) }.max() ?? 0
    let size = NSSize(
        width: pad + CGFloat(menus.count) * (MenuSize.width + pad), height: pad + 26 + height + pad)
    let title: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
        .foregroundColor: NSColor(white: 0.92, alpha: 1),
    ]
    return writePNG(size: size, scale: 2, to: path) {
        for (index, (name, menu)) in menus.enumerated() {
            let x = pad + CGFloat(index) * (MenuSize.width + pad)
            (name as NSString).draw(at: NSPoint(x: x, y: size.height - pad - 18), withAttributes: title)
            drawMenu(menu, x: x, top: size.height - pad - 26)
        }
    }
}

@MainActor
private func cpuMenu(_ finder: AppFinder, problem: Bool) -> NSMenu {
    let menu = CPUMenu(finder: finder) {}
    let calm = (0..<300).map { (second: Int) -> Double in
        let spike = second % 37 == 0 ? 0.2 : 0
        return 0.1 + 0.04 * sin(Double(second) / 3) + spike
    }
    var cores = [0.3, 0.2, 0.15, 0.1, 0.08, 0.05, 0.03, 0.02, 0.02, 0.01, 0.01, 0.01]
    if problem { cores[4] = 1 }
    menu.state = CPUMenuState(
        load: CPULoad(user: 0.1, system: 0.03, cores: cores), efficiencyCores: 4,
        history: problem ? Array(calm.prefix(120)) + Array(repeating: 0.14, count: 180) : calm,
        usual: 0.2, learning: false,
        apps: [
            AppUse(app: "/Applications/Slack.app", amount: problem ? 1 : 0.04),
            AppUse(app: "/Applications/Google Chrome.app", amount: 0.09),
            AppUse(app: "/Applications/Rex.app", amount: 0.04),
        ].sorted { $0.amount > $1.amount },
        stuck: problem ? ("/Applications/Slack.app", Date(timeIntervalSinceNow: -360)) : nil)
    menu.refresh()
    return menu.menu
}

@MainActor
private func gpuMenu(_ finder: AppFinder, problem: Bool) -> NSMenu {
    let menu = GPUMenu(finder: finder) {}
    let calm = (0..<300).map { $0 % 23 == 5 ? 0.35 : 0.08 + 0.02 * sin(Double($0)) }
    let busy = (0..<120).map { 0.6 + 0.05 * sin(Double($0) / 4) }
    menu.state = GPUMenuState(
        stats: GPUStats(load: problem ? 0.62 : 0.08, memory: problem ? 2.2e9 : 1.4e9, restarts: 0),
        history: problem ? Array(calm.prefix(180)) + busy : calm, usual: 0.2, learning: false,
        busySince: problem ? Date(timeIntervalSinceNow: -105) : nil,
        apps: [
            AppUse(app: "/Applications/Google Chrome.app", amount: problem ? 0.51 : 0.01),
            AppUse(
                app: "/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer",
                amount: 0.07),
            AppUse(app: "/Applications/Rex.app", amount: 0.01),
        ].sorted { $0.amount > $1.amount })
    menu.refresh()
    return menu.menu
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
        .font: NSFont.menuFont(ofSize: 0), .foregroundColor: NSColor(white: 0.92, alpha: 1),
    ]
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
            NSRect(x: x + 10, y: y + height / 2, width: MenuSize.width - 20, height: 1).fill()
        } else {
            (item.title as NSString).draw(at: NSPoint(x: x + MenuSize.inset, y: y + 3), withAttributes: text)
            if !item.keyEquivalent.isEmpty {
                let shortcut = "⌘" + item.keyEquivalent.uppercased() as NSString
                let width = shortcut.size(withAttributes: text).width
                shortcut.draw(
                    at: NSPoint(x: x + MenuSize.width - MenuSize.inset - width, y: y + 3),
                    withAttributes: text)
            }
        }
    }
}
