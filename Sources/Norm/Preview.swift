// `make preview`: takes the screenshots for the README. They show the real menus and windows of Norm with the made-up
// readings of Examples.swift. Only the piece of the desktop behind an open menu is drawn.
// Only in debug builds: the released Norm has no code that takes screenshots.

#if DEBUG

import AppKit
import NormCore
@preconcurrency import ScreenCaptureKit
import SwiftUI

@available(macOS 26.0, *)
@MainActor
func writePreview(to folder: String) async throws {
    NSApp.applicationIconImage = NSImage(contentsOfFile: "Resources/AppIcon.icns")
    for (name, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        let pictures = Pictures(folder: folder, end: "-\(name).png", look: look)
        try pictures.saveDrawings()
        try pictures.saveNormal()
        try await pictures.saveMenus()
        try await pictures.save("help", HelpView(close: {}))
        try await pictures.save(
            "update",
            UpdateView.offer(
                "1.1.0", installed: "1.0.0", changes: releases(in: exampleChangelog, after: "1.0.0"),
                choices: [("Later", {}), ("Update", {})]))
    }
}

struct PictureFailure: Error {
    let message: String
}

@MainActor
struct Pictures {
    let folder: String
    let end: String
    let look: NSAppearance.Name

    func write(_ image: CGImage?, to name: String) throws {
        let png = image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
        guard let png else { throw PictureFailure(message: "no picture for \(name)") }
        let file = URL(filePath: "\(folder)/\(name)\(end)")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: file)
    }
}

// MARK: - Menus

@available(macOS 26.0, *)
extension Pictures {
    private var normalIcons: [NSImage] {
        [
            renderCPU(CPUExample.normal.load, efficiencyCores: 4, height: MenuBar.iconHeight),
            gpuIcon(GPUExample.normal.state),
            renderMemoryNumber(MemoryExample.normal.stats, height: MenuBar.iconHeight),
        ]
    }

    /// As wide as "cpu", because the README shows one below the other.
    fileprivate func saveNormal() throws {
        let icons = normalIcons
        let size = NSSize(width: MenuSize.width + 2 * Desktop.margin, height: MenuBar.height)
        try draw("normal", size, scale: 4, corners: 12) { rect in
            MenuBar.drawDesktop(in: rect)
            MenuBar.draw(
                icons, xs: MenuBar.xs(icons, from: Desktop.margin + 8), clockEnd: rect.maxX - 16, in: rect)
        }
    }

    /// Each menu opens only once and shows one state after the other: that is faster, and an open menu disturbs whoever
    /// uses the Mac.
    fileprivate func saveMenus() async throws {
        let finder = AppFinder()
        let normal = normalIcons  // the other two are next to the menu in "cpu"

        let cpu = LoadMenu("CPU", color: .systemBlue, finder: finder)
        try await photograph(cpu, icons: normal, open: 0) { shot in
            for example in CPUExample.allCases {
                let state = example.state
                cpu.state = state
                let icon = renderCPU(
                    example.load, efficiencyCores: 4, busyness: state.busyness, height: MenuBar.iconHeight)
                if example == .normal { try await shot.save("menus/cpu", icon, .menu) }
                if example == .busy {
                    try await shot.save("cpu", icon, .desktop)
                    try await shot.save("rules/long-work", icon, .top(2))
                }
                try await shot.save(
                    example == .peak ? "rules/short-peak" : "states/cpu-\(example.rawValue)", icon, .top(2))
            }
        }
        let gpu = LoadMenu("GPU", color: gpuColor, finder: finder)
        try await photograph(gpu, icons: normal, open: 1) { shot in
            for example in GPUExample.allCases {
                gpu.state = example.state
                let icon = gpuIcon(gpu.state)
                if example == .normal { try await shot.save("menus/gpu", icon, .menu) }
                try await shot.save("states/gpu-\(example.rawValue)", icon, .top(example == .idle ? 4 : 2))
            }
        }
        let memory = MemoryMenu(finder: finder)
        try await photograph(memory, icons: normal, open: 2) { shot in
            for example in MemoryExample.allCases {
                memory.state = example.state
                let icon = renderMemoryNumber(example.stats, height: MenuBar.iconHeight)
                if example == .normal { try await shot.save("menus/memory", icon, .menu) }
                try await shot.save("states/memory-\(example.rawValue)", icon, .top(3))
            }
        }
    }

    private func gpuIcon(_ state: LoadState) -> NSImage {
        renderGPU(state.history, usual: state.usual, busyness: state.busyness, height: MenuBar.iconHeight)
    }

    /// A click anywhere closes a menu, so it has three tries.
    private func photograph(
        _ menu: InfoMenu, icons: [NSImage], open index: Int, _ takePictures: (OpenMenu) async throws -> Void
    ) async throws {
        for _ in 1...3 {
            let open = OpenMenu(menu.menu, icons: icons, open: index, pictures: self)
            try await open.start()
            do {
                try await takePictures(open)
                if await open.end() { return }
            } catch is OpenMenu.Closed {
                _ = await open.end()
            }
        }
        throw PictureFailure(message: "a menu closed too early, three times")
    }
}

/// A real open menu, below its icon on a drawn piece of the desktop.
@available(macOS 26.0, *)
@MainActor
private final class OpenMenu {
    struct Closed: Error {}

    enum Piece {
        /// All three icons, the clock and the whole menu.
        case desktop
        /// The icon of the menu and the whole menu.
        case menu
        /// The same, but only the first lines of the menu.
        case top(Int)

        var isWide: Bool {
            if case .desktop = self { true } else { false }
        }
    }

    private let menu: NSMenu
    private let desktop: Desktop
    private let window: NSWindow
    private let pictures: Pictures
    private var glass: NSWindow?
    private var isOpen = true

    init(_ menu: NSMenu, icons: [NSImage], open: Int, pictures: Pictures) {
        self.menu = menu
        self.pictures = pictures
        desktop = Desktop(icons: icons, open: open)
        window = NSWindow(contentRect: desktop.frame, styleMask: .borderless, backing: .buffered, defer: false)
        menu.appearance = NSAppearance(named: pictures.look)
        // As after the installation. AppKit would ask for the real state.
        menu.autoenablesItems = false
        menu.items.first { $0.offStateImage != nil }?.state = .on
        window.isReleasedWhenClosed = false
        window.appearance = menu.appearance
        window.contentView = desktop
        window.backgroundColor = .clear
        window.isOpaque = false
        window.level = .popUpMenu
        window.setFrameOrigin(middleOfTheScreen(for: desktop.frame.size))
    }

    func start() async throws {
        window.orderFrontRegardless()
        let corner = window.convertPoint(toScreen: desktop.menuCorner)
        // From the run loop: an open menu blocks its caller, and this task must go on.
        RunLoop.main.perform { [self] in
            MainActor.assumeIsolated {
                _ = menu.popUp(positioning: nil, at: corner, in: nil)
                isOpen = false
            }
        }
        try await Task.sleep(for: .seconds(0.7))
        // A menu is two windows. The larger one is the glass with the shadow, and it brings the other one. As a child
        // of the desktop, it is in the same screenshot.
        glass = NSApp.windows
            .filter { $0.isVisible && $0.level == .popUpMenu && $0 != window }
            .max { $0.frame.width < $1.frame.width }
        if let glass { window.addChildWindow(glass, ordered: .above) }
        try await Task.sleep(for: .seconds(0.3))
    }

    /// Says if the menu was open until now.
    func end() async -> Bool {
        try? await Task.sleep(for: .seconds(0.3))  // a menu that closes is still open while it fades out
        defer {
            menu.cancelTracking()
            window.close()
        }
        return isOpen
    }

    func save(_ name: String, _ icon: NSImage, _ piece: Piece) async throws {
        desktop.show(icon, onlyThis: !piece.isWide)
        try await Task.sleep(for: .seconds(0.3))
        guard isOpen, let glass else { throw Closed() }

        let menuTop = window.convertPoint(toScreen: desktop.menuCorner).y
        let views = menu.items.filter { !$0.isHidden }.compactMap(\.view)
        func bottom(of view: NSView?) -> CGFloat {
            guard let view, let window = view.window else { return menuTop }
            return window.convertToScreen(view.convert(view.bounds, to: nil)).minY
        }
        let bottom =
            switch piece {
            case .desktop: menuTop - menu.size.height - Desktop.margin
            case .menu: menuTop - menu.size.height - Desktop.smallMargin
            case .top(let lines): bottom(of: views[lines - 1]) - 4
            }
        let left = window.frame.minX + (piece.isWide ? 0 : desktop.menuCorner.x - Desktop.smallMargin)
        let width = piece.isWide ? desktop.width : MenuSize.width + 2 * Desktop.smallMargin
        let area = CGRect(x: left, y: bottom, width: width, height: window.frame.maxY - bottom)
        // The screenshot holds both windows, and the glass can be larger than the desktop.
        try await pictures.save(
            name, number: window.windowNumber, area: area, of: window.frame.union(glass.frame), corners: 12)
    }
}

/// A piece of the desktop with the menu bar at the top. It is larger than every picture of it.
private final class Desktop: NSView {
    static let margin: CGFloat = 24
    static let smallMargin: CGFloat = 10
    private let icons: [NSImage]
    private let open: Int
    private var icon: NSImage
    private var onlyThis = false

    private var xs: [CGFloat] { MenuBar.xs(icons, from: Self.margin + 8) }
    /// The upper left corner of the menu.
    var menuCorner: CGPoint { CGPoint(x: xs[open] - 8, y: bounds.height - MenuBar.height - 4) }
    /// Of the picture with all icons.
    var width: CGFloat { menuCorner.x + MenuSize.width + Self.margin }

    init(icons: [NSImage], open: Int) {
        self.icons = icons
        self.open = open
        icon = icons[open]
        super.init(frame: CGRect(x: 0, y: 0, width: 500, height: 640))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ icon: NSImage, onlyThis: Bool) {
        self.icon = icon
        self.onlyThis = onlyThis
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        var shown = icons.map { onlyThis ? nil : $0 }
        shown[open] = icon
        MenuBar.drawDesktop(in: bounds)
        MenuBar.draw(
            shown, xs: xs, open: open, clockEnd: onlyThis ? nil : width - 16,
            in: NSRect(x: 0, y: bounds.height - MenuBar.height, width: bounds.width, height: MenuBar.height))
    }
}

// MARK: - Windows

/// Looks active without the keyboard: the blue button is only blue in an active window.
private final class ExampleDialog: SmallWindow {
    // AppKit asks this method. It is not public.
    @objc func hasKeyAppearance() -> Bool { true }
}

/// The lower left corner of a window in the middle of the sharpest display.
@MainActor
private func middleOfTheScreen(for size: CGSize) -> CGPoint {
    let screen = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }
    let area = screen?.visibleFrame ?? .zero
    return CGPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2)
}

@available(macOS 26.0, *)
extension Pictures {
    fileprivate func save(_ name: String, _ dialog: some View) async throws {
        let window = ExampleDialog(name)
        window.appearance = NSAppearance(named: look)
        window.fill(with: dialog)
        window.setFrameOrigin(middleOfTheScreen(for: window.frame.size))
        window.orderBack(nil)  // behind all other windows, so it disturbs nobody
        defer { window.close() }
        try await Task.sleep(for: .seconds(0.5))
        try await save(name, number: window.windowNumber)
    }

    /// macOS lets an app take screenshots of its own windows without a permission. `area` is a part of the `whole`
    /// screenshot, on the screen.
    fileprivate func save(
        _ name: String, number: Int, area: CGRect = .zero, of whole: CGRect = .zero, corners: CGFloat = 0
    ) async throws {
        let content = try await SCShareableContent.currentProcess
        guard let window = content.windows.first(where: { $0.windowID == number }) else {
            throw PictureFailure(message: "no window for \(name)")
        }
        let settings = SCScreenshotConfiguration()
        settings.showsCursor = false
        settings.ignoreShadows = false
        var image = try await SCScreenshotManager.captureScreenshot(
            contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: settings
        ).sdrImage
        if let all = image, whole != area {
            let scale = CGFloat(all.width) / whole.width
            guard abs(scale - CGFloat(all.height) / whole.height) < 0.01 else {
                throw PictureFailure(message: "the picture for \(name) has no menu")
            }
            image = all.cropping(
                to: CGRect(
                    x: (area.minX - whole.minX) * scale, y: (whole.maxY - area.maxY) * scale,
                    width: area.width * scale, height: area.height * scale)
            ).flatMap { rounded($0, corners: corners * scale) }
        }
        try write(image, to: name)
    }

    private func rounded(_ image: CGImage, corners: CGFloat) -> CGImage? {
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.addPath(CGPath(roundedRect: rect, cornerWidth: corners, cornerHeight: corners, transform: nil))
        context?.clip()
        context?.draw(image, in: rect)
        return context?.makeImage()
    }
}

private let exampleChangelog = """
    ## 1.1.0 (2026-12-28)

    ### New

    - **How Norm Works** in the menus explains the colors of the three icons.
    - The menu of the CPU names an app that keeps a full core busy.

    ### Changed

    - On battery, Norm reads less often.

    ### Fixed

    - The graphs start again after the Mac was asleep.
    """

#endif
