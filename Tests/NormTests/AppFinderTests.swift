// These read the real processes of this Mac. They fail when a new macOS closes the numbers that Norm needs.

import AppKit
import NormCore
import Testing

@testable import Norm

@MainActor
@Test func aProgramThatHasEndedStillCounts() throws {
    let reader = ProcessReader()
    let before = reader.read()
    let program = try Process.run(
        URL(filePath: "/usr/bin/awk"), arguments: ["BEGIN { for (i = 0; i < 5000000; i++) x += i }"])
    program.waitUntilExit()
    var use = rusage()
    getrusage(RUSAGE_CHILDREN, &use)
    let after = reader.read()

    let group = try #require(after.groups[getpid()])
    let used = Double(try #require(after.cpu[group]) - (before.cpu[group] ?? 0)) / 1e9
    let ofProgram = Double(use.ru_utime.tv_sec) + Double(use.ru_utime.tv_usec) / 1e6
    #expect(after.ownCPU[program.processIdentifier] == nil)
    #expect(ofProgram > 0.05)
    #expect(used > ofProgram * 0.9)

    let own = after.ownCPU.reduce(into: [:]) { $0[$1.key] = Double($1.value - (before.ownCPU[$1.key] ?? 0)) / 1e9 }
    let app = try #require(AppFinder().apps(byGroup: [group: used], own: own, in: after).first)
    #expect(app.programs["ended programs", default: 0] > ofProgram * 0.9)
}

@Test func theNumbersOfMacOSAreOpen() throws {
    let reading = ProcessReader().read()
    let launchd = try #require(reading.groups[1])
    #expect(reading.ownCPU[1] == nil)
    #expect(try #require(reading.cpu[launchd]) > 0)
}

@MainActor
@Test func everyProcessCountsForAnAppWithANormalName() {
    let reading = ProcessReader().read()
    let finder = AppFinder()
    let apps = finder.apps(byGroup: reading.cpu.mapValues { Double($0) }, own: [:], in: reading)
    let names = apps.map { finder.name($0.app) }
    #expect(names.contains("macOS"))
    #expect(Set(names).count == names.count)
    #expect(names.filter { $0.hasPrefix("com.") }.isEmpty)
}

@MainActor
@Test(arguments: [
    ("/System/Applications/Mail.app/Contents/MacOS/Mail", "/System/Applications/Mail.app", nil),
    ("/System/Applications/Photos.app/Contents/PlugIns/A.appex/Contents/MacOS/A", "/System/Applications/Photos.app", nil),
    ("/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", "/System/Library/CoreServices/Finder.app", nil),
    // An app without an icon, and three services
    ("/System/Library/CoreServices/loginwindow.app/Contents/MacOS/loginwindow", AppFinder.macOS, "loginwindow"),
    ("/System/Library/CoreServices/TimeMachine/backupd", AppFinder.macOS, "Time Machine"),
    ("/System/Library/Frameworks/WebKit.framework/com.apple.WebKit.GPU.xpc", AppFinder.macOS, "WebKit.GPU"),
    ("/usr/libexec/runningboardd", AppFinder.macOS, "runningboardd"),
    // The helper of an app has the ID of the app in its name
    ("/Library/PrivilegedHelperTools/com.apple.mail.helper", "/System/Applications/Mail.app", nil),
    // Not in an app
    ("/bin/sh", "/bin/sh", nil),
    ("/opt/homebrew/bin/postgres", "/opt/homebrew/bin/postgres", nil),
])
func aGroupBelongsToTheAppOfItsMainProgram(_ path: String, _ app: String, _ service: String?) {
    #expect(AppFinder().group(of: path) == AppFinder.Group(app: app, service: service))
}
