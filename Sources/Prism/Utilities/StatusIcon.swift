import AppKit

/// Dibuja el icono de plantilla de la barra de menús (un prisma con rayos).
enum StatusIcon {
    static func make(paused: Bool) -> NSImage {
        let size = NSSize(width: 20, height: 18)
        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return NSImage(size: size) }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.black.setStroke()
        NSColor.black.setFill()

        // Prisma
        let prism = NSBezierPath()
        prism.move(to: NSPoint(x: 10, y: 16))
        prism.line(to: NSPoint(x: 17.5, y: 3))
        prism.line(to: NSPoint(x: 2.5, y: 3))
        prism.close()
        prism.lineWidth = 1.6
        prism.lineJoinStyle = .round
        prism.stroke()

        if paused {
            for x in [8.0, 11.5] {
                NSBezierPath(roundedRect: NSRect(x: x, y: 5.5, width: 1.8, height: 5.5), xRadius: 0.9, yRadius: 0.9).fill()
            }
        } else {
            // Rayo de entrada
            let beam = NSBezierPath()
            beam.move(to: NSPoint(x: 0.5, y: 7.5))
            beam.line(to: NSPoint(x: 8.2, y: 9.2))
            beam.lineWidth = 1.4
            beam.lineCapStyle = .round
            beam.stroke()
            // Haz dispersado (relleno)
            let fan = NSBezierPath()
            fan.move(to: NSPoint(x: 9.2, y: 9.4))
            fan.line(to: NSPoint(x: 14.2, y: 10.4))
            fan.line(to: NSPoint(x: 13.0, y: 7.6))
            fan.close()
            fan.fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        let image = NSImage(size: size)
        image.addRepresentation(rep)
        image.isTemplate = true
        return image
    }

    /// Imagen pequeña para un elemento de menú.
    static func menuImage(for item: ClipItem) -> NSImage? {
        let side: CGFloat = 16
        if item.kind == .image, let data = item.thumbnailData, let image = NSImage(data: data) {
            return roundedThumb(image, side: side)
        }
        if item.kind == .color, let hex = item.colorHex, let c = HexColor.components(hex) {
            let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
                NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1).setFill()
                NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4).fill()
                NSColor.separatorColor.setStroke()
                NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4).stroke()
                return true
            }
            return image
        }
        let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        return NSImage(systemSymbolName: item.kind.symbol, accessibilityDescription: item.kind.label)?
            .withSymbolConfiguration(config)
    }

    private static func roundedThumb(_ image: NSImage, side: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3).addClip()
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
    }
}
