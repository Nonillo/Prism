// Genera el fondo del DMG de Prism (660×420 pt, @1x y @2x).
// Uso: swift Tools/make-dmg-background.swift <salida-1x.png> <salida-2x.png>
// Posiciones de iconos (Finder, origen arriba-izquierda): app (170, 200) · Aplicaciones (490, 200)
import AppKit
import CoreGraphics
import CoreText

let W: CGFloat = 660, H: CGFloat = 420

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func drawText(_ ctx: CGContext, _ text: String, size: CGFloat, weight: NSFont.Weight, color: CGColor, centerX: CGFloat, baselineY: CGFloat) {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color)!])
    let line = CTLineCreateWithAttributedString(attr)
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    ctx.textPosition = CGPoint(x: centerX - CGFloat(width) / 2, y: baselineY)
    CTLineDraw(line, ctx)
}

func render(scale: CGFloat) -> Data? {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(data: nil, width: Int(W * scale), height: Int(H * scale), bitsPerComponent: 8,
                              bytesPerRow: 0, space: space,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.scaleBy(x: scale, y: scale)

    // Fondo claro con un toque violeta
    let bg = CGGradient(colorsSpace: space, colors: [rgb(0.97, 0.96, 1.0), rgb(0.91, 0.90, 0.98)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])
    let glow = CGGradient(colorsSpace: space, colors: [rgb(0.62, 0.50, 1.0, 0.18), rgb(0.62, 0.50, 1.0, 0)] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: W / 2, y: H - 200), startRadius: 0,
                           endCenter: CGPoint(x: W / 2, y: H - 200), endRadius: 300, options: [])

    // Flecha con degradado espectral entre los dos iconos (y = 200 desde arriba)
    let y = H - 200
    let x0: CGFloat = 255, x1: CGFloat = 405
    let arrow = CGMutablePath()
    arrow.move(to: CGPoint(x: x0, y: y - 5))
    arrow.addLine(to: CGPoint(x: x1 - 22, y: y - 5))
    arrow.addLine(to: CGPoint(x: x1 - 22, y: y - 15))
    arrow.addLine(to: CGPoint(x: x1, y: y))
    arrow.addLine(to: CGPoint(x: x1 - 22, y: y + 15))
    arrow.addLine(to: CGPoint(x: x1 - 22, y: y + 5))
    arrow.addLine(to: CGPoint(x: x0, y: y + 5))
    arrow.closeSubpath()
    ctx.saveGState()
    ctx.addPath(arrow)
    ctx.clip()
    let spectrum = CGGradient(colorsSpace: space,
                              colors: [rgb(0.35, 0.55, 1.0), rgb(0.62, 0.36, 0.98), rgb(0.98, 0.42, 0.62)] as CFArray,
                              locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(spectrum, start: CGPoint(x: x0, y: y), end: CGPoint(x: x1, y: y), options: [])
    ctx.restoreGState()

    drawText(ctx, "Arrastra Prism a Aplicaciones", size: 17, weight: .semibold,
             color: rgb(0.16, 0.14, 0.30), centerX: W / 2, baselineY: 92)
    drawText(ctx, "Luego ábrelo desde Aplicaciones · consulta LEEME.txt", size: 12, weight: .regular,
             color: rgb(0.35, 0.33, 0.48), centerX: W / 2, baselineY: 70)

    guard let image = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: image)
    rep.size = NSSize(width: W, height: H)
    return rep.representation(using: .png, properties: [:])
}

let args = CommandLine.arguments
guard args.count == 3 else { print("uso: make-dmg-background <1x.png> <2x.png>"); exit(1) }
try render(scale: 1)!.write(to: URL(fileURLWithPath: args[1]))
try render(scale: 2)!.write(to: URL(fileURLWithPath: args[2]))
