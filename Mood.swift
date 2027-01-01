import Foundation

/// How Punch feels: 好感度, 心情 and 飢餓度 (kept as fullness, so low means hungry).
final class Mood: ObservableObject {
    enum Feeling: String { case angry, starving, hungry, loving, happy, calm }
    static let shared = Mood()

    // Whole numbers for the screen; they change only now and then.
    @Published private(set) var fullness = 80
    @Published private(set) var happiness = 65
    @Published private(set) var affection = 40

    private var food = 80.0, cheer = 65.0, love = 40.0
    private var roughs: [Double] = []
    private var angryUntil = 0.0
    private var lastPet = 0.0
    private var nextSave = 0.0
    private let store = UserDefaults.standard
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    private init() {
        if let saved = store.array(forKey: "feelings") as? [Double], saved.count == 4 {
            let minutes = max(0, Date().timeIntervalSince1970 - saved[3]) / 60
            // Time apart makes him peckish, but never starving.
            food = max(min(saved[0], 35), saved[0] - minutes * 0.2)
            cheer = saved[1] + (60 - saved[1]) * min(1, minutes / 120)
            love = saved[2]
        }
        publish()
    }

    var feeling: Feeling {
        if now < angryUntil { return .angry }
        if food < 10 { return .starving }
        if food < 30 { return .hungry }
        if love > 70 { return .loving }
        if cheer > 75 { return .happy }
        return .calm
    }

    func tick(_ dt: Double) {
        food -= dt * 0.0097                                  // full to hungry in about two hours
        let rest = food < 30 ? 20.0 : 60.0
        cheer += max(-dt * 0.03, min(dt * 0.03, rest - cheer))
        love -= dt * 0.001
        publish()
        if now > nextSave {
            nextSave = now + 15
            save()
        }
    }

    func save() {
        store.set([food, cheer, love, Date().timeIntervalSince1970], forKey: "feelings")
    }

    func fed() {
        food += 14
        cheer += 5
        love += 2
        angryUntil = 0
        publish()
    }

    /// A click on him.
    func petted() {
        if angryUntil > now { angryUntil -= 8 }
        guard now - lastPet > 1.5 else { return }
        lastPet = now
        love += 5
        cheer += 8
        publish()
    }

    func played() {
        cheer += 8
        publish()
    }

    /// Pulled about, or his orangutan taken. Four times in a minute and he is cross.
    func rough() {
        roughs.append(now)
        roughs.removeAll { now - $0 > 60 }
        cheer -= 3
        if roughs.count >= 4 {
            roughs.removeAll()
            angryUntil = now + 35
            cheer -= 20
            love -= 6
        }
        publish()
    }

    private func publish() {
        food = min(max(food, 0), 100)
        cheer = min(max(cheer, 0), 100)
        love = min(max(love, 0), 100)
        if fullness != Int(food.rounded()) { fullness = Int(food.rounded()) }
        if happiness != Int(cheer.rounded()) { happiness = Int(cheer.rounded()) }
        if affection != Int(love.rounded()) { affection = Int(love.rounded()) }
    }
}
