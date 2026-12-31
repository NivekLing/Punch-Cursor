import Cocoa

/// The orange toy as jointed pieces under gravity, so it swings when carried
/// by the mouse and flops when it is put down.
struct Ragdoll {
    // 0 head, 1 neck, 2 hip, 3-4 left elbow and paw, 5-6 right, 7-8 left knee and foot, 9-10 right
    private(set) var points: [CGPoint]
    private var before: [CGPoint]
    private let unit: CGFloat          // points on screen per model unit
    var held: Int?                     // the piece the mouse has hold of
    var floor: CGFloat
    private var calm = 0               // steps in a row without movement
    private var hand = CGPoint.zero    // where the held piece is: it lags the mouse
    private var handSpeed = CGPoint.zero
    /// A stuffed head and belly are heavy; the limbs swing around them.
    private static let mass: [CGFloat] = [2.6, 3.2, 3.2, 1, 1, 1, 1, 1, 1, 1, 1]

    private static let bones: [(Int, Int, CGFloat)] = [
        (0, 1, 21), (1, 2, 27), (0, 2, 47),
        (1, 3, 21), (3, 4, 19), (1, 5, 21), (5, 6, 19),
        (2, 7, 17), (7, 8, 15), (2, 9, 17), (9, 10, 15),
    ]
    /// Pieces that should not fold on top of each other.
    private static let apart: [(Int, Int, CGFloat)] = [(3, 5, 20), (7, 9, 15), (4, 0, 18), (6, 0, 18)]

    /// Laid out on its side at `spot`; `direction` is -1 or 1, the way its head points.
    init(at spot: CGPoint, direction: CGFloat, width: CGFloat, floor: CGFloat) {
        unit = width / 200
        self.floor = floor
        let layout: [(CGFloat, CGFloat)] = [
            (34, 6), (14, 4), (-13, 2),
            (4, 20), (-12, 26), (10, -12), (-6, -16),
            (-28, 10), (-42, 8), (-28, -8), (-42, -10),
        ]
        points = layout.map { CGPoint(x: spot.x + $0.0 * direction * width / 200,
                                      y: spot.y + $0.1 * width / 200) }
        before = points
    }

    var middle: CGPoint {
        CGPoint(x: (points[1].x + points[2].x) / 2, y: (points[1].y + points[2].y) / 2)
    }

    /// True once it has lain still for a third of a second.
    var resting: Bool { calm > 20 }

    mutating func letGo(floor: CGFloat) {
        held = nil
        self.floor = floor
        calm = 0
    }

    func distance(to p: CGPoint) -> CGFloat {
        points.map { hypot($0.x - p.x, $0.y - p.y) }.min() ?? .greatestFiniteMagnitude
    }

    mutating func grab(at p: CGPoint) {
        held = points.indices.min { a, b in
            hypot(points[a].x - p.x, points[a].y - p.y) < hypot(points[b].x - p.x, points[b].y - p.y)
        }
        if let h = held { hand = points[h] }
        handSpeed = .zero
        calm = 0
    }

    mutating func step(_ dt: CGFloat, mouse: CGPoint, left: CGFloat, right: CGFloat) {
        let gravity = 2600 * unit
        // Its weight makes it follow a moment behind, and carry on when you stop.
        if held != nil {
            handSpeed.x += ((mouse.x - hand.x) * 300 - handSpeed.x * 25) * dt
            handSpeed.y += ((mouse.y - hand.y) * 300 - handSpeed.y * 25) * dt
            hand.x += handSpeed.x * dt
            hand.y += handSpeed.y * dt
        }
        for i in points.indices {
            let p = points[i]
            let vx = (p.x - before[i].x) * 0.985
            let vy = (p.y - before[i].y) * 0.985
            before[i] = p
            points[i] = CGPoint(x: p.x + vx, y: p.y + vy - gravity * dt * dt)
        }
        for _ in 0..<12 {
            if let h = held { points[h] = hand }
            for bone in Ragdoll.bones { pull(bone.0, bone.1, to: bone.2 * unit, onlyIfCloser: false, stiffness: 1) }
            for pair in Ragdoll.apart { pull(pair.0, pair.1, to: pair.2 * unit, onlyIfCloser: true, stiffness: 0.15) }
            for i in points.indices where i != held {
                let radius: CGFloat = (i == 0 ? 11 : i <= 2 ? 9 : 4) * unit
                if held == nil && points[i].y < floor + radius {
                    points[i].y = floor + radius
                    before[i].y = points[i].y                                       // no bounce: a soft thud
                    before[i].x = points[i].x - (points[i].x - before[i].x) * 0.45  // friction
                }
                points[i].x = min(max(points[i].x, left + radius), right - radius)
            }
        }
        // A lying toy keeps a tiny solver tremor that does not move it: ignore that.
        let tremor = 0.35 * unit
        let still = zip(points, before).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < tremor }
        calm = still ? calm + 1 : 0
    }

    private mutating func pull(_ a: Int, _ b: Int, to length: CGFloat, onlyIfCloser: Bool, stiffness: CGFloat) {
        let dx = points[b].x - points[a].x
        let dy = points[b].y - points[a].y
        let d = max(hypot(dx, dy), 0.001)
        if onlyIfCloser && d >= length { return }
        let giveA: CGFloat = a == held ? 0 : 1 / Ragdoll.mass[a]
        let giveB: CGFloat = b == held ? 0 : 1 / Ragdoll.mass[b]
        let total = max(giveA + giveB, 0.001)
        let k = (d - length) / d * stiffness
        points[a].x += dx * k * giveA / total
        points[a].y += dy * k * giveA / total
        points[b].x -= dx * k * giveB / total
        points[b].y -= dy * k * giveB / total
    }
}

/// Draws the ragdoll from the toy's rendered pieces. Each piece picture covers 200 model units.
final class ToyView: NSView {
    var doll: Ragdoll?
    var pieces: [String: NSImage] = [:]
    var origin = NSPoint.zero
    var width: CGFloat = 220
    var onGrab: () -> Void = {}
    var onDrop: () -> Void = {}

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onGrab() }
    override func mouseUp(with event: NSEvent) { onDrop() }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        bounds.fill(using: .copy)
        guard let doll = doll else { return }
        NSGraphicsContext.current?.imageInterpolation = .high
        let p = doll.points.map { NSPoint(x: $0.x - origin.x, y: $0.y - origin.y) }

        // Soft shadow on the floor once it is down.
        if doll.held == nil {
            let floorY = doll.floor - origin.y
            NSColor(white: 0, alpha: 0.18).setFill()
            NSBezierPath(ovalIn: NSRect(x: p[2].x - width * 0.16, y: floorY - width * 0.02,
                                        width: width * 0.36, height: width * 0.06)).fill()
        }

        bone(p[2], p[7], 17); bone(p[7], p[8], 15); paw(p[8])
        bone(p[1], p[3], 21); bone(p[3], p[4], 19); paw(p[4])
        bone(p[2], p[9], 17); bone(p[9], p[10], 15); paw(p[10])
        let spine = NSPoint(x: (p[1].x + p[2].x) / 2, y: (p[1].y + p[2].y) / 2)
        piece("body", at: spine, angle: angle(p[2], p[1]), stretch: 1)
        bone(p[1], p[5], 21); bone(p[5], p[6], 19); paw(p[6])
        piece("head", at: p[0], angle: angle(p[1], p[0]), stretch: 1)
    }

    /// Degrees needed to turn "straight up" toward the line from a to b.
    private func angle(_ a: NSPoint, _ b: NSPoint) -> CGFloat {
        atan2(b.y - a.y, b.x - a.x) * 180 / .pi - 90
    }

    private func bone(_ a: NSPoint, _ b: NSPoint, _ length: CGFloat) {
        // The limb picture is 22 units long between its rounded ends.
        piece("limb", at: NSPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2),
              angle: angle(a, b), stretch: length / 22)
    }

    private func paw(_ p: NSPoint) { piece("paw", at: p, angle: 0, stretch: 1) }

    private func piece(_ name: String, at p: NSPoint, angle: CGFloat, stretch: CGFloat) {
        guard let image = pieces[name] else { return }
        NSGraphicsContext.saveGraphicsState()
        let move = NSAffineTransform()
        move.translateX(by: p.x, yBy: p.y)
        move.rotate(byDegrees: angle)
        move.scaleX(by: 1, yBy: stretch)
        move.concat()
        image.draw(in: NSRect(x: -width / 2, y: -width / 2, width: width, height: width),
                   from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
    }
}
