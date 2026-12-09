import AppKit
import SwiftUI
import Observation

/// Estado observable de la animación de entrada.
/// (El contenido se pasa por `rootView` para que la medición sea síncrona.)
@Observable
final class PreviewBubbleModel {
    var isShown = false
}

/// Burbuja de vista previa junto al menú emergente (no recibe clics).
///
/// El tamaño de la ventana se calcula SIEMPRE a partir del contenido SwiftUI con
/// `NSHostingController.sizeThatFits(in:)` (ancho fijo, alto libre) antes de mostrarla.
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
        // Nosotros fijamos el tamaño de la ventana; el controlador no debe redimensionarla.
        hosting.sizingOptions = []
        panel.contentViewController = hosting
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
    }

    /// Tamaño real que necesita el contenido actual con el ancho fijo.
    private func measuredSize() -> NSSize {
        let fit = hosting.sizeThatFits(in: NSSize(width: Self.width, height: 10_000))
        return NSSize(width: Self.width, height: min(ceil(fit.height), Self.maxHeight))
    }

    /// - Parameters:
    ///   - anchor: marco del menú emergente (pantalla).
    ///   - rowTop: borde superior de la fila seleccionada (coordenadas de pantalla).
    func show(entry: PanelEntry, besides anchor: NSRect, rowTop: CGFloat, visible: NSRect) {
        let wasVisible = panel.isVisible
        if !wasVisible { model.isShown = false }
        // Asignar rootView actualiza el contenido de forma síncrona, así la medición
        // corresponde al elemento nuevo (no al anterior).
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

    /// Comprobación de depuración: la ventana debe medir exactamente lo que pide el contenido.
    private static func debugCheck(panel: NSPanel, measured: NSSize, hosting: NSHostingController<PreviewBubbleRoot>) {
        let content = panel.contentView?.frame.size ?? .zero
        let fitting = hosting.view.fittingSize
        let ok = abs(panel.frame.height - measured.height) < 0.5
            && abs(content.height - measured.height) < 0.5
            && abs(content.width - measured.width) < 0.5
        NSLog("Prism bubble: panel=\(panel.frame.size) content=\(content) measured=\(measured) fitting=\(fitting) \(ok ? "OK" : "MISMATCH")")
        assert(ok, "El tamaño de la burbuja no coincide con su contenido")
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

/// Contenido de la burbuja: compacto, alineado a la izquierda y anclado arriba.
struct PreviewBubbleView: View {
    let entry: PanelEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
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

    // MARK: Cabecera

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
                Text(snippet.folder?.name ?? "Snippets").lineLimit(1)
                Spacer(minLength: 6)
                Text("\(snippet.content.count) caracteres")
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Cuerpo

    @ViewBuilder
    private var content: some View {
        switch entry {
        case .snippet(let snippet):
            VStack(alignment: .leading, spacing: 4) {
                Text(snippet.title.isEmpty ? "Sin título" : snippet.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                bodyText(snippet.content)
            }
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
                Text(item.url?.host() ?? "Enlace")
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
                Text("y \(item.filePaths.count - 4) más…")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }
}
