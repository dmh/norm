import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

#if DEBUG
let arguments = CommandLine.arguments
if arguments.contains("--sample") { exit(printSample() ? 0 : 1) }
if arguments.count > 2, arguments[1] == "--sheets" { exit(writeSheets(to: arguments[2]) ? 0 : 1) }
if arguments.count > 2, arguments[1] == "--preview" {
    Task {
        do {
            guard #available(macOS 26.0, *) else { throw CocoaError(.featureUnsupported) }
            try await writePreview(to: arguments[2])
            exit(0)
        } catch {
            print("Error: \(error)")
            exit(1)
        }
    }
    app.run()
}
#endif

let delegate = AppDelegate()
app.delegate = delegate
app.run()
