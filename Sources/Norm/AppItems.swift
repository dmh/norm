// The last items of each menu: about Norm itself, the same in all three menus.

import AppKit
import ServiceManagement

@MainActor
final class AppItems: NSObject, NSMenuItemValidation {
    static let shared = AppItems()

    let updater = Updater()
    private lazy var about = SmallWindow("About \(AppInfo.name)")
    private lazy var help = SmallWindow("How Norm Works")

    func add(to menu: NSMenu) {
        menu.addItem(.separator())
        // Without an image for "off", macOS takes away the column of the check marks, and all texts move to the left.
        add("Start at Login", #selector(toggleLogin), to: menu).offStateImage = NSImage(size: MenuSize.check)
        add("How Norm Works", #selector(showHelp), to: menu)
        // An update would install the released Norm next to Norm Dev.
        if !AppInfo.isDev { add("Check for Updates…", #selector(checkForUpdates), to: menu) }
        add("About \(AppInfo.name)", #selector(showAbout), to: menu)
        menu.addItem(
            withTitle: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate),
            keyEquivalent: "q")
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    /// AppKit calls it for each item before a menu opens.
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(toggleLogin) { item.state = StartAtLogin.isOn ? .on : .off }
        return true
    }

    @objc private func toggleLogin() { StartAtLogin.set(!StartAtLogin.isOn) }
    @objc private func showAbout() { about.show(AboutView(close: about.close)) }
    @objc private func showHelp() { help.show(HelpView(close: help.close)) }
    @objc private func checkForUpdates() { updater.check() }
}

/// Starts this copy of the app at login. `install.sh` turns it on, but not when it updates Norm.
@MainActor
enum StartAtLogin {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            log.error("start at login not changed: \(error.localizedDescription, privacy: .public)")
        }
        if on, !isOn { SMAppService.openSystemSettingsLoginItems() }
    }
}
