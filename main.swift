import Cocoa
import SwiftUI
import Combine

// MARK: - System cursor hiding

/// macOS normally lets only the frontmost app hide the pointer. The private
/// "SetsCursorInBackground" window server property lifts that limit.
/// The symbols are looked up at run time, so the build never depends on them.
final class SystemCursor {
    private typealias ConnectionFn = @convention(c) () -> Int32
    private typealias SetPropertyFn = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private typealias VisibleFn = @convention(c) () -> Int32

    private let handle = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
    private var isVisibleFn: VisibleFn?
    private var hideCount = 0

    init() {
        if let c = dlsym(handle, "_CGSDefaultConnection"),
           let s = dlsym(handle, "CGSSetConnectionProperty") {
            let connection = unsafeBitCast(c, to: ConnectionFn.self)()
            let setProperty = unsafeBitCast(s, to: SetPropertyFn.self)
            _ = setProperty(connection, connection,
                            "SetsCursorInBackground" as CFString, kCFBooleanTrue!)
        }
        if let v = dlsym(handle, "CGCursorIsVisible") {
            isVisibleFn = unsafeBitCast(v, to: VisibleFn.self)
        }
    }

    /// Called every frame: macOS brings the pointer back now and then.
    func keepHidden() {
        let visible: Bool
        if let isVisible = isVisibleFn {
            visible = isVisible() != 0
        } else {
            visible = hideCount == 0
        }
        if visible {
            CGDisplayHideCursor(CGMainDisplayID())
            hideCount += 1
        }
    }

    /// Hide calls are counted by the system, so undo every one of them.
    func restore() {
        while hideCount > 0 {
            CGDisplayShowCursor(CGMainDisplayID())
            hideCount -= 1
        }
    }
}

// MARK: - App

/// True when macOS opened the app because it is a login item.
private func openedAtLogin(_ settings: AppSettings) -> Bool {
    if let event = NSAppleEventManager.shared().currentAppleEvent,
       event.eventID == AEEventID(0x6F617070),                                        // 'oapp'
       event.paramDescriptor(forKeyword: AEKeyword(0x70726474))?.enumCodeValue == OSType(0x6C676974) {  // 'prdt' = 'lgit'
        return true
    }
    // In case macOS does not say: a login item opened within minutes of starting up.
    return settings.launchAtLogin && ProcessInfo.processInfo.systemUptime < 150
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let settings = AppSettings()
    private let frames = Frames()
    private var stage: Stage?
    private var mainWindow: NSWindow?
    private var updateWindow: NSWindow?
    private var statusItem: NSStatusItem!
    private var appearanceWatch: AnyCancellable?
    private var goodbyeDone = false
    private var shuttingDown = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Never hide the real pointer if there is nothing to draw in its place.
        if !frames.complete {
            let alert = NSAlert()
            alert.messageText = "Punch's pictures are missing. Please run build.sh again."
            alert.runModal()
            exit(1)
        }
        let quietStart = openedAtLogin(settings)

        appearanceWatch = settings.$appearance.sink { choice in
            NSApp.appearance = choice.nsAppearance
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(powerOff),
            name: NSWorkspace.willPowerOffNotification, object: nil)

        let punch = Stage(settings: settings, frames: frames)
        punch.start()
        stage = punch

        buildStatusItem()
        if !quietStart { showWindow(tab: .guide) }

        Updater.shared.present = { [weak self] in self?.showUpdateWindow() }
        if settings.autoCheck { Task { await Updater.shared.checkAtLaunch() } }
    }

    /// Opening the app again from Applications brings the window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow(tab: settings.tab)
        return true
    }

    @objc private func powerOff() { shuttingDown = true }

    /// Punch gets to say goodbye first. Shutting down, or quitting twice, skips it.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let reason = NSAppleEventManager.shared().currentAppleEvent?
            .attributeDescriptor(forKeyword: AEKeyword(0x7768793F))           // 'why?': logging out
        if Updater.installing { return .terminateNow }
        guard let punch = stage, !goodbyeDone, !shuttingDown, reason == nil,
              !settings.paused, !punch.leaving else { return .terminateNow }
        mainWindow?.close()
        updateWindow?.close()
        punch.goodbye { [weak self] in
            self?.goodbyeDone = true
            NSApp.terminate(nil)
        }
        return .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        stage?.shutDown()
    }

    // MARK: Window

    private func showWindow(tab: WindowTab) {
        settings.tab = tab
        settings.refreshLoginState()
        if mainWindow == nil {
            let host = NSHostingController(rootView: RootView(settings: settings, frames: frames))
            let created = NSWindow(contentViewController: host)
            created.title = "Punch Cursor"
            created.styleMask = [.titled, .closable, .miniaturizable]
            created.isReleasedWhenClosed = false
            created.delegate = self
            created.center()
            mainWindow = created
        }
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    private func showUpdateWindow() {
        if updateWindow == nil {
            let view = UpdateView(settings: settings, close: { [weak self] in self?.updateWindow?.close() })
            let created = NSWindow(contentViewController: NSHostingController(rootView: view))
            created.title = "Punch Cursor"
            created.styleMask = [.titled, .closable]
            created.isReleasedWhenClosed = false
            created.center()
            updateWindow = created
        }
        NSApp.activate(ignoringOtherApps: true)
        updateWindow?.makeKeyAndOrderFront(nil)
    }

    /// The login setting may have been changed in System Settings meanwhile.
    func windowDidBecomeKey(_ notification: Notification) {
        settings.refreshLoginState()
    }

    // MARK: Menu bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🐵"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Built each time it opens, so it always matches the language and settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item(settings.t("open"), #selector(openWindow)))
        menu.addItem(.separator())

        let pause = item(settings.t("pause"), #selector(togglePause))
        pause.state = settings.paused ? .on : .off
        menu.addItem(pause)

        var treats = Art.snacks.map { kind -> NSMenuItem in
            let entry = item(settings.t(kind), #selector(feed(_:)))
            entry.representedObject = kind
            return entry
        }
        treats.append(.separator())
        let bucket = item(settings.t("bucket"), #selector(toggleBucket))
        bucket.state = settings.bucket ? .on : .off
        treats.append(bucket)
        menu.addItem(submenu(settings.t("feed"), treats))

        menu.addItem(submenu(settings.t("behaviour"), choices(Behaviour.allCases.map { ($0.rawValue, settings.t($0.key)) },
                                                             current: settings.behaviour.rawValue, #selector(chooseBehaviour(_:)))))
        menu.addItem(submenu(settings.t("toy"), choices(ToyMode.allCases.map { ($0.rawValue, settings.t($0.key)) },
                                                       current: settings.toy.rawValue, #selector(chooseToy(_:)))))
        menu.addItem(submenu(settings.t("style"), choices(PunchStyle.allCases.map { ($0.rawValue, settings.t($0.rawValue)) },
                                                         current: settings.style.rawValue, #selector(chooseStyle(_:)))))
        menu.addItem(submenu(settings.t("pointer"), choices(PointerStyle.allCases.map { ($0.rawValue, settings.t($0.key)) },
                                                           current: settings.pointer.rawValue, #selector(choosePointer(_:)))))
        menu.addItem(submenu(settings.t("size"), choices(sizeChoices.map { (String(Int($0.width)), settings.t($0.key)) },
                                                        current: String(Int(settings.width)), #selector(chooseSize(_:)))))

        menu.addItem(.separator())
        menu.addItem(item(settings.t("about"), #selector(openAbout)))
        menu.addItem(item(settings.t("quit"), #selector(quit)))
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    private func choices(_ list: [(String, String)], current: String, _ action: Selector) -> [NSMenuItem] {
        list.map { choice -> NSMenuItem in
            let entry = item(choice.1, action)
            entry.representedObject = choice.0
            entry.state = choice.0 == current ? .on : .off
            return entry
        }
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let menu = NSMenu()
        items.forEach { menu.addItem($0) }
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        parent.submenu = menu
        return parent
    }

    private func value(_ sender: NSMenuItem) -> String { sender.representedObject as? String ?? "" }

    @objc private func openWindow() { showWindow(tab: .guide) }
    @objc private func openAbout() { showWindow(tab: .about) }
    @objc private func togglePause() { settings.paused.toggle() }
    @objc private func toggleBucket() { settings.bucket.toggle() }
    @objc private func feed(_ sender: NSMenuItem) { stage?.feed(value(sender)) }
    @objc private func chooseBehaviour(_ sender: NSMenuItem) {
        if let choice = Behaviour(rawValue: value(sender)) { settings.behaviour = choice }
    }
    @objc private func chooseToy(_ sender: NSMenuItem) {
        if let choice = ToyMode(rawValue: value(sender)) { settings.toy = choice }
    }
    @objc private func chooseStyle(_ sender: NSMenuItem) {
        if let choice = PunchStyle(rawValue: value(sender)) { settings.style = choice }
    }
    @objc private func choosePointer(_ sender: NSMenuItem) {
        if let choice = PointerStyle(rawValue: value(sender)) { settings.pointer = choice }
    }
    @objc private func chooseSize(_ sender: NSMenuItem) {
        if let width = Double(value(sender)) { settings.width = width }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

// Startup runs on the main thread; say so, because newer compilers check.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()          // never returns, so `delegate` stays alive
}
