// "About Norm": the version and the links of the project.

import AppKit
import SwiftUI

struct AboutView: View {
    let close: () -> Void
    private let project = AppInfo.project
    private let copyright =
        Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(AppInfo.name) \(AppInfo.version)").font(.headline)
                    Group {
                        Text("CPU, GPU and memory in the menu bar. It never sends what it measures.")
                        if let copyright { Text(copyright) }
                    }
                    .foregroundStyle(.secondary)
                    HStack(spacing: 16) {
                        // Left as is: the first release adds CHANGELOG.md. Until then, only Norm Dev has this link.
                        Link("Changelog", destination: project.appending(path: "blob/main/CHANGELOG.md"))
                        Link("Source Code", destination: project)
                        Link("Report a Problem", destination: project.appending(path: "issues"))
                    }
                }
                .padding(.top, 6)
            }
            DialogButtons(choices: [("OK", close)])
        }
        .font(.system(size: 13))
        .fixedSize()
        .padding(20)
    }
}
