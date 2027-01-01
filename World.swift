import Cocoa

/// The top edge of something Punch can stand on.
struct Ledge {
    let id: Int          // 0 the floor or Dock, above 0 a window, below 0 the wallpaper
    var x0: CGFloat
    var x1: CGFloat
    var y: CGFloat
    var base: CGFloat    // where a climb up to it starts
    var onWallpaper: Bool { id < 0 }
}

/// What is on the screen. Needs no screen recording or accessibility permission:
/// only window positions, input timing and the wallpaper picture are read.
@MainActor
enum World {
    static func screen(at point: NSPoint) -> NSScreen? {
        NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main ?? NSScreen.screens.first
    }

    /// True if nothing is on the other side of this edge, so Punch can hide there.
    static func isOpenSide(of screen: NSScreen, left: Bool) -> Bool {
        let edge = left ? screen.frame.minX : screen.frame.maxX
        return !NSScreen.screens.contains { other in
            other.frame != screen.frame
                && abs((left ? other.frame.maxX : other.frame.minX) - edge) < 2
                && other.frame.minY < screen.frame.maxY && other.frame.maxY > screen.frame.minY
        }
    }

    /// With gravity on, the ground sits a little above the bottom edge of the screen.
    static var lift: CGFloat = 0

    static let dockID = 1_000_000_000      // no window number gets this high
    static let rightFloorID = 999_999_999
    private static var dockCache: (key: String, until: Double, span: (CGFloat, CGFloat)?)? = nil

    /// Roughly where the Dock is along the bottom. macOS does not say, so this is
    /// worked out from how many icons it holds and how big they are.
    static func dockSpan(on screen: NSScreen) -> (CGFloat, CGFloat)? {
        let height = screen.visibleFrame.minY - screen.frame.minY
        if height < 20 { return nil }                 // hidden, at a side, or on another screen
        let key = NSStringFromRect(screen.frame)
        let now = ProcessInfo.processInfo.systemUptime
        if let c = dockCache, c.key == key, now < c.until { return c.span }

        let dock = UserDefaults(suiteName: "com.apple.dock")
        let pinned = dock?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []
        var ids = Set<String>(pinned.compactMap { ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String })
        ids.insert("com.apple.finder")
        var extra = 0
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let id = app.bundleIdentifier, !ids.contains(id) {
                ids.insert(id)
                extra += 1
            }
        }
        let others = dock?.array(forKey: "persistent-others")?.count ?? 0
        let count = pinned.count + extra + others + 2                // Finder and Trash
        let chosen = CGFloat(dock?.object(forKey: "tilesize") as? Double ?? 48)
        let tile = min(chosen, max(16, height - 14))                 // a full Dock shrinks its icons
        let width = min(CGFloat(count) * tile * 1.09 + 36, screen.frame.width)
        let span = (screen.frame.midX - width / 2, screen.frame.midX + width / 2)
        dockCache = (key, now + 3, span)
        return span
    }

    /// The ground under `x`: the top of the Dock where it is, the screen edge beside it.
    static func floorY(at x: CGFloat, on screen: NSScreen) -> CGFloat {
        if let dock = dockSpan(on: screen), x > dock.0, x < dock.1 { return screen.visibleFrame.minY }
        return screen.frame.minY + lift
    }

    private static func windowList(_ options: CGWindowListOption) -> [[String: Any]] {
        CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    }

    /// Window positions come measured from the top of the main screen.
    private static func rect(of info: [String: Any]) -> NSRect? {
        guard let bounds = info[kCGWindowBounds as String] as? NSDictionary,
              let r = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return nil }
        let top = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
    }

    /// Open drop-down, right-click and pop-up menus.
    static func openMenus() -> [NSRect] {
        let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
        return windowList([.optionOnScreenOnly]).compactMap { info -> NSRect? in
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == menuLevel,
                  let r = rect(of: info), r.width > 40, r.height > 30 else { return nil }
            return r
        }
    }

    /// Ordinary windows of other apps, front one first.
    static func windows() -> [(id: Int, frame: NSRect)] {
        let mine = Int(ProcessInfo.processInfo.processIdentifier)
        return windowList([.optionOnScreenOnly, .excludeDesktopElements]).compactMap { info -> (id: Int, frame: NSRect)? in
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let owner = info[kCGWindowOwnerPID as String] as? Int, owner != mine,
                  let number = info[kCGWindowNumber as String] as? Int,
                  let r = rect(of: info), r.width >= 200, r.height >= 100 else { return nil }
            if let alpha = info[kCGWindowAlpha as String] as? Double, alpha < 0.1 { return nil }
            return (number, r)
        }
    }

    /// The longest stretch of an edge that nothing in front covers.
    private static func visibleRun(from x0: CGFloat, to x1: CGFloat, y: CGFloat, under covers: [NSRect]) -> (CGFloat, CGFloat)? {
        var best: (CGFloat, CGFloat)? = nil
        var start: CGFloat? = nil
        var x = x0
        while x <= x1 {
            if covers.contains(where: { $0.contains(NSPoint(x: x, y: y - 3)) }) {
                start = nil
            } else {
                let from = start ?? x
                start = from
                if x - from > (best.map { $0.1 - $0.0 } ?? 90) { best = (from, x) }
            }
            x += 14
        }
        return best
    }

    /// The floor, the Dock, window tops and wallpaper lines.
    static func ledges(on screen: NSScreen, room: CGFloat, wallpaper: Bool) -> [Ledge] {
        let area = screen.visibleFrame
        let bottom = screen.frame.minY + lift
        var found: [Ledge] = []
        if let dock = dockSpan(on: screen) {
            found.append(Ledge(id: 0, x0: area.minX, x1: dock.0, y: bottom, base: bottom))
            found.append(Ledge(id: rightFloorID, x0: dock.1, x1: area.maxX, y: bottom, base: bottom))
            found.append(Ledge(id: dockID, x0: dock.0, x1: dock.1, y: area.minY, base: bottom))
        } else {
            let ground = max(area.minY, bottom)
            found.append(Ledge(id: 0, x0: area.minX, x1: area.maxX, y: ground, base: ground))
        }
        var covers: [NSRect] = []
        for window in windows() {
            let y = window.frame.maxY
            let x0 = max(window.frame.minX, area.minX), x1 = min(window.frame.maxX, area.maxX)
            if y > area.minY + 40 && y < area.maxY - room && x1 > x0,
               let run = visibleRun(from: x0, to: x1, y: y, under: covers) {
                found.append(Ledge(id: window.id, x0: run.0, x1: run.1, y: y, base: max(window.frame.minY, bottom)))
            }
            covers.append(window.frame)
        }
        if wallpaper {
            for line in wallpaperLines(on: screen) where line.y > area.minY + 80 && line.y < area.maxY - room {
                if let run = visibleRun(from: line.x0, to: line.x1, y: line.y, under: covers) {
                    found.append(Ledge(id: line.id, x0: run.0, x1: run.1, y: line.y, base: max(line.y - room * 2, bottom)))
                }
            }
        }
        return found
    }

    private static var cached: (key: String, lines: [Ledge])? = nil

    /// Long level edges in the wallpaper (roofs, ledges, horizons). A guess from
    /// the picture alone: it does not know what a building is.
    private static func wallpaperLines(on screen: NSScreen) -> [Ledge] {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return [] }
        // Never open another app's private folder: macOS would ask about it at every launch.
        let real = url.resolvingSymlinksInPath().path
        if real.contains("/Library/Containers/") || real.contains("/Library/Group Containers/") { return [] }
        let key = url.path + NSStringFromRect(screen.frame)
        if let c = cached, c.key == key { return c.lines }
        var lines: [Ledge] = []
        defer { cached = (key, lines) }
        guard let picture = NSImage(contentsOf: url),
              let cg = picture.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return lines }

        let w = 160
        let h = max(40, Int(160 * screen.frame.height / screen.frame.width))
        var pixels = [UInt8](repeating: 0, count: w * h)
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            let scale = max(CGFloat(w) / CGFloat(cg.width), CGFloat(h) / CGFloat(cg.height))
            let size = CGSize(width: CGFloat(cg.width) * scale, height: CGFloat(cg.height) * scale)
            context.draw(cg, in: CGRect(x: (CGFloat(w) - size.width) / 2, y: (CGFloat(h) - size.height) / 2,
                                        width: size.width, height: size.height))
        }

        var runs: [(length: Int, row: Int, from: Int)] = []
        for row in 2..<(h - 2) {
            var length = 0
            for x in 0...w {
                let edge = x < w && abs(Int(pixels[(row + 1) * w + x]) - Int(pixels[(row - 1) * w + x])) > 34
                if edge {
                    length += 1
                } else {
                    if length >= 12 { runs.append((length, row, x - length)) }
                    length = 0
                }
            }
        }
        var chosen: [(length: Int, row: Int, from: Int)] = []
        for run in runs.sorted(by: { $0.length > $1.length }) where chosen.count < 8 {
            if chosen.allSatisfy({ abs($0.row - run.row) > h / 12 }) { chosen.append(run) }
        }
        let frame = screen.frame
        lines = chosen.enumerated().map { index, run in
            Ledge(id: -1 - index,
                  x0: frame.minX + CGFloat(run.from) / CGFloat(w) * frame.width,
                  x1: frame.minX + CGFloat(run.from + run.length) / CGFloat(w) * frame.width,
                  y: frame.maxY - CGFloat(run.row) / CGFloat(h) * frame.height,
                  base: frame.minY)
        }
        return lines
    }

    /// Seconds since the last key press or scroll, whichever is more recent.
    static func secondsSinceReading() -> Double {
        let keys = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let scroll = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .scrollWheel)
        return min(keys, scroll)
    }

    /// The nearest place beside `menu` where a picture of this width fits.
    static func spot(beside menu: NSRect, near point: NSPoint, width: CGFloat, screen: NSRect) -> NSPoint {
        let room = width * 0.36
        let choices = [
            NSPoint(x: menu.minX - room, y: point.y),
            NSPoint(x: menu.maxX + room, y: point.y),
            NSPoint(x: point.x, y: menu.minY - room),
            NSPoint(x: point.x, y: menu.maxY + room),
        ]
        let inside = screen.insetBy(dx: width * 0.25, dy: width * 0.25)
        let distance = { (p: NSPoint) -> CGFloat in hypot(p.x - point.x, p.y - point.y) }
        if let best = choices.filter({ inside.contains($0) }).min(by: { distance($0) < distance($1) }) {
            return best
        }
        let x = point.x < screen.midX ? screen.maxX - width * 0.35 : screen.minX + width * 0.35
        return NSPoint(x: x, y: screen.minY + width * 0.35)
    }

    /// A short run to one side of the pointer, leaving what is under it in view.
    static func aside(of point: NSPoint, width: CGFloat, screen: NSRect) -> NSPoint {
        let fitsRight = point.x + width * 1.7 < screen.maxX
        let x = point.x + (fitsRight ? 1.4 : -1.4) * width
        let y = min(max(point.y - width * 0.65, screen.minY + width * 0.35), screen.maxY - width * 0.35)
        return NSPoint(x: x, y: y)
    }
}
