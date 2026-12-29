// `releases(in:after:)`: what is new since a version, read from the text of CHANGELOG.md. The update window
// shows it.

import Foundation

/// One release in CHANGELOG.md: a title like "0.2.0 Beta (2026-12-28)" and the lines under it.
public struct Release: Equatable, Sendable {
    /// The texts can have Markdown for bold, code and links.
    public enum Line: Equatable, Sendable {
        case heading(String), item(String), text(String)
    }

    public let title: String
    public private(set) var lines: [Line] = []
    /// The next line belongs to the last one: the file breaks long lines.
    private var isOpen = false

    init(title: String) {
        self.title = title
    }

    mutating func add(_ line: String) {
        if line.isEmpty {
            isOpen = false
        } else if line.hasPrefix("#") {
            lines.append(.heading(line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)))
            isOpen = false
        } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
            lines.append(.item(line.dropFirst(2).trimmingCharacters(in: .whitespaces)))
            isOpen = true
        } else if isOpen, case .item(let start) = lines.last {
            lines[lines.count - 1] = .item(start + " " + line)
        } else if isOpen, case .text(let start) = lines.last {
            lines[lines.count - 1] = .text(start + " " + line)
        } else {
            lines.append(.text(line))
            isOpen = true
        }
    }
}

/// Newest first, as in the file. A part without a version in its title, like "Unreleased", is left out.
public func releases(in changelog: String, after version: String) -> [Release] {
    var releases: [Release] = []
    var isNew = false
    for line in changelog.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
        let line = line.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("## ") {
            let title = line.dropFirst(3).trimmingCharacters(in: .whitespaces)
            let number = title.firstMatch(of: /\d+(\.\d+)+/).map { String($0.output.0) }
            isNew = number.map { isNewer($0, than: version) } ?? false
            if isNew { releases.append(Release(title: title)) }
        } else if isNew {
            releases[releases.count - 1].add(line)
        }
    }
    return releases
}
