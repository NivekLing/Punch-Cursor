import SwiftUI

struct RootView: View {
    @ObservedObject var settings: AppSettings
    let frames: Frames

    var body: some View {
        TabView(selection: $settings.tab) {
            GuideView(settings: settings, frames: frames)
                .tabItem { Text(settings.t("tabGuide")) }
                .tag(WindowTab.guide)
            CursorView(settings: settings)
                .tabItem { Text(settings.t("tabCursor")) }
                .tag(WindowTab.cursor)
            SettingsView(settings: settings)
                .tabItem { Text(settings.t("tabSettings")) }
                .tag(WindowTab.settings)
            AboutView(settings: settings)
                .tabItem { Text(settings.t("tabAbout")) }
                .tag(WindowTab.about)
        }
        .padding(16)
        .frame(width: 580, height: 700)
    }
}

// MARK: - Remembering Punch

/// One Punch at the zoo, resting, walking, running, eating and sleeping at random.
struct GuideView: View {
    @ObservedObject var settings: AppSettings
    let frames: Frames
    @Environment(\.colorScheme) private var scheme

    @State private var mood = "idle"
    @State private var facing = 0
    @State private var moodUntil = 0.0

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                if let zoo = frames.image(scheme == .dark ? "zoo_night" : "zoo_day") {
                    Image(nsImage: zoo).resizable().scaledToFill()
                }
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    punch(at: context.date.timeIntervalSinceReferenceDate)
                }
                .offset(y: 12)
            }
            .frame(width: 520, height: 312)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            Text("Punch").font(.title).bold()
            Text("2025.7.26 – 2026.12.11").font(.callout).foregroundColor(.secondary)
            Text(settings.t("memorial"))
                .font(.title3)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            Spacer(minLength: 0)
        }
        .padding(8)
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in
            chooseMood()
        }
    }

    private func chooseMood() {
        let now = Date().timeIntervalSinceReferenceDate
        if now < moodUntil { return }
        mood = ["idle", "walk", "run", "eat", "sleep", "wave"].filter { $0 != mood }.randomElement() ?? "idle"
        facing = [6, 7, 0, 1, 2].randomElement() ?? 0
        moodUntil = now + Double.random(in: 4...7)
    }

    private func frameName(at time: Double) -> String {
        let toy = settings.toy != .off
        let suffix = toy ? "" : "solo"
        let name: String
        switch mood {
        case "walk": name = "\(toy ? "drag" : "solo")\(facing)_\(Int(time * 13) % 12)"
        case "run": name = "run\(suffix)\(facing)_\(Int(time * 16) % 8)"
        case "eat": name = "eatapple\(suffix)_\(Int(time * 5) % 8)"
        case "wave": name = "wave\(suffix)_\(Int(time * 9) % 8)"
        case "sleep": name = "sleep\(suffix)_\(Int(time * 1.6) % 4)"
        default:
            let blinking = time.truncatingRemainder(dividingBy: 3.4) < 0.16
            name = blinking ? "blink\(suffix)_0" : "\(toy ? "hug" : "look")0_\(Int(time * 1.6) % 4)"
        }
        return (settings.style == .cute ? "c_" : "") + name
    }

    @ViewBuilder
    private func punch(at time: Double) -> some View {
        if let image = frames.image(frameName(at: time)) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: 290, height: 290)
        } else {
            Color.clear
        }
    }
}

// MARK: - Cursor

struct CursorView: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section(settings.t("pointer")) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                    ForEach(PointerStyle.allCases) { style in
                        button(for: style)
                    }
                }
                Picker(settings.t("pointerSize"), selection: $settings.pointerSize) {
                    ForEach(pointerSizes) { choice in
                        Text(settings.t(choice.key)).tag(choice.width)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("Punch") {
                Picker(settings.t("style"), selection: $settings.style) {
                    ForEach(PunchStyle.allCases) { style in
                        Text(settings.t(style.rawValue)).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Picker(settings.t("size"), selection: $settings.width) {
                    ForEach(sizeChoices) { choice in
                        Text(settings.t(choice.key)).tag(choice.width)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
    }

    private func button(for style: PointerStyle) -> some View {
        Button {
            settings.pointer = style
        } label: {
            VStack(spacing: 6) {
                Image(nsImage: style.image(scale: 1.3))
                Text(settings.t(style.key)).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(Color.gray.opacity(0.16))
            .overlay(RoundedRectangle(cornerRadius: 9)
                .stroke(settings.pointer == style ? Color.accentColor : Color.clear, lineWidth: 2.5))
            .clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    private var loginBinding: Binding<Bool> {
        Binding(get: { settings.launchAtLogin }, set: { settings.setLaunchAtLogin($0) })
    }

    private func costume(_ holiday: Holiday) -> Binding<Bool> {
        Binding(get: { !settings.bareHolidays.contains(holiday.rawValue) },
                set: { wear in
                    if wear { settings.bareHolidays.remove(holiday.rawValue) }
                    else { settings.bareHolidays.insert(holiday.rawValue) }
                })
    }

    var body: some View {
        VStack(spacing: 0) {
            form
            UpdateBar(settings: settings)
        }
    }

    private var form: some View {
        Form {
            Section {
                Picker(settings.t("language"), selection: $settings.language) {
                    ForEach(Language.allCases) { language in
                        Text(language.nativeName).tag(language)
                    }
                }
                Picker(settings.t("appearance"), selection: $settings.appearance) {
                    ForEach(AppLook.allCases) { choice in
                        Text(settings.t(choice.key)).tag(choice)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("Punch") {
                Picker(settings.t("behaviour"), selection: $settings.behaviour) {
                    ForEach(Behaviour.allCases) { choice in
                        Text(settings.t(choice.key)).tag(choice)
                    }
                }
                Picker(settings.t("toy"), selection: $settings.toy) {
                    ForEach(ToyMode.allCases) { mode in
                        Text(settings.t(mode.key)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Toggle(settings.t("bucket"), isOn: $settings.bucket)
                Toggle(settings.t("gravity"), isOn: $settings.gravity)
                Toggle(isOn: $settings.wallpaper) {
                    Text(settings.t("wallpaper"))
                    Text(settings.t("wallpaperNote"))
                }
                Toggle(settings.t("outOfWay"), isOn: $settings.outOfWay)
                Toggle(settings.t("sounds"), isOn: $settings.sounds)
                Toggle(settings.t("pause"), isOn: $settings.paused)
            }
            Section(settings.t("holidays")) {
                Toggle(settings.t("festive"), isOn: $settings.festive)
                ForEach(Holiday.allCases.filter { $0.applies(language: settings.language) }) { holiday in
                    Toggle(isOn: costume(holiday)) { Text(settings.t(holiday.key)) }
                }
                Text(settings.t("holidayNote")).font(.callout).foregroundColor(.secondary)
            }
            Section {
                Toggle(settings.t("startup"), isOn: loginBinding)
                if let message = settings.loginMessage {
                    Text(settings.t(message)).font(.callout).foregroundColor(.secondary)
                }
                Button(settings.t("loginItems")) { settings.openLoginItems() }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About

struct AboutView: View {
    @ObservedObject var settings: AppSettings

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.13"
    }

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 160, height: 160)
            Text("Punch Cursor").font(.largeTitle).bold()
            Text("\(settings.t("version")) \(version)").foregroundColor(.secondary)
            Text("\(settings.t("author")): Kevin Hou").font(.title3)
            Text(settings.t("personal"))
                .font(.callout)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
