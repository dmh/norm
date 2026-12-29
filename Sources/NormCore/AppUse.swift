// What each app uses: `AppUse` for one reading, `RecentUse` for the last 30 seconds.

public struct AppUse: Sendable {
    /// The path of the app.
    public var app: String
    /// A share of the whole CPU or GPU, or GB of memory.
    public var amount: Double
    /// How much of the amount goes to programs that run in the app but don't belong to it, like `node` in Terminal, by
    /// name. For macOS: to its parts.
    public var programs: [String: Double]

    public init(app: String, amount: Double = 0, programs: [String: Double] = [:]) {
        self.app = app
        self.amount = amount
        self.programs = programs
    }

    /// The three programs that use the most, without those below a tenth of the amount.
    public var parts: [(name: String, amount: Double)] {
        programs.filter { $0.value >= amount / 10 }
            .sorted { ($1.value, $0.key) < ($0.value, $1.key) }
            .prefix(3).map { ($0.key, $0.value) }
    }

    mutating func add(_ other: AppUse, times factor: Double) {
        amount += other.amount * factor
        for (program, amount) in other.programs { programs[program, default: 0] += amount * factor }
    }
}

struct RecentUse {
    private var readings: [(apps: [AppUse], seconds: Double)] = []

    mutating func add(_ apps: [AppUse], seconds: Double) {
        readings.append((apps, seconds))
        while readings.dropFirst().reduce(0, { $0 + $1.seconds }) >= Double(LoadWatch.window) {
            readings.removeFirst()
        }
    }

    /// The average of the last 30 seconds, the largest first. `load` is the whole load in the same time. The graphics
    /// driver counts more time for the apps than that while the GPU has little to do and runs slowly: then all shares
    /// get smaller, so that they never add up to more.
    func apps(of load: Double) -> [AppUse] {
        var left = Double(LoadWatch.window)
        var sums: [String: AppUse] = [:]
        for reading in readings.reversed() {
            let seconds = min(reading.seconds, left)
            left -= seconds
            for use in reading.apps { sums[use.app, default: AppUse(app: use.app)].add(use, times: seconds) }
        }
        let seconds = Double(LoadWatch.window) - left
        let all = sums.values.reduce(0) { $0 + $1.amount }
        guard all > 0 else { return [] }
        let factor = min(1 / seconds, load / all)
        return sums.values.map { sum in
            var use = AppUse(app: sum.app)
            use.add(sum, times: factor)
            return use
        }.sorted { ($1.amount, $0.app) < ($0.amount, $1.app) }
    }
}
