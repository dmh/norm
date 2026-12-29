import AppKit

// A view in a menu keeps its own colors: the menu doesn't gray it out or highlight it.

@MainActor
enum MenuSize {
    /// Where macOS ends its own menu items.
    static let right: CGFloat = {
        if #available(macOS 26, *) { return 16 }
        return 14
    }()
    /// The image of a check mark. `AppItems` keeps its column when nothing is checked, so the texts never move.
    static let check = NSSize(width: 13, height: 13)
    /// Where macOS starts the text of its own menu items: after the column of the check marks.
    static let left = right + check.width + 1
    static let content: CGFloat = 258
    static let width = left + content + right
    static let font = NSFont.menuFont(ofSize: 0)
    static let small = NSFont.systemFont(ofSize: 11)
    /// All digits have the same width, so numbers that change don't move.
    static func digits(_ weight: NSFont.Weight) -> NSFont {
        .monospacedDigitSystemFont(ofSize: font.pointSize, weight: weight)
    }
}

/// The first lines of a menu: what is going on now.
struct Status: Equatable {
    var color = NSColor.systemGreen
    var title = ""
    var number = ""
    var note = ""
}

final class StatusView: NSView {
    private static let top: CGFloat = 7
    private static let dot: CGFloat = 8
    private var status = Status()

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: MenuSize.width, height: 44))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ status: Status) {
        guard status != self.status else { return }
        self.status = status
        setFrameSize(NSSize(width: MenuSize.width, height: Self.top + ceil(titleSize.height + noteSize.height) + 5))
        needsDisplay = true
    }

    private var title: NSAttributedString {
        NSAttributedString(
            string: status.title,
            attributes: [
                .font: NSFont.systemFont(ofSize: MenuSize.font.pointSize, weight: .semibold),
                .foregroundColor: NSColor.labelColor,
            ])
    }
    private var number: NSAttributedString {
        NSAttributedString(
            string: status.number,
            attributes: [.font: MenuSize.digits(.semibold), .foregroundColor: NSColor.labelColor])
    }
    private var note: NSAttributedString {
        NSAttributedString(
            string: status.note, attributes: [.font: MenuSize.small, .foregroundColor: NSColor.secondaryLabelColor])
    }
    private var titleSize: NSSize { size(of: title, width: MenuSize.content - ceil(number.size().width) - 8) }
    private var noteSize: NSSize { size(of: note, width: MenuSize.content) }

    private func size(of text: NSAttributedString, width: CGFloat) -> NSSize {
        text.boundingRect(with: NSSize(width: width, height: 1000), options: .usesLineFragmentOrigin).size
    }

    override func draw(_ dirtyRect: NSRect) {
        let titleSize = titleSize
        let noteSize = noteSize
        let titleBottom = bounds.maxY - Self.top - ceil(titleSize.height)
        // In the column of the check marks, with the same middle.
        status.color.setFill()
        NSBezierPath(
            ovalIn: NSRect(
                x: MenuSize.left - 12.5 - Self.dot / 2, y: bounds.maxY - Self.top - 12, width: Self.dot, height: Self.dot)
        ).fill()
        title.draw(
            with: NSRect(origin: NSPoint(x: MenuSize.left, y: titleBottom), size: titleSize),
            options: .usesLineFragmentOrigin)
        let width = ceil(number.size().width)
        number.draw(
            at: NSPoint(x: bounds.maxX - MenuSize.right - width, y: bounds.maxY - Self.top - ceil(number.size().height)))
        note.draw(
            with: NSRect(origin: NSPoint(x: MenuSize.left, y: titleBottom - ceil(noteSize.height)), size: noteSize),
            options: .usesLineFragmentOrigin)
    }
}

/// An app, or the small gray line above a list.
final class RowView: NSView {
    private static let lineHeight: CGFloat = 22
    private static let partsHeight: CGFloat = 16
    private static let captionHeight: CGFloat = 18

    var icon: NSImage? { didSet { needsDisplay = true } }
    var text = "" { didSet { needsDisplay = true } }
    var detail = "" { didSet { needsDisplay = true } }
    /// A second line, small and gray. The last ones are left out when they don't fit.
    var parts: [String] = [] {
        didSet {
            let height = Self.lineHeight + (parts.isEmpty ? 0 : Self.partsHeight)
            if frame.height != height { setFrameSize(NSSize(width: frame.width, height: height)) }
            needsDisplay = true
        }
    }
    private let isCaption: Bool
    private let isGray: Bool

    init(caption: Bool = false, gray: Bool = false) {
        isCaption = caption
        isGray = caption || gray
        super.init(
            frame: NSRect(
                x: 0, y: 0, width: MenuSize.width, height: caption ? Self.captionHeight : Self.lineHeight))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        let line = NSRect(
            x: MenuSize.left, y: isCaption ? 0 : bounds.maxY - Self.lineHeight, width: MenuSize.content,
            height: isCaption ? Self.captionHeight : Self.lineHeight)
        let textX = line.minX + (isCaption ? 0 : 22)
        icon?.draw(in: NSRect(x: line.minX, y: line.midY - 8, width: 16, height: 16))
        let detail = NSAttributedString(
            string: detail,
            attributes: [
                .font: isCaption ? MenuSize.small : MenuSize.digits(.regular),
                .foregroundColor: NSColor.secondaryLabelColor,
            ])
        let detailX = line.maxX - ceil(detail.size().width)
        write(detail, from: detailX, to: line.maxX, midY: line.midY)
        write(
            NSAttributedString(
                string: text,
                attributes: [
                    .font: isCaption ? MenuSize.small : MenuSize.font,
                    .foregroundColor: isGray ? NSColor.secondaryLabelColor : .labelColor,
                ]), from: textX, to: detailX - 8, midY: line.midY)
        if !parts.isEmpty {
            write(partsLine(width: line.maxX - textX), from: textX, to: line.maxX, midY: line.minY - 5)
        }
    }

    private func partsLine(width: CGFloat) -> NSAttributedString {
        func line(_ count: Int) -> NSAttributedString {
            NSAttributedString(
                string: parts.prefix(count).joined(separator: ", "),
                attributes: [.font: MenuSize.small, .foregroundColor: NSColor.secondaryLabelColor])
        }
        return (1...parts.count).reversed().map(line).first { $0.size().width <= width } ?? line(1)
    }

    /// Text that is too long ends with "…".
    private func write(_ text: NSAttributedString, from start: CGFloat, to end: CGFloat, midY: CGFloat) {
        let line = NSMutableAttributedString(attributedString: text)
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        line.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: line.length))
        let height = line.size().height
        line.draw(in: NSRect(x: start, y: (midY - height / 2).rounded(), width: end - start, height: height))
    }
}

final class DrawingView: NSView {
    var drawing: ((NSRect) -> Void)? { didSet { needsDisplay = true } }

    init(height: CGFloat) {
        super.init(frame: NSRect(x: 0, y: 0, width: MenuSize.width, height: height))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        drawing?(NSRect(x: MenuSize.left, y: 0, width: MenuSize.content, height: bounds.height))
    }
}

/// Draws one line of small text. `right`: `x` is its right end.
func write(
    _ text: String, x: CGFloat, midY: CGFloat, font: NSFont, color: NSColor, right: Bool = false
) {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let size = (text as NSString).size(withAttributes: attributes)
    (text as NSString).draw(
        at: NSPoint(x: right ? x - size.width : x, y: (midY - size.height / 2).rounded()),
        withAttributes: attributes)
}
