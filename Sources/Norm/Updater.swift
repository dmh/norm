// "Check for Updates…": asks GitHub for the newest version and shows the answer in a small window, with
// everything that changed since this version.
// `install.sh` does the update. It is the script that people install Norm with, and a copy is in the app:
// it downloads the new version, checks its signature, puts it in place, quits this one and starts it.

import AppKit
import NormCore
import SwiftUI

@MainActor
final class Updater {
    private static let oldVersion = "updatingFrom"
    /// Keeps no cookies, so GitHub can't recognize this Mac by them.
    private static let network = {
        let settings = URLSessionConfiguration.ephemeral
        settings.httpCookieStorage = nil
        return URLSession(configuration: settings)
    }()

    private lazy var window = SmallWindow("Norm Update", level: .floating)
    private var search: Task<Void, Never>?
    private var isUpdating = false

    func check() {
        guard !isUpdating else { return showUpdating() }
        show("Looking for a new version…", isBusy: true, button: "Cancel")
        search?.cancel()
        search = Task {
            do {
                let page = try await Self.newestPage()
                guard !Task.isCancelled, window.isVisible else { return }
                guard let version = releaseVersion(in: page) else {
                    throw Failure(errorDescription: "GitHub shows no release of Norm. Try again later.")
                }
                log.notice("newest version: \(version, privacy: .public)")
                if isNewer(version, than: AppInfo.version) {
                    let changes = await Self.changes(in: page.lastPathComponent)
                    guard !Task.isCancelled, window.isVisible else { return }
                    offer(version, page, changes)
                } else {
                    show("Norm is up to date", "You have version \(AppInfo.version).")
                }
            } catch {
                guard !Task.isCancelled, window.isVisible else { return }
                show("Norm can't look for a new version", error.localizedDescription)
            }
        }
    }

    /// Call it at every start: after an update, the new version says that it worked.
    func finish() {
        guard let old = UserDefaults.standard.string(forKey: Self.oldVersion) else { return }
        UserDefaults.standard.removeObject(forKey: Self.oldVersion)
        if old != AppInfo.version {
            show("Norm is updated", "You have version \(AppInfo.version) now.")
        }
    }

    private func offer(_ version: String, _ page: URL, _ changes: [Release]) {
        var choices: [Choice] = [
            ("Later", window.close), ("Update", { [weak self] in self?.update() }),
        ]
        if changes.isEmpty {
            choices.insert(("What's New", { NSWorkspace.shared.open(page) }), at: 0)
        }
        window.show(
            UpdateView.offer(
                version, installed: AppInfo.version, changes: changes, choices: choices))
    }

    private func update() {
        guard !isUpdating else { return }
        isUpdating = true
        showUpdating()
        UserDefaults.standard.set(AppInfo.version, forKey: Self.oldVersion)
        Task {
            do {
                try await Self.run(Bundle.main.url(forResource: "install", withExtension: "sh"))
            } catch {
                UserDefaults.standard.removeObject(forKey: Self.oldVersion)
                log.error("not updated: \(error.localizedDescription, privacy: .public)")
                show("Norm isn't updated", error.localizedDescription)
            }
            isUpdating = false
        }
    }

    /// GitHub sends this address on to the page of the newest release.
    private static func newestPage() async throws -> URL {
        let newest = AppInfo.project.appending(path: "releases/latest")
        // Long enough to answer a firewall that asks about the connection first.
        var request = URLRequest(url: newest, timeoutInterval: 30)
        request.httpMethod = "HEAD"
        let (_, response) = try await network.data(for: request)
        return response.url ?? newest
    }

    /// What is new since this version. Empty when it can't be read: the update works without it.
    private static func changes(in tag: String) async -> [Release] {
        // The file of that release, because the one in `main` can be ahead of it.
        let file = AppInfo.project.appending(path: "raw/\(tag)/CHANGELOG.md")
        let answer = try? await network.data(for: URLRequest(url: file, timeoutInterval: 30))
        guard let (text, response) = answer, (response as? HTTPURLResponse)?.statusCode == 200 else {
            log.error("changelog of \(tag, privacy: .public) not read")
            return []
        }
        return releases(in: String(decoding: text, as: UTF8.self), after: AppInfo.version)
    }

    /// When the script fails, its last line says why. When it works, it quits this app before it ends.
    static func run(_ script: URL?) async throws {
        // An app that is moved while it runs still knows only its old place.
        guard let script, FileManager.default.fileExists(atPath: script.path) else {
            throw Failure(errorDescription: "Norm is in another folder now. Quit it, open it again and try again.")
        }
        let output = FileManager.default.temporaryDirectory.appending(path: "\(AppInfo.id).update.txt")
        try Data().write(to: output)
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = [script.path]
        // So that it replaces this Norm, wherever it is.
        process.environment = ProcessInfo.processInfo.environment.merging(["NORM_APP": Bundle.main.bundlePath]) { $1 }
        // A file, not a pipe: a pipe breaks when this app quits, and that would stop the script halfway.
        process.standardOutput = try FileHandle(forWritingTo: output)
        process.standardError = process.standardOutput
        let status = try await withCheckedThrowingContinuation {
            (done: CheckedContinuation<Int32, any Error>) in
            process.terminationHandler = { done.resume(returning: $0.terminationStatus) }
            do { try process.run() } catch { done.resume(throwing: error) }
        }
        guard status != 0 else { return }
        let lines = try String(contentsOf: output, encoding: .utf8).split(separator: "\n")
        throw Failure(errorDescription: lines.last.map(String.init))
    }

    private struct Failure: LocalizedError {
        let errorDescription: String?
    }

    // MARK: The window

    /// The update goes on without the window: stopped halfway, the script could leave no Norm at all.
    private func showUpdating() { show("Updating Norm…", isBusy: true, button: "Hide") }

    private func show(
        _ title: String, _ text: String? = nil, isBusy: Bool = false, button: String = "OK"
    ) {
        window.show(
            UpdateView(
                title: title, text: text, isBusy: isBusy, changes: [],
                choices: [(button, window.close)]))
    }
}

struct UpdateView: View {
    let title: String
    let text: String?
    let isBusy: Bool
    let changes: [Release]
    let choices: [Choice]

    static func offer(
        _ version: String, installed: String, changes: [Release], choices: [Choice]
    ) -> UpdateView {
        UpdateView(
            title: "Norm \(version) is available",
            text: """
                You have version \(installed). Norm quits for a moment to update. It keeps your usual \
                levels.
                """, isBusy: false, changes: changes, choices: choices)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.headline)
                    if let text { Text(text).foregroundStyle(.secondary) }
                    if isBusy { ProgressView().controlSize(.small) }
                }
                .padding(.top, 6)
            }
            if !changes.isEmpty { ChangesView(releases: changes) }
            DialogButtons(choices: choices, hasDefault: !isBusy)
        }
        .font(.system(size: 13))
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 440, alignment: .leading)
        .padding(20)
    }
}

/// The part of the changelog that is new for this user. A long one scrolls.
private struct ChangesView: View {
    let releases: [Release]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(releases.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(releases[index].title).fontWeight(.semibold)
                        ForEach(releases[index].lines.indices, id: \.self) {
                            line(releases[index].lines[$0])
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicatorsFlash(onAppear: true)
        .frame(maxHeight: 300)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private func line(_ line: Release.Line) -> some View {
        switch line {
        case .heading(let text):
            Text(text).foregroundStyle(.secondary).padding(.top, 4)
        case .item(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•")
                Text(markdown(text))
            }
        case .text(let text):
            Text(markdown(text))
        }
    }

    /// Links can't be clicked: only the app is signed, not this text, so they could be from somebody who
    /// stole the GitHub account.
    private func markdown(_ text: String) -> AttributedString {
        var result = (try? AttributedString(markdown: text)) ?? AttributedString(text)
        result.link = nil
        return result
    }
}
