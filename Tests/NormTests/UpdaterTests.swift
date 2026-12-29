import Foundation
import Testing

@testable import Norm

@MainActor
private func run(_ script: String) async throws {
    let file = FileManager.default.temporaryDirectory.appending(path: "norm-\(UUID().uuidString).sh")
    defer { try? FileManager.default.removeItem(at: file) }
    try Data(script.utf8).write(to: file)
    try await Updater.run(file)
}

@MainActor
@Test func aFailedUpdateSaysWhyInItsLastLine() async throws {
    try await run("echo fine")
    let error = await #expect(throws: (any Error).self) {
        try await run("echo Downloading; echo 'No connection.' >&2; exit 1")
    }
    #expect(error?.localizedDescription == "No connection.")
}
