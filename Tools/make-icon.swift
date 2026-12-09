// Genera el icono de Prism (AppIcon.iconset) con CoreGraphics.
// Uso: swift Tools/make-icon.swift <directorio-salida.iconset>
import AppKit
import CoreGraphics

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func drawIcon(px: Int) -> Data? {
    let s = CGFloat(px)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.scaleBy(x: s / 1024, y: s / 1024)
    ctx.setShouldAntialias(true)

    // Fondo tipo squircle (rejilla de iconos de macOS: 824pt con margen de 100pt)
    let bgRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Sombra
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0, 0, 0, 0.35))
    ctx.addPath(bgPath); ctx.setFillColor(rgb(0.08, 0.07, 0.16)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(bgPath); ctx.clip()
    let bg = CGGradient(colorsSpace: space, colors: [rgb(0.10, 0.09, 0.24), rgb(0.05, 0.04, 0.11)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    // Resplandor
    let glow = CGGradient(colorsSpace: space, colors: [rgb(0.55, 0.45, 1.0, 0.45), rgb(0.55, 0.45, 1.0, 0)] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 560, y: 520), startRadius: 0,
                           endCenter: CGPoint(x: 560, y: 520), endRadius: 460, options: [])

    // Haz arcoíris (detrás del prisma)
    let exit = CGPoint(x: 600, y: 520)
    let colors: [CGColor] = [rgb(1.0, 0.27, 0.35), rgb(1.0, 0.58, 0.18), rgb(1.0, 0.86, 0.22),
                             rgb(0.30, 0.86, 0.45), rgb(0.22, 0.62, 1.0), rgb(0.58, 0.36, 1.0)]
    let top: CGFloat = 690, bottom: CGFloat = 330, endX: CGFloat = 940
    let band = (top - bottom) / CGFloat(colors.count)
    for (i, color) in colors.enumerated() {
        let y0 = top - CGFloat(i) * band
        let y1 = y0 - band
        ctx.beginPath()
        ctx.move(to: exit)
        ctx.addLine(to: CGPoint(x: endX, y: y0))
        ctx.addLine(to: CGPoint(x: endX, y: y1))
        ctx.closePath()
        ctx.setFillColor(color.copy(alpha: 0.92)!)
        ctx.fillPath()
    }

    // Rayo blanco de entrada
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 18, color: rgb(1, 1, 1, 0.8))
    ctx.setStrokeColor(rgb(1, 1, 1, 0.95))
    ctx.setLineWidth(22)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: 120, y: 400))
    ctx.addLine(to: CGPoint(x: 372, y: 466))
    ctx.strokePath()
    ctx.restoreGState()

    // Prisma de cristal
    let a = CGPoint(x: 512, y: 790), b = CGPoint(x: 760, y: 300), c = CGPoint(x: 264, y: 300)
    let tri = CGMutablePath()
    tri.move(to: a); tri.addLine(to: b); tri.addLine(to: c); tri.closeSubpath()
    ctx.saveGState()
    ctx.addPath(tri); ctx.clip()
    let glass = CGGradient(colorsSpace: space,
                           colors: [rgb(1, 1, 1, 0.42), rgb(0.85, 0.85, 1.0, 0.16), rgb(1, 1, 1, 0.30)] as CFArray,
                           locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(glass, start: CGPoint(x: 300, y: 790), end: CGPoint(x: 720, y: 300), options: [])
    // Brillo interno
    ctx.setFillColor(rgb(1, 1, 1, 0.22))
    ctx.beginPath()
    ctx.move(to: a); ctx.addLine(to: CGPoint(x: 400, y: 300)); ctx.addLine(to: c); ctx.closePath()
    ctx.fillPath()
    ctx.restoreGState()

    // Rayo refractado dentro del prisma
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 12, color: rgb(1, 1, 1, 0.6))
    ctx.setStrokeColor(rgb(1, 1, 1, 0.75))
    ctx.setLineWidth(14)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: 372, y: 466))
    ctx.addLine(to: exit)
    ctx.strokePath()
    ctx.restoreGState()

    ctx.addPath(tri)
    ctx.setStrokeColor(rgb(1, 1, 1, 0.9))
    ctx.setLineWidth(14)
    ctx.setLineJoin(.round)
    ctx.strokePath()

    // Borde superior del fondo (reflejo)
    ctx.restoreGState()
    ctx.addPath(bgPath)
    ctx.setStrokeColor(rgb(1, 1, 1, 0.10))
    ctx.setLineWidth(3)
    ctx.strokePath()

    guard let image = ctx.makeImage() else { return nil }
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
}

let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024)
]
for (name, px) in sizes {
    if let data = drawIcon(px: px) {
        try data.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png"))
    }
}
print("Icono generado en \(outDir)")
