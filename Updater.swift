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

    func check() async {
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

/// The status line and button at the bottom right of the Settings page.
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
        VStack(alignment: .trailing, spacing: 6) {
            if case .available = updater.state, !updater.notes.isEmpty {
                ScrollView {
                    Text(updater.notes).font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 70)
            }
            HStack(spacing: 10) {
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                Text(message).font(.callout).foregroundColor(.secondary)
                if case .available = updater.state {
                    Button(settings.t("updateNow")) { Task { await updater.install() } }
                        .buttonStyle(.borderedProminent)
                }
                Button(settings.t("checkUpdate")) { Task { await updater.check() } }
                    .disabled(busy)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}
