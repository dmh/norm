// Made-up readings for the pictures: each menu in all the states it can have. `make sheets` draws them, and
// `make preview` opens the real menus with them. A raw value is the name of a picture in docs/states.
// Only in debug builds.

#if DEBUG

import AppKit
import NormCore

/// Apps that every Mac has.
enum ExampleApp {
    // Its real place: the icon of the one in /Applications has the arrow of an alias.
    static let safari = "/System/Cryptexes/App/System/Applications/Safari.app"
    static let photos = "/System/Applications/Photos.app"
    static let mail = "/System/Applications/Mail.app"
    static let music = "/System/Applications/Music.app"
    static let notes = "/System/Applications/Notes.app"
    static let calendar = "/System/Applications/Calendar.app"
    static let terminal = "/System/Applications/Utilities/Terminal.app"
}

enum CPUExample: String, CaseIterable {
    case normal, little, busy
    case veryBusy = "very-busy"
    case stuckApp = "stuck-app"
    case stuckProgram = "stuck-program"
    case stuckMacOS = "stuck-macos"
    case hot, measuring
    case firstHour = "first-hour"
    case firstHourBusy = "first-hour-busy"
    case firstHourVeryBusy = "first-hour-very-busy"
    /// Not a state of its own: it explains why a short peak has no color.
    case peak

    var title: String {
        switch self {
        case .normal: "Normal"
        case .little: "Between the usual level and orange"
        case .busy: "Orange"
        case .veryBusy: "Red"
        case .stuckApp: "An app with a full core for 2 minutes"
        case .stuckProgram: "A program in an app"
        case .stuckMacOS: "A part of macOS"
        case .hot: "Hot"
        case .measuring: "The first 30 seconds"
        case .firstHour: "The first hour"
        case .firstHourBusy: "The first hour, orange"
        case .firstHourVeryBusy: "The first hour, red"
        case .peak: "A short peak"
        }
    }

    var state: LoadState {
        let macOS = AppUse(
            app: AppFinder.macOS, amount: 0.031, programs: ["drawing windows": 0.019, "Spotlight": 0.007])
        let sixMinutesAgo = Date(timeIntervalSinceNow: -370)
        func apps(_ top: AppUse) -> [AppUse] {
            let others = [
                macOS, AppUse(app: ExampleApp.safari, amount: 0.021), AppUse(app: ExampleApp.music, amount: 0.009),
                AppUse(app: ExampleApp.mail, amount: 0.004), AppUse(app: ExampleApp.photos, amount: 0.003),
                AppUse(app: ExampleApp.notes, amount: 0.002),
            ]
            return [top] + others.filter { $0.app != top.app }
        }
        func state(_ load: Double, for seconds: Int = 0, _ top: AppUse? = nil) -> LoadState {
            LoadState(
                load, history: calm(0.08, then: load, for: seconds), apps: top.map(apps) ?? Array(apps(macOS)))
        }
        let photos = AppUse(app: ExampleApp.photos, amount: 0.392)
        let terminal = AppUse(
            app: ExampleApp.terminal, amount: 0.861, programs: ["ended programs": 0.482, "node": 0.291])

        switch self {
        case .normal: return state(0.08)
        case .little: return state(0.31, for: 90, AppUse(app: ExampleApp.safari, amount: 0.235))
        case .busy: return state(0.47, for: 75, photos)
        case .veryBusy: return state(0.94, for: 160, terminal)
        case .stuckApp:
            var stuck = state(0.15, for: 200, AppUse(app: ExampleApp.mail, amount: 0.083))
            stuck.stuck = StuckApp(app: ExampleApp.mail, since: sixMinutesAgo)
            return stuck
        case .stuckProgram:
            var stuck = state(0.15, for: 200, AppUse(app: ExampleApp.terminal, amount: 0.084, programs: ["node": 0.083]))
            stuck.stuck = StuckApp(app: ExampleApp.terminal, program: "node", since: sixMinutesAgo)
            return stuck
        case .stuckMacOS:
            let analysis = AppUse(
                app: AppFinder.macOS, amount: 0.112, programs: ["photo analysis": 0.083, "drawing windows": 0.019])
            var stuck = state(0.15, for: 200, analysis)
            stuck.stuck = StuckApp(app: AppFinder.macOS, program: "photo analysis", since: sixMinutesAgo)
            return stuck
        case .hot:
            var hot = state(0.94, for: 300, AppUse(app: ExampleApp.photos, amount: 0.861))
            hot.thermal = .serious
            return hot
        case .measuring:
            let start = AppUse(app: AppFinder.macOS, amount: 0.214, programs: ["Spotlight": 0.128, "iCloud": 0.041])
            var measuring = state(0.29, start)
            measuring.history = (0..<12).map { 0.29 + 0.05 * sin(Double($0)) }
            return measuring
        case .firstHour, .firstHourBusy, .firstHourVeryBusy:
            let example = self == .firstHour ? CPUExample.normal : self == .firstHourBusy ? .busy : .veryBusy
            var firstHour = example.state
            firstHour.isLearned = false
            return firstHour
        case .peak:
            var peak = state(0.08)
            for second in 0..<6 { peak.history[peak.history.count - 90 + second] = second % 5 == 0 ? 0.6 : 1 }
            return peak
        }
    }

    /// For the icon. A full core has a full column.
    var load: CPULoad {
        switch self {
        case .stuckApp, .stuckProgram, .stuckMacOS:
            CPULoad(user: 0.12, system: 0.03, cores: [0.3, 0.2, 0.2, 0.1, 0.1, 0.1, 1, 0.1, 0, 0.1, 0, 0])
        default: madeUpLoad(state.load)
        }
    }
}

enum GPUExample: String, CaseIterable {
    case normal, idle, little, busy
    case veryBusy = "very-busy"
    case measuring
    case firstHour = "first-hour"
    case firstHourBusy = "first-hour-busy"
    case firstHourVeryBusy = "first-hour-very-busy"

    var title: String {
        switch self {
        case .normal: "Normal"
        case .idle: "Idle"
        case .little: "Between the usual level and orange"
        case .busy: "Orange"
        case .veryBusy: "Red"
        case .measuring: "The first 30 seconds"
        case .firstHour: "The first hour"
        case .firstHourBusy: "The first hour, orange"
        case .firstHourVeryBusy: "The first hour, red"
        }
    }

    var state: LoadState {
        func state(_ load: Double, for seconds: Int = 0, safari: Double = 0.012, python: Double = 0) -> LoadState {
            let apps = [
                AppUse(app: ExampleApp.terminal, amount: python, programs: ["python3": python]),
                AppUse(app: ExampleApp.safari, amount: safari),
                AppUse(app: AppFinder.macOS, amount: 0.031, programs: ["drawing windows": 0.031]),
                AppUse(app: ExampleApp.photos, amount: 0.002),
            ]
            return LoadState(
                load, history: calm(0.05, then: load, for: seconds), apps: apps.sorted { $0.amount > $1.amount })
        }
        switch self {
        case .normal: return state(0.05)
        case .idle: return LoadState(0, history: Array(repeating: 0, count: LoadWatch.shown + LoadWatch.window), apps: [])
        case .little: return state(0.31, for: 90, safari: 0.271)
        case .busy: return state(0.55, for: 125, safari: 0.511)
        case .veryBusy: return state(0.96, for: 220, python: 0.913)
        case .measuring:
            var measuring = state(0.11, safari: 0.071)
            measuring.history = (0..<12).map { 0.11 + 0.04 * sin(Double($0)) }
            return measuring
        case .firstHour, .firstHourBusy, .firstHourVeryBusy:
            let example = self == .firstHour ? GPUExample.normal : self == .firstHourBusy ? .busy : .veryBusy
            var firstHour = example.state
            firstHour.isLearned = false
            return firstHour
        }
    }
}

enum MemoryExample: String, CaseIterable {
    case normal, little, tight, full

    var title: String {
        switch self {
        case .normal: "Normal"
        case .little: "Little free, but fine"
        case .tight: "Tight"
        case .full: "Full"
        }
    }

    var state: MemoryState { MemoryState(stats: stats, apps: apps) }

    var stats: MemoryStats {
        func stats(
            _ apps: Double, packed: Double, gpu: Double, _ pressure: MemoryPressure = .normal, toDisk: Double = 0,
            onDisk: Double = 0
        ) -> MemoryStats {
            let unused = 0.3
            let cached = max(24 - apps - packed - 2.6 - gpu - 0.6 - unused, 0)
            return MemoryStats(
                total: 24, apps: apps, compressed: packed, system: 2.6, gpu: gpu, hardware: 0.6, cached: cached,
                unused: unused, pressure: pressure, swappedNow: toDisk, swapUsed: onDisk)
        }
        return switch self {
        case .normal: stats(7, packed: 0.8, gpu: 1.2)
        case .little: stats(13, packed: 4.5, gpu: 1.5, onDisk: 0.9)
        case .tight: stats(6, packed: 2.5, gpu: 12, .warning, toDisk: 0.2, onDisk: 2.5)
        case .full: stats(13.4, packed: 5.5, gpu: 1.5, .critical, toDisk: 1.5, onDisk: 7)
        }
    }

    private var apps: [AppUse] {
        let top =
            switch self {
            case .normal: AppUse(app: ExampleApp.safari, amount: 3)
            case .little: AppUse(app: ExampleApp.safari, amount: 8)
            case .tight: AppUse(app: ExampleApp.terminal, amount: 12, programs: ["python3": 11])
            case .full: AppUse(app: ExampleApp.safari, amount: 9)
            }
        return [
            top, AppUse(app: ExampleApp.photos, amount: 0.8), AppUse(app: ExampleApp.mail, amount: 0.6),
            AppUse(app: ExampleApp.notes, amount: 0.3), AppUse(app: ExampleApp.calendar, amount: 0.2),
        ]
    }
}

extension LoadState {
    /// Its color follows from `history`, as in the app. The usual level is 20%.
    fileprivate init(_ load: Double, history: [Double], apps: [AppUse]) {
        let levels = NormCore.busyness(history, usual: 0.2)
        let busy = levels.reversed().prefix { $0 != .normal }.count
        self.init(
            load: load, busyness: levels.last ?? .normal,
            busySince: busy > 0 ? Date(timeIntervalSinceNow: -Double(busy)) : nil, history: history, usual: 0.2, apps: apps)
    }
}

/// A calm load with small peaks, and in the last `seconds` another one.
private func calm(_ calm: Double, then load: Double, for seconds: Int) -> [Double] {
    let count = LoadWatch.shown + LoadWatch.window
    return (0..<count).map { second in
        let wave = sin(Double(second) / 4)
        let isCalm = second < count - seconds
        return isCalm ? calm + 0.02 * wave + (second % 53 == 0 ? 0.1 : 0) : load + 0.04 * wave * (1 - load)
    }
}

/// Four efficiency cores and eight performance cores.
func madeUpLoad(_ total: Double) -> CPULoad {
    let spread = [1.3, 1.2, 1.1, 1.0, 1.4, 0.6, 1.1, 0.8, 1.2, 0.7, 0.9, 0.7]
    return CPULoad(user: total * 0.7, system: total * 0.3, cores: spread.map { min(1, total * $0) })
}

#endif
