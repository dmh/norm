import Foundation
import NormCore
import Testing

private let second: UInt64 = 1_000_000_000

@Test func aRateIsTheShareOfTheTimeBetweenTwoReadings() {
    let rates = TimeRates<pid_t>()
    #expect(rates.rates([1: 5 * second, 2: second], now: 10 * second) == nil)
    // 1 used one of the two seconds, 2 nothing, and 3 is new: it used all its time since the reading before.
    #expect(rates.rates([1: 6 * second, 2: second, 3: second], now: 12 * second) == [1: 0.5, 3: 0.5])
    // The id 1 came back as another process, with less time than the one before.
    #expect(rates.rates([1: second, 3: 3 * second], now: 13 * second) == [3: 2])

    rates.forget()
    #expect(rates.rates([3: 4 * second], now: 14 * second) == nil)
}

@Test func theProcessWithTheLongestFullCoreIsStuck() throws {
    let watch = StuckWatch()
    func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

    #expect(watch.update([1: 0.5], now: date(0)) == nil)
    _ = watch.update([1: 0.95], now: date(10))
    let first = try #require(watch.update([1: 1, 2: 1], now: date(20)))
    #expect(first == (1, date(10)))
    // One quiet reading is enough: it isn't stuck.
    let second = try #require(watch.update([1: 0.2, 2: 1], now: date(30)))
    #expect(second == (2, date(20)))
    #expect(watch.update([:], now: date(40)) == nil)
}
