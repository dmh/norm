import Foundation
import NormCore
import Testing

private func watch() -> LoadWatch { LoadWatch(usual: UsualLevel(key: "usual", settings: TestSettings())) }
private let build = AppUse(app: "Terminal", amount: 0.6, programs: ["swift-frontend": 0.5])
private let safari = AppUse(app: "Safari", amount: 0.05)

@Test func theBusyTimeStartsWithTheColor() {
    func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }
    let watch = watch()
    watch.add(1, seconds: 29, now: date(29))
    #expect(watch.busySince == nil)
    watch.add(1, seconds: 1, now: date(30))
    watch.add(1, seconds: 2, now: date(32))
    #expect(watch.busyness == .veryBusy)
    #expect(watch.busySince == date(30))
    watch.add(0, seconds: 30, now: date(62))
    #expect(watch.busyness == .normal)
    #expect(watch.busySince == nil)
}

@Test func theAppsAreAboutTheLast30Seconds() throws {
    let watch = watch()
    watch.add(0.8, seconds: 40)
    watch.add([AppUse(app: "Photos", amount: 0.7)], seconds: 10)
    watch.add([build, safari], seconds: 20)
    // The build has just ended, so Safari is the only app of the last reading.
    watch.add([safari], seconds: 10)
    #expect(watch.apps.map(\.app) == ["Terminal", "Safari"])
    let terminal = try #require(watch.apps.first)
    #expect(abs(terminal.amount - 0.4) < 0.001)
    #expect(abs(try #require(terminal.programs["swift-frontend"]) - 0.333) < 0.001)

    // Only the last 20 of these 60 seconds, and in the 10 seconds after them no app did anything.
    watch.add([build], seconds: 60)
    watch.add([], seconds: 10)
    #expect(abs(try #require(watch.apps.first).amount - 0.4) < 0.001)
}

@Test func theAppsNeverAddUpToMoreThanTheLoad() {
    let watch = watch()
    watch.add(0.013, seconds: 30)
    watch.add([build, safari], seconds: 10)
    #expect(abs(watch.apps.reduce(0) { $0 + $1.amount } - 0.013) < 0.0001)
    #expect(abs(watch.apps[0].amount - 0.012) < 0.0001)
    #expect(abs(watch.apps[0].programs["swift-frontend", default: 0] - 0.01) < 0.0001)
}

@Test func theGraphKeepsFiveMinutesAndTheSecondsBeforeThem() {
    let watch = watch()
    watch.add(0.1, seconds: 400)
    #expect(watch.history.count == 330)
    watch.add([build], seconds: 10)
    watch.forget()
    #expect(watch.history.isEmpty)
    #expect(watch.apps.isEmpty)
}

@Test func theGrayLineHasTheThreeLargestPrograms() {
    let programs = ["node": 0.9, "zsh": 0.1, "swift-frontend": 3, "ld": 0.7, "git": 0.8]
    let parts = AppUse(app: "Terminal", amount: 6, programs: programs).parts
    #expect(parts.map(\.name) == ["swift-frontend", "node", "git"])
    // One below a tenth of the app is left out.
    #expect(AppUse(app: "Terminal", amount: 9, programs: programs).parts.map(\.name) == ["swift-frontend", "node"])
}
