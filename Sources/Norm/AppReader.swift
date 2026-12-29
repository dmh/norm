// What each app has used since the last reading: `ProcessReader` and `GPUSampler` read the total times, and `AppFinder`
// says which app that was.

import Foundation
import NormCore

@MainActor
final class AppReader {
    /// `cpu` and `gpu` are shares of the whole CPU and GPU. nil for the first reading: it has nothing to compare with.
    struct Reading {
        var cpu: [AppUse]?
        var gpu: [AppUse]?
        var stuck: StuckApp?
    }

    private let finder: AppFinder
    private let gpu: GPUSampler
    private let processReader = ProcessReader()
    private var processes = ProcessReading()
    private let groupCPU = TimeRates<UInt64>()
    private let ownCPU = TimeRates<pid_t>()
    private let appGPU = TimeRates<pid_t>()
    private let stuckWatch = StuckWatch()

    init(finder: AppFinder, gpu: GPUSampler) {
        self.finder = finder
        self.gpu = gpu
    }

    func read() -> Reading {
        processes = processReader.read()
        finder.forget(keeping: processes)
        var reading = Reading()
        // From shares of one core to shares of the whole CPU. Each core counts the same, as in Activity Monitor.
        let cores = Double(ProcessInfo.processInfo.processorCount)
        let own = ownCPU.rates(processes.ownCPU) ?? [:]
        reading.cpu = groupCPU.rates(processes.cpu).map { groups in
            finder.apps(
                byGroup: groups.mapValues { $0 / cores }, own: own.mapValues { $0 / cores }, in: processes)
        }
        reading.gpu = appGPU.rates(gpu.appTimes()).map { finder.apps(byProcess: $0, in: processes) }
        if let full = stuckWatch.update(own), Date().timeIntervalSince(full.since) >= 120,
            let (app, program) = finder.app(of: full.pid, in: processes)
        {
            reading.stuck = StuckApp(app: app, program: program, since: full.since)
        }
        return reading
    }

    /// In GB, now.
    var memory: [AppUse] { finder.apps(byProcess: processes.ownMemory, in: processes) }

    /// After a pause, so that its hours don't count. The next reading is a first one again.
    func forget() {
        groupCPU.forget()
        ownCPU.forget()
        appGPU.forget()
        _ = stuckWatch.update([:])
    }
}
