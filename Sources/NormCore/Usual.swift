// What is usual on this Mac, and how busy the CPU or the GPU is compared with that.

import Foundation

/// The load that the average of each minute stays under 90% of the time, over the last 168 hours of use.
public final class UsualLevel {
    /// In minutes.
    private static let needed = 60
    private static let kept = 168 * 60
    private static let guess = 0.2
    /// So that a quiet Mac doesn't call each small load unusual.
    private static let lowest = 0.1

    private let key: String
    private let settings: UserDefaults
    private var minutes: [Float]
    private var sum = 0.0
    private var count = 0
    private var unsaved = 0
    public private(set) var value = guess

    public init(key: String, settings: UserDefaults = .standard) {
        self.key = key
        self.settings = settings
        let data = settings.data(forKey: key) ?? Data()
        minutes = data.withUnsafeBytes { raw in
            (0..<raw.count / 4).map { raw.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self) }
        }
        learn()
    }

    /// In the first hour, `value` is a guess.
    public var isLearned: Bool { minutes.count >= Self.needed }

    /// Takes one reading a second.
    public func add(_ load: Double) {
        sum += load
        count += 1
        guard count == 60 else { return }
        minutes.append(Float(sum / 60))
        sum = 0
        count = 0
        if minutes.count > Self.kept { minutes.removeFirst(minutes.count - Self.kept) }
        learn()
        unsaved += 1
        if unsaved >= 10 { save() }  // to keep disk writes low
    }

    public func save() {
        settings.set(minutes.withUnsafeBufferPointer { Data(buffer: $0) }, forKey: key)
        unsaved = 0
    }

    private func learn() {
        guard isLearned else { return }
        let sorted = minutes.sorted()
        value = max(Double(sorted[Int(Double(sorted.count - 1) * 0.9)]), Self.lowest)
    }
}

/// The color of an icon, of its graph and of the status in its menu: none, orange or red.
public enum Busyness: Sendable {
    case normal, busy, veryBusy
}

/// How busy it was at each second of `history`, from the average of the 30 seconds up to it. It is busy from a quarter of
/// the way from the usual level to 100% on, and very busy from three quarters on: so both can happen at every usual
/// level. The first 29 seconds are normal: right after a start or a wake, the readings are a burst.
public func busyness(_ history: [Double], usual: Double) -> [Busyness] {
    history.indices.map { second in
        guard second >= LoadWatch.window - 1 else { return .normal }
        let load = average(history[second - LoadWatch.window + 1...second])
        let way = (load - usual) / (1 - usual)
        return way >= 0.75 ? .veryBusy : way >= 0.25 ? .busy : .normal
    }
}

func average(_ values: ArraySlice<Double>) -> Double {
    values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
}
