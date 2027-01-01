import SwiftUI

struct RootView: View {
    @ObservedObject var settings: AppSettings
    let frames: Frames

    var body: some View {
        TabView(selection: $settings.tab) {
            GuideView(settings: settings, frames: frames)
                .tabItem { Text(settings.t("tabGuide")) }
                .tag(WindowTab.guide)
            CursorView(settings: settings, frames: frames)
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
    @ObservedObject private var feelings = Mood.shared
    @Environment(\.colorScheme) private var scheme

    @State private var mood = "idle"
    @State private var facing = 0
    @State private var moodUntil = 0.0

    private var holiday: Holiday? { Holiday.today(language: settings.language) }

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                if let zoo = frames.image(scheme == .dark ? "zoo_night" : "zoo_day") {
                    Image(nsImage: zoo).resizable().scaledToFill()
                }
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    punch(at: context.date.timeIntervalSinceReferenceDate)
                }
                .offset(y: 10)
            }
            .frame(width: 480, height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            Text("Punch").font(.title).bold()
            Text("2025.7.26 – 2026.12.11").font(.callout).foregroundColor(.secondary)
            Text(settings.t("memorial"))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            if let today = holiday {                    // only there on the day itself
                Toggle(isOn: surprise(today)) {
                    Text("\(settings.t("holidayToggle")) · \(settings.t(today.key))")
                }
                .toggleStyle(.switch)
            }
            VStack(spacing: 6) {
                bar("affection", feelings.affection, .pink)
                bar("happiness", feelings.happiness, .orange)
                bar("fullness", feelings.fullness, .green)
            }
            .frame(width: 320)
            Spacer(minLength: 0)
        }
        .padding(8)
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in
            chooseMood()
        }
    }

    private func bar(_ key: String, _ value: Int, _ colour: Color) -> some View {
        HStack(spacing: 10) {
            Text(settings.t(key)).font(.callout).frame(width: 80, alignment: .leading)
            ProgressView(value: Double(value), total: 100).tint(colour)
            Text("\(value)%").font(.callout).monospacedDigit().frame(width: 42, alignment: .trailing)
        }
    }

    private func surprise(_ today: Holiday) -> Binding<Bool> {
        Binding(get: { settings.holidayOff != today.occasion },
                set: { settings.holidayOff = $0 ? "" : today.occasion })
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
        case "walk": name = "\(toy ? "drag" : "solo")\(facing)_\(Int(time * 17) % 16)"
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
        let name = frameName(at: time)
        let side: CGFloat = 245
        if let image = frames.image(name) {
            ZStack {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: side, height: side)
                if let today = holiday, settings.holidayOff != today.occasion,
                   let hat = frames.image(today.hat), let anchor = frames.anchors[name] {
                    Image(nsImage: hat)
                        .resizable()
                        .frame(width: side * 0.36, height: side * 0.36)
                        .rotationEffect(.degrees(-anchor[2]), anchor: UnitPoint(x: 0.5, y: 196.0 / 256))
                        .offset(x: side * (CGFloat(anchor[0]) - 0.5),
                                y: side * (CGFloat(anchor[1]) - 0.5) - side * 0.36 * (196.0 / 256 - 0.5))
                }
            }
        } else {
            Color.clear
        }
    }
}

// MARK: - Cursor

struct CursorView: View {
    @ObservedObject var settings: AppSettings
    let frames: Frames

    var body: some View {
        VStack(spacing: 8) {
            preview
            Form {
                Section(settings.t("pointer")) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                        ForEach(PointerStyle.allCases) { style in
                            button(for: style)
                        }
                    }
                }
                Section(settings.t("pointerSize")) {
                    size($settings.pointerSize, from: pointerSizes.first?.width ?? 0.85,
                         to: pointerSizes.last?.width ?? 1.9)
                }
                Section(settings.t("style")) {
                    HStack(spacing: 14) {
                        ForEach(PunchStyle.allCases) { style in
                            face(for: style)
                        }
                    }
                }
                Section(settings.t("size")) {
                    size($settings.width, from: sizeChoices.first?.width ?? 120, to: sizeChoices.last?.width ?? 380)
                }
            }
            .formStyle(.grouped)
        }
    }

    /// Your pointer and your Punch, at the size they will be.
    private var preview: some View {
        HStack(spacing: 0) {
            VStack {
                Spacer()
                Image(nsImage: settings.pointer.image(scale: CGFloat(settings.pointerSize)))
                Spacer()
                Text(settings.t("pointer")).font(.caption).foregroundColor(.secondary)
            }
            .frame(width: 170)
            Divider()
            VStack(spacing: 0) {
                TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
                    still(at: context.date.timeIntervalSinceReferenceDate)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                Text("Punch").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
        .frame(height: 240)
        .background(Color.gray.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private func still(at time: Double) -> some View {
        let name = (settings.style == .cute ? "c_" : "")
            + (settings.toy == .off ? "look" : "hug") + "0_\(Int(time * 1.6) % 4)"
        if let image = frames.image(name) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: CGFloat(settings.width), height: CGFloat(settings.width))
        }
    }

    private func size(_ value: Binding<Double>, from low: Double, to high: Double) -> some View {
        Slider(value: value, in: low...high) {
            EmptyView()
        } minimumValueLabel: {
            Image(systemName: "circle.fill").font(.system(size: 6))
        } maximumValueLabel: {
            Image(systemName: "circle.fill").font(.system(size: 16))
        }
        .labelsHidden()
    }

    private func face(for style: PunchStyle) -> some View {
        Button {
            settings.style = style
        } label: {
            VStack(spacing: 6) {
                if let image = frames.image(style == .cute ? "face_cute" : "face_real") {
                    Image(nsImage: image).resizable().frame(width: 96, height: 96)
                }
                Text(settings.t(style.rawValue))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.gray.opacity(0.16))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(settings.style == style ? Color.accentColor : Color.clear, lineWidth: 3))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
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
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0"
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
