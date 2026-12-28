import AppKit

// A view in a menu keeps its own colors: the menu doesn't gray it out or highlight it.

enum MenuSize {
    static let width: CGFloat = 290
    static let inset: CGFloat = 14
}

final class RowView: NSView {
    var icon: NSImage? { didSet { needsDisplay = true } }
    var text = "" { didSet { needsDisplay = true } }
    var detail = "" { didSet { needsDisplay = true } }
    var detailColor = NSColor.secondaryLabelColor { didSet { needsDisplay = true } }
    private let caption: Bool

    init(caption: Bool = false) {
        self.caption = caption
        super.init(frame: NSRect(x: 0, y: 0, width: MenuSize.width, height: caption ? 18 : 22))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        let font = caption ? NSFont.systemFont(ofSize: 11) : NSFont.menuFont(ofSize: 0)
        var x = MenuSize.inset
        if let icon {
            icon.draw(in: NSRect(x: x, y: (bounds.height - 16) / 2, width: 16, height: 16))
            x += 22
        }
        let color = caption ? NSColor.secondaryLabelColor : .labelColor
        write(text, x: x, font: font, color: color)
        if !detail.isEmpty {
            let width = (detail as NSString).size(withAttributes: [.font: font]).width
            write(detail, x: bounds.maxX - MenuSize.inset - width, font: font, color: detailColor)
        }
    }

    private func write(_ string: String, x: CGFloat, font: NSFont, color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let height = (string as NSString).size(withAttributes: attributes).height
        (string as NSString).draw(
            at: NSPoint(x: x, y: ((bounds.height - height) / 2).rounded()), withAttributes: attributes)
    }
}

final class DrawingView: NSView {
    var drawing: ((NSRect) -> Void)? { didSet { needsDisplay = true } }

    init(height: CGFloat) {
        super.init(frame: NSRect(x: 0, y: 0, width: MenuSize.width, height: height))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        drawing?(
            NSRect(
                x: MenuSize.inset, y: 3, width: bounds.width - 2 * MenuSize.inset,
                height: bounds.height - 6))
    }
}

final class SentenceView: NSView {
    private var text = ""
    private var color = NSColor.systemGreen

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: MenuSize.width, height: 30))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ text: String, _ color: NSColor) {
        guard text != self.text || color != self.color else { return }
        self.text = text
        self.color = color
        setFrameSize(NSSize(width: MenuSize.width, height: ceil(textSize().height) + 12))
        needsDisplay = true
    }

    private var attributes: [NSAttributedString.Key: Any] {
        [.font: NSFont.menuFont(ofSize: 0), .foregroundColor: NSColor.labelColor]
    }

    private func textSize() -> NSSize {
        (text as NSString).boundingRect(
            with: NSSize(width: MenuSize.width - 2 * MenuSize.inset - 14, height: 1000),
            options: .usesLineFragmentOrigin, attributes: attributes
        ).size
    }

    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        NSBezierPath(
            ovalIn: NSRect(x: MenuSize.inset, y: bounds.maxY - 16, width: 8, height: 8)
        ).fill()
        let size = textSize()
        (text as NSString).draw(
            with: NSRect(
                x: MenuSize.inset + 14, y: bounds.maxY - 6 - size.height, width: size.width,
                height: size.height),
            options: .usesLineFragmentOrigin, attributes: attributes)
    }
}
