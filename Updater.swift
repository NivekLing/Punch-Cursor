import AppKit
import SwiftUI

/// Checks the GitHub releases of this app, and swaps in a newer copy when asked.
@MainActor final class Updater: ObservableObject {
    static let shared = Updater()
    /// True while restarting into the new version, so Punch skips his goodbye.
    static var installing = false
    private static let repo = "NivekLing/Punch-Cursor"

    enum State: Equatable {
        case idle, checking, current, noRelease, downloading, failed
        case available(String)
    }

    @Published var state = State.idle
    @Published var notes = ""
    /// Opens the update window; set by the app.
    var present: () -> Void = {}
    private var download: URL?

    private struct Release: Decodable {
        let tag_name: String
        let body: String?
        let assets: [Asset]
    }
    private struct Asset: Decodable {
        let name: String
        let browser_download_url: URL
    }
    private struct Problem: Error {}

    private static func version(of bundle: Bundle?) -> String {
        bundle?.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    private static func isNewer(_ other: String) -> Bool {
        other.compare(version(of: .main), options: .numeric) == .orderedDescending
    }

    /// A check you asked for: the window opens if there is something newer.
    func checkAndShow() async {
        await check()
        if case .available = state { present() }
    }

    /// The check at launch. It stays silent unless there is something newer.
    func checkAtLaunch() async {
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        guard state == .idle else { return }
        await check()
        if case .available = state { present() } else { state = .idle }
    }

    static var current: String { version(of: .main) }

    func check() async {
        if state == .downloading || state == .checking { return }
        state = .checking
        notes = ""
        do {
            let url = URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode
            if status == 404 {
                state = .noRelease
                return
            }
            guard status == 200 else { throw Problem() }
            let release = try JSONDecoder().decode(Release.self, from: data)
            var latest = release.tag_name
            if latest.hasPrefix("v") { latest.removeFirst() }
            guard Self.isNewer(latest) else {
                state = .current
                return
            }
            guard let asset = release.assets.first(where: { $0.name == "Punch-Cursor.dmg" }) else { throw Problem() }
            download = asset.browser_download_url
            notes = release.body ?? ""
            state = .available(latest)
        } catch {
            state = .failed
        }
    }

    func install() async {
        guard case .available = state, let download = download else { return }
        let app = Bundle.main.bundleURL
        let folder = app.deletingLastPathComponent().path
        // Running from the disk image or a quarantined copy: it cannot replace itself.
        if app.path.contains("/AppTranslocation/") || !FileManager.default.isWritableFile(atPath: folder) {
            NSWorkspace.shared.open(URL(string: "https://github.com/\(Self.repo)/releases/latest")!)
            return
        }
        state = .downloading
        do {
            let (file, response) = try await URLSession.shared.download(from: download)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Problem() }
            let work = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            // Open the disk image out of sight, copy the app out of it, and close it again.
            let mount = work.appendingPathComponent("disk")
            try FileManager.default.createDirectory(at: mount, withIntermediateDirectories: true)
            let image = work.appendingPathComponent("Punch-Cursor.dmg")
            try FileManager.default.moveItem(at: file, to: image)
            try run("/usr/bin/hdiutil", ["attach", image.path, "-nobrowse", "-readonly", "-mountpoint", mount.path])
            defer { try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }
            let fresh = work.appendingPathComponent("Punch Cursor.app")
            try run("/usr/bin/ditto", [mount.appendingPathComponent("Punch Cursor.app").path, fresh.path])
            let bundle = Bundle(url: fresh)
            guard bundle?.bundleIdentifier == Bundle.main.bundleIdentifier,
                  Self.isNewer(Self.version(of: bundle)) else { throw Problem() }
            try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", fresh.path])

            // Once this app has quit: swap the two, keeping the old one if anything fails.
            let script = """
            while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
            rm -rf "$3.old"
            if mv "$3" "$3.old"; then
              if mv "$2" "$3"; then rm -rf "$3.old"; else rm -rf "$3"; mv "$3.old" "$3"; fi
            fi
            open "$3"
            """
            let swap = Process()
            swap.executableURL = URL(fileURLWithPath: "/bin/sh")
            swap.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), fresh.path, app.path]
            try swap.run()
            Self.installing = true
            NSApp.terminate(nil)
        } catch {
            state = .failed
        }
    }

    private func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 { throw Problem() }
    }
}

/// The bottom of the Settings page: check at launch, and check now.
struct UpdateBar: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject private var updater = Updater.shared

    private var message: String {
        switch updater.state {
        case .idle: return ""
        case .checking: return settings.t("checking")
        case .current: return settings.t("upToDate")
        case .noRelease: return settings.t("noRelease")
        case .downloading: return settings.t("updating")
        case .failed: return settings.t("updateFailed")
        case .available(let version): return "\(settings.t("updateAvailable")) \(version)"
        }
    }

    private var busy: Bool { updater.state == .checking || updater.state == .downloading }

    var body: some View {
        VStack(spacing: 10) {
            Divider()
            Toggle(settings.t("autoCheck"), isOn: $settings.autoCheck)
                .toggleStyle(.switch)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                if busy { ProgressView().controlSize(.small) }
                Text(message).font(.callout).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if case .available = updater.state {
                    Button(settings.t("viewUpdate")) { updater.present() }
                        .buttonStyle(.borderedProminent)
                }
                Button(settings.t("checkUpdate")) { Task { await updater.checkAndShow() } }
                    .disabled(busy)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .padding(.bottom, 14)
    }
}

/// The window that offers a newer version and lists what changed.
struct UpdateView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject private var updater = Updater.shared
    let close: () -> Void

    private struct Line: Identifiable {
        let id: Int
        var text: String
        let bullet: Bool
    }

    /// The release notes as separate points; wrapped lines are joined again.
    private var lines: [Line] {
        var found: [Line] = []
        for raw in updater.notes.components(separatedBy: .newlines) {
            let text = raw.trimmingCharacters(in: .whitespaces)
            if text.isEmpty { continue }
            if text.hasPrefix("- ") || text.hasPrefix("* ") {
                found.append(Line(id: found.count, text: String(text.dropFirst(2)), bullet: true))
            } else if raw.hasPrefix(" "), !found.isEmpty {
                found[found.count - 1].text += " " + text
            } else {
                found.append(Line(id: found.count, text: text.replacingOccurrences(of: "#", with: ""), bullet: false))
            }
        }
        return found
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 5) {
                    if case .available(let version) = updater.state {
                        Text("Punch Cursor \(version)").font(.title2).bold()
                    } else {
                        Text("Punch Cursor").font(.title2).bold()
                    }
                    Text(settings.t("updateTitle")).font(.headline)
                    Text("\(settings.t("youHave")) \(Updater.current)").font(.callout).foregroundColor(.secondary)
                }
            }
            Text(settings.t("whatsNew")).font(.headline)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(lines) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            if line.bullet { Text("•").foregroundColor(.accentColor) }
                            Text(line.text).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .frame(height: 220)
            .background(Color.gray.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            HStack(spacing: 10) {
                if updater.state == .downloading {
                    ProgressView().controlSize(.small)
                    Text(settings.t("updating")).foregroundColor(.secondary)
                } else if updater.state == .failed {
                    Text(settings.t("updateFailed")).foregroundColor(.secondary)
                }
                Spacer()
                Button(settings.t("later"), action: close)
                if case .available = updater.state {
                    Button(settings.t("updateNow")) { Task { await updater.install() } }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}
