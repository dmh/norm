import Foundation
import NormCore
import Testing

/// Only in memory: settings with a name of their own leave a file in ~/Library/Preferences.
final class TestSettings: UserDefaults, @unchecked Sendable {
    private var values: [String: Any] = [:]

    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
}

private func level(_ settings: UserDefaults = TestSettings()) -> UsualLevel {
    UsualLevel(key: "usual", settings: settings)
}

extension UsualLevel {
    fileprivate func add(_ load: Double, minutes: Int) {
        for _ in 0..<minutes * 60 { add(load) }
    }
}

@Test func theFirstHourIsAGuess() {
    let usual = level()
    usual.add(0.5, minutes: 59)
    #expect(usual.value == 0.2)
    #expect(!usual.isLearned)
    usual.add(0.5, minutes: 1)
    #expect(usual.value == 0.5)
    #expect(usual.isLearned)
}

@Test func theBusiestTenthOfTheTimeIsNotUsual() {
    let usual = level()
    usual.add(0.25, minutes: 91)
    usual.add(1, minutes: 9)
    #expect(usual.value == 0.25)
    usual.add(1, minutes: 10)
    #expect(usual.value == 1)
}

@Test func aQuietMacStillHasALevel() {
    let usual = level()
    usual.add(0.01, minutes: 60)
    #expect(usual.value == 0.1)
}

@Test func theLevelIsThereAfterARestart() {
    let settings = TestSettings()
    let usual = level(settings)
    usual.add(0.5, minutes: 60)
    usual.save()
    #expect(level(settings).value == 0.5)
    #expect(level(settings).isLearned)
}

/// Also a test of the saved format: people keep what Norm has learned when they update it.
@Test func onlyTheLast168HoursCount() {
    let kept = 168 * 60
    let settings = TestSettings()
    let minutes: [Float] = [1] + Array(repeating: 0.25, count: kept - 1)
    settings.set(minutes.withUnsafeBufferPointer { Data(buffer: $0) }, forKey: "usual")
    let usual = level(settings)
    #expect(usual.value == 0.25)
    usual.add(0.5, minutes: 1)
    usual.save()
    #expect(settings.data(forKey: "usual")?.count == kept * 4)
}

@Test(arguments: [
    (0.2, 0.39, Busyness.normal), (0.2, 0.41, .busy), (0.2, 0.79, .busy), (0.2, 0.81, .veryBusy),
    // Also with a high usual level, orange and red are possible.
    (0.7, 0.76, .normal), (0.7, 0.79, .busy), (0.7, 0.94, .veryBusy),
])
func theColorIsAboutTheWayFromTheUsualLevelToFull(_ usual: Double, _ load: Double, _ expected: Busyness) {
    #expect(busyness(Array(repeating: load, count: 30), usual: usual).last == expected)
}

@Test func theFirstSecondsHaveNoColor() {
    let levels = busyness(Array(repeating: 1, count: 31), usual: 0.2)
    #expect(levels == Array(repeating: .normal, count: 29) + [.veryBusy, .veryBusy])
}
