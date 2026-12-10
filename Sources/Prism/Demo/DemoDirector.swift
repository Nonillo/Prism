#if PRISM_DEMO
// Demo mode: compiled only into the screenshot build (`PRISM_DEMO_BUILD=1 ./build.sh`, which
// passes -DPRISM_DEMO). Release builds contain none of this code.
//
// The demo app keeps a fictional history in memory, never reads or writes the clipboard, the
// real store, the Keychain or Prism's preferences, registers no global shortcuts and shows no
// menu bar icon. A "director" lays out Prism's real views on a generated backdrop inside one
// borderless "stage" window so Liquid Glass refracts our gradient (never the user's desktop),
// and advances scripted steps on SIGUSR1 so GIF frames can be captured one by one.
import AppKit
import SwiftUI
import Observation

@Observable
final class DemoDirector {
    static let shared = DemoDirector()
    /// Screenshots show the normal state, with Accessibility granted.
    nonisolated(unsafe) static var showsGrantedAccess = true

    // MARK: Stage state (read by DemoStageView)

    var stageSize = CGSize(width: 520, height: 620)
    var panelOrigin: CGPoint? = CGPoint(x: 104, y: 40)
    var bubbleEntry: PanelEntry?
    var hud: (text: String, symbol: String, origin: CGPoint)?
    var keycap: (text: String, origin: CGPoint)?
    var showMenuBar = false
    var menuBarCount: Int?
    var form: DemoForm?
    var editor: DemoEditor?

    @ObservationIgnored let panelModel = PanelViewModel()
    @ObservationIgnored private(set) var recordShortcut = false
    @ObservationIgnored private var steps: [(hold: Double, apply: () -> Void)] = []
    @ObservationIgnored private var stepIndex = 0
    @ObservationIgnored private var window: NSWindow?
    @ObservationIgnored private var signalSource: DispatchSourceSignal?

    private init() {}

    private var scene: String {
        ProcessInfo.processInfo.environment["PRISM_DEMO_SCENE"] ?? "hero"
    }

    // MARK: Run

    func run() {
        if ProcessInfo.processInfo.environment["PRISM_DEMO_APPEARANCE"] == "dark" {
            NSApp.appearance = NSAppearance(named: .darkAqua)
        } else {
            NSApp.appearance = NSAppearance(named: .aqua)
        }
        Preferences.shared.hasCompletedOnboarding = true
        DemoSeed.seed()
        configure(scene)

        let source = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main)
        signal(SIGUSR1, SIG_IGN)
        source.setEventHandler { MainActor.assumeIsolated { DemoDirector.shared.advance() } }
        source.resume()
        signalSource = source

        Task {
            try? await Task.sleep(for: .seconds(1.2))
            NSLog("DEMO_READY steps=\(steps.count) hold=\(steps.first?.hold ?? 1)")
        }
    }

    private func advance() {
        guard stepIndex + 1 < steps.count else { NSLog("DEMO_END"); return }
        stepIndex += 1
        withAnimation(.easeOut(duration: 0.18)) { steps[stepIndex].apply() }
        NSLog("DEMO_STEP \(stepIndex) hold=\(steps[stepIndex].hold)")
    }

    // MARK: Scenes

    private func configure(_ scene: String) {
        let model = panelModel
        model.prepareForOpen()
        switch scene {
        case "settings", "recorder", "appearance":
            recordShortcut = scene == "recorder"
            // The Settings window's material blurs whatever sits behind it, so put the
            // backdrop there first: the capture must never pick up the user's own windows.
            stageSize = CGSize(width: 1200, height: 1000)
            panelOrigin = nil
            showStage(level: .normal)
            AppDelegate.shared?.openSettings(scene == "appearance" ? .appearance : .general)
            Task { [self] in
                try? await Task.sleep(for: .seconds(0.4))
                guard let stage = window,
                      let settings = NSApp.windows.first(where: { $0 !== stage && $0.isVisible && $0.canBecomeMain })
                else { return }
                let screen = Self.captureScreen.visibleFrame
                // Tall enough to show the Paste Stack section too.
                settings.setContentSize(NSSize(width: settings.contentLayoutRect.width,
                                               height: max(600, min(screen.height - 140, 780))))
                settings.setFrameOrigin(NSPoint(x: screen.midX - settings.frame.width / 2,
                                                y: screen.midY - settings.frame.height / 2))
                let frame = settings.frame.insetBy(dx: -200, dy: -100)
                stageSize = frame.size
                stage.setFrame(frame, display: true)
                stage.order(.below, relativeTo: settings.windowNumber)
                Self.forceActivate() // controls in an inactive app render dimmed
                settings.makeKeyAndOrderFront(nil)
                try? await Task.sleep(for: .seconds(0.4))
                if !NSApp.isActive { Self.forceActivate() }
                settings.makeKeyAndOrderFront(nil)
                NSLog("DEMO_ACTIVE \(NSApp.isActive)")
            }
            steps = [(1, {})]
            return
        case "hero":
            stageSize = CGSize(width: 1040, height: 640)
            panelOrigin = CGPoint(x: 210, y: 64)
            select { $0.text?.hasPrefix("struct Greeting") == true }
            steps = [(1, { [self] in bubbleEntry = model.selectedEntry })]
        case "popup":
            stageSize = CGSize(width: 520, height: 620)
            select { $0.text?.hasPrefix("struct Greeting") == true }
            steps = [(1, {})]
        case "actions":
            stageSize = CGSize(width: 520, height: 640)
            select { $0.text?.hasPrefix("{\"name\"") == true }
            steps = [(1, { model.toggleActions() })]
        case "sensitive":
            stageSize = CGSize(width: 780, height: 600)
            panelOrigin = CGPoint(x: 90, y: 40)
            select { $0.isSensitive }
            steps = [(1, { [self] in bubbleEntry = model.selectedEntry })]
        case "stack":
            stageSize = CGSize(width: 680, height: 560)
            showMenuBar = true
            panelOrigin = CGPoint(x: 70, y: 70)
            fillStack()
            menuBarCount = PasteStack.shared.count
            model.selectedID = model.rows.first { row in
                if case .stackItem(_, position: 1) = row { return true }
                return false
            }?.id
            steps = [(1, { [self] in
                hud = (String(localized: "\(2) left"), "square.stack.3d.up", CGPoint(x: 430, y: 330))
            })]
        case "gif-search":
            stageSize = CGSize(width: 520, height: 600)
            var list: [(Double, () -> Void)] = [(1.0, {})]
            for word in ["swift", "#"] {
                for i in 1...word.count {
                    let prefix = String(word.prefix(i))
                    list.append((0.22, { model.query = prefix }))
                }
                list[list.count - 1].0 = 1.6
                list.append((0.5, { model.query = "" }))
            }
            list.append((0.22, { model.query = "g" }))
            list.append((0.22, { model.query = "gi" }))
            list.append((0.22, { model.query = "git" }))
            list.append((1.8, { model.query = "github" }))
            steps = list
        case "gif-json":
            stageSize = CGSize(width: 1000, height: 600)
            panelOrigin = CGPoint(x: 48, y: 48)
            select { $0.text?.hasPrefix("{\"name\"") == true }
            editor = DemoEditor(title: "config.json", text: "")
            let json = model.selectedEntry.flatMap { entry -> String? in
                if case .clip(let item) = entry { return item.text }
                return nil
            } ?? "{}"
            steps = [
                (1.2, {}),
                (0.7, { [self] in keycap = ("⌘K", CGPoint(x: 420, y: 520)) }),
                (1.3, { [self] in model.toggleActions(); keycap = nil }),
                (0.7, { [self] in keycap = ("↩", CGPoint(x: 420, y: 520)) }),
                (2.6, { [self] in
                    model.closeActions()
                    panelOrigin = nil
                    keycap = nil
                    editor?.text = Transform.prettyJSON(json) ?? json
                    hud = (String(localized: "Format JSON"), "curlybraces", CGPoint(x: 560, y: 500))
                })
            ]
        case "gif-stack":
            stageSize = CGSize(width: 1000, height: 520)
            showMenuBar = true
            panelOrigin = nil
            form = DemoForm()
            buildStackSteps()
        default:
            steps = [(1, {})]
        }
        showStage()
        steps.first?.apply()
    }

    private func select(_ predicate: (ClipItem) -> Bool) {
        let row = panelModel.rows.first { row in
            if case .clip(let item)? = row.entry { return predicate(item) }
            return false
        }
        panelModel.selectedID = row?.id
    }

    private func fillStack() {
        PasteStack.shared.demoActivate()
        for (text, sensitive) in [("Ada Lovelace", false), ("ada@example.com", false),
                                  ("DEPLOY_KEY=" + DemoSeed.fakeToken, true)] {
            var clip = CapturedClip(kind: .text, hash: "", text: text)
            clip.isSensitive = sensitive
            PasteStack.shared.collect(clip)
        }
    }

    private func buildStackSteps() {
        let source = DemoForm.values
        let keyPoint = CGPoint(x: 440, y: 440)
        var list: [(Double, () -> Void)] = [(1.2, {})]
        list.append((2.2, { [self] in
            PasteStack.shared.demoActivate()
            menuBarCount = 0
            keycap = ("⌃⇧C", keyPoint)
            let paste = Preferences.shared.stackPasteHotKey.display
            hud = (String(localized: "Paste Stack on: copy items, then press \(paste) to paste them in order"),
                   "square.stack.3d.up", CGPoint(x: 300, y: 60))
        }))
        for (i, value) in source.enumerated() {
            list.append((0.75, { [self] in
                hud = nil
                form?.copied = i
                keycap = ("⌘C", keyPoint)
                PasteStack.shared.collect(CapturedClip(kind: .text, hash: "", text: value))
                menuBarCount = PasteStack.shared.count
            }))
        }
        list.append((0.8, { [self] in form?.copied = nil; keycap = nil; form?.focused = 0 }))
        for i in source.indices {
            list.append((0.45, { [self] in form?.focused = i; keycap = nil }))
            list.append((i == source.count - 1 ? 2.6 : 0.9, { [self] in
                keycap = ("⌃⌘V", keyPoint)
                if let item = PasteStack.shared.demoPopNext() { form?.filled[i] = item.text ?? "" }
                let left = PasteStack.shared.count
                let fieldPoint = CGPoint(x: 760, y: 150 + CGFloat(i) * 62)
                if left == 0 {
                    PasteStack.shared.stop(.finished)
                    HUDController.shared.hide()
                    menuBarCount = nil
                    hud = (String(localized: "Last item pasted · Paste Stack finished"), "checkmark.circle",
                           CGPoint(x: 560, y: 425))
                    form?.focused = nil
                } else {
                    menuBarCount = left
                    hud = (String(localized: "\(left) left"), "square.stack.3d.up", fieldPoint)
                }
            }))
        }
        steps = list
    }

    // MARK: Stage window

    /// The sharpest display, so captures come out @2x even with a 1x monitor attached.
    private static var captureScreen: NSScreen {
        NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    /// `NSApp.activate()` is cooperative and is refused while another app is frontmost;
    /// the Settings shots need a really active app, so use the older forcing call.
    private static func forceActivate() {
        let selector = NSSelectorFromString("activateIgnoringOtherApps:")
        guard let method = NSApp.method(for: selector) else { return }
        typealias Activate = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(method, to: Activate.self)(NSApp, selector, true)
    }

    private func showStage(level: NSWindow.Level = .floating) {
        let screen = Self.captureScreen.visibleFrame
        let frame = NSRect(x: screen.midX - stageSize.width / 2, y: screen.midY - stageSize.height / 2,
                           width: stageSize.width, height: stageSize.height)
        let window = DemoStageWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.title = "PrismDemoStage"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true // the pointer must not change the selection mid-shot
        window.level = level
        window.contentView = NSHostingView(rootView: DemoStageView(director: self))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        self.window = window
    }
}

private final class DemoStageWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

// MARK: - Fictional form / editor

struct DemoForm {
    static let labels = ["Name", "Email", "Phone", "City"]
    static let values = ["Ada Lovelace", "ada@example.com", "+44 20 7946 0958", "London"]
    var filled = Array(repeating: "", count: values.count)
    var copied: Int?
    var focused: Int?
}

struct DemoEditor {
    var title: String
    var text: String
}

// MARK: - Stage view

struct DemoStageView: View {
    @Bindable var director: DemoDirector
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let model = director.panelModel
        ZStack(alignment: .topLeading) {
            DemoBackdrop()

            if director.showMenuBar { menuBar }
            if let form = director.form { formViews(form) }
            if let editor = director.editor { editorView(editor) }

            if let origin = director.panelOrigin {
                let height = min(model.preferredHeight(for: model.rows), director.stageSize.height - origin.y - 30)
                PanelView(model: model)
                    .frame(width: PanelController.width, height: height)
                    .shadow(color: .black.opacity(0.28), radius: 24, y: 12)
                    .offset(x: origin.x, y: origin.y)
                if let entry = director.bubbleEntry {
                    PreviewBubbleView(entry: entry)
                        .shadow(color: .black.opacity(0.22), radius: 18, y: 8)
                        .offset(x: origin.x + PanelController.width + PreviewBubbleController.gap,
                                y: origin.y + max(0, model.selectedRowFrame.minY))
                }
            }

            if let hud = director.hud {
                HUDView(message: hud.text, symbol: hud.symbol)
                    .fixedSize()
                    .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                    .offset(x: hud.origin.x, y: hud.origin.y)
                    .transition(.opacity)
            }
            if let keycap = director.keycap {
                Text(verbatim: keycap.text)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
                    .offset(x: keycap.origin.x, y: keycap.origin.y)
                    .transition(.opacity)
            }
        }
        // Square and fully opaque: captures have no alpha edges to fringe.
        .frame(width: director.stageSize.width, height: director.stageSize.height, alignment: .topLeading)
        .clipped()
    }

    private var menuBar: some View {
        HStack(spacing: 14) {
            Spacer()
            HStack(spacing: 3) {
                Image(nsImage: StatusIcon.make(paused: false))
                    .renderingMode(.template)
                if let count = director.menuBarCount {
                    Text(verbatim: "\(count)")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 5).fill(.primary.opacity(director.menuBarCount == nil ? 0 : 0.12)))
            Image(systemName: "wifi").font(.system(size: 13, weight: .medium))
            Image(systemName: "battery.75percent").font(.system(size: 15))
            Text(verbatim: "Fri 9:41").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .frame(width: director.stageSize.width, height: 30)
        .background(.ultraThinMaterial)
    }

    private func card<Content: View>(_ title: String, width: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: title).font(.system(size: 15, weight: .semibold))
            content()
        }
        .padding(22)
        .frame(width: width, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color(nsColor: .windowBackgroundColor).opacity(0.55)))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 10)
    }

    @ViewBuilder
    private func formViews(_ form: DemoForm) -> some View {
        card("Contact card", width: 340) {
            ForEach(DemoForm.labels.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: DemoForm.labels[i]).font(.system(size: 11)).foregroundStyle(.secondary)
                    Text(verbatim: DemoForm.values[i])
                        .font(.system(size: 14))
                        .padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: 4)
                            .fill(form.copied == i ? Color.accentColor.opacity(0.35) : .clear))
                }
                .frame(height: 44, alignment: .leading)
            }
        }
        .offset(x: 70, y: 110)

        card("New Contact", width: 380) {
            ForEach(DemoForm.labels.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: DemoForm.labels[i]).font(.system(size: 11)).foregroundStyle(.secondary)
                    HStack(spacing: 1) {
                        Text(verbatim: form.filled[i]).font(.system(size: 14))
                        if form.focused == i {
                            Rectangle().fill(Color.accentColor).frame(width: 1.5, height: 16)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 28)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(form.focused == i ? Color.accentColor : .primary.opacity(0.15),
                                      lineWidth: form.focused == i ? 2.5 : 0.5))
                }
                .frame(height: 48, alignment: .leading)
            }
        }
        .offset(x: 540, y: 90)
    }

    private func editorView(_ editor: DemoEditor) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 11, height: 11) }
                Spacer()
                Text(verbatim: editor.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            Divider()
            HStack(alignment: .top, spacing: 0) {
                Text(editor.text.isEmpty ? "" : editor.text)
                    .font(.system(size: 13, design: .monospaced))
                    .lineSpacing(3)
                if editor.text.isEmpty {
                    Rectangle().fill(Color.accentColor).frame(width: 1.5, height: 17)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
            Spacer(minLength: 0)
        }
        .frame(width: 460, height: 440)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(nsColor: .textBackgroundColor)))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 22, y: 10)
        .offset(x: 470, y: 70)
    }
}

/// Generated wallpaper in Prism's colors.
struct DemoBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        ZStack {
            LinearGradient(colors: dark
                           ? [Color(red: 0.10, green: 0.08, blue: 0.26), Color(red: 0.16, green: 0.10, blue: 0.38), Color(red: 0.02, green: 0.22, blue: 0.27)]
                           : [Color(red: 0.62, green: 0.58, blue: 1.0), Color(red: 0.47, green: 0.42, blue: 0.96), Color(red: 0.30, green: 0.80, blue: 0.78)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color(red: 0.42, green: 0.36, blue: 0.98).opacity(dark ? 0.55 : 0.6))
                .frame(width: 520).blur(radius: 90).offset(x: -260, y: -180)
            Circle().fill(Color(red: 0.18, green: 0.83, blue: 0.75).opacity(dark ? 0.35 : 0.55))
                .frame(width: 460).blur(radius: 100).offset(x: 300, y: 220)
            Circle().fill(Color(red: 1.0, green: 0.42, blue: 0.62).opacity(dark ? 0.25 : 0.35))
                .frame(width: 380).blur(radius: 110).offset(x: 260, y: -240)
        }
    }
}

// MARK: - Fictional history

enum DemoSeed {
    /// Clearly fake, but shaped like a GitHub token so the detector masks it.
    static let fakeToken = "ghp_" + "DEMO0fake0TOKEN0not0real0EXAMPLE0a3f"

    static func seed() {
        let store = DataStore.shared
        let swift = """
        struct Greeting: View {
            let name: String

            var body: some View {
                Text("Hello, \\(name)!")
                    .font(.title.bold())
                    .foregroundStyle(.tint)
            }
        }
        """
        let json = #"{"name":"Prism","version":"1.1.0","features":["paste stack","quick actions","encrypted history"],"platform":"macOS 26","license":"MIT"}"#
        let rtf = #"{\rtf1\ansi{\fonttbl\f0 Helvetica;}\f0\b Design review\b0  moved to Thursday 10:00 — bring the icon explorations.}"#

        // Oldest first; `minutesAgo` gives natural relative times.
        var clips: [(CapturedClip, String, Int)] = []
        func add(_ clip: CapturedClip, _ bundle: String, _ minutesAgo: Int) { clips.append((clip, bundle, minutesAgo)) }

        add(CapturedClip(kind: .file, hash: "", filePaths: ["/Applications/Safari.app"]), "com.apple.finder", 190)
        add(CapturedClip(kind: .text, hash: "", text: "Grocery list: oat milk, lemons, sourdough, basil"), "com.apple.Notes", 150)
        add(CapturedClip(kind: .link, hash: "", text: "https://www.apple.com/macos/"), "com.apple.Safari", 120)
        add(CapturedClip(kind: .color, hash: "", text: "#2DD4BF", colorHex: "#2DD4BF"), "com.apple.dt.Xcode", 95)
        add(CapturedClip(kind: .color, hash: "", text: "#FF6A3D", colorHex: "#FF6A3D"), "com.apple.dt.Xcode", 80)
        add(CapturedClip(kind: .richText, hash: "", text: "Design review moved to Thursday 10:00 — bring the icon explorations.",
                         rtfData: Data(rtf.utf8)), "com.apple.mail", 64)
        add(imageClip(), "com.apple.finder", 41)
        add(CapturedClip(kind: .text, hash: "", text: "GITHUB_TOKEN=" + fakeToken), "com.apple.Terminal", 4)
        add(CapturedClip(kind: .text, hash: "", text: json), "com.apple.Safari", 3)
        add(CapturedClip(kind: .link, hash: "", text: "https://github.com/Nonillo/Prism"), "com.apple.Safari", 2)
        add(CapturedClip(kind: .text, hash: "", text: swift), "com.apple.dt.Xcode", 1)
        add(CapturedClip(kind: .color, hash: "", text: "#6B5CF6", colorHex: "#6B5CF6"), "com.apple.dt.Xcode", 300)

        for (i, entry) in clips.enumerated() {
            var clip = entry.0
            clip.hash = "demo-\(i)"
            clip.sourceBundleID = entry.1
            clip.sourceAppName = NSWorkspace.shared.urlForApplication(withBundleIdentifier: entry.1)
                .map { FileManager.default.displayName(atPath: $0.path) }
            if let text = clip.text, clip.kind == .text, SensitiveDataDetector.containsSensitiveData(text) {
                clip.isSensitive = true
            }
            store.record(clip)
        }
        let now = Date.now
        for (i, entry) in clips.enumerated() {
            guard let item = store.items.first(where: { $0.contentHash == "demo-\(i)" }) else { continue }
            item.lastUsedAt = now.addingTimeInterval(-Double(entry.2) * 60)
            item.createdAt = item.lastUsedAt
        }
        store.save()
        store.reloadItems()
        for item in store.items where item.colorHex == "#6B5CF6" || item.text == "https://github.com/Nonillo/Prism" {
            store.togglePin(item)
        }
    }

    /// A gradient "screenshot" image.
    private static func imageClip() -> CapturedClip {
        func png(_ size: NSSize) -> Data {
            let image = NSImage(size: size, flipped: false) { rect in
                NSGradient(colors: [NSColor(red: 0.42, green: 0.36, blue: 0.98, alpha: 1),
                                    NSColor(red: 0.98, green: 0.42, blue: 0.62, alpha: 1),
                                    NSColor(red: 0.18, green: 0.83, blue: 0.75, alpha: 1)])?
                    .draw(in: rect, angle: -35)
                NSColor.white.withAlphaComponent(0.85).setFill()
                let w = rect.width * 0.18
                let path = NSBezierPath()
                path.move(to: NSPoint(x: rect.midX, y: rect.midY + w))
                path.line(to: NSPoint(x: rect.midX + w, y: rect.midY - w * 0.8))
                path.line(to: NSPoint(x: rect.midX - w, y: rect.midY - w * 0.8))
                path.close()
                path.fill()
                return true
            }
            guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                  let data = rep.representation(using: .png, properties: [:]) else { return Data() }
            return data
        }
        var clip = CapturedClip(kind: .image, hash: "")
        clip.imageData = png(NSSize(width: 800, height: 500))
        clip.thumbnailData = png(NSSize(width: 96, height: 60))
        clip.imageUTType = NSPasteboard.PasteboardType.png.rawValue
        clip.imageSize = .init(width: 800, height: 500)
        return clip
    }
}
#endif
