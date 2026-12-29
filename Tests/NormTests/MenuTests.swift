import AppKit
import NormCore
import Testing

@testable import Norm

private let measured = Array(repeating: 0.1, count: 60)

@MainActor
private func status(_ state: LoadState) -> Status {
    LoadMenu("CPU", color: .systemBlue, finder: AppFinder()).status(state)
}

@MainActor
@Test func theStatusSaysWhatWasMeasured() {
    var state = LoadState(load: 0.02, history: measured)
    #expect(status(state) == Status(title: "Normal", number: "2%", note: "Usually below 20%"))
    state.load = 0.35
    #expect(status(state).title == "A little busier than usual")

    state.load = 0.6
    state.busyness = .busy
    state.busySince = Date(timeIntervalSinceNow: -27)
    #expect(
        status(state)
            == Status(
                color: .systemOrange, title: "Busier than usual", number: "60%",
                note: "For 27 s. Usually below 20%"))
    state.busyness = .veryBusy
    #expect(status(state).title == "Much busier than usual")
    #expect(status(state).color == .systemRed)
}

/// In the first hour the usual level is a guess, and in the first 30 seconds there is no average.
@MainActor
@Test func theStatusDoesNotCompareWithAGuess() {
    var state = LoadState(load: 0.9, history: measured, isLearned: false)
    #expect(status(state).title == "Not busy")
    state.busyness = .busy
    state.busySince = Date()
    #expect(status(state).title == "Busy")
    #expect(status(state).note == "For 0 s. Norm is still learning what is usual.")

    state = LoadState(load: 0.9, history: Array(repeating: 0.9, count: 29))
    #expect(status(state).title == "Measuring")
}

@MainActor
@Test func aProgramWithAFullCoreHasAnAdvice() {
    func stuck(_ app: String, _ program: String? = nil) -> Status {
        let stuck = StuckApp(app: app, program: program, since: Date(timeIntervalSinceNow: -180))
        return status(LoadState(history: measured, stuck: stuck))
    }
    let mail = "/System/Applications/Mail.app"
    #expect(stuck(mail).title == "Mail keeps a full core busy")
    #expect(stuck(mail, "node").title == "node keeps a full core busy")
    #expect(stuck(mail, "node").note.hasPrefix("For 3 min, in Mail. "))
    #expect(
        stuck(AppFinder.macOS, "photo analysis").note
            == "For 3 min, for photo analysis. If it doesn't end, restart your Mac.")
}

@MainActor
@Test func theHeatComesBeforeAllOtherMessages() {
    let stuck = StuckApp(app: "/System/Applications/Mail.app", since: Date(timeIntervalSinceNow: -180))
    var state = LoadState(load: 0.5, busyness: .busy, busySince: Date(), history: measured, stuck: stuck)
    state.thermal = .fair
    #expect(status(state).title == "Busier than usual")
    state.thermal = .serious
    #expect(status(state).title == "Your Mac is hot")
    #expect(status(state).color == .systemOrange)
    state.busyness = .veryBusy
    #expect(status(state).color == .systemRed)

    state = LoadState(thermal: .critical)
    #expect(status(state).title == "Your Mac is hot")
    #expect(status(state).color == .systemRed)
}

@MainActor
@Test func theAppsAddUpToTheNumberAtTheTop() {
    let menu = LoadMenu("CPU", color: .systemBlue, finder: AppFinder())
    func lastRow(_ apps: [String]) -> RowView? {
        menu.state = LoadState(
            load: 0.47, history: measured, apps: apps.map { AppUse(app: "/System/Applications/\($0).app", amount: 0.02) })
        menu.refresh()
        return menu.menu.items.filter { !$0.isHidden }.compactMap { $0.view as? RowView }.last
    }
    // The sixth app has no line of its own.
    let others = lastRow(["Mail", "Photos", "Music", "Notes", "Calendar", "Maps"])
    #expect(others?.text == "All others")
    #expect(others?.detail == share(0.37))
    #expect(lastRow([])?.text == "No app uses the CPU now")
}

@MainActor
@Test func theMemoryAdviceIsForAnAppThatPeopleCanQuit() {
    let menu = MemoryMenu(finder: AppFinder())
    let stats = MemoryStats(
        total: 24, apps: 13, compressed: 5, system: 3, gpu: 1, hardware: 1, cached: 1, unused: 0,
        pressure: .warning, swappedNow: 0, swapUsed: 0)
    let mail = AppUse(app: "/System/Applications/Mail.app", amount: 3)
    #expect(menu.status(stats, biggest: mail).note.contains("Quit Mail ("))
    #expect(menu.status(stats, biggest: nil).note.hasSuffix("Quit an app to help."))
}

/// The lines that Norm draws start where macOS starts the texts of its own items, with a check mark or without.
@MainActor
@Test func aCheckMarkMovesNoText() {
    // A new menu each time: AppKit doesn't measure one again when only an image changes.
    func width(_ change: (NSMenuItem) -> Void) -> CGFloat {
        let menu = NSMenu()
        AppItems.shared.add(to: menu)
        change(menu.items[1])
        return menu.size.width
    }
    let checked = width { $0.state = .on }
    #expect(width { $0.state = .off } == checked)
    #expect(width { $0.offStateImage = nil } == checked - (MenuSize.left - MenuSize.right))
}

@MainActor
@Test func everyMenuEndsWithTheItemsAboutTheApp() {
    let finder = AppFinder()
    for menu in [LoadMenu("CPU", color: .systemBlue, finder: finder), MemoryMenu(finder: finder)] {
        #expect(
            menu.menu.items.suffix(5).map(\.title) == [
                "Start at Login", "How Norm Works", "Check for Updates…", "About Norm", "Quit Norm",
            ])
    }
}
