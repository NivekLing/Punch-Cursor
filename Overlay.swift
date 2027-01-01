import Cocoa

/// macOS normally keeps windows on screen; Punch needs to hide just past the edge.
final class OverlayPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

@MainActor
func makeOverlay(_ content: NSView, level: Int, clickThrough: Bool) -> OverlayPanel {
    let panel = OverlayPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    // Left untouched, clicks pass through only the see-through parts.
    if clickThrough { panel.ignoresMouseEvents = true }
    panel.hidesOnDeactivate = false
    panel.level = NSWindow.Level(rawValue: level)
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    panel.contentView = content
    return panel
}

/// A hat or a cape, pinned to a point of Punch's picture.
struct Prop {
    let image: NSImage
    let at: NSPoint            // where it is pinned, in the view
    let size: NSSize
    let pin: NSPoint           // the pinned point of the prop: from its left and from its top, 0-1
    let roll: CGFloat          // degrees, anticlockwise

    func draw() {
        NSGraphicsContext.saveGraphicsState()
        let turn = NSAffineTransform()
        turn.translateX(by: at.x, yBy: at.y)
        turn.rotate(byDegrees: roll)
        turn.concat()
        image.draw(in: NSRect(x: -pin.x * size.width, y: -(1 - pin.y) * size.height,
                              width: size.width, height: size.height),
                   from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// Punch's picture, which can lean or swing around a point above its centre.
final class PunchView: NSView {
    var image: NSImage?
    var side: CGFloat = 220        // width of the picture on screen
    var angle: CGFloat = 0         // degrees, anticlockwise
    var pivot: CGFloat = 0         // how far above the centre he swings from
    var stretch: CGFloat = 1       // taller or squatter: breathing and landing
    var under: [Prop] = []         // worn behind him
    var over: [Prop] = []          // worn in front

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        bounds.fill(using: .copy)
        NSGraphicsContext.current?.imageInterpolation = .high
        let centre = NSPoint(x: bounds.midX, y: bounds.midY)
        NSGraphicsContext.saveGraphicsState()
        let turn = NSAffineTransform()
        turn.translateX(by: centre.x, yBy: centre.y + pivot)
        turn.rotate(byDegrees: angle)
        turn.translateX(by: -centre.x, yBy: -(centre.y + pivot))
        turn.concat()
        if stretch != 1 {                              // squash about his feet
            let squash = NSAffineTransform()
            let feet = centre.y - side * 0.3
            squash.translateX(by: centre.x, yBy: feet)
            squash.scaleX(by: 1 + (1 - stretch) * 0.6, yBy: stretch)
            squash.translateX(by: -centre.x, yBy: -feet)
            squash.concat()
        }
        for prop in under { prop.draw() }
        image?.draw(in: NSRect(x: centre.x - side / 2, y: centre.y - side / 2, width: side, height: side),
                    from: .zero, operation: .sourceOver, fraction: 1)
        for prop in over { prop.draw() }
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// Something that can be clicked or dragged: Punch himself, or the bucket.
final class HitView: NSView {
    var image: NSImage?
    var onClick: () -> Void = {}
    var onDragStart: () -> Void = {}
    var onDrag: () -> Void = {}
    var onRelease: () -> Void = {}
    private var start = NSPoint.zero
    private(set) var dragging = false
    var handle: CGFloat? = nil          // the bucket's handle: 0 hanging down, 1 held up

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        start = NSEvent.mouseLocation
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let now = NSEvent.mouseLocation
        if !dragging && hypot(now.x - start.x, now.y - start.y) > 4 {
            dragging = true
            onDragStart()
        }
        if dragging { onDrag() }
    }

    override func mouseUp(with event: NSEvent) {
        if dragging {
            dragging = false
            onRelease()
        } else {
            onClick()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let image = image else { return }
        // The bucket sits in the middle of its picture.
        let w = image.size.width, h = image.size.height
        image.draw(in: bounds, from: NSRect(x: w * 0.15, y: h * 0.15, width: w * 0.7, height: h * 0.7),
                   operation: .sourceOver, fraction: 1)
        if let lift = handle { drawHandle(lift) }
    }
}

extension HitView {
    /// Drawn here so it can swing up from its two knobs when you carry the bucket.
    fileprivate func drawHandle(_ lift: CGFloat) {
        // Measured on the bucket picture, which is 320 across and shown from 48 to 272.
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: (x - 48) / 224 * bounds.width, y: (272 - y) / 224 * bounds.height)
        }
        let reach = 86 - 158 * lift
        let path = NSBezierPath()
        path.move(to: point(65, 126))
        for i in 1...40 {
            let t = CGFloat(i) / 40
            path.line(to: point(160 - 95 * cos(.pi * t), 126 + reach * pow(max(0, sin(.pi * t)), 0.8)))
        }
        let unit = bounds.width / 224
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        NSColor(red: 0.09, green: 0.21, blue: 0.41, alpha: 1).setStroke()
        path.lineWidth = 13 * unit
        path.stroke()
        NSColor(red: 0.95, green: 0.97, blue: 0.99, alpha: 1).setStroke()
        path.lineWidth = 7 * unit
        path.stroke()
    }
}

// MARK: - Pointers

enum PointerStyle: String, CaseIterable, Identifiable {
    case system, classic, windows, dot, ring, banana, paw, heart

    var id: String { rawValue }
    var key: String { "ptr_" + rawValue }

    /// The exact click point, in a 32 x 32 box measured from the top left.
    var hotspot: NSPoint {
        switch self {
        case .dot: return NSPoint(x: 12, y: 12)
        case .ring: return NSPoint(x: 14, y: 14)
        case .paw: return NSPoint(x: 5, y: 3)
        default: return NSPoint(x: 2, y: 2)
        }
    }

    func image(scale: CGFloat) -> NSImage {
        let side = 32 * scale
        return NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            let zoom = NSAffineTransform()
            zoom.scale(by: scale)
            zoom.concat()
            self.paint()
            return true
        }
    }

    private func polygon(_ points: [(CGFloat, CGFloat)]) -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: points[0].0, y: points[0].1))
        for p in points.dropFirst() { path.line(to: NSPoint(x: p.0, y: p.1)) }
        path.close()
        path.lineJoinStyle = .round
        return path
    }

    private func finish(_ path: NSBezierPath, fill: NSColor, edge: NSColor, width: CGFloat) {
        fill.setFill()
        path.fill()
        edge.setStroke()
        path.lineWidth = width
        path.stroke()
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    private func paint() {
        switch self {
        case .system:      // only used as the preview; the real Mac pointer is shown
            finish(polygon([(2, 2), (2, 20), (6.4, 16), (9.4, 23), (12.6, 21.6), (9.7, 14.8), (15.5, 14.8)]),
                   fill: .black, edge: .white, width: 1.4)
        case .classic:
            finish(polygon([(2, 2), (2, 19), (6.5, 15), (14, 14)]), fill: .white, edge: .black, width: 1.3)
        case .windows:
            finish(polygon([(2, 2), (2, 22), (6.8, 17.4), (10.2, 25), (13.8, 23.4), (10.5, 16), (17, 15.8)]),
                   fill: .white, edge: NSColor(white: 0.12, alpha: 1), width: 1.1)
        case .dot:
            finish(oval(12, 12, 5.5), fill: NSColor(white: 0.1, alpha: 1), edge: .white, width: 1.6)
        case .ring:
            finish(oval(14, 14, 9), fill: .clear, edge: .white, width: 4)
            finish(oval(14, 14, 9), fill: .clear, edge: NSColor(white: 0.1, alpha: 1), width: 1.8)
            finish(oval(14, 14, 1.8), fill: NSColor(white: 0.1, alpha: 1), edge: .white, width: 0.8)
        case .banana:
            let path = NSBezierPath()
            path.move(to: NSPoint(x: 2, y: 2))
            path.curve(to: NSPoint(x: 24, y: 25), controlPoint1: NSPoint(x: 17, y: 3), controlPoint2: NSPoint(x: 28, y: 14))
            path.curve(to: NSPoint(x: 2, y: 2), controlPoint1: NSPoint(x: 14, y: 24), controlPoint2: NSPoint(x: 5, y: 13))
            path.close()
            finish(path, fill: NSColor(red: 1, green: 0.84, blue: 0.25, alpha: 1),
                   edge: NSColor(red: 0.42, green: 0.27, blue: 0.08, alpha: 1), width: 1.4)
        case .paw:
            let fur = NSColor(red: 0.5, green: 0.38, blue: 0.3, alpha: 1)
            let skin = NSColor(red: 0.95, green: 0.8, blue: 0.72, alpha: 1)
            for toe in [(5.0, 6.0), (12.0, 4.5), (19.0, 7.0), (4.5, 17.0)] {
                finish(oval(CGFloat(toe.0), CGFloat(toe.1), 3.4), fill: skin, edge: fur, width: 1.4)
            }
            finish(oval(14, 17, 8), fill: skin, edge: fur, width: 1.6)
        case .heart:
            let path = NSBezierPath()
            path.move(to: NSPoint(x: 2, y: 2))
            path.curve(to: NSPoint(x: 24, y: 14), controlPoint1: NSPoint(x: 10, y: 3), controlPoint2: NSPoint(x: 20, y: 6))
            path.curve(to: NSPoint(x: 18, y: 18), controlPoint1: NSPoint(x: 29, y: 22), controlPoint2: NSPoint(x: 21, y: 24))
            path.curve(to: NSPoint(x: 14, y: 24), controlPoint1: NSPoint(x: 24, y: 21), controlPoint2: NSPoint(x: 22, y: 29))
            path.curve(to: NSPoint(x: 2, y: 2), controlPoint1: NSPoint(x: 6, y: 20), controlPoint2: NSPoint(x: 3, y: 10))
            path.close()
            finish(path, fill: NSColor(red: 1, green: 0.45, blue: 0.55, alpha: 1), edge: .white, width: 1.5)
        }
    }
}

enum PointerAction { case idle, move, copy, copied, loading }

/// Draws the chosen pointer, a ring when you click, and a badge for what you are doing.
final class TipView: NSView {
    static let box: CGFloat = 64        // the canvas, in pointer units
    static let anchor: CGFloat = 24     // where the click point sits, from the top left

    var image: NSImage?
    var scale: CGFloat = 1
    var spot = NSPoint.zero
    var action = PointerAction.idle
    var pressed = false
    var ripple: CGFloat? = nil          // 0 to 1 after a click
    var time = 0.0
    var since: CGFloat = 0              // seconds since something was copied

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        bounds.fill(using: .copy)
        let zoom = NSAffineTransform()
        zoom.scale(by: scale)
        zoom.concat()
        let tip = NSPoint(x: Self.anchor, y: Self.anchor)

        if let p = ripple {
            let ring = circle(tip.x, tip.y, 4 + 17 * p)
            NSColor(white: 1, alpha: 1 - p).setStroke()
            ring.lineWidth = 3.5
            ring.stroke()
            NSColor(white: 0.1, alpha: 1 - p).setStroke()
            ring.lineWidth = 1.4
            ring.stroke()
        }
        if let image = image {
            let side: CGFloat = pressed ? 28 : 32          // it dips when you press
            image.draw(in: NSRect(x: tip.x - spot.x * side / 32, y: tip.y - spot.y * side / 32,
                                  width: side, height: side),
                       from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }

        let x: CGFloat = 45, y: CGFloat = 46
        let green = NSColor(red: 0.18, green: 0.68, blue: 0.36, alpha: 1)
        switch action {
        case .idle:
            break
        case .move:
            let reach = 6.5 + CGFloat(sin(time * 9)) * 1.2
            badge(x, y, 11, .white)
            for (dx, dy) in [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)] as [(CGFloat, CGFloat)] {
                let end = NSPoint(x: x + dx * reach, y: y + dy * reach)
                line([NSPoint(x: x, y: y), end], 1.8, .black)
                line([NSPoint(x: end.x - dx * 2.6 - dy * 2.6, y: end.y - dy * 2.6 - dx * 2.6), end,
                      NSPoint(x: end.x - dx * 2.6 + dy * 2.6, y: end.y - dy * 2.6 + dx * 2.6)], 1.8, .black)
            }
        case .copy:
            let bob = CGFloat(sin(time * 8)) * 1.5
            badge(x, y + bob, 10, green)
            line([NSPoint(x: x - 5, y: y + bob), NSPoint(x: x + 5, y: y + bob)], 2.4, .white)
            line([NSPoint(x: x, y: y + bob - 5), NSPoint(x: x, y: y + bob + 5)], 2.4, .white)
        case .copied:
            let pop = min(since / 0.18, 1) * (1 + max(0, 0.35 - since) * 0.8)
            badge(x, y, 10 * pop, green)
            line([NSPoint(x: x - 4.5 * pop, y: y), NSPoint(x: x - 1 * pop, y: y + 3.5 * pop),
                  NSPoint(x: x + 5 * pop, y: y - 3.5 * pop)], 2.4, .white)
        case .loading:
            badge(x, y, 11, NSColor(white: 1, alpha: 0.92))
            let turn = Int(time * 12)
            for i in 0..<8 {
                let a = CGFloat(i) * .pi / 4
                let age = ((turn - i) % 8 + 8) % 8
                NSColor(white: 0.15, alpha: 1 - CGFloat(age) * 0.11).setFill()
                circle(x + cos(a) * 6.6, y + sin(a) * 6.6, 1.7).fill()
            }
        }
    }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    private func badge(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ fill: NSColor) {
        let path = circle(x, y, r)
        fill.setFill()
        path.fill()
        NSColor(white: 0.1, alpha: 0.7).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private func line(_ points: [NSPoint], _ width: CGFloat, _ colour: NSColor) {
        let path = NSBezierPath()
        path.move(to: points[0])
        for p in points.dropFirst() { path.line(to: p) }
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        colour.setStroke()
        path.stroke()
    }
}

// MARK: - Pictures

/// Moving and sitting are drawn from 8 directions:
/// 0 = facing you, 2 = right, 4 = his back (going up), 6 = left.
enum Art {
    static let snacks = ["apple", "banana", "potato", "carrot", "cabbage"]
    static let finds = ["twig", "stick"]
    static let pieces = ["head", "body", "limb", "paw"]

    static let names: [String] = {
        var list: [String] = []
        for d in 0..<8 {
            for kind in ["drag", "point", "carry", "solo", "solopoint"] {
                list += (0..<16).map { "\(kind)\(d)_\($0)" }
            }
            for kind in ["stickrun", "stickrunsolo"] { list += (0..<16).map { "\(kind)\(d)_\($0)" } }
            for kind in ["broom", "broomsolo", "panic", "panicsolo"] { list += (0..<4).map { "\(kind)\(d)_\($0)" } }
            for kind in ["run", "runsolo"] { list += (0..<8).map { "\(kind)\(d)_\($0)" } }
            for kind in ["hug", "look"] { list += (0..<4).map { "\(kind)\(d)_\($0)" } }
        }
        for suffix in ["", "solo"] {
            list.append("blink\(suffix)_0")
            for pose in ["moodsad", "moodangry", "moodhappy", "smile", "belly"] {
                list += (0..<4).map { "\(pose)\(suffix)_\($0)" }
            }
            for pose in ["scratch", "yawn", "peek", "shake"] { list += (0..<8).map { "\(pose)\(suffix)_\($0)" } }
            list += (0..<3).map { "tap\(suffix)_\($0)" }
            for pose in ["scared", "groom", "sleep", "wake", "watch"] {
                list += (0..<4).map { "\(pose)\(suffix)_\($0)" }
            }
            for pose in ["climb", "struggle", "cheer", "wave", "chew", "swing"] + snacks.map({ "eat" + $0 }) {
                list += (0..<8).map { "\(pose)\(suffix)_\($0)" }
            }
        }
        // Full tummy
        var plump: [String] = []
        for d in 0..<8 {
            for kind in ["drag", "solo"] { plump += (0..<16).map { "f_\(kind)\(d)_\($0)" } }
            for kind in ["hug", "look"] { plump += (0..<4).map { "f_\(kind)\(d)_\($0)" } }
        }
        for suffix in ["", "solo"] {
            plump.append("f_blink\(suffix)_0")
            for snack in snacks { plump += (0..<8).map { "f_eat\(snack)\(suffix)_\($0)" } }
            list += (0..<4).map { "stuffed\(suffix)_\($0)" }
        }
        list += plump
        var all: [String] = []
        for prefix in ["", "c_"] { all += list.map { prefix + $0 } }   // realistic, cute
        all += pieces.map { "part_" + $0 }
        all += (snacks + finds).map { "snack_" + $0 }
        all += ["bucket", "zoo_day", "zoo_night"]
        return all
    }()
}

/// Loads pictures when first needed and lets old ones go, to keep memory low.
final class Frames {
    private let cache = NSCache<NSString, NSImage>()
    /// For each picture: where a hat sits (x, y, tilt), where a cape hangs (x, y), and whether he faces away.
    lazy var anchors: [String: [Double]] = {
        guard let url = Bundle.main.url(forResource: "anchors", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [Double]].self, from: data)) ?? [:]
    }()
    init() { cache.countLimit = 260 }

    var complete: Bool {
        Art.names.allSatisfy { Bundle.main.url(forResource: $0, withExtension: "png") != nil }
    }

    func image(_ name: String) -> NSImage? {
        if let found = cache.object(forKey: name as NSString) { return found }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
}
