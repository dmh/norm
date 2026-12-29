// Which Norm this is: the released one, or Norm Dev from `make dev`. Both are the same program; only
// Info.plist and the icon differ. `OtherNorm` makes sure that only one of them runs.

import AppKit

enum AppInfo {
    static let releasedID = "io.github.dmh.norm"
    static let devID = "\(releasedID).dev"

    /// Also names the settings and the log, so the two never share them.
    static let id = Bundle.main.bundleIdentifier ?? releasedID
    static let isDev = id == devID
    static let name = isDev ? "Norm Dev" : "Norm"
    static let version =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    static let project = URL(string: "https://github.com/dmh/norm")!
}

@MainActor
enum OtherNorm {
    /// So the menu bar doesn't show every icon twice.
    static func quit() {
        // Without a bundle, this is a program from a test. It runs next to the others.
        guard Bundle.main.bundleIdentifier != nil else { return }
        for id in [AppInfo.releasedID, AppInfo.devID] {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: id)
            where app != .current {
                log.notice("asks \(id, privacy: .public) to quit")
                app.terminate()
            }
        }
    }
}
