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
        allCases.first { $0.falls(on: date) && $0.applies(language: language) }
    }
}

/// Small fireworks in the sky above him.
final class FireworksView: NSView {
    private struct Spark {
        var at: CGPoint
        var speed: CGVector
        var life: CGFloat
        var colour: NSColor
        var rocket: Bool
    }
    private var sparks: [Spark] = []
    private var wait: CGFloat = 0
    var isEmpty: Bool { sparks.isEmpty }

    func step(_ dt: CGFloat, launching: Bool) {
        wait -= dt
        let w = bounds.width, h = bounds.height
        if launching && wait <= 0 {
            wait = CGFloat.random(in: 0.5...1.1)
            let colours: [NSColor] = [.systemRed, .systemYellow, .systemGreen, .systemTeal, .systemPink, .systemOrange]
            sparks.append(Spark(at: CGPoint(x: CGFloat.random(in: 0.22...0.78) * w, y: 0),
                                speed: CGVector(dx: CGFloat.random(in: -0.04...0.04) * w, dy: CGFloat.random(in: 1.05...1.35) * h),
                                life: CGFloat.random(in: 0.5...0.62), colour: colours.randomElement() ?? .systemYellow,
                                rocket: true))
        }
        var next: [Spark] = []
        for var spark in sparks {
            spark.life -= dt
            spark.speed.dy -= (spark.rocket ? 0.9 : 0.45) * h * dt
            if !spark.rocket {
                spark.speed.dx *= 1 - 1.6 * dt
                spark.speed.dy *= 1 - 1.6 * dt
            }
            spark.at.x += spark.speed.dx * dt
            spark.at.y += spark.speed.dy * dt
            if spark.life > 0 {
                next.append(spark)
            } else if spark.rocket {                    // burst
                let reach = CGFloat.random(in: 0.28...0.42) * h
                for i in 0..<40 {
                    let angle = CGFloat(i) / 40 * 2 * .pi
                    let force = reach * (i % 2 == 0 ? 1 : 0.62) * CGFloat.random(in: 0.9...1.1)
                    next.append(Spark(at: spark.at, speed: CGVector(dx: cos(angle) * force * 1.6, dy: sin(angle) * force * 1.6),
                                      life: CGFloat.random(in: 0.9...1.4), colour: spark.colour, rocket: false))
                }
            }
        }
        sparks = next
        needsDisplay = true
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
    }
}
