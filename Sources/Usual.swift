import Foundation

final class UsualLevel {
    static let needed = 60
    private static let kept = 7 * 24 * 60

    private let key: String
    private let start: Double
    private let lowest: Double
    private var minutes: [Float]
    private var sum = 0.0
    private var count = 0
    private var unsaved = 0
    private(set) var value: Double

    /// `lowest` keeps a very quiet level from making small loads look unusual.
    init(key: String, start: Double, lowest: Double) {
        self.key = key
        self.start = start
        self.lowest = lowest
        let data = UserDefaults.standard.data(forKey: key) ?? Data()
        minutes = data.withUnsafeBytes { raw in
            (0..<raw.count / 4).map { raw.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self) }
        }
        value = start
        value = learned()
    }

    var learnedMinutes: Int { minutes.count }

    /// Takes one reading a second.
    func add(_ load: Double) {
        sum += load
        count += 1
        guard count == 60 else { return }
        minutes.append(Float(sum / 60))
        sum = 0
        count = 0
        if minutes.count > Self.kept { minutes.removeFirst(minutes.count - Self.kept) }
        value = learned()
        unsaved += 1
        if unsaved >= 10 { save() }  // to keep disk writes low
    }

    func reset() {
        minutes = []
        sum = 0
        count = 0
        value = start
        save()
    }

    func save() {
        UserDefaults.standard.set(minutes.withUnsafeBufferPointer { Data(buffer: $0) }, forKey: key)
        unsaved = 0
    }

    private func learned() -> Double {
        guard minutes.count >= Self.needed else { return start }
        let sorted = minutes.sorted()
        return max(Double(sorted[Int(Double(sorted.count - 1) * 0.9)]), lowest)
    }
}
