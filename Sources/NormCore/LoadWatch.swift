// What Norm knows about the CPU, and the same about the GPU: the load of each second, how busy that is compared with the
// usual level, and which apps it was. The number, the color and the list of apps are all about the last 30 seconds.

import Foundation

public final class LoadWatch {
    /// In seconds.
    public static let window = 30
    public static let shown = 300

    public let usual: UsualLevel
    /// A value for each second, for the graph and the 30 seconds before it.
    public private(set) var history: [Double] = []
    public private(set) var busyness = Busyness.normal
    public private(set) var busySince: Date?
    private var recent = RecentUse()

    public init(usual: UsualLevel) {
        self.usual = usual
    }

    /// One reading stands for all `seconds` since the one before.
    public func add(_ load: Double, seconds: Int, now: Date = Date()) {
        for _ in 0..<seconds {
            history.append(load)
            usual.add(load)
        }
        history.removeFirst(max(history.count - Self.shown - Self.window, 0))
        busyness = NormCore.busyness(Array(history.suffix(Self.window)), usual: usual.value).last ?? .normal
        busySince = busyness == .normal ? nil : busySince ?? now
    }

    /// The shares of the whole CPU or GPU that the apps have used in the last `seconds`.
    public func add(_ apps: [AppUse], seconds: Int) {
        recent.add(apps, seconds: Double(seconds))
    }

    public var load: Double { average(history.suffix(Self.window)) }

    /// The largest first. Together they are never more than `load`.
    public var apps: [AppUse] { recent.apps(of: load) }

    /// After a pause: "busy for" must not count the hours asleep.
    public func forget() {
        history = []
        busyness = .normal
        busySince = nil
        recent = RecentUse()
    }
}
