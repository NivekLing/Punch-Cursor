import Cocoa

/// The days Punch dresses up for. Which ones depends on the Mac's region setting.
enum Holiday: String, CaseIterable, Identifiable {
    case newYear, lunar, halloween, christmas
    var id: String { rawValue }
    var key: String { "holiday_" + rawValue }
    var hasFireworks: Bool { self == .newYear || self == .lunar }
    var hat: String {
        switch self {
        case .newYear: return "hat_party"
        case .lunar: return "hat_lunar"
        case .halloween: return "hat_witch"
        case .christmas: return "hat_santa"
        }
    }

    private static var region: String { Locale.current.region?.identifier ?? "" }

    /// Whether this one is celebrated where the Mac is set to.
    func applies(language: Language) -> Bool {
        switch self {
        case .newYear, .christmas:
            return true
        case .halloween:
            return ["US", "CA", "GB", "IE", "AU", "NZ", "MX", "JP", "HK", "TW", "SG", "PH"].contains(Self.region)
        case .lunar:
            if ["TW", "HK", "MO", "CN", "SG", "MY", "KR", "VN"].contains(Self.region) { return true }
            let tongues = [language.rawValue] + Locale.preferredLanguages
            return tongues.contains { $0.hasPrefix("zh") || $0.hasPrefix("ko") || $0.hasPrefix("vi") }
        }
    }

    private func falls(on date: Date) -> Bool {
        let day = Calendar(identifier: .gregorian).dateComponents([.month, .day], from: date)
        let month = day.month ?? 0, number = day.day ?? 0
        switch self {
        case .newYear: return (month == 12 && number == 31) || (month == 1 && number == 1)
        case .christmas: return month == 12 && (24...26).contains(number)
        case .halloween: return month == 10 && number == 31
        case .lunar:
            let old = Calendar(identifier: .chinese).dateComponents([.month, .day], from: date)
            return old.month == 1 && (1...3).contains(old.day ?? 0)
        }
    }

    static func today(language: Language, date: Date = Date()) -> Holiday? {
        // For trying a holiday out of season: defaults write local.punchcursor pretendHoliday halloween
        if let pretend = UserDefaults.standard.string(forKey: "pretendHoliday"),
           let holiday = Holiday(rawValue: pretend) { return holiday }
        return allCases.first { $0.falls(on: date) && $0.applies(language: language) }
    }

    /// Names this one occasion, so switching it off does not carry to next year.
    var occasion: String { "\(rawValue)-\(Calendar(identifier: .gregorian).component(.year, from: Date()))" }
}

/// What flies about on a holiday: fireworks, ghosts and bats, lanterns and red envelopes.
final class SkyView: NSView {
    private struct Spark {
        var at: CGPoint
        var speed: CGVector
        var life: CGFloat
        var colour: NSColor
        var rocket: Bool
    }
    private enum Kind { case ghost, bat, lantern, envelope, banner }
    private struct Flyer {
        var kind: Kind
        var at: CGPoint
        var speed: CGVector
        var age: CGFloat = 0
        var life: CGFloat
        let size: CGFloat
        let phase = CGFloat.random(in: 0...6)
    }
    private var sparks: [Spark] = []
    private var flyers: [Flyer] = []
    private var wait: CGFloat = 0
    private var nextVisit: CGFloat = 3
    var isEmpty: Bool { sparks.isEmpty && flyers.isEmpty }

    /// `punch` is where he is, in this view.
    func step(_ dt: CGFloat, holiday: Holiday?, fireworks: Bool, punch: CGPoint, width: CGFloat) {
        wait -= dt
        nextVisit -= dt
        if nextVisit <= 0 {
            nextVisit = CGFloat.random(in: 12...35)
            if holiday == .halloween { haunt() }
            if holiday == .lunar { festival(punch: punch, width: width) }
        }
        if fireworks && wait <= 0 {
            wait = CGFloat.random(in: 0.45...1.0)
            let colours: [NSColor] = holiday == .lunar
                ? [.systemRed, .systemRed, .systemYellow, .systemOrange]
                : [.systemRed, .systemYellow, .systemGreen, .systemTeal, .systemPink, .systemOrange]
            let x = punch.x + CGFloat.random(in: -1.3...1.3) * width
            sparks.append(Spark(at: CGPoint(x: x, y: punch.y + width * 0.2),
                                speed: CGVector(dx: CGFloat.random(in: -0.1...0.1) * width, dy: CGFloat.random(in: 2.0...2.6) * width),
                                life: CGFloat.random(in: 0.5...0.65), colour: colours.randomElement() ?? .systemYellow,
                                rocket: true))
        }
        var next: [Spark] = []
        for var spark in sparks {
            spark.life -= dt
            spark.speed.dy -= (spark.rocket ? 1.8 : 0.9) * width * dt
            if !spark.rocket {
                spark.speed.dx *= 1 - 1.6 * dt
                spark.speed.dy *= 1 - 1.6 * dt
            }
            spark.at.x += spark.speed.dx * dt
            spark.at.y += spark.speed.dy * dt
            if spark.life > 0 {
                next.append(spark)
            } else if spark.rocket {                    // burst
                let reach = CGFloat.random(in: 0.5...0.8) * width
                for i in 0..<40 {
                    let angle = CGFloat(i) / 40 * 2 * .pi
                    let force = reach * (i % 2 == 0 ? 1.6 : 1) * CGFloat.random(in: 0.9...1.1)
                    next.append(Spark(at: spark.at, speed: CGVector(dx: cos(angle) * force, dy: sin(angle) * force),
                                      life: CGFloat.random(in: 0.9...1.4), colour: spark.colour, rocket: false))
                }
            }
        }
        sparks = next

        for i in flyers.indices {
            flyers[i].age += dt
            flyers[i].at.x += flyers[i].speed.dx * dt
            flyers[i].at.y += flyers[i].speed.dy * dt
        }
        flyers.removeAll { $0.age > $0.life }
        needsDisplay = true
    }

    private func haunt() {
        let w = bounds.width, h = bounds.height
        let fromLeft = Bool.random()
        let way: CGFloat = fromLeft ? 1 : -1
        let y = CGFloat.random(in: 0.25...0.8) * h
        if Bool.random() {
            let speed = CGFloat.random(in: 90...160)
            flyers.append(Flyer(kind: .ghost, at: CGPoint(x: fromLeft ? -60 : w + 60, y: y),
                                speed: CGVector(dx: way * speed, dy: 0), life: (w + 120) / speed, size: CGFloat.random(in: 44...76)))
        } else {
            for _ in 0..<Int.random(in: 2...5) {
                let speed = CGFloat.random(in: 220...360)
                let x = (fromLeft ? -40 : w + 40) - way * CGFloat.random(in: 0...120)
                flyers.append(Flyer(kind: .bat, at: CGPoint(x: x, y: y + CGFloat.random(in: -80...80)),
                                    speed: CGVector(dx: way * speed, dy: CGFloat.random(in: -30...30)),
                                    life: (w + 260) / speed, size: CGFloat.random(in: 26...44)))
            }
        }
    }

    private func festival(punch: CGPoint, width: CGFloat) {
        let w = bounds.width, h = bounds.height
        switch Int.random(in: 0...2) {
        case 0:                                          // lanterns rising
            for _ in 0..<Int.random(in: 2...4) {
                flyers.append(Flyer(kind: .lantern, at: CGPoint(x: CGFloat.random(in: 0.08...0.92) * w, y: CGFloat.random(in: -140 ... -40)),
                                    speed: CGVector(dx: CGFloat.random(in: -8...8), dy: CGFloat.random(in: 55...85)),
                                    life: (h + 200) / 55, size: CGFloat.random(in: 40...62)))
            }
        case 1:                                          // red envelopes falling near him
            for _ in 0..<8 {
                flyers.append(Flyer(kind: .envelope, at: CGPoint(x: punch.x + CGFloat.random(in: -1.5...1.5) * width, y: h + CGFloat.random(in: 20...220)),
                                    speed: CGVector(dx: CGFloat.random(in: -20...20), dy: CGFloat.random(in: -190 ... -120)),
                                    life: (h + 250) / 120, size: CGFloat.random(in: 26...36)))
            }
        default:
            flyers.append(Flyer(kind: .banner, at: CGPoint(x: punch.x + width * 0.55, y: punch.y + width * 0.35),
                                speed: .zero, life: 6, size: max(20, width * 0.11)))
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        bounds.fill(using: .copy)
        for spark in sparks {
            let size: CGFloat = spark.rocket ? 4 : 3 + spark.life * 2
            spark.colour.withAlphaComponent(min(1, spark.life * 1.6 + (spark.rocket ? 0.5 : 0))).set()
            NSBezierPath(ovalIn: NSRect(x: spark.at.x - size / 2, y: spark.at.y - size / 2,
                                        width: size, height: size)).fill()
        }
        for flyer in flyers {
            NSGraphicsContext.saveGraphicsState()
            let place = NSAffineTransform()
            let bob = flyer.kind == .ghost ? sin(flyer.age * 2.4 + flyer.phase) * 22
                : flyer.kind == .bat ? sin(flyer.age * 6 + flyer.phase) * 28 : 0
            let drift = flyer.kind == .envelope || flyer.kind == .lantern ? sin(flyer.age * 1.8 + flyer.phase) * 14 : 0
            place.translateX(by: flyer.at.x + drift, yBy: flyer.at.y + bob)
            if flyer.kind == .envelope { place.rotate(byDegrees: sin(flyer.age * 2 + flyer.phase) * 30) }
            place.concat()
            let fade = min(1, flyer.age * 2, (flyer.life - flyer.age) * 2)
            switch flyer.kind {
            case .ghost: ghost(flyer, fade)
            case .bat: bat(flyer)
            case .lantern: lantern(flyer.size)
            case .envelope: envelope(flyer.size)
            case .banner: banner(flyer.size, fade)
            }
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        NSBezierPath(ovalIn: NSRect(x: x - w / 2, y: y - h / 2, width: w, height: h)).fill()
    }

    private func ghost(_ flyer: Flyer, _ fade: CGFloat) {
        let s = flyer.size
        let body = NSBezierPath()
        body.move(to: NSPoint(x: -s * 0.45, y: -s * 0.55))
        body.line(to: NSPoint(x: -s * 0.45, y: s * 0.1))
        body.appendArc(withCenter: NSPoint(x: 0, y: s * 0.1), radius: s * 0.45, startAngle: 180, endAngle: 0, clockwise: true)
        body.line(to: NSPoint(x: s * 0.45, y: -s * 0.55))
        for i in 0..<4 {                                   // a wavy hem
            let x = s * 0.45 - CGFloat(i + 1) * s * 0.225
            let dip = sin(flyer.age * 7 + CGFloat(i)) * s * 0.05
            body.curve(to: NSPoint(x: x, y: -s * 0.55), controlPoint1: NSPoint(x: x + s * 0.18, y: -s * 0.35 + dip),
                       controlPoint2: NSPoint(x: x + s * 0.05, y: -s * 0.35 + dip))
        }
        body.close()
        NSColor(white: 0.96, alpha: 0.82 * fade).setFill()
        body.fill()
        NSColor(white: 0.45, alpha: 0.7 * fade).setStroke()
        body.lineWidth = 1.5
        body.stroke()
        NSColor(white: 0.1, alpha: fade).setFill()
        oval(-s * 0.16, s * 0.18, s * 0.13, s * 0.2)
        oval(s * 0.16, s * 0.18, s * 0.13, s * 0.2)
        oval(0, -s * 0.08, s * 0.14, s * 0.2)
    }

    private func bat(_ flyer: Flyer) {
        let s = flyer.size
        let flap = sin(flyer.age * 18 + flyer.phase) * s * 0.35
        NSColor(red: 0.12, green: 0.08, blue: 0.17, alpha: 0.95).setFill()
        for way in [CGFloat(-1), 1] {
            let wing = NSBezierPath()
            wing.move(to: NSPoint(x: 0, y: s * 0.08))
            wing.curve(to: NSPoint(x: way * s, y: flap + s * 0.15), controlPoint1: NSPoint(x: way * s * 0.35, y: s * 0.35 + flap * 0.4),
                       controlPoint2: NSPoint(x: way * s * 0.7, y: s * 0.35 + flap))
            wing.curve(to: NSPoint(x: way * s * 0.55, y: flap * 0.5 - s * 0.1), controlPoint1: NSPoint(x: way * s * 0.8, y: flap * 0.7),
                       controlPoint2: NSPoint(x: way * s * 0.65, y: flap * 0.7))
            wing.curve(to: NSPoint(x: 0, y: -s * 0.15), controlPoint1: NSPoint(x: way * s * 0.35, y: flap * 0.3),
                       controlPoint2: NSPoint(x: way * s * 0.15, y: 0))
            wing.close()
            wing.fill()
            let ear = NSBezierPath()
            ear.move(to: NSPoint(x: way * s * 0.14, y: s * 0.12))
            ear.line(to: NSPoint(x: way * s * 0.13, y: s * 0.36))
            ear.line(to: NSPoint(x: 0, y: s * 0.18))
            ear.fill()
        }
        oval(0, 0, s * 0.34, s * 0.42)
        NSColor.systemYellow.setFill()
        oval(-s * 0.07, s * 0.06, s * 0.07, s * 0.07)
        oval(s * 0.07, s * 0.06, s * 0.07, s * 0.07)
    }

    private func lantern(_ s: CGFloat) {
        let gold = NSColor(red: 0.96, green: 0.76, blue: 0.22, alpha: 1)
        NSColor(red: 1, green: 0.6, blue: 0.2, alpha: 0.18).setFill()
        oval(0, 0, s * 1.6, s * 1.4)
        NSColor(red: 0.84, green: 0.1, blue: 0.1, alpha: 0.96).setFill()
        oval(0, 0, s, s * 0.8)
        gold.setStroke()
        for k in [CGFloat(0.62), 0.26] {
            let rib = NSBezierPath(ovalIn: NSRect(x: -s * k / 2, y: -s * 0.4, width: s * k, height: s * 0.8))
            rib.lineWidth = 1.2
            rib.stroke()
        }
        gold.setFill()
        NSRect(x: -s * 0.22, y: s * 0.36, width: s * 0.44, height: s * 0.1).fill()
        NSRect(x: -s * 0.22, y: -s * 0.46, width: s * 0.44, height: s * 0.1).fill()
        for x in [-s * 0.1, 0, s * 0.1] { NSRect(x: x - 1, y: -s * 0.78, width: 2, height: s * 0.32).fill() }
    }

    private func envelope(_ s: CGFloat) {
        NSColor(red: 0.86, green: 0.1, blue: 0.1, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: -s * 0.36, y: -s * 0.55, width: s * 0.72, height: s * 1.1), xRadius: 3, yRadius: 3).fill()
        NSColor(red: 0.96, green: 0.76, blue: 0.22, alpha: 1).setFill()
        oval(0, s * 0.12, s * 0.34, s * 0.34)
        NSRect(x: -s * 0.36, y: s * 0.26, width: s * 0.72, height: s * 0.05).fill()
    }

    private func banner(_ s: CGFloat, _ fade: CGFloat) {
        let box = NSRect(x: -s * 0.8, y: -s * 2.6, width: s * 1.6, height: s * 5.2)
        NSColor(red: 0.8, green: 0.08, blue: 0.08, alpha: 0.95 * fade).setFill()
        NSBezierPath(roundedRect: box, xRadius: 5, yRadius: 5).fill()
        let gold = NSColor(red: 1, green: 0.84, blue: 0.35, alpha: fade)
        gold.setStroke()
        let frame = NSBezierPath(rect: box.insetBy(dx: 4, dy: 4))
        frame.lineWidth = 1.5
        frame.stroke()
        let look: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: s), .foregroundColor: gold]
        for (i, word) in ["恭", "喜", "發", "財"].enumerated() {
            let size = word.size(withAttributes: look)
            word.draw(at: NSPoint(x: -size.width / 2, y: s * 1.3 - CGFloat(i) * s * 1.17), withAttributes: look)
        }
    }
}
