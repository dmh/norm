// A dialog with one SwiftUI view, for the help, the updates and "About". It has no title bar, so each view
// needs a button that closes it: see `DialogButtons`. Esc closes it too.
// `show` again puts another view into the same window.

import AppKit
import Carbon.HIToolbox
import SwiftUI

class SmallWindow: NSWindow {
    private var isPlaced = false

    /// Nobody sees the title, but VoiceOver reads it.
    init(_ title: String, level: NSWindow.Level = .normal) {
        super.init(
            contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered,
            defer: true)
        self.title = title
        self.level = level
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
    }

    func show(_ view: some View) {
        fill(with: view)
        if !isPlaced { center() }
        isPlaced = true
        NSApp.activate()
        makeKeyAndOrderFront(nil)
    }

    func fill(with view: some View) {
        let content = NSHostingView(rootView: view)
        content.safeAreaRegions = []  // no empty space for the title bar
        contentView = content
        setContentSize(content.fittingSize)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == kVK_Escape { close() } else { super.keyDown(with: event) }
    }
}

typealias Choice = (title: String, action: () -> Void)

struct DialogButtons: View {
    let choices: [Choice]
    /// Return presses the last one.
    var hasDefault = true

    var body: some View {
        HStack {
            Spacer()
            ForEach(choices.indices, id: \.self) { index in
                let button = Button(choices[index].title, action: choices[index].action)
                if hasDefault, index == choices.count - 1 {
                    button.keyboardShortcut(.defaultAction)
                } else {
                    button
                }
            }
        }
    }
}
