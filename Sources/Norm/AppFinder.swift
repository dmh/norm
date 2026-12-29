// Turns the numbers of groups and processes into a list of apps, with names and icons that people know. An app counts
// with its helpers and with every program that runs in it. The rest of macOS counts as one app, `AppFinder.macOS`.

import AppKit
import Darwin
import NormCore

@MainActor
final class AppFinder {
    nonisolated static let macOS = "/System"

    struct Group: Equatable {
        var app: String
        /// What this part of macOS does. nil for all other apps.
        var service: String?
    }

    private var known: [UInt64: Group] = [:]
    private var mainApps: [String: String] = [:]
    private var names: [String: String] = [:]
    private var bundleNames: [String: String] = [:]
    private var icons: [String: NSImage] = [:]

    /// The largest first. The numbers of single processes are not complete: they only show which programs use the most
    /// in an app.
    func apps(byGroup groups: [UInt64: Double], own: [pid_t: Double], in reading: ProcessReading) -> [AppUse] {
        let members = Dictionary(grouping: reading.groups.keys) { reading.groups[$0] ?? 0 }
        var uses: [String: AppUse] = [:]
        for (id, amount) in groups {
            let pids = members[id] ?? []
            guard let group = known[id] ?? find(pids) else { continue }
            known[id] = group
            var use = uses[group.app] ?? AppUse(app: group.app)
            use.amount += amount
            if let service = group.service {
                use.programs[service, default: 0] += amount
            } else {
                for pid in pids {
                    guard let used = own[pid], let program = program(pid, in: group.app) else { continue }
                    use.programs[program, default: 0] += used
                }
                let ended = amount - pids.reduce(0) { $0 + (own[$1] ?? 0) }
                if ended > amount / 100, pids.allSatisfy({ isOpen($0, in: reading) }) {
                    use.programs["ended programs", default: 0] += ended
                }
            }
            uses[group.app] = use
        }
        return uses.values.sorted { $0.amount > $1.amount }
    }

    /// The time that no process of a group has used is of programs that have ended, but only when the numbers of all its
    /// processes are open. Those of `login` are closed, and it does nothing: Terminal starts one in each tab.
    private func isOpen(_ pid: pid_t, in reading: ProcessReading) -> Bool {
        reading.ownCPU[pid] != nil || path(of: pid) == "/usr/bin/login"
    }

    func apps(byProcess processes: [pid_t: Double], in reading: ProcessReading) -> [AppUse] {
        var groups: [UInt64: Double] = [:]
        for (pid, amount) in processes {
            if let group = reading.groups[pid] { groups[group, default: 0] += amount }
        }
        return apps(byGroup: groups, own: processes, in: reading)
    }

    func app(of pid: pid_t, in reading: ProcessReading) -> (app: String, program: String?)? {
        guard let group = reading.groups[pid].flatMap({ known[$0] }) else { return nil }
        return (group.app, group.service ?? program(pid, in: group.app))
    }

    func forget(keeping reading: ProcessReading) {
        known = known.filter { reading.cpu[$0.key] != nil }
    }

    // MARK: - Groups

    private func find(_ members: [pid_t]) -> Group? {
        // An app has no path when an update has deleted its files. Then macOS still knows its old place.
        let programs = members.compactMap { pid in
            (path(of: pid) ?? place(of: pid)).map { (pid: pid, path: $0) }
        }
        // For a moment, each new app and service is this program, which then turns into it.
        guard let main = programs.max(by: { rank($0) < rank($1) }), main.path != "/usr/libexec/xpcproxy"
        else { return nil }
        // Chrome runs from a copy in a temporary folder while it updates itself.
        return group(of: place(of: main.pid) ?? main.path)
    }

    private func place(of pid: pid_t) -> String? {
        NSRunningApplication(processIdentifier: pid)?.bundleURL?.path
    }

    /// The main process of an app is in an app, and `launchd` (1) has started it. `launchd` also starts the helpers
    /// that macOS lends to an app: an .xpc or .appex.
    private func rank(_ process: (pid: pid_t, path: String)) -> Int {
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        let done = proc_pidinfo(process.pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size
        return (outerApp(process.path) != nil ? 4 : 0) + (done && info.pbsi_ppid == 1 ? 2 : 0)
            + (isHelper(process.path) ? 0 : 1)
    }

    /// The app of a group whose main program is at this path.
    func group(of path: String) -> Group {
        let file = (path as NSString).lastPathComponent
        if let app = outerApp(path) {
            let main = mainApp(app)
            return isPartOfMacOS(main) ? Group(app: Self.macOS, service: service(name(main))) : Group(app: main)
        }
        // /usr/bin has the programs that people and their scripts start.
        let isService = ["/System/", "/Library/Apple/", "/usr/libexec/", "/usr/sbin/", "/sbin/"]
            .contains { path.hasPrefix($0) }
        guard isService else { return Group(app: appAbove(file) ?? path) }
        return Group(
            app: Self.macOS, service: service(file.replacing(/^com\.apple\.|\.(xpc|appex|bundle)$/, with: "")))
    }

    private func service(_ name: String) -> String { Self.services[name] ?? name }

    /// macOS has many apps that nobody ever sees. They have no icon.
    private func isPartOfMacOS(_ app: String) -> Bool {
        guard app.contains("/System/Library/") || app.hasPrefix("/Library/Apple/") else { return false }
        let bundle = Bundle(path: app)
        if bundle?.object(forInfoDictionaryKey: "CFBundleIconName") != nil { return false }
        let file = bundle?.object(forInfoDictionaryKey: "CFBundleIconFile") as? NSString
        return file.flatMap { bundle?.path(forResource: $0.deletingPathExtension, ofType: "icns") } == nil
    }

    /// Mostly from what Apple's manual pages say about each program. All others keep their own name.
    private static let services = {
        let programs = [
            "the kernel": "launchd",  // both are in the same group
            "drawing windows": "WindowServer",
            "the menu bar": "MenuBarAgent",
            "Spotlight": """
                mds mds_stores mdworker mdworker_shared mdbulkimport corespotlightd managedcorespotlightd \
                spotlightknowledged spotlightknowledged.updater
                """,
            "Time Machine": "backupd",
            "photo analysis": "mediaanalysisd photoanalysisd",
            "the photo library": "photolibraryd",
            "iCloud": "cloudd bird cloudphotod",
            "Safari bookmarks": "SafariBookmarksSyncAgent",
            "contacts": "contactsd",
            "calendars": "calaccessd",
            "reminders": "remindd",
            "Shortcuts": "siriactionsd",
            "suggestions": "duetexpertd suggestd",
            "Apple Intelligence": """
                intelligencetasksd generativeexperiencesd knowledgeconstructiond modelcatalogd
                """,
            "sound": "coreaudiod",
            "screen brightness": "corebrightnessd",
            "Bluetooth": "bluetoothd",
            "Wi-Fi": "airportd DriverKit-AppleBCMWLAN",
            "DNS": "mDNSResponder",
            "location": "locationd",
            "AirDrop": "sharingd",
            "push notifications": "apsd",
            "background downloads": "nsurlsessiond",
            "software updates": "softwareupdated",
            "installing software": "installd system_installd",
            "user accounts": "opendirectoryd",
            "the keychain": "secd",
            "certificate checks": "trustd",
            "security checks": """
                syspolicyd XProtect xprotectd XprotectService XProtectBridgeService XProtectUpdateService
                """,
            "file changes": "fseventsd",
            "the system log": "logd diagnosticd",
            "crash reports": "ReportCrash spindump",
        ]
        return Dictionary(
            uniqueKeysWithValues: programs.flatMap { name, files in
                files.split(separator: " ").map { (String($0), name) }
            })
    }()

    // MARK: - Programs

    /// The name of a program that runs in an app but doesn't belong to it.
    private func program(_ pid: pid_t, in app: String) -> String? {
        guard let path = path(of: pid), !isHelper(path) else { return nil }
        guard let other = outerApp(path).map(mainApp) else {
            let file = (path as NSString).lastPathComponent
            return file == name(app) ? nil : file
        }
        let name = bundleName(other)
        return other == app || name == self.name(app) ? nil : name
    }

    /// The file can have a technical name: "Claude Code" is claude.app.
    private func bundleName(_ app: String) -> String {
        if let name = bundleNames[app] { return name }
        let name = Bundle(path: app)?.object(forInfoDictionaryKey: "CFBundleName") as? String ?? name(app)
        bundleNames[app] = name
        return name
    }

    private func path(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = Int(proc_pidpath(pid, &buffer, UInt32(buffer.count)))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(length).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    private func isHelper(_ path: String) -> Bool { path.contains(".xpc/") || path.contains(".appex/") }

    /// A helper inside Chrome.app counts as Chrome.
    private func outerApp(_ path: String) -> String? {
        let folder = path + "/"
        return folder.range(of: ".app/").map { String(folder[..<$0.lowerBound]) + ".app" }
    }

    /// An app in a Library folder can be a helper of another one.
    private func mainApp(_ app: String) -> String {
        if let known = mainApps[app] { return known }
        let id = app.contains("/Library/") ? Bundle(path: app)?.bundleIdentifier : nil
        let main = id.flatMap(appAbove) ?? app
        mainApps[app] = main
        return main
    }

    /// The ID of a helper is often the ID of its app and one more word: com.docker.docker.helper.
    private func appAbove(_ id: String) -> String? {
        var parts = id.split(separator: ".").dropLast()
        while parts.count >= 2 {
            let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: parts.joined(separator: "."))
            if let app { return app.path }
            parts.removeLast()
        }
        return nil
    }

    // MARK: - Names and icons

    func name(_ app: String) -> String {
        if app == Self.macOS { return "macOS" }
        if let name = names[app] { return name }
        var name = FileManager.default.displayName(atPath: app)
        if name.hasSuffix(".app") { name.removeLast(4) }
        names[app] = name
        return name
    }

    func icon(_ app: String) -> NSImage {
        if let icon = icons[app] { return icon }
        let file = app == Self.macOS ? "/System/Applications/System Settings.app" : app
        let icon = NSWorkspace.shared.icon(forFile: file).copy() as! NSImage
        icon.size = NSSize(width: 16, height: 16)
        icons[app] = icon
        return icon
    }
}
