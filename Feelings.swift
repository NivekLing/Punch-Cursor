import Cocoa

/// A small sign above his head: ♥ 💢 💧 ♪
final class EmoteView: NSView {
    var sign = "" { didSet { if sign != oldValue { needsDisplay = true } } }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        bounds.fill(using: .copy)
        if sign.isEmpty { return }
        let bubble = bounds.insetBy(dx: 3, dy: 3)
        NSColor(white: 1, alpha: 0.95).setFill()
        let path = NSBezierPath(ovalIn: bubble)
        path.fill()
        NSColor(white: 0.25, alpha: 0.8).setStroke()
        path.lineWidth = 1.5
        path.stroke()
        let look: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: bounds.height * 0.46),
                                                   .foregroundColor: NSColor.systemPink]
        let size = sign.size(withAttributes: look)
        sign.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2), withAttributes: look)
    }
}

/// Click him and see how he is: his face up close, and three bars.
final class CardView: NSView {
    var portrait: NSImage?
    var crop = NSRect.zero              // which part of the picture is his face
    var title = ""
    var bars: [(String, Int, NSColor)] = []

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        bounds.fill(using: .copy)
        let card = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), xRadius: 14, yRadius: 14)
        NSColor(red: 1, green: 0.97, blue: 0.9, alpha: 0.98).setFill()
        card.fill()
        NSColor(red: 0.35, green: 0.24, blue: 0.16, alpha: 1).setStroke()
        card.lineWidth = 3
        card.stroke()

        let face = NSRect(x: 12, y: (bounds.height - 84) / 2, width: 84, height: 84)
        NSColor(red: 0.86, green: 0.93, blue: 0.86, alpha: 1).setFill()
        NSBezierPath(roundedRect: face, xRadius: 10, yRadius: 10).fill()
        portrait?.draw(in: face, from: crop, operation: .sourceOver, fraction: 1)

        let ink = NSColor(red: 0.25, green: 0.18, blue: 0.12, alpha: 1)
        title.draw(at: NSPoint(x: 108, y: bounds.height - 30),
                   withAttributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: ink])
        for (i, bar) in bars.enumerated() {
            let y = bounds.height - 50 - CGFloat(i) * 21
            bar.0.draw(at: NSPoint(x: 108, y: y - 2),
                       withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: ink])
            let track = NSRect(x: 180, y: y + 1, width: bounds.width - 194, height: 9)
            NSColor(white: 0, alpha: 0.12).setFill()
            NSBezierPath(roundedRect: track, xRadius: 4.5, yRadius: 4.5).fill()
            bar.2.setFill()
            var filled = track
            filled.size.width = max(9, track.width * CGFloat(bar.1) / 100)
            NSBezierPath(roundedRect: filled, xRadius: 4.5, yRadius: 4.5).fill()
        }
    }
}
