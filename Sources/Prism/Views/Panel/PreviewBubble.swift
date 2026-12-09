import AppKit
import SwiftUI
import Observation

/// Observable state for the appear animation.
/// (The content is passed through `rootView` so measuring is synchronous.)
@Observable
final class PreviewBubbleModel {
    var isShown = false
}

/// Preview bubble next to the popup menu (doesn't receive clicks).
///
/// The window size is ALWAYS computed from the SwiftUI content with
/// `NSHostingController.sizeThatFits(in:)` (fixed width, free height) before showing it.
final class PreviewBubbleController {
    static let width: CGFloat = 272
    static let gap: CGFloat = 8
    static let maxHeight: CGFloat = 420

    private let panel = PrismPanel(size: NSSize(width: PreviewBubbleController.width, height: 100),
                                   interactive: false)
    private let model = PreviewBubbleModel()
    private let hosting: NSHostingController<PreviewBubbleRoot>

    var isVisible: Bool { panel.isVisible }

    init() {
        hosting = NSHostingController(rootView: PreviewBubbleRoot(entry: nil, model: model))
        // We set the window size ourselves; the controller must not resize it.
        hosting.sizingOptions = []
        panel.contentViewController = hosting
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
    }

    /// Actual size the current content needs at the fixed width.
    private func measuredSize() -> NSSize {
        let fit = hosting.sizeThatFits(in: NSSize(width: Self.width, height: 10_000))
        return NSSize(width: Self.width, height: min(ceil(fit.height), Self.maxHeight))
    }

    /// - Parameters:
    ///   - anchor: frame of the popup menu (screen).
    ///   - rowTop: top edge of the selected row (screen coordinates).
    func show(entry: PanelEntry, besides anchor: NSRect, rowTop: CGFloat, visible: NSRect) {
        let wasVisible = panel.isVisible
        if !wasVisible { model.isShown = false }
        // Assigning rootView updates the content synchronously, so the measurement
        // matches the new item (not the previous one).
        hosting.rootView = PreviewBubbleRoot(entry: entry, model: model)

        let size = measuredSize()
        var x = anchor.maxX + Self.gap
        if x + size.width > visible.maxX - 4 { x = anchor.minX - Self.gap - size.width }
        x = max(visible.minX + 4, x)
        var y = rowTop - size.height
        y = min(max(y, visible.minY + 4), visible.maxY - size.height - 4)
        let frame = NSRect(origin: NSPoint(x: x, y: y), size: size)

        panel.setFrame(frame, display: false)
        hosting.view.frame = NSRect(origin: .zero, size: size)
        hosting.view.layoutSubtreeIfNeeded()
        panel.display()
        panel.invalidateShadow()
        if ProcessInfo.processInfo.environment["PRISM_DEBUG_BUBBLE"] != nil {
            Self.debugCheck(panel: panel, measured: size, hosting: hosting)
        }

        guard !wasVisible else { return }
        panel.alphaValue = 0
        panel.orderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
        withAnimation(.easeOut(duration: 0.15)) { model.isShown = true }
    }

    func hide() {
        guard panel.isVisible else { return }
        model.isShown = false
        panel.orderOut(nil)
    }

    /// Debug check: the window must be exactly the size the content asks for.
    private static func debugCheck(panel: NSPanel, measured: NSSize, hosting: NSHostingController<PreviewBubbleRoot>) {
        let content = panel.contentView?.frame.size ?? .zero
        let fitting = hosting.view.fittingSize
        let ok = abs(panel.frame.height - measured.height) < 0.5
            && abs(content.height - measured.height) < 0.5
            && abs(content.width - measured.width) < 0.5
        NSLog("Prism bubble: panel=\(panel.frame.size) content=\(content) measured=\(measured) fitting=\(fitting) \(ok ? "OK" : "MISMATCH")")
        assert(ok, "Bubble size doesn't match its content")
    }
}

struct PreviewBubbleRoot: View {
    let entry: PanelEntry?
    let model: PreviewBubbleModel

    var body: some View {
        Group {
            if let entry {
                PreviewBubbleView(entry: entry)
                    .scaleEffect(model.isShown ? 1 : 0.96, anchor: .topLeading)
            }
        }
        .frame(width: PreviewBubbleController.width, alignment: .topLeading)
    }
}

/// Bubble content: compact, left-aligned and anchored to the top.
struct PreviewBubbleView: View {
    let entry: PanelEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
            plainTextHint
        }
        .padding(11)
        .frame(width: PreviewBubbleController.width, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
        )
        .tint(Preferences.shared.accent.color)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 5) {
            switch entry {
            case .clip(let item):
                SourceAppIcon(bundleID: item.sourceBundleID, size: 13)
                Text(item.sourceAppName ?? item.kind.label)
                    .lineLimit(1)
                Spacer(minLength: 6)
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Preferences.shared.accent.color)
                }
                Text(RelativeTime.string(for: item.lastUsedAt))
            case .snippet(let snippet):
                Image(systemName: snippet.folder?.symbol ?? "folder")
                Text(snippet.folder?.name ?? String(localized: "Snippets")).lineLimit(1)
                Spacer(minLength: 6)
                Text("\(snippet.content.count) characters")
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Body

    @ViewBuilder
    private var content: some View {
        switch entry {
        case .snippet(let snippet):
            VStack(alignment: .leading, spacing: 4) {
                Text(snippet.title.isEmpty ? String(localized: "Untitled") : snippet.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                bodyText(snippet.content)
            }
        case .clip(let item) where item.isSensitive:
            sensitiveBody(item)
        case .clip(let item):
            switch item.kind {
            case .text, .richText:
                bodyText(item.text ?? "")
            case .link:
                linkBody(item)
            case .color:
                colorBody(item.colorHex ?? "#000000")
            case .image:
                imageBody(item)
            case .file:
                filesBody(item)
            }
        }
    }

    /// Secrets are never shown in clear: masked text plus a lock banner.
    private func sensitiveBody(_ item: ClipItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("Sensitive data hidden")
                    .font(.system(size: 11, weight: .semibold))
            } icon: {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(.secondary)
            Text(String((item.displayText ?? "").prefix(400)).trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            if let expiry = expiryText(for: item) {
                Text(expiry)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func expiryText(for item: ClipItem) -> String? {
        let minutes = Preferences.shared.sensitiveExpiryMinutes
        guard minutes > 0, !item.isPinned, Preferences.shared.detectSensitiveData else { return nil }
        let remaining = max(1, Int(ceil(item.sensitiveExpiry(minutes: minutes).timeIntervalSinceNow / 60)))
        return String(localized: "Deleted automatically in \(remaining) min")
    }

    /// "⌥↩ Paste as plain text" for formatted text.
    @ViewBuilder
    private var plainTextHint: some View {
        if case .clip(let item) = entry, item.kind == .richText, !Preferences.shared.alwaysPastePlainText {
            HStack(spacing: 4) {
                Text(verbatim: "⌥↩")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                Text("Paste as plain text")
                    .font(.system(size: 10))
            }
            .foregroundStyle(.tertiary)
        }
    }

    private func bodyText(_ text: String) -> some View {
        Text(String(text.prefix(1200)).trimmingCharacters(in: .whitespacesAndNewlines))
            .font(.system(size: 12))
            .lineSpacing(1.5)
            .lineLimit(8)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func linkBody(_ item: ClipItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: "globe")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ClipKind.link.tint)
                Text(item.url?.host() ?? String(localized: "Link"))
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            Text(item.text ?? "")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func colorBody(_ hex: String) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(HexColor.color(hex))
                .frame(width: 44, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
            VStack(alignment: .leading, spacing: 2) {
                Text(hex)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                Text(HexColor.rgbString(hex))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func imageBody(_ item: ClipItem) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if let data = item.thumbnailData, let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 240, maxHeight: 160, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            Text("\(item.imageWidth) × \(item.imageHeight) px"
                 + (item.imageData.map { " · " + ImageUtils.byteString($0.count) } ?? ""))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private func filesBody(_ item: ClipItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(item.filePaths.prefix(4), id: \.self) { path in
                HStack(spacing: 7) {
                    Image(nsImage: AppIconCache.shared.fileIcon(for: path))
                        .resizable()
                        .frame(width: 22, height: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        Text((path as NSString).lastPathComponent)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text((path as NSString).deletingLastPathComponent)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 0)
                }
            }
            if item.filePaths.count > 4 {
                Text("and \(item.filePaths.count - 4) more…")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }
}
