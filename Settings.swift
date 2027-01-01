import Cocoa
import ServiceManagement

enum ToyMode: String, CaseIterable, Identifiable {
    case on, auto, off
    var id: String { rawValue }
    var key: String {
        switch self {
        case .on: return "toyOn"
        case .auto: return "toyAuto"
        case .off: return "toyOff"
        }
    }
}

struct SizeChoice: Identifiable {
    let key: String
    let width: Double
    var id: Double { width }
}

enum PunchStyle: String, CaseIterable, Identifiable {
    case realistic, cute
    var id: String { rawValue }
}

let sizeChoices = [SizeChoice(key: "tiny", width: 120),
                   SizeChoice(key: "small", width: 160),
                   SizeChoice(key: "medium", width: 220),
                   SizeChoice(key: "large", width: 300),
                   SizeChoice(key: "huge", width: 380)]

let pointerSizes = [SizeChoice(key: "small", width: 0.85),
                    SizeChoice(key: "medium", width: 1),
                    SizeChoice(key: "large", width: 1.4),
                    SizeChoice(key: "huge", width: 1.9)]

enum Behaviour: String, CaseIterable, Identifiable {
    case follow, roam, auto
    var id: String { rawValue }
    var key: String {
        switch self {
        case .follow: return "follow"
        case .roam: return "roam"
        case .auto: return "autoBoth"
        }
    }
}

enum AppLook: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var key: String { "look_" + rawValue }
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum WindowTab: Hashable { case guide, cursor, settings, about }

/// Everything the menu and the window can change. Saved as soon as it changes.
final class AppSettings: ObservableObject {
    private let store = UserDefaults.standard

    @Published var language: Language { didSet { store.set(language.rawValue, forKey: "language") } }
    @Published var toy: ToyMode { didSet { store.set(toy.rawValue, forKey: "toy") } }
    @Published var style: PunchStyle { didSet { store.set(style.rawValue, forKey: "style") } }
    @Published var width: Double { didSet { store.set(width, forKey: "size2") } }
    @Published var behaviour: Behaviour { didSet { store.set(behaviour.rawValue, forKey: "behaviour") } }
    @Published var appearance: AppLook { didSet { store.set(appearance.rawValue, forKey: "appearance") } }
    @Published var pointer: PointerStyle { didSet { store.set(pointer.rawValue, forKey: "pointer") } }
    @Published var pointerSize: Double { didSet { store.set(pointerSize, forKey: "pointerSize") } }
    @Published var bucket: Bool { didSet { store.set(bucket, forKey: "bucket") } }
    @Published var wallpaper: Bool { didSet { store.set(wallpaper, forKey: "wallpaperClimb") } }
    @Published var gravity: Bool { didSet { store.set(gravity, forKey: "gravity") } }
    @Published var autoCheck: Bool { didSet { store.set(autoCheck, forKey: "autoCheck") } }
    @Published var festive: Bool { didSet { store.set(festive, forKey: "festive") } }
    /// Holidays whose costume is switched off.
    @Published var bareHolidays: Set<String> { didSet { store.set(Array(bareHolidays), forKey: "bareHolidays") } }
    var bucketX: Double { didSet { store.set(bucketX, forKey: "bucketX") } }
    var bucketY: Double { didSet { store.set(bucketY, forKey: "bucketY") } }
    @Published var outOfWay: Bool { didSet { store.set(outOfWay, forKey: "outOfWay") } }
    @Published var sounds: Bool { didSet { store.set(sounds, forKey: "sounds") } }
    @Published var paused = false
    @Published var tab = WindowTab.guide

    // Start at login: macOS keeps this, under System Settings > General > Login Items.
    @Published private(set) var launchAtLogin = false
    @Published private(set) var loginMessage: String? = nil

    init() {
        let store = UserDefaults.standard
        language = Language(rawValue: store.string(forKey: "language") ?? "") ?? Language.system
        toy = ToyMode(rawValue: store.string(forKey: "toy") ?? "") ?? ToyMode.on
        style = PunchStyle(rawValue: store.string(forKey: "style") ?? "") ?? PunchStyle.realistic
        let saved = store.double(forKey: "size2")
        width = saved > 0 ? saved : 220
        behaviour = Behaviour(rawValue: store.string(forKey: "behaviour") ?? "") ?? Behaviour.follow
        appearance = AppLook(rawValue: store.string(forKey: "appearance") ?? "") ?? AppLook.system
        pointer = PointerStyle(rawValue: store.string(forKey: "pointer") ?? "") ?? PointerStyle.classic
        let scale = store.double(forKey: "pointerSize")
        pointerSize = scale > 0 ? scale : 1
        bucket = store.bool(forKey: "bucket")
        gravity = store.bool(forKey: "gravity")
        wallpaper = store.bool(forKey: "wallpaperClimb")   // off until asked for
        bucketX = store.object(forKey: "bucketX") as? Double ?? -100_000
        bucketY = store.object(forKey: "bucketY") as? Double ?? -100_000
        sounds = store.bool(forKey: "sounds")
        autoCheck = store.object(forKey: "autoCheck") as? Bool ?? true
        festive = store.object(forKey: "festive") as? Bool ?? true
        bareHolidays = Set(store.stringArray(forKey: "bareHolidays") ?? [])
        outOfWay = store.object(forKey: "outOfWay") as? Bool ?? true
        refreshLoginState()
    }

    func t(_ key: String) -> String { language.text(key) }

    func refreshLoginState() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        loginMessage = status == .requiresApproval ? "approve" : nil
    }

    func setLaunchAtLogin(_ wanted: Bool) {
        do {
            if wanted {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLoginState()
        } catch {
            refreshLoginState()
            loginMessage = "startupFailed"
        }
    }

    func openLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
