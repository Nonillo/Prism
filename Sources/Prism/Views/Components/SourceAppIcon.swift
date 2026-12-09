import SwiftUI
import AppKit

/// Icono de la app de origen.
struct SourceAppIcon: View {
    let bundleID: String?
    var size: CGFloat = 14

    var body: some View {
        if let icon = AppIconCache.shared.icon(for: bundleID) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "app.dashed")
                .font(.system(size: size * 0.8))
                .foregroundStyle(.tertiary)
                .frame(width: size, height: size)
        }
    }
}
