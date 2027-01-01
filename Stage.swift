import Cocoa

/// Everything Punch does on screen, 60 times a second.
@MainActor
final class Stage: NSObject {
    private let settings: AppSettings
    private let frames: Frames
    private let cursor = SystemCursor()

    private let view = PunchView()
    private let tipView = TipView()
    private let toyView = ToyView()
    private let hitView = HitView()
    private let bucketView = HitView()
    private lazy var window: OverlayPanel = makeOverlay(view, level: Self.cursorLevel - 1, clickThrough: true)
    private lazy var tipWindow: OverlayPanel = makeOverlay(tipView, level: Self.cursorLevel + 1, clickThrough: true)
    private lazy var toyWindow: OverlayPanel = makeOverlay(toyView, level: Self.barLevel, clickThrough: false)
    private lazy var hitWindow: OverlayPanel = makeOverlay(hitView, level: Self.barLevel + 1, clickThrough: false)
    private lazy var bucketWindow: OverlayPanel = makeOverlay(bucketView, level: Self.barLevel, clickThrough: false)
    private let findView = PunchView()
    private lazy var findWindow: OverlayPanel = makeOverlay(findView, level: Self.barLevel, clickThrough: true)
    private static var cursorLevel: Int { Int(CGWindowLevelForKey(.cursorWindow)) }
    private static var barLevel: Int { NSWindow.Level.statusBar.rawValue }
    private var timer: Timer?

    private enum Scene { case peeking, walkingIn, greeting, living, held, fetchingForBye, walkingOut, waving, gone }
    private enum Rest { case awake, asleep, waking }
    private enum Plan {
        case rest(until: Double)
        case walk(to: CGFloat, onto: Ledge?, fast: Bool)
        case go(to: NSPoint, climb: Ledge?, fast: Bool)     // anywhere on the open screen
        case climb(to: Ledge)
    }
    private struct Find {
        var kind: String
        var at: NSPoint
    }
    /// A treat on the screen. Each has its own little window, sized by how near it is.
    private struct Food {
        let id: Int
        let kind: String
        var from: NSPoint
        var to: NSPoint          // where it comes to rest
        var at: NSPoint
        var t: CGFloat = 0       // 0-1 the throw, then a small bounce until 1.35
        let time: CGFloat
        var arc: CGFloat
        let scale: CGFloat       // farther away is smaller
        let spin: CGFloat
        var landed = false
        let view: PunchView
        let panel: OverlayPanel
    }
    private static let mostFood = 15

    // Where he is and what he is doing
    private var scene = Scene.peeking
    private var sceneStart = 0.0
    private var position = NSPoint.zero
    private var facing = 0
    private var lastTurn = 0.0
    private var lastStep = 0.0
    private var velocity: CGFloat = 0
    private var startAt = 0.0                  // a moment's pause before he sets off
    private var gait = 0.0                     // walking cycles so far
    private var angle: CGFloat = 0
    private var carrying = false
    private var nextCarryChange = 0.0
    private var pointing = false
    private var nextPointChange = 0.0
    private var idleSince = 0.0
    private var nextBlink = 0.0
    private var tapUntil = 0.0
    private var scaredUntil = 0.0
    private var cheerUntil = 0.0
    private var eatUntil = 0.0
    private var eating = "apple"
    private var escaping = false               // running out of the way
    private var fleeing = false                // just wriggled free of your grip

    // Sleep
    private var rest = Rest.awake
    private var restSince = 0.0
    private var wakeAt = 0.0
    private var strollUntil = 0.0
    private var lastNap = 0.0

    // Roaming
    private var support: Ledge? = nil
    private var plan = Plan.rest(until: 0)
    private var ledges: [Ledge] = []
    private var nextScan = 0.0
    private var fallX: CGFloat = 0
    private var fallY: CGFloat = 0
    private var visiting = false               // Auto: he has come to see you
    private var visitUntil = 0.0
    private var nextDecision = 0.0

    private var dropTo: CGFloat? = nil          // open screen: the ground he is falling to

    // Things he comes across
    private var find: Find? = nil
    private var playing: String? = nil
    private var playUntil = 0.0
    private var playSpot: NSPoint? = nil
    private var nextFind = ProcessInfo.processInfo.systemUptime + Double.random(in: 30...70)

    // Which way he hurries
    private var hurrying = false
    private var fourLegs = false

    // Being picked up
    private var escapeAt = 0.0
    private var swing: CGFloat = 0
    private var swingSpeed: CGFloat = 0
    private var lastHand = NSPoint.zero
    private var handSpeed = CGPoint.zero

    // Mouse
    private var lastMouse = NSEvent.mouseLocation
    private var lastTick = ProcessInfo.processInfo.systemUptime
    private var lastActivity = ProcessInfo.processInfo.systemUptime
    private var lastPointerMove = 0.0
    private var wasPressed = false
    private var wasPaused = false
    private var lastDirection: CGFloat = 0
    private var reversals: [Double] = []
    private var menus: [NSRect] = []
    private var nextMenuCheck = 0.0
    private var readingSpot: NSPoint? = nil
    private var restingMouse = NSPoint.zero
    private var pointerShown = ""
    private var pointerDown = false
    private var pressAt = NSPoint.zero
    private var clickAt = -10.0
    private var copiedUntil = 0.0
    private var loadingUntil = 0.0
    private var clipboardCount = NSPasteboard.general.changeCount

    // Toy and snacks
    private var toyHeld = true
    private var toyDragged = false
    private var fetching = false
    private var hoverArmed = false
    private var nextDrop = 0.0
    private var dragStarted = 0.0
    private var lastToyMode = ToyMode.on
    private var foods: [Food] = []
    private var foodCount = 0                  // for giving each treat a number
    private var targetFood: Int? = nil

    // How full he is
    private var meals = 0
    private var stuffAt = 10                   // somewhere from 8 to 12
    private var fullUntil = 0.0
    private var stuffedUntil = 0.0             // lying belly up
    private var full: Bool { meals > 5 }
    private var bucketGrip = NSPoint.zero
    private var bucketFall: CGFloat = 0

    // Gravity: what can be stood on, per screen, and Punch's way to a treat
    private var grounds: [String: (until: Double, ledges: [Ledge])] = [:]
    private var climbingTo: CGFloat? = nil
    private var nextSettle = 0.0

    // Holidays
    private var holiday: Holiday? = nil
    private var nextHolidayCheck = 0.0
    private var nextCelebration = ProcessInfo.processInfo.systemUptime + 15
    private var watchUntil = 0.0
    private let sky = SkyView()
    private lazy var skyWindow: OverlayPanel = makeOverlay(sky, level: Self.cursorLevel - 2, clickThrough: true)
    private var climbX: CGFloat = 0

    // Feelings
    private let mood = Mood.shared
    private var moodRoam = false               // what he feels takes him off on his own
    private var episodeUntil = 0.0             // a burst of wanting attention, or of joy
    private var episodeStart = 0.0
    private var nextEpisode = ProcessInfo.processInfo.systemUptime + 25
    private var moodSpot: NSPoint? = nil
    private var nextShuffle = 0.0
    private var wasAngry = false
    private var smileUntil = 0.0
    private var cardUntil = 0.0
    private let emoteView = EmoteView()
    private lazy var emoteWindow: OverlayPanel = makeOverlay(emoteView, level: Self.cursorLevel - 1, clickThrough: true)
    private let cardView = CardView()
    private lazy var cardWindow: OverlayPanel = makeOverlay(cardView, level: Self.cursorLevel - 1, clickThrough: true)

    // Little movements
    private var idleAct: (name: String, start: Double)? = nil
    private var nextIdleAct = 0.0
    private var lastSpot = NSPoint.zero
    private var pace = CGVector.zero           // how fast he is really moving
    private var landedAt = -10.0

    // The broom, and the bucket in your hand
    private var flight: NSPoint? = nil
    private var flightFast = false
    private var nextFlight = ProcessInfo.processInfo.systemUptime + 12
    private var panicUntil = 0.0
    private var pointerSpeed: CGFloat = 0
    private var handleLift: CGFloat = 0
    private var handleSwing: CGFloat = 0
    private var bucketMouse = NSPoint.zero
    private var bucketSpeed = CGVector.zero
    private var lastSpill = 0.0

    // Leaving
    private(set) var leaving = false
    private var deadline = 0.0
    private var onGone: () -> Void = {}
    private var side: CGFloat = 1              // +1 entering from the left edge, -1 from the right
    private var edge: CGFloat = 0

    private var width: CGFloat { CGFloat(settings.width) }
    private var feet: CGFloat { width * 0.16 }  // how far below his centre he stands
    private var solo: String { toyHeld ? "" : "solo" }
    private var clock: Double { ProcessInfo.processInfo.systemUptime }

    init(settings: AppSettings, frames: Frames) {
        self.settings = settings
        self.frames = frames
        super.init()
    }

    @objc private func appWillLaunch() { loadingUntil = clock + 8 }
    @objc private func appDidLaunch() { loadingUntil = min(loadingUntil, clock + 0.8) }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(appWillLaunch),
                              name: NSWorkspace.willLaunchApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(appDidLaunch),
                              name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        hitWindow.ignoresMouseEvents = false          // its see-through square must catch clicks
        for name in Art.pieces { toyView.pieces[name] = frames.image("part_" + name) }
        bucketView.image = frames.image("bucket")

        toyView.onGrab = { [weak self] in self?.grabToy() }
        toyView.onDrop = { [weak self] in self?.releaseToy() }
        hitView.onClick = { [weak self] in self?.pet() }
        hitView.onDragStart = { [weak self] in self?.pickUp() }
        hitView.onRelease = { [weak self] in self?.putDown() }
        bucketView.onClick = { [weak self] in self?.takeFromBucket() }
        bucketView.onDragStart = { [weak self] in
            guard let self = self else { return }
            let mouse = NSEvent.mouseLocation, origin = self.bucketWindow.frame.origin
            self.bucketGrip = NSPoint(x: mouse.x - origin.x, y: mouse.y - origin.y)
        }
        bucketView.onDrag = { [weak self] in
            guard let self = self else { return }
            let mouse = NSEvent.mouseLocation
            self.bucketWindow.setFrameOrigin(NSPoint(x: mouse.x - self.bucketGrip.x, y: mouse.y - self.bucketGrip.y))
        }
        bucketView.onRelease = { [weak self] in
            guard let self = self else { return }
            self.settings.bucketX = Double(self.bucketWindow.frame.minX)
            self.settings.bucketY = Double(self.bucketWindow.frame.minY)
        }

        lastToyMode = settings.toy
        toyHeld = settings.toy != .off
        nextDrop = clock + Double.random(in: 15...30)
        applySize()
        enter()

        let t = Timer(timeInterval: 1.0 / 60.0, target: self, selector: #selector(tick),
                      userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)   // keeps running while menus are open
        timer = t
    }

    func shutDown() {
        mood.save()
        timer?.invalidate()
        cursor.restore()
    }

    /// Called every frame: the windows are a little larger than the picture so it can swing.
    private func applySize() {
        window.setContentSize(NSSize(width: width * 1.6, height: width * 1.6))
        toyWindow.setContentSize(NSSize(width: width * 1.6, height: width * 1.6))
        hitWindow.setContentSize(NSSize(width: width * 0.4, height: width * 0.42))
        let bucket = max(64, width * 0.4)
        bucketWindow.setContentSize(NSSize(width: bucket, height: bucket))
        toyView.width = width
        for food in foods { place(food) }
        findWindow.setContentSize(NSSize(width: width, height: width))
        findView.side = width
        if let doll = toyView.doll {
            toyView.doll = Ragdoll(at: doll.middle, direction: 1, width: width, floor: doll.floor)
            placeToy()
        }
        placeBucket()
    }

    private func placeBucket() {
        let size = bucketWindow.frame.size
        var origin = NSPoint(x: settings.bucketX, y: settings.bucketY)
        let onScreen = NSScreen.screens.contains { $0.frame.contains(NSPoint(x: origin.x + 20, y: origin.y + 20)) }
        if !onScreen, let screen = NSScreen.main {
            let x = screen.frame.maxX - size.width - 12
            origin = NSPoint(x: x, y: World.floorY(at: x, on: screen) + 4)
        }
        bucketWindow.setFrameOrigin(origin)
        bucketView.needsDisplay = true
    }

    // MARK: - Every frame

    @objc private func tick() {
        let now = clock
        let dt = CGFloat(min(now - lastTick, 0.05))
        lastTick = now

        if settings.paused && !leaving {
            if !wasPaused {
                wasPaused = true
                for panel in [window, tipWindow, toyWindow, hitWindow, bucketWindow, findWindow] { panel.orderOut(nil) }
                for food in foods { food.panel.orderOut(nil) }
                skyWindow.orderOut(nil)
                emoteWindow.orderOut(nil)
                cardWindow.orderOut(nil)
                mood.save()
                cursor.restore()
            }
            return
        }
        if wasPaused {
            wasPaused = false
            lastActivity = now
            if toyView.doll != nil { toyWindow.orderFrontRegardless() }
            restackFood()
        }
        if abs(window.frame.width - width * 1.6) > 1 { applySize() }

        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - lastMouse.x
        if hypot(dx, mouse.y - lastMouse.y) > 0.5 {
            lastActivity = now
            lastPointerMove = now
        }
        pointerSpeed = pointerSpeed * 0.8 + hypot(dx, mouse.y - lastMouse.y) / max(dt, 0.001) * 0.2
        lastMouse = mouse
        World.lift = settings.gravity ? 5 : 0
        mood.tick(Double(dt))
        if dt > 0 {
            pace = CGVector(dx: pace.dx * 0.8 + (position.x - lastSpot.x) / dt * 0.2,
                            dy: pace.dy * 0.8 + (position.y - lastSpot.y) / dt * 0.2)
        }
        lastSpot = position

        updatePointer(mouse)
        updateToy(at: now, dt: dt, mouse: mouse)
        if now > nextHolidayCheck {
            holiday = Holiday.today(language: settings.language)
            if holiday?.occasion == settings.holidayOff { holiday = nil }
            nextHolidayCheck = now + 1
        }
        settleFood(now)
        updateFood(dt)
        digest(now)

        if now > nextMenuCheck {
            menus = settings.outOfWay && !leaving ? World.openMenus() : []
            nextMenuCheck = now + 0.15
        }

        angle += (0 - angle) * min(1, dt * 8)
        var name: String
        switch scene {
        case .peeking: name = peek(now)
        case .walkingIn: name = walkIn(now, dt)
        case .greeting: name = greet(now)
        case .living: name = live(now, dt, mouse: mouse, dx: dx)
        case .held: name = dangle(now, dt, mouse: mouse)
        case .fetchingForBye: name = fetchToy(now, dt)
        case .walkingOut: name = walkOut(now, dt)
        case .waving: name = waveGoodbye(now)
        case .gone: return
        }
        show(name)
        updateHit()
        updateBucket(dt)
        updateFind()
        updateSky(now, dt)
        updateFeelings(now)

        if leaving && now > deadline { finish() }
    }

    private func show(_ wanted: String) {
        guard scene != .gone else { return }
        var name = wanted
        var hover: CGFloat = 0
        let travelling = ["drag", "point", "carry", "solo", "run", "stickrun"].contains { name.hasPrefix($0) }
        if holiday == .halloween && scene == .living && travelling && !full {
            // On Halloween he flies. Too fast, and he is barely hanging on.
            let speed = hypot(pace.dx, pace.dy)
            if speed > 480 || (following && pointerSpeed > 1800) { panicUntil = clock + 0.7 }
            let scared = clock < panicUntil
            name = "\(scared ? "panic" : "broom")\(solo)\(facing)_\(Int(clock * (scared ? 12 : 6)) % 4)"
            hover = width * 0.06 + sin(CGFloat(clock.truncatingRemainder(dividingBy: 100)) * 5) * width * 0.025
        }
        // On the wallpaper he is behind your windows. He keeps his size.
        var level = Int(CGWindowLevelForKey(.cursorWindow)) - 1
        var far = support?.onWallpaper ?? false
        if case .climb(let to) = plan { far = far || to.onWallpaper }
        if far && scene == .living && roaming {
            level = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
        }
        if window.level.rawValue != level { window.level = NSWindow.Level(rawValue: level) }

        let plump = full && (["drag", "hug", "look", "eat", "blink"].contains(where: { name.hasPrefix($0) })
            || (name.hasPrefix("solo") && !name.hasPrefix("solopoint")))
        let picture = (settings.style == .cute ? "c_" : "") + (plump ? "f_" : "") + name
        view.image = frames.image(picture)
        dress(picture, pose: name)
        view.side = width
        // A lean into the way he is going, breathing at rest, a squash when he lands.
        let lean = scene == .living && hover == 0 ? max(-5, min(5, -pace.dx / width * 2.2)) : 0
        view.angle = angle + lean
        var stretch: CGFloat = 1
        let since = CGFloat(clock - landedAt)
        if since < 0.6 {
            stretch = 1 - 0.14 * exp(-since * 8) * cos(since * 24)
        } else if hypot(pace.dx, pace.dy) < 8 && scene == .living {
            stretch = 1 + 0.015 * sin(CGFloat(clock.truncatingRemainder(dividingBy: 1000)) * 2.3)
        }
        view.stretch = stretch
        view.pivot = scene == .held ? width * 0.17 : 0
        view.needsDisplay = true
        let half = width * 0.8
        window.setFrameOrigin(NSPoint(x: position.x - half, y: position.y - half + hover))
        window.alphaValue = menus.contains(where: { $0.intersects(body(position)) }) ? 0.25 : 1
        window.orderFrontRegardless()
    }

    /// The chosen pointer, or the Mac's own, with its little animations.
    private func updatePointer(_ mouse: NSPoint) {
        let style = settings.pointer
        if leaving {
            cursor.restore()
            tipWindow.orderOut(nil)
            return
        }
        if style == .system { cursor.restore() } else { cursor.keepHidden() }
        let scale = CGFloat(settings.pointerSize)
        let key = "\(style.rawValue)\(scale)"
        if key != pointerShown {
            pointerShown = key
            tipView.image = style == .system ? nil : style.image(scale: scale * 2)
            tipView.scale = scale
            tipView.spot = style.hotspot
            tipWindow.setContentSize(NSSize(width: TipView.box * scale, height: TipView.box * scale))
        }

        let now = clock
        let down = NSEvent.pressedMouseButtons & 1 != 0
        if down && !pointerDown {
            pressAt = mouse
            clickAt = now
        }
        pointerDown = down
        let count = NSPasteboard.general.changeCount       // only the count, never the contents
        if count != clipboardCount {
            clipboardCount = count
            copiedUntil = now + 1.1
        }

        let action: PointerAction
        if down && hypot(mouse.x - pressAt.x, mouse.y - pressAt.y) > 6 {
            action = NSEvent.modifierFlags.contains(.option) ? .copy : .move
        } else if now < copiedUntil {
            action = .copied
        } else if now < loadingUntil {
            action = .loading
        } else {
            action = .idle
        }
        let ripple = CGFloat((now - clickAt) / 0.4)
        tipView.action = action
        tipView.pressed = down
        tipView.ripple = ripple < 1 ? ripple : nil
        tipView.time = now
        tipView.since = CGFloat(now - (copiedUntil - 1.1))
        tipView.needsDisplay = true

        tipWindow.setFrameOrigin(NSPoint(x: mouse.x - TipView.anchor * scale,
                                         y: mouse.y - (TipView.box - TipView.anchor) * scale))
        if style == .system && action == .idle && tipView.ripple == nil {
            tipWindow.orderOut(nil)
        } else {
            tipWindow.orderFrontRegardless()
        }
    }

    private func body(_ p: NSPoint) -> NSRect {
        NSRect(x: p.x - width * 0.3, y: p.y - width * 0.3, width: width * 0.6, height: width * 0.6)
    }

    // MARK: - Moving

    /// Turns one eighth of a circle at a time, the short way round.
    private func turn(toward wanted: Int, at now: Double) {
        if wanted == facing || now - lastTurn < 0.055 { return }
        let difference = (wanted - facing + 8) % 8
        facing = (facing + (difference <= 4 ? 1 : 7)) % 8
        lastTurn = now
    }

    /// Straight toward `goal`, easing in and out.
    private func move(to goal: NSPoint, now: Double, dt: CGFloat, hurry: Bool, cap: CGFloat) {
        let gx = goal.x - position.x, gy = goal.y - position.y
        let gap = hypot(gx, gy)
        if velocity < 1 && gap > width * 0.2 && now > startAt + 1 && !hurry {
            startAt = now + Double.random(in: 0.15...0.55)
        }
        var wanted: CGFloat = 0
        if gap > 2 && (now >= startAt || hurry) {
            wanted = min(max(gap * (hurry ? 7 : 4), hurry ? 170 : 40), cap)
        }
        let change = (hurry ? 2200 : 1400) * dt
        velocity = wanted > velocity ? min(wanted, velocity + change) : max(wanted, velocity - change * 2)
        if velocity > 1 && gap > 0.5 {
            let step = min(gap, velocity * dt)
            position.x += gx / gap * step
            position.y += gy / gap * step
            if step > 0.3 { lastStep = now }
            if gap > 6 {
                let heading = atan2(Double(gx), Double(-gy))
                turn(toward: (Int((heading / (Double.pi / 4)).rounded()) + 8) % 8, at: now)
            }
        }
    }

    /// The walking or running picture. Steps follow distance, so feet do not skate.
    private func stride(_ now: Double, _ dt: CGFloat, speed: CGFloat, running: Bool) -> String {
        let quick = !full && (running || speed > 520)
        if quick && !hurrying {                // decided once for each dash
            hurrying = true
            fourLegs = Double.random(in: 0..<1) < 0.18
        }
        if !running && speed < 200 { hurrying = false }
        let run = quick && fourLegs
        let length = width * (run ? 0.8 : quick ? 0.62 : 0.45)
        gait += min(Double(speed / length), run ? 2.8 : quick ? 3.0 : 2.2) * Double(dt)
        if speed > 300 && now > nextPointChange {
            pointing = Double.random(in: 0..<1) < 0.65
            nextPointChange = now + Double.random(in: 1.0...2.2)
        }
        if speed < 250 || full { pointing = false }
        if now > nextCarryChange {
            carrying = Double.random(in: 0..<1) < 0.2
            nextCarryChange = now + Double.random(in: 4...8)
        }
        if run { return "run\(solo)\(facing)_\(Int(gait * 8) % 8)" }
        let kind: String
        if pointing { kind = toyHeld ? "point" : "solopoint" }
        else if !toyHeld { kind = "solo" }
        else { kind = carrying && !full ? "carry" : "drag" }
        return "\(kind)\(facing)_\(Int(gait * 16) % 16)"
    }

    /// Sitting: looks about, has an apple, grooms, blinks.
    private func sitting(_ now: Double) -> String {
        if now - lastStep > 1.2 { turn(toward: 0, at: now) }
        let seat = toyHeld ? "hug" : "look"
        let pace = toyHeld ? 4.0 : 1.2
        let calm = "\(seat)\(facing)_\(Int(now * pace) % 4)"
        if facing != 0 { return calm }
        let idle = now - max(idleSince, lastStep)
        if idle > 2.5 && !full {                          // small things that make him seem alive
            if let act = idleAct {
                let frame = Int((now - act.start) * 5.5)
                if act.name == "eatapple" && frame < 16 { return "eatapple\(solo)_\(frame % 8)" }
                if act.name == "groom" && frame < 12 { return "groom\(solo)_\(frame % 4)" }
                if act.name != "eatapple" && act.name != "groom" && frame < 8 { return "\(act.name)\(solo)_\(frame)" }
                idleAct = nil
                nextIdleAct = now + Double.random(in: 2...6)
            } else if now > nextIdleAct {
                let name = ["peek", "peek", "scratch", "yawn", "shake", "groom", "eatapple"].randomElement() ?? "peek"
                idleAct = (name, now)
            }
        } else {
            idleAct = nil
        }
        if now > nextBlink + 0.16 { nextBlink = now + Double.random(in: 2...5) }
        else if now > nextBlink { return "blink\(solo)_0" }
        return calm
    }

    // MARK: - Coming in

    private func enter() {
        let screen = World.screen(at: NSEvent.mouseLocation) ?? NSScreen.screens[0]
        var left = Bool.random()
        if !World.isOpenSide(of: screen, left: left) && World.isOpenSide(of: screen, left: !left) { left.toggle() }
        side = left ? 1 : -1
        edge = left ? screen.frame.minX : screen.frame.maxX
        let area = screen.visibleFrame
        position = NSPoint(x: edge - side * width * 0.4,
                           y: area.minY + feet + CGFloat.random(in: 0...max(1, area.height * 0.4)))
        scene = .peeking
        sceneStart = clock
    }

    /// Head round the side of the screen, having a look at you.
    private func peek(_ now: Double) -> String {
        let t = now - sceneStart
        var out = min(t / 0.8, 1)
        if t > 1.4 && t < 1.9 { out = 0.45 }        // shy: ducks back once
        let eased = CGFloat(out * out * (3 - 2 * out))
        let goal = edge - side * width * 0.3 + side * width * 0.34 * eased
        position.x += (goal - position.x) * 0.2
        angle = -side * 26
        facing = 0
        if t > 3.0 {
            scene = .walkingIn
            sceneStart = now
            velocity = 0
        }
        if t > 2.4 && t < 2.56 { return "blink\(solo)_0" }
        return "\(toyHeld ? "hug" : "look")0_0"
    }

    private func walkIn(_ now: Double, _ dt: CGFloat) -> String {
        let goal = NSPoint(x: edge + side * width * 1.0, y: position.y)
        move(to: goal, now: now, dt: dt, hurry: true, cap: 80)
        if abs(goal.x - position.x) < 4 {
            scene = .greeting
            sceneStart = now
            facing = 0
        }
        return stride(now, dt, speed: velocity, running: false)
    }

    private func greet(_ now: Double) -> String {
        if now - sceneStart > 1.8 {
            scene = .living
            velocity = 0
            support = nil
            lastActivity = now
            idleSince = now
            visiting = false
            nextDecision = now + Double.random(in: 8...20)
        }
        return "wave\(solo)_\(Int(now * 9) % 8)"
    }

    // MARK: - Living

    private var following: Bool {
        !moodRoam && (settings.behaviour == .follow || (settings.behaviour == .auto && visiting))
    }

    private var roaming: Bool { !following }

    /// Auto: now and then he decides to come over, or to wander off again.
    private func decide(_ now: Double) {
        if settings.behaviour != .auto { visiting = false; return }
        if visiting {
            if now > visitUntil {
                visiting = false
                nextDecision = now + Double.random(in: 15...45)
            }
        } else if now > nextDecision {
            if Double.random(in: 0..<1) < Double.random(in: 0.25...0.75) && rest == .awake {
                visiting = true
                visitUntil = now + Double.random(in: 8...22)
            } else {
                nextDecision = now + Double.random(in: 10...30)
            }
        }
    }

    private func wakeUp() {
        guard rest == .asleep else { return }
        rest = .waking
        restSince = clock
    }

    private func live(_ now: Double, _ dt: CGFloat, mouse: NSPoint, dx: CGFloat) -> String {
        decide(now)
        let feeling = mood.feeling
        startEpisode(feeling, now, mouse: mouse)
        moodRoam = feeling == .angry || feeling == .hungry || feeling == .starving || now < episodeUntil
        let chasing = stuffedUntil == 0 && toyView.doll != nil && (toyDragged || fetching)
        let screen = World.screen(at: following ? mouse : position) ?? NSScreen.screens[0]
        let area = screen.visibleFrame

        // Shaking and clicking only matter when he is with the pointer.
        if following && !toyDragged {
            if abs(dx) > 14 {
                let direction: CGFloat = dx > 0 ? 1 : -1
                if lastDirection != 0 && direction != lastDirection { reversals.append(now) }
                lastDirection = direction
            }
            reversals.removeAll { now - $0 > 0.9 }
            if reversals.count >= 4 && !chasing && rest == .awake && !full {
                scaredUntil = now + 1.2
                reversals.removeAll()
            }
        }
        let pressed = NSEvent.pressedMouseButtons != 0
        if pressed && !wasPressed && !toyDragged && rest == .awake && following && !bucketView.dragging {
            tapUntil = now + 0.35
            lastActivity = now
            if settings.sounds { NSSound(named: "Pop")?.play() }
        }
        wasPressed = pressed

        // While you read, he goes a little way off and waits.
        if !settings.outOfWay || toyDragged || pressed || !following
            || hypot(mouse.x - restingMouse.x, mouse.y - restingMouse.y) > 12 {
            readingSpot = nil
        }
        if settings.outOfWay && following && readingSpot == nil && World.secondsSinceReading() < 0.3
            && now - lastPointerMove > 0.5 && !toyDragged && !pressed && rest == .awake {
            readingSpot = World.aside(of: mouse, width: width, screen: area)
            restingMouse = mouse
            escaping = true
        }

        // Too full to move: he finishes his mouthful, then lies on his back.
        if stuffedUntil > 0 {
            facing = 0
            velocity = 0
            if now < eatUntil { return "eat\(eating)\(solo)_\(Int(now * 5) % 8)" }
            return "stuffed\(solo)_\(Int(now * 1.6) % 4)"
        }
        let meal = nextFood()

        // Sleeping and waking. Moving the mouse does not wake him.
        switch rest {
        case .asleep:
            if roaming { scan(now, on: screen) }      // wake if what he lies on goes away
            if now > wakeAt || toyDragged || meal != nil { wakeUp() }
            facing = 0
            return "sleep\(solo)_\(Int(now * 1.6) % 4)"
        case .waking:
            if now - restSince > 2.8 {
                rest = .awake
                strollUntil = now + 10
                lastActivity = now
                idleSince = now
                lastNap = now
                plan = .rest(until: now + 1)
            }
            facing = 0
            return "wake\(solo)_\(min(3, Int((now - restSince) * 1.45)))"
        case .awake:
            break
        }

        // Things he stops to do.
        if now < eatUntil { facing = 0; velocity = 0; return "eat\(eating)\(solo)_\(Int(now * 5) % 8)" }
        if now < cheerUntil { facing = 0; velocity = 0; return "cheer\(solo)_\(Int(now * 8) % 8)" }
        if now < smileUntil { facing = 0; velocity = 0; return "smile\(solo)_\(Int(now * 5) % 4)" }
        if now < scaredUntil { facing = 0; velocity = 0; return "scared\(solo)_\(Int(now * 14) % 4)" }
        if now < tapUntil && !full { facing = 0; return "tap\(solo)_\(Int(now * 9) % 3)" }

        let busy = full || meal != nil || chasing || (following && now - lastPointerMove < 0.3)
        if let game = playing {
            if now > playUntil || busy || menus.contains(where: { $0.intersects(body(position)) }) {
                playing = nil
                nextFind = now + Double.random(in: 45...120)
            } else {
                return play(game, now, dt, on: screen)
            }
        }
        if find != nil && following && now - lastPointerMove < 0.3 { find = nil }      // you come first
        if find == nil && now > nextFind && !busy && (!following || now - lastPointerMove > 5) {
            comeAcross(now, on: screen)
        }

        if let picture = celebrate(now, busy: busy || toyDragged) { return picture }

        // Where he wants to be. Nil means wherever he likes.
        var goal: NSPoint? = nil
        var forSnack = false
        if let food = meal {
            goal = NSPoint(x: food.to.x, y: food.to.y + width * 0.1)
            forSnack = true
        } else if chasing, let doll = toyView.doll {
            goal = doll.middle
        } else if let thing = find {
            goal = NSPoint(x: thing.at.x, y: thing.at.y + feet)
        } else if following {
            let extra = CGFloat(settings.pointerSize - 1) * 12
            goal = NSPoint(x: mouse.x + width * 0.14 + 8 + extra, y: mouse.y - width * 0.27 - 8 - extra)
            if let spot = readingSpot { goal = spot }
        }

        // Run out of the way of menus.
        let wanted = goal ?? position
        let blocked = menus.filter { $0.intersects(body(wanted)) }
        if let first = blocked.first {
            let whole = blocked.dropFirst().reduce(first) { $0.union($1) }
            goal = World.spot(beside: whole, near: wanted, width: width, screen: area)
            escaping = true
        }

        // With gravity on he gets to treats along the ground and up walls, never through the air.
        if settings.gravity && blocked.isEmpty && !chasing && (meal != nil || find != nil) {
            var spot = NSPoint.zero
            if let food = meal {
                spot = NSPoint(x: food.to.x, y: food.to.y - width * 0.044 * food.scale)
            } else if let thing = find {
                spot = thing.at
            }
            support = nil
            dropTo = nil
            plan = .rest(until: 0)
            fallX = 0
            if let picture = trek(to: spot, now, dt, on: screen) { return picture }
            if let food = meal, food.landed {
                eat(food, at: now)
            } else if meal == nil, let thing = find {
                playing = thing.kind
                mood.played()
                playUntil = now + Double.random(in: 11...19)
                playSpot = nil
                find = nil
            }
            facing = 0
            velocity = 0
            return sitting(now)
        }
        if goal == nil && rest == .awake, let picture = feel(feeling, now, dt, mouse: mouse, on: screen) { return picture }
        climbingTo = nil

        if let goal = goal {
            support = nil
            dropTo = nil
            plan = .rest(until: 0)
            fallX = 0
            fallY = 0
            let gap = hypot(goal.x - position.x, goal.y - position.y)
            if gap < 10 { escaping = false }
            var cap: CGFloat = toyHeld ? 650 : 800
            if now < strollUntil { cap = 130 }
            if forSnack { cap = feeling == .starving ? 55 : feeling == .hungry ? 110 : 320 }
            if chasing { cap = 430 }
            if escaping { cap = 720 }
            if full { cap = 100 }          // heavy tummy
            if gap < 8 { strollUntil = 0 }
            move(to: goal, now: now, dt: dt, hurry: !full && (chasing || escaping || forSnack), cap: cap)

            if forSnack, let food = meal, food.landed, gap < width * 0.12 {
                eat(food, at: now)
            }
            if let thing = find, meal == nil, !chasing, gap < width * 0.12 {
                playing = thing.kind
                mood.played()
                playUntil = now + Double.random(in: 11...19)
                playSpot = nil
                find = nil
                facing = 0
                velocity = 0
            }
            let moving = now - lastStep < 0.12
            maybeDropToy(now, moving: moving && !escaping)
            if moving { return stride(now, dt, speed: velocity, running: escaping && !full) }

            if following && readingSpot == nil && facing == 0 && toyView.doll == nil
                && now - lastActivity > 40 {
                fallAsleep(now)
            }
            return sitting(now)
        }
        escaping = false
        if let picture = fly(now, dt, on: screen) { return picture }
        return roam(now, dt, on: screen)
    }

    // MARK: - Feelings

    /// Fond or cheerful, he now and then breaks off to show it, even from following you.
    private func startEpisode(_ feeling: Mood.Feeling, _ now: Double, mouse: NSPoint) {
        guard feeling == .loving || feeling == .happy, now > nextEpisode, rest == .awake, !full,
              toyView.doll == nil, !following || now - lastPointerMove > 2,
              let screen = World.screen(at: following ? mouse : position) else { return }
        nextEpisode = now + Double.random(in: 45...100)
        episodeStart = now
        episodeUntil = now + (feeling == .loving ? 14 : 9)
        let area = screen.visibleFrame
        if feeling == .loving {                          // comes to you
            moodSpot = NSPoint(x: min(max(mouse.x + width * 0.35, area.minX + width * 0.3), area.maxX - width * 0.3),
                               y: max(mouse.y - width * 0.35, World.floorY(at: mouse.x, on: screen) + feet))
        } else {
            moodSpot = nearby(on: screen)
        }
    }

    /// What he does about how he feels, when nothing else needs him. Nil means carry on as usual.
    private func feel(_ feeling: Mood.Feeling, _ now: Double, _ dt: CGFloat, mouse: NSPoint, on screen: NSScreen) -> String? {
        let angry = feeling == .angry
        if angry && !wasAngry {                          // he stomps off
            moodSpot = nearby(on: screen)
            episodeUntil = 0
        }
        wasAngry = angry

        let episode = now < episodeUntil
        guard angry || feeling == .hungry || feeling == .starving || episode else {
            moodSpot = nil
            return nil
        }

        if feeling == .hungry && now > nextShuffle {     // a slow few steps now and then
            nextShuffle = now + Double.random(in: 12...25)
            moodSpot = NSPoint(x: position.x + (Bool.random() ? 1 : -1) * width * 0.6, y: position.y)
        }
        if feeling == .starving { moodSpot = nil }
        support = nil
        dropTo = nil
        plan = .rest(until: 0)
        fallX = 0

        if var spot = moodSpot {
            let margin = width * 0.25
            spot.x = min(max(spot.x, screen.frame.minX + margin), screen.frame.maxX - margin)
            let cap: CGFloat = feeling == .hungry ? 45 : 320
            if settings.gravity {
                let ground = groundY(at: spot.x, below: spot.y - feet, on: screen)
                if let picture = trek(to: NSPoint(x: spot.x, y: ground), now, dt, on: screen, cap: cap) { return picture }
                moodSpot = nil
            } else if hypot(spot.x - position.x, spot.y - position.y) > 8 {
                move(to: spot, now: now, dt: dt, hurry: cap > 100, cap: cap)
                return stride(now, dt, speed: velocity, running: false)
            } else {
                moodSpot = nil
            }
        } else if settings.gravity, let picture = trek(to: NSPoint(x: position.x, y: position.y - feet), now, dt, on: screen) {
            return picture                                // in the air: down he comes
        }

        facing = 0
        velocity = 0
        idleSince = now
        if angry { return "moodangry\(solo)_\(Int(now * 3) % 4)" }
        if feeling == .starving || feeling == .hungry { return "moodsad\(solo)_\(Int(now * 1.5) % 4)" }
        if feeling == .loving {                           // smiles, then shows you his belly
            if now - episodeStart < 3.5 { return "smile\(solo)_\(Int(now * 5) % 4)" }
            return "belly\(solo)_\(Int(now * 4) % 4)"
        }
        if now > nextShuffle {                            // hyper: hops about, then dashes off
            nextShuffle = now + 2.5
            if now > episodeStart + 2 { moodSpot = nearby(on: screen) }
        }
        return "moodhappy\(solo)_\(Int(now * 9) % 4)"
    }

    /// Halloween, roaming: every so often a flight across the screen, sometimes far too fast.
    private func fly(_ now: Double, _ dt: CGFloat, on screen: NSScreen) -> String? {
        guard holiday == .halloween, !full, rest == .awake else { flight = nil; return nil }
        if flight == nil && now > nextFlight {
            let area = screen.visibleFrame
            var spot = NSPoint(x: CGFloat.random(in: (area.minX + width * 0.5)...(area.maxX - width * 0.5)),
                               y: CGFloat.random(in: (area.minY + width * 0.4)...(area.maxY - width * 0.6)))
            if settings.gravity { spot.y = groundY(at: spot.x, below: spot.y, on: screen) + feet }
            flight = spot
            flightFast = Double.random(in: 0..<1) < 0.35
            nextFlight = now + Double.random(in: 20...50)
        }
        guard let spot = flight else { return nil }
        support = nil
        dropTo = nil
        plan = .rest(until: 0)
        fallX = 0
        fallY = 0
        if hypot(spot.x - position.x, spot.y - position.y) < 10 {
            flight = nil
            velocity = 0
            return nil
        }
        move(to: spot, now: now, dt: dt, hurry: true, cap: flightFast ? 850 : 280)
        return stride(now, dt, speed: velocity, running: false)
    }

    /// The sign over his head, and the card you get for clicking him.
    private func updateFeelings(_ now: Double) {
        let shown = scene == .living || scene == .held
        var sign = ""
        if shown && rest == .awake {
            switch mood.feeling {
            case .angry: sign = "💢"
            case .starving: sign = "💧"
            case .hungry: sign = Int(now / 4) % 2 == 0 ? "🍎" : "💧"
            case .loving: if now < episodeUntil || now < smileUntil { sign = "♥" }
            case .happy: if now < episodeUntil { sign = "♪" }
            case .calm: break
            }
            if now < smileUntil && mood.feeling != .angry { sign = "♥" }
        }
        emoteView.sign = sign
        if sign.isEmpty {
            emoteWindow.orderOut(nil)
        } else {
            let side = max(26, width * 0.17)
            emoteWindow.setFrame(NSRect(x: position.x + width * 0.14, y: position.y + width * 0.2 + sin(CGFloat(now.truncatingRemainder(dividingBy: 100)) * 4) * 3,
                                        width: side, height: side), display: true)
            emoteWindow.orderFrontRegardless()
        }

        guard shown && now < cardUntil, let screen = World.screen(at: position) else {
            cardWindow.orderOut(nil)
            return
        }
        let size = NSSize(width: 290, height: 108)
        let x = min(max(position.x - size.width / 2, screen.frame.minX + 8), screen.frame.maxX - size.width - 8)
        var y = position.y + width * 0.38
        if y + size.height > screen.visibleFrame.maxY { y = position.y - width * 0.35 - size.height }
        cardView.bars = [(settings.t("affection"), mood.affection, .systemPink),
                         (settings.t("happiness"), mood.happiness, .systemOrange),
                         (settings.t("fullness"), mood.fullness, .systemGreen)]
        cardView.needsDisplay = true
        cardWindow.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        cardWindow.orderFrontRegardless()
    }

    private func showCard() {
        let feeling = mood.feeling
        let pose: String
        switch feeling {
        case .angry: pose = "moodangry_0"
        case .hungry, .starving: pose = "moodsad_0"
        default: pose = "smile_1"
        }
        let picture = (settings.style == .cute ? "c_" : "") + pose
        cardView.title = settings.t("feeling_" + feeling.rawValue)
        cardView.portrait = frames.image(picture)
        if let anchor = frames.anchors[picture], let image = cardView.portrait {
            // Anchors count from the top; pictures are cropped from the bottom.
            let x = CGFloat(anchor[0] + anchor[3]) / 2, y = CGFloat(anchor[1] + anchor[4]) / 2, half: CGFloat = 0.15
            cardView.crop = NSRect(x: (x - half) * image.size.width, y: (1 - y - half) * image.size.height,
                                   width: half * 2 * image.size.width, height: half * 2 * image.size.height)
        }
        cardUntil = clock + 4
    }

    private func fallAsleep(_ now: Double) {
        rest = .asleep
        restSince = now
        wakeAt = now + Double.random(in: 25...90)
    }

    // MARK: - Roaming

    private func scan(_ now: Double, on screen: NSScreen) {
        if now < nextScan { return }
        nextScan = now + 0.3
        ledges = World.ledges(on: screen, room: width * 0.45, wallpaper: settings.wallpaper)
        // Did the thing under his feet move or close?
        if let under = support {
            if let same = ledges.first(where: { $0.id == under.id }),
               abs(same.y - under.y) < 60, position.x > same.x0 - 30, position.x < same.x1 + 30 {
                position.y += same.y - under.y
                support = same
            } else {
                support = nil
                if !settings.gravity { dropTo = max(under.base, World.floorY(at: position.x, on: screen)) }
                if rest == .asleep { wakeUp() }
            }
        }
    }

    // MARK: - Finding things

    /// A shoot to chew or a stick to play with turns up somewhere nearby.
    private func comeAcross(_ now: Double, on screen: NSScreen) {
        var spot = nearby(on: screen)
        if settings.gravity { spot.y = groundY(at: spot.x, below: spot.y - feet, on: screen) + feet }
        let kind = Double.random(in: 0..<1) < 0.6 ? "twig" : "stick"
        find = Find(kind: kind, at: NSPoint(x: spot.x, y: spot.y - feet))
        findView.image = frames.image("snack_" + kind)
        findView.needsDisplay = true
        nextFind = now + 60
    }

    /// A place a little way off for him to stand, on the open screen.
    private func nearby(on screen: NSScreen) -> NSPoint {
        let area = screen.visibleFrame
        let x = min(max(position.x + CGFloat.random(in: 1.0...3.5) * (Bool.random() ? width : -width),
                        screen.frame.minX + width * 0.4), screen.frame.maxX - width * 0.4)
        let low = World.floorY(at: x, on: screen) + feet
        let high = max(low, area.maxY - width * 0.5)
        let y = min(max(position.y + CGFloat.random(in: -1.5...1.5) * width, low), high)
        return NSPoint(x: x, y: y)
    }

    private func updateFind() {
        if let thing = find, !leaving {
            findWindow.setFrameOrigin(NSPoint(x: thing.at.x - width / 2, y: thing.at.y - width / 2))
            findWindow.orderFrontRegardless()
        } else {
            findWindow.orderOut(nil)
        }
    }

    /// Chews a shoot sitting down; with the stick he swings it, then dashes about.
    private func play(_ game: String, _ now: Double, _ dt: CGFloat, on screen: NSScreen) -> String {
        idleSince = now
        lastActivity = now
        if game == "twig" {
            facing = 0
            velocity = 0
            return "chew\(solo)_\(Int(now * 5) % 8)"
        }
        if Int((playUntil - now) / 4) % 2 == 0 {
            facing = 0
            velocity = 0
            playSpot = nil
            return "swing\(solo)_\(Int(now * 9) % 8)"
        }
        var spot = playSpot ?? nearby(on: screen)
        if settings.gravity { spot.y = position.y }
        if hypot(spot.x - position.x, spot.y - position.y) < 8 {
            playSpot = nil
        } else {
            playSpot = spot
        }
        move(to: spot, now: now, dt: dt, hurry: true, cap: 300)
        gait += min(Double(velocity / (width * 0.55)), 2.8) * Double(dt)
        return "stickrun\(solo)\(facing)_\(Int(gait * 16) % 16)"
    }

    private func land(on ledge: Ledge, _ now: Double) {
        landedAt = now
        position.y = ledge.y + feet
        support = ledge
        fallX = 0
        fallY = 0
        velocity = 0
        idleSince = now
        plan = .rest(until: now + Double.random(in: 0.8...2))
        if fleeing {                           // run to the far end once his feet are down
            fleeing = false
            let far = position.x < (ledge.x0 + ledge.x1) / 2 ? ledge.x1 - width * 0.2 : ledge.x0 + width * 0.2
            plan = .walk(to: far, onto: nil, fast: true)
        }
    }

    private func roam(_ now: Double, _ dt: CGFloat, on screen: NSScreen) -> String {
        scan(now, on: screen)
        let area = screen.visibleFrame

        if case .climb(let to) = plan {
            guard let top = ledges.first(where: { $0.id == to.id }) else {
                plan = .rest(until: now)
                support = nil
                if !settings.gravity { dropTo = World.floorY(at: position.x, on: screen) }
                return "struggle\(solo)_0"
            }
            facing = 4
            position.y += 85 * dt
            lastStep = now
            gait += 1.3 * Double(dt)
            if position.y - feet >= top.y {
                land(on: top, now)
                facing = 0
            }
            return "climb\(solo)_\(Int(gait * 8) % 8)"
        }

        let open = !settings.gravity          // the whole screen is ground
        if support == nil && (!open || dropTo != nil) {        // falling
            fallY -= 1600 * dt
            position.x += fallX * dt
            let low = area.minX + width * 0.2, high = area.maxX - width * 0.2
            if position.x < low || position.x > high {
                position.x = min(max(position.x, low), high)
                fallX *= -0.4
            }
            let before = position.y - feet
            let after = before + fallY * dt
            if let ground = dropTo, open {
                if fallY <= 0 && after <= ground {
                    position.y = ground + feet
                    dropTo = nil
                    fallX = 0
                    fallY = 0
                    idleSince = now
                    plan = .rest(until: now + Double.random(in: 0.8...2))
                    if fleeing {
                        fleeing = false
                        plan = .go(to: nearby(on: screen), climb: nil, fast: true)
                    }
                    return sitting(now)
                }
            } else if fallY <= 0 {
                let caught = ledges.filter { !$0.onWallpaper && position.x > $0.x0 - 8 && position.x < $0.x1 + 8
                    && $0.y <= before + 1 && $0.y >= after }
                if let ledge = caught.max(by: { $0.y < $1.y }) {
                    land(on: ledge, now)
                    return sitting(now)
                }
                let ground = World.floorY(at: position.x, on: screen)
                if after <= ground {
                    land(on: Ledge(id: 0, x0: area.minX, x1: area.maxX, y: ground, base: ground), now)
                    return sitting(now)
                }
            }
            position.y = min(position.y + fallY * dt, area.maxY)
            facing = 0
            if abs(fallY) > 220 { return "struggle\(solo)_\(Int(now * 10) % 8)" }
            return "\(toyHeld ? "hug" : "look")0_0"
        }

        switch plan {
        case .rest(let until):
            velocity = 0
            if now > until {
                if let under = support { choose(now, from: under) } else { wander(now, on: screen) }
            }
            return sitting(now)

        case .go(let spot, let target, let fast):
            move(to: spot, now: now, dt: dt, hurry: fast && !full, cap: fast && !full ? 340 : full ? 70 : 100)
            if hypot(spot.x - position.x, spot.y - position.y) < 8 {
                velocity = 0
                idleSince = now
                if let target = target {
                    plan = .climb(to: target)
                } else {
                    plan = .rest(until: now + Double.random(in: 2...9))
                }
                return sitting(now)
            }
            maybeDropToy(now, moving: true)
            if now - lastStep < 0.12 { return stride(now, dt, speed: velocity, running: fast) }
            return sitting(now)

        case .walk(let x, let onto, let fast):
            guard let under = support else {
                plan = .rest(until: now)
                return sitting(now)
            }
            let gap = x - position.x
            if abs(gap) > 4 {
                velocity = fast ? 340 : 95
                position.x += (gap > 0 ? 1 : -1) * min(abs(gap), velocity * dt)
                lastStep = now
                turn(toward: gap > 0 ? 2 : 6, at: now)
                maybeDropToy(now, moving: true)
                return stride(now, dt, speed: velocity, running: fast)
            }
            velocity = 0
            idleSince = now
            if let next = onto, next.y > under.y + 20 {
                plan = .climb(to: next)
                support = nil
            } else if onto != nil {                            // hop down
                support = nil
                plan = .rest(until: 0)
                fallY = 260
                fallX = (position.x > under.x0 + (under.x1 - under.x0) / 2 ? 1 : -1) * 110
            } else {
                plan = .rest(until: now + Double.random(in: 3...12))
            }
            return sitting(now)

        case .climb:
            return sitting(now)
        }
    }

    /// Open screen: stroll anywhere, or go over and climb a window or the Dock.
    private func wander(_ now: Double, on screen: NSScreen) {
        let roll = Double.random(in: 0..<1)
        let inset = width * 0.12
        let climbable = ledges.filter { $0.id != 0 && $0.id != World.rightFloorID && $0.y - $0.base > 30 }
        if roll < 0.35 && !full, let target = climbable.randomElement() {
            var x = abs(position.x - target.x0) < abs(position.x - target.x1) ? target.x0 + inset : target.x1 - inset
            if target.onWallpaper && target.x1 - target.x0 > inset * 2 {
                x = CGFloat.random(in: (target.x0 + inset)...(target.x1 - inset))
            }
            plan = .go(to: NSPoint(x: x, y: target.base + feet), climb: target, fast: false)
        } else if roll < 0.82 {
            plan = .go(to: nearby(on: screen), climb: nil, fast: Double.random(in: 0..<1) < 0.2)
        } else if roll > 0.94 && facing == 0 && toyView.doll == nil && now - lastNap > 90 {
            fallAsleep(now)
        } else {
            plan = .rest(until: now + Double.random(in: 4...10))
        }
    }

    /// What next: a stroll, a climb, a jump down, a nap, or nothing much.
    private func choose(_ now: Double, from under: Ledge) {
        let roll = Double.random(in: 0..<1)
        let inset = width * 0.12
        func somewhere(on ledge: Ledge) -> CGFloat {
            let low = ledge.x0 + inset, high = ledge.x1 - inset
            return low < high ? CGFloat.random(in: low...high) : (ledge.x0 + ledge.x1) / 2
        }
        let others = ledges.filter { $0.id != under.id }

        if !settings.gravity {           // up on something: look around, then hop down
            if roll < 0.45 {
                plan = .walk(to: somewhere(on: under), onto: nil, fast: false)
            } else if roll < 0.6 {
                plan = .rest(until: now + Double.random(in: 4...10))
            } else {
                support = nil
                dropTo = max(under.base, World.floorY(at: position.x, on: World.screen(at: position) ?? NSScreen.screens[0]))
                fallY = 220
                fallX = (position.x > (under.x0 + under.x1) / 2 ? 1 : -1) * 110
                plan = .rest(until: 0)
            }
            return
        }

        if roll < 0.55 && !full, let next = others.randomElement() {
            if next.y > under.y + 20 {
                // Up the side of a window; anywhere along a wallpaper line.
                let near = abs(position.x - next.x0) < abs(position.x - next.x1) ? next.x0 + inset : next.x1 - inset
                let x = next.onWallpaper ? somewhere(on: next) : near
                if x >= under.x0 && x <= under.x1 {
                    plan = .walk(to: x, onto: next, fast: false)
                    return
                }
            }
            if under.id != 0 && under.id != World.rightFloorID {
                let end = position.x > (under.x0 + under.x1) / 2 ? under.x1 - 6 : under.x0 + 6
                plan = .walk(to: end, onto: ledges.first, fast: false)
                return
            }
        }
        if roll > 0.9 && facing == 0 && toyView.doll == nil && now - lastNap > 90 {
            fallAsleep(now)
            return
        }
        if roll < 0.85 {
            plan = .walk(to: somewhere(on: under), onto: nil, fast: Double.random(in: 0..<1) < 0.2)
        } else {
            plan = .rest(until: now + Double.random(in: 4...10))
        }
    }

    // MARK: - Being picked up

    private func pet() {
        if rest == .asleep { wakeUp() }
        else if scene == .living {
            mood.petted()
            if mood.feeling != .angry { smileUntil = clock + 2.5 }
            showCard()
        }
    }

    private func pickUp() {
        guard scene == .living, roaming, !leaving else { return }
        rest = .awake
        mood.rough()
        flight = nil
        scene = .held
        sceneStart = clock
        dropTo = nil
        playing = nil
        find = nil
        escapeAt = clock + Double.random(in: 5...7)
        support = nil
        plan = .rest(until: 0)
        swing = 0
        swingSpeed = 0
        lastHand = NSEvent.mouseLocation
        handSpeed = .zero
        eatUntil = 0
        cheerUntil = 0
    }

    private func putDown() {
        guard scene == .held else { return }
        scene = .living
        fallX = min(max(handSpeed.x, -700), 700)
        fallY = min(max(handSpeed.y, -700), 700)
        lastActivity = clock
        if !settings.gravity, let screen = World.screen(at: position) {
            // A short drop, and he lands about where you let go.
            dropTo = max(World.floorY(at: position.x, on: screen), position.y - feet - width * 0.3)
        }
    }

    /// Hanging from the pointer by the scruff, swinging and kicking.
    private func dangle(_ now: Double, _ dt: CGFloat, mouse: NSPoint) -> String {
        let speed = CGPoint(x: (mouse.x - lastHand.x) / max(dt, 0.001), y: (mouse.y - lastHand.y) / max(dt, 0.001))
        lastHand = mouse
        let pull = min(max((speed.x - handSpeed.x) * 0.3 / max(dt, 0.001), -6000), 6000)
        handSpeed = CGPoint(x: handSpeed.x * 0.7 + speed.x * 0.3, y: handSpeed.y * 0.7 + speed.y * 0.3)

        let length = width * 0.3
        let gravity: CGFloat = -(1800 / length) * sin(swing)
        let flung: CGFloat = -(pull / length) * cos(swing)
        swingSpeed += (gravity + flung - 3.5 * swingSpeed) * dt
        swing = min(max(swing + swingSpeed * dt, -1.2), 1.2)
        let drop = width * 0.17
        position = NSPoint(x: mouse.x + sin(swing) * drop, y: mouse.y - cos(swing) * drop)
        angle = swing * 180 / .pi
        facing = 0

        let time = now - sceneStart
        if now > escapeAt {                       // wriggles free and runs for it
            putDown()
            let away: CGFloat = Bool.random() ? 1 : -1
            fallX = away * 430
            fallY = 520
            fleeing = true
            visiting = false
            nextDecision = now + 30
            plan = .rest(until: now)
        } else if NSEvent.pressedMouseButtons == 0 {
            putDown()
        }
        gait += (1.0 + min(time, 5) * 0.2) * Double(dt)
        return "struggle\(solo)_\(Int(gait * 8) % 8)"
    }

    /// The invisible handle over him, only when clicking him means something.
    private func updateHit() {
        let wanted = !leaving && (scene == .held
            || (scene == .living && (rest == .asleep || roaming) && menus.isEmpty))
        if wanted {
            hitWindow.setFrameOrigin(NSPoint(x: position.x - width * 0.2, y: position.y - width * 0.2))
            if !hitWindow.isVisible { hitWindow.orderFrontRegardless() }
        } else if hitWindow.isVisible && !hitView.dragging {
            hitWindow.orderOut(nil)
        }
    }

    // MARK: - Snacks

    private func updateBucket(_ dt: CGFloat) {
        if settings.bucket && !leaving {
            if !bucketWindow.isVisible {
                placeBucket()
                bucketWindow.orderFrontRegardless()
            }
            carryBucket(dt)
            if settings.gravity && !bucketView.dragging { dropBucket(dt) } else { bucketFall = 0 }
        } else {
            bucketWindow.orderOut(nil)
        }
    }

    /// Held by the handle it swings up into your hand; rush it about and food spills out.
    private func carryBucket(_ dt: CGFloat) {
        let held = bucketView.dragging
        handleSwing += (((held ? 1 : 0) - handleLift) * 170 - handleSwing * 15) * dt
        handleLift += handleSwing * dt
        if bucketView.handle == nil || abs((bucketView.handle ?? 0) - handleLift) > 0.003 {
            bucketView.handle = handleLift
            bucketView.needsDisplay = true
        }
        let mouse = NSEvent.mouseLocation
        let side = bucketWindow.frame.height
        if held {
            // The top of the raised handle settles under your pointer.
            let grip = NSPoint(x: side / 2, y: side * (272 - 56) / 224)
            let ease = min(1, dt * 14)
            bucketGrip.x += (grip.x - bucketGrip.x) * ease
            bucketGrip.y += (grip.y - bucketGrip.y) * ease
            bucketWindow.setFrameOrigin(NSPoint(x: mouse.x - bucketGrip.x, y: mouse.y - bucketGrip.y))
            bucketSpeed = CGVector(dx: bucketSpeed.dx * 0.7 + (mouse.x - bucketMouse.x) / max(dt, 0.001) * 0.3,
                                   dy: bucketSpeed.dy * 0.7 + (mouse.y - bucketMouse.y) / max(dt, 0.001) * 0.3)
            if hypot(bucketSpeed.dx, bucketSpeed.dy) > 2200 && clock - lastSpill > 1.5 { spill() }
        } else {
            bucketSpeed = .zero
        }
        bucketMouse = mouse
    }

    private func spill() {
        lastSpill = clock
        let box = bucketWindow.frame
        guard let screen = World.screen(at: NSPoint(x: box.midX, y: box.midY)) else { return }
        let mouth = NSPoint(x: box.midX, y: box.minY + box.height * (272 - 122) / 224)
        for _ in 0..<Int.random(in: 3...5) {
            guard let kind = Art.snacks.randomElement() else { continue }
            let drift = bucketSpeed.dx * CGFloat.random(in: 0.02...0.12)
            let x = min(max(box.midX + drift + CGFloat.random(in: -0.9...0.9) * width, screen.frame.minX + width * 0.2),
                        screen.frame.maxX - width * 0.2)
            var y = max(screen.frame.minY + width * 0.06, box.minY - CGFloat.random(in: 0...0.6) * width)
            if settings.gravity { y = groundY(at: x, below: box.minY + width * 0.2, on: screen) + width * 0.044 }
            toss(kind, from: mouth, to: NSPoint(x: x, y: y), scale: 1, arc: width * CGFloat.random(in: 0.1...0.35))
        }
    }

    /// The bucket falls until it stands on the bottom, the Dock or a window.
    private func dropBucket(_ dt: CGFloat) {
        var origin = bucketWindow.frame.origin
        let side = bucketWindow.frame.height
        let margin = side * 0.025                       // empty space under the bucket in its picture
        guard let screen = World.screen(at: NSPoint(x: bucketWindow.frame.midX, y: bucketWindow.frame.midY)) else { return }
        var bottom = origin.y + margin
        // Let go a little below a ledge's edge and it still lands on it.
        let floor = groundY(at: bucketWindow.frame.midX, below: bottom + side * 0.25, on: screen)
        if bottom > floor + 0.5 {
            bucketFall -= 1600 * dt
            bottom = max(floor, bottom + bucketFall * dt)
        } else if bottom < floor - 0.5 {
            bottom = floor
        } else {
            return
        }
        origin.y = bottom - margin
        bucketWindow.setFrameOrigin(origin)
        if bottom <= floor + 0.5 {
            bucketFall = 0
            settings.bucketX = Double(origin.x)
            settings.bucketY = Double(origin.y)
        }
    }

    // MARK: - Gravity

    /// The highest thing at `x` that is no higher than `limit`: a window, the Dock or the bottom.
    private func groundY(at x: CGFloat, below limit: CGFloat, on screen: NSScreen) -> CGFloat {
        let key = NSStringFromRect(screen.frame)
        let now = clock
        var known = grounds[key]?.ledges ?? []
        if now > (grounds[key]?.until ?? 0) {
            known = World.ledges(on: screen, room: width * 0.45, wallpaper: false)
            grounds[key] = (now + 0.3, known)
        }
        var best = World.floorY(at: x, on: screen)
        for ledge in known where x >= ledge.x0 - 8 && x <= ledge.x1 + 8 && ledge.y <= limit + 1 {
            best = max(best, ledge.y)
        }
        return best
    }

    /// One step toward something standing at `spot`. Nil once he is there.
    private func trek(to spot: NSPoint, _ now: Double, _ dt: CGFloat, on screen: NSScreen, cap: CGFloat = 320) -> String? {
        func climbing() -> String {
            facing = 4
            lastStep = now
            gait += 1.3 * Double(dt)
            return "climb\(solo)_\(Int(gait * 8) % 8)"
        }
        if let top = climbingTo {
            if groundY(at: climbX, below: top + 2, on: screen) < top - 4 {
                climbingTo = nil                       // what he was climbing to has gone
            } else {
                position.y += 110 * dt
                if position.y - feet >= top {
                    position.y = top + feet
                    position.x = climbX
                    climbingTo = nil
                    facing = 0
                }
                return climbing()
            }
        }
        let foot = position.y - feet
        let ground = groundY(at: position.x, below: foot + 6, on: screen)
        if foot - ground > 4 {                         // nothing under him: he falls
            fallY -= 1600 * dt
            position.y = max(ground + feet, position.y + fallY * dt)
            facing = 0
            velocity = 0
            if abs(fallY) > 220 { return "struggle\(solo)_\(Int(now * 10) % 8)" }
            return "\(toyHeld ? "hug" : "look")0_0"
        }
        fallY = 0
        position.y = ground + feet
        let gap = spot.x - position.x
        if abs(gap) > width * 0.1 {
            velocity = full ? min(cap, 100) : cap
            let way: CGFloat = gap > 0 ? 1 : -1
            let step = min(abs(gap), velocity * dt)
            // The Dock's side is a wall: up it he climbs.
            let ahead = position.x + way * (step + width * 0.05)
            let wall = World.floorY(at: ahead, on: screen)
            if wall > ground + 8 {
                climbingTo = wall
                climbX = ahead
                return climbing()
            }
            position.x += way * step
            lastStep = now
            turn(toward: gap > 0 ? 2 : 6, at: now)
            return stride(now, dt, speed: velocity, running: false)
        }
        if spot.y - ground > 12 {                      // it is up there: climb
            climbX = position.x
            climbingTo = spot.y
            return climbing()
        }
        if ground - spot.y > 12 {                      // it is down there: hop off
            position.y -= 14
            fallY = -60
            return "struggle\(solo)_0"
        }
        return nil
    }

    /// If what a treat lies on closes or moves, it falls to whatever is below.
    private func settleFood(_ now: Double) {
        guard settings.gravity, now > nextSettle else { return }
        nextSettle = now + 0.3
        for i in foods.indices where foods[i].landed {
            var food = foods[i]
            let offset = width * 0.044 * food.scale
            guard let screen = World.screen(at: food.to) else { continue }
            let floor = groundY(at: food.to.x, below: food.to.y - offset + 12, on: screen) + offset
            if abs(food.to.y - floor) > 3 {
                food.from = food.at
                food.to = NSPoint(x: food.to.x, y: floor)
                food.arc = 0
                food.t = 0
                food.landed = false
                foods[i] = food
            }
        }
    }

    // MARK: - Holidays

    /// A hat, and on Halloween a cape, for the picture about to be shown.
    private func dress(_ picture: String, pose: String) {
        view.under = []
        view.over = []
        guard let today = holiday,
              let anchor = frames.anchors[picture], anchor.count == 6,
              let hat = frames.image(today.hat) else { return }
        let corner = width * 0.3                       // the window is 1.6 widths across
        func spot(_ x: Double, _ y: Double) -> NSPoint {
            NSPoint(x: corner + CGFloat(x) * width, y: corner + CGFloat(1 - y) * width)
        }
        view.over.append(Prop(image: hat, at: spot(anchor[0], anchor[1]),
                              size: NSSize(width: width * 0.36, height: width * 0.36),
                              pin: NSPoint(x: 0.5, y: 196.0 / 256), roll: CGFloat(anchor[2])))
        let lying = pose.hasPrefix("sleep") || pose.hasPrefix("stuffed") || pose.hasPrefix("belly")
        if today == .halloween && !lying, let cape = frames.image("cape") {
            let prop = Prop(image: cape, at: spot(anchor[3], anchor[4]),
                            size: NSSize(width: width * 0.46, height: width * 0.32),
                            pin: NSPoint(x: 0.5, y: 40.0 / 256), roll: 0)
            if anchor[5] > 0 { view.over.insert(prop, at: 0) } else { view.under.append(prop) }
        }
        if today == .lunar && !lying && anchor[5] == 0, let collar = frames.image("collar") {
            view.over.insert(Prop(image: collar, at: spot(anchor[3], anchor[4]),
                                  size: NSSize(width: width * 0.3, height: width * 0.3),
                                  pin: NSPoint(x: 0.5, y: 60.0 / 256), roll: 0), at: 0)
        }
    }

    /// Now and then on a holiday: he watches fireworks, or cheers.
    private func celebrate(_ now: Double, busy: Bool) -> String? {
        guard let today = holiday, !busy,
              find == nil, !menus.contains(where: { $0.intersects(body(position)) }) else {
            watchUntil = 0
            return nil
        }
        // Not in mid-air when gravity is on.
        if roaming && settings.gravity && support == nil {
            watchUntil = 0
            return nil
        }
        if roaming && dropTo != nil { return nil }
        if case .climb = plan { return nil }
        if now > nextCelebration && (!following || now - lastPointerMove > 3) {
            nextCelebration = now + Double.random(in: 60...150)
            if today.hasFireworks {
                watchUntil = now + 9
            } else {
                cheerUntil = now + 2.5
            }
        }
        guard now < watchUntil else { return nil }
        facing = 0
        velocity = 0
        idleSince = now
        return "watch\(solo)_\(Int(now * 3) % 4)"
    }

    private func updateSky(_ now: Double, _ dt: CGFloat) {
        let fireworks = now < watchUntil && scene == .living
        let flying = holiday == .halloween || holiday == .lunar
        guard !leaving, let screen = World.screen(at: position), fireworks || flying || !sky.isEmpty else {
            skyWindow.orderOut(nil)
            return
        }
        if skyWindow.frame != screen.frame { skyWindow.setFrame(screen.frame, display: false) }
        let punch = CGPoint(x: position.x - screen.frame.minX, y: position.y - screen.frame.minY)
        sky.step(dt, holiday: holiday, fireworks: fireworks, punch: punch, width: width)
        if sky.isEmpty {
            skyWindow.orderOut(nil)
        } else if !skyWindow.isVisible {
            skyWindow.orderFrontRegardless()
        }
    }

    /// One treat per tap. With fifteen out, the oldest one left vanishes to make room.
    private func takeFromBucket() {
        guard let kind = Art.snacks.randomElement() else { return }
        let box = bucketWindow.frame
        guard let screen = World.screen(at: NSPoint(x: box.midX, y: box.midY)) else { return }
        // Mostly toward the middle of the screen, sometimes the other way.
        var side: CGFloat = box.midX < screen.frame.midX ? 1 : -1
        let behind = side > 0 ? box.midX - screen.frame.minX : screen.frame.maxX - box.midX
        if behind > width * 0.6 && Double.random(in: 0..<1) < 0.35 { side = -side }
        let x = box.midX + side * CGFloat.random(in: 0.35...2.6) * width
        // Higher up is farther back, lower is nearer to you.
        let ground = box.minY + width * 0.06
        let y = ground + CGFloat.random(in: -0.2...0.6) * width
        var to = NSPoint(
            x: min(max(x, screen.frame.minX + width * 0.2), screen.frame.maxX - width * 0.2),
            y: min(max(y, screen.frame.minY + width * 0.06), screen.visibleFrame.maxY - width * 0.4))
        var scale = min(max(1 - (to.y - ground) / width * 0.55, 0.65), 1.15)
        if settings.gravity {                           // it lands on the bottom or a ledge
            scale = 1
            to.y = groundY(at: to.x, below: box.minY + width * 0.2, on: screen) + width * 0.044
        }
        toss(kind, from: NSPoint(x: box.midX, y: box.maxY), to: to,
             scale: scale, arc: width * CGFloat.random(in: 0.3...0.9))
    }

    /// From the menu: a treat drops in beside him.
    func feed(_ kind: String) {
        guard !leaving, !settings.paused, let screen = World.screen(at: position) else { return }
        let area = screen.visibleFrame
        let toward: CGFloat = position.x < area.midX ? 1 : -1
        let x = position.x + toward * CGFloat.random(in: 0.5...1.0) * width
        let y = max(position.y - feet + CGFloat.random(in: -0.1...0.2) * width, screen.frame.minY + 8)
        var to = NSPoint(x: min(max(x, area.minX + 30), area.maxX - 30), y: y)
        if settings.gravity {
            to.y = groundY(at: to.x, below: position.y, on: screen) + width * 0.044
        }
        toss(kind, from: NSPoint(x: to.x, y: min(to.y + width * 1.2, area.maxY - 30)), to: to, scale: 1, arc: 0)
    }

    private func toss(_ kind: String, from: NSPoint, to: NSPoint, scale: CGFloat, arc: CGFloat) {
        if foods.count >= Self.mostFood { foods.removeFirst().panel.orderOut(nil) }
        let view = PunchView()
        view.image = frames.image("snack_" + kind)
        let panel = makeOverlay(view, level: Self.barLevel, clickThrough: true)
        foodCount += 1
        let food = Food(id: foodCount, kind: kind, from: from, to: to, at: from,
                        time: CGFloat.random(in: 0.45...0.8), arc: arc, scale: scale,
                        spin: CGFloat.random(in: -300...300), view: view, panel: panel)
        foods.append(food)
        place(food)
        restackFood()
        lastActivity = clock
        if stuffedUntil == 0 { wakeUp() }
    }

    private func place(_ food: Food) {
        let side = width * food.scale
        food.view.side = side
        food.panel.setFrame(NSRect(x: food.at.x - side / 2, y: food.at.y - side / 2, width: side, height: side),
                            display: false)
        food.view.needsDisplay = true
    }

    /// Nearer treats are drawn over farther ones.
    private func restackFood() {
        for food in foods.sorted(by: { $0.to.y > $1.to.y }) { food.panel.orderFrontRegardless() }
    }

    private func updateFood(_ dt: CGFloat) {
        for i in foods.indices where !foods[i].landed {
            var food = foods[i]
            food.t = min(food.t + dt / food.time, 1.35)
            if food.t <= 1 {                                   // through the air
                let t = food.t
                food.at = NSPoint(x: food.from.x + (food.to.x - food.from.x) * t,
                                  y: food.from.y + (food.to.y - food.from.y) * t + food.arc * 4 * t * (1 - t))
                food.view.angle = food.spin * (1 - t)
            } else {                                           // one little bounce
                let u = (food.t - 1) / 0.35
                food.at = NSPoint(x: food.to.x, y: food.to.y + width * 0.08 * 4 * u * (1 - u))
                food.view.angle = 0
            }
            food.landed = food.t >= 1.35
            foods[i] = food
            place(food)
        }
    }

    /// The treat he is after: he sticks with one until it is eaten, then takes the closest.
    private func nextFood() -> Food? {
        if stuffedUntil > 0 { return nil }
        if let id = targetFood, let same = foods.first(where: { $0.id == id }) { return same }
        let closest = foods.min { a, b in
            hypot(a.to.x - position.x, a.to.y - position.y) < hypot(b.to.x - position.x, b.to.y - position.y)
        }
        targetFood = closest?.id
        return closest
    }

    private func eat(_ food: Food, at now: Double) {
        food.panel.orderOut(nil)
        foods.removeAll { $0.id == food.id }
        targetFood = nil
        mood.fed()
        eating = food.kind
        eatUntil = now + 2.6
        idleSince = now
        lastActivity = now
        if meals == 0 { stuffAt = Int.random(in: 8...12) }
        meals += 1
        fullUntil = eatUntil + Double.random(in: 6...15)
        if meals >= stuffAt {
            stuffedUntil = fullUntil
            playing = nil
            cheerUntil = 0
        }
    }

    /// His tummy goes down again.
    private func digest(_ now: Double) {
        guard meals > 0, now > fullUntil, now > eatUntil, stuffedUntil > 0 || foods.isEmpty else { return }
        if stuffedUntil > 0 {
            stuffedUntil = 0
            rest = .awake
            plan = .rest(until: now + 2)
            idleSince = now
            lastActivity = now
            lastNap = now
        }
        meals = 0
    }

    private func clearFood() {
        for food in foods { food.panel.orderOut(nil) }
        foods.removeAll()
        targetFood = nil
    }

    // MARK: - The toy

    private func placeToy() {
        guard let doll = toyView.doll else { return }
        let size = width * 1.6
        let middle = doll.middle
        toyView.origin = NSPoint(x: middle.x - size / 2, y: middle.y - size / 2)
        toyWindow.setFrameOrigin(toyView.origin)
        toyView.needsDisplay = true
    }

    private func maybeDropToy(_ now: Double, moving: Bool) {
        guard settings.toy == .auto, toyHeld, moving, now > nextDrop, nextFood() == nil, !leaving else { return }
        // Behind him, the way it was being dragged.
        let heading = CGFloat(facing) * .pi / 4
        var spot = NSPoint(x: position.x - sin(heading) * width * 0.3,
                           y: position.y - width * 0.05 + cos(heading) * width * 0.1)
        var floor = support?.y ?? (spot.y - width * 0.13)
        if let screen = World.screen(at: position) {
            let area = screen.visibleFrame
            spot.x = min(max(spot.x, area.minX + width * 0.3), area.maxX - width * 0.3)
            floor = min(max(floor, World.floorY(at: spot.x, on: screen)), area.maxY - width * 0.4)
            spot.y = min(max(spot.y, floor + width * 0.05), area.maxY - width * 0.15)
        }
        toyView.doll = Ragdoll(at: spot, direction: sin(heading) > 0 ? -1 : 1, width: width, floor: floor)
        toyHeld = false
        fetching = false
        hoverArmed = false
        placeToy()
        toyWindow.orderFrontRegardless()
    }

    private func clearToy(held: Bool, at now: Double) {
        toyView.doll = nil
        toyDragged = false
        fetching = false
        toyHeld = held
        toyWindow.orderOut(nil)
        nextDrop = now + Double.random(in: 15...35)
    }

    private func grabToy() {
        guard toyView.doll != nil, !leaving else { return }
        toyDragged = true
        mood.rough()
        dragStarted = clock
        lastActivity = dragStarted
        toyView.doll?.grab(at: NSEvent.mouseLocation)
    }

    private func releaseToy() {
        guard let doll = toyView.doll, toyDragged else { return }
        toyDragged = false
        fetching = true
        let pointer = NSEvent.mouseLocation
        let ground = World.screen(at: pointer).map { World.floorY(at: pointer.x, on: $0) }
        let lowest = doll.points.map { $0.y }.min() ?? doll.middle.y
        toyView.doll?.letGo(floor: max(lowest - width * 0.45, ground ?? 0))
    }

    private func updateToy(at now: Double, dt: CGFloat, mouse: NSPoint) {
        if settings.toy != lastToyMode {
            lastToyMode = settings.toy
            switch settings.toy {
            case .on: clearToy(held: true, at: now)
            case .off: clearToy(held: false, at: now)
            case .auto:
                if toyView.doll == nil { toyHeld = true }
                nextDrop = now + 6
            }
        }
        guard toyView.doll != nil else { return }
        if toyDragged && NSEvent.pressedMouseButtons == 0 { releaseToy() }

        let screen = World.screen(at: mouse)?.frame
        let left = toyDragged ? (screen?.minX ?? -100_000) : -100_000
        let right = toyDragged ? (screen?.maxX ?? 100_000) : 100_000
        if toyDragged || !(toyView.doll?.resting ?? true) {
            toyView.doll?.step(dt, mouse: mouse, left: left, right: right)
            placeToy()
        }

        guard let doll = toyView.doll, scene == .living else { return }
        let middle = doll.middle
        let hovering = doll.distance(to: mouse) < width * 0.1
        if !hovering { hoverArmed = true }
        if hovering && hoverArmed { fetching = true }
        let close = hypot(position.x - middle.x, position.y - middle.y) < width * 0.22
        if close && rest == .awake && stuffedUntil == 0 && ((toyDragged && now - dragStarted > 1.2) || (!toyDragged && fetching)) {
            let won = toyDragged
            clearToy(held: true, at: now)
            if won && !full { cheerUntil = now + 2.6 } else { tapUntil = now + 0.35 }
        }
    }

    // MARK: - Saying goodbye

    /// Walks off, peeks back and waves, then calls `done`.
    func goodbye(_ done: @escaping () -> Void) {
        leaving = true
        onGone = done
        let now = clock
        deadline = now + 15
        rest = .awake
        clearFood()
        meals = 0
        stuffedUntil = 0
        find = nil
        playing = nil
        dropTo = nil
        findWindow.orderOut(nil)
        hitWindow.orderOut(nil)
        bucketWindow.orderOut(nil)
        emoteWindow.orderOut(nil)
        cardWindow.orderOut(nil)
        skyWindow.orderOut(nil)
        moodRoam = false
        flight = nil
        mood.save()
        cursor.restore()
        tipWindow.orderOut(nil)
        support = nil
        velocity = 0
        eatUntil = 0
        cheerUntil = 0
        toyDragged = false
        if toyView.doll != nil && settings.toy != .off {
            toyView.doll?.held = nil
            scene = .fetchingForBye
        } else {
            startLeaving()
        }
    }

    private func startLeaving() {
        let screen = World.screen(at: position) ?? NSScreen.screens[0]
        var left = position.x < screen.frame.midX
        if !World.isOpenSide(of: screen, left: left) && World.isOpenSide(of: screen, left: !left) { left.toggle() }
        side = left ? 1 : -1
        edge = left ? screen.frame.minX : screen.frame.maxX
        scene = .walkingOut
    }

    private func fetchToy(_ now: Double, _ dt: CGFloat) -> String {
        guard let doll = toyView.doll else {
            startLeaving()
            return "look0_0"
        }
        let goal = doll.middle
        move(to: goal, now: now, dt: dt, hurry: true, cap: 700)
        if hypot(goal.x - position.x, goal.y - position.y) < width * 0.22 {
            clearToy(held: true, at: now)
            startLeaving()
        }
        return stride(now, dt, speed: max(velocity, 200), running: true)
    }

    private func walkOut(_ now: Double, _ dt: CGFloat) -> String {
        let goal = NSPoint(x: edge - side * width * 0.55, y: position.y)
        move(to: goal, now: now, dt: dt, hurry: true, cap: 260)
        // However far it is, leave time for the wave.
        if abs(goal.x - position.x) < 6 || now > deadline - 4.5 {
            position.x = goal.x
            scene = .waving
            sceneStart = now
        }
        return stride(now, dt, speed: velocity, running: false)
    }

    private func waveGoodbye(_ now: Double) -> String {
        let t = now - sceneStart
        var out = min(max((t - 0.5) / 0.5, 0), 1)
        if t > 3.3 { out = max(0, 1 - (t - 3.3) / 0.45) }
        position.x = edge - side * width * 0.55 + side * width * 0.63 * CGFloat(out)
        angle = -side * 18 * CGFloat(out)
        facing = 0
        if t > 3.9 { finish() }
        return "wave\(solo)_\(Int(now * 9) % 8)"
    }

    private func finish() {
        guard scene != .gone else { return }
        scene = .gone
        for panel in [window, tipWindow, toyWindow, hitWindow, bucketWindow, findWindow] { panel.orderOut(nil) }
        clearFood()
        shutDown()
        onGone()
    }
}
