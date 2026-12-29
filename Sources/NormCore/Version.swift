// Which version a release page on GitHub is about, and which of two versions is newer.

import Foundation

/// "1.2.3" for the address `…/releases/tag/1.2.3` or `…/releases/tag/v1.2.3`, nil for any other page.
public func releaseVersion(in page: URL) -> String? {
    guard page.deletingLastPathComponent().lastPathComponent == "tag" else { return nil }
    let tag = page.lastPathComponent
    let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
    return version.first?.isNumber == true ? version : nil
}

/// Left as is: "0.1.0" counts as newer than "0.1". A release has the same text in its tag and in Info.plist, so
/// only a build from before the first release has the short form, and it should get that release.
public func isNewer(_ version: String, than other: String) -> Bool {
    version.compare(other, options: .numeric) == .orderedDescending
}
