// Draws the StickyTasks app icon: a square sticker with a checklist, and a quill pen lying
// diagonally on top of it. Run: swift Icon/make_icon.swift <output-folder>
// Produces icon_1024.png plus an AppIcon.iconset ready for `iconutil`.
import AppKit

let size: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawIcon(in ctx: CGContext) {
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // ---- The sticker: a slightly tilted yellow square with a folded corner -------------
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 470)
    ctx.rotate(by: -0.06)
    let s: CGFloat = 640
    let fold: CGFloat = 120
    let rect = CGRect(x: -s / 2, y: -s / 2, width: s, height: s)
    let r: CGFloat = 46

    // Outline with the bottom-right corner cut off for the fold.
    let paper = CGMutablePath()
    paper.move(to: CGPoint(x: rect.minX + r, y: rect.maxY))
    paper.addLine(to: CGPoint(x: rect.maxX - r, y: rect.maxY))
    paper.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY - r), radius: r)
    paper.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
    paper.addLine(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
    paper.addLine(to: CGPoint(x: rect.minX + r, y: rect.minY))
    paper.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.minX, y: rect.minY + r), radius: r)
    paper.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
    paper.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX + r, y: rect.maxY), radius: r)
    paper.closeSubpath()

    // Soft shadow under the sticker.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 48, color: color(0x000000, 0.35).cgColor)
    ctx.addPath(paper)
    ctx.setFillColor(color(0xFFD84D).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Paper gradient: lighter at the top.
    ctx.saveGState()
    ctx.addPath(paper)
    ctx.clip()
    let paperGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                   colors: [color(0xFFF1A1).cgColor, color(0xFFD94F).cgColor] as CFArray,
                                   locations: [0, 1])!
    ctx.drawLinearGradient(paperGradient, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    ctx.restoreGState()

    // The folded-over corner.
    let flap = CGMutablePath()
    flap.move(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
    flap.addLine(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
    flap.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + fold), control: CGPoint(x: rect.maxX - fold * 0.82, y: rect.minY + fold * 0.82))
    flap.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: -6, height: 8), blur: 14, color: color(0x8A6A00, 0.35).cgColor)
    ctx.addPath(flap)
    ctx.setFillColor(color(0xF2C230).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Checklist: three rows, the first two ticked.
    let ink = color(0x5B4A12, 0.75)
    for row in 0..<3 {
        let y = rect.maxY - 150 - CGFloat(row) * 125
        let box = CGRect(x: rect.minX + 80, y: y - 34, width: 68, height: 68)
        ctx.setStrokeColor(ink.cgColor)
        ctx.setLineWidth(12)
        ctx.addPath(CGPath(roundedRect: box, cornerWidth: 14, cornerHeight: 14, transform: nil))
        ctx.strokePath()
        if row < 2 {
            ctx.setStrokeColor(color(0x2E9E4F).cgColor)
            ctx.setLineWidth(16)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: box.minX + 14, y: box.midY + 2))
            ctx.addLine(to: CGPoint(x: box.minX + 30, y: box.minY + 16))
            ctx.addLine(to: CGPoint(x: box.maxX + 4, y: box.maxY + 8))
            ctx.strokePath()
        }
        let lineLength: CGFloat = row == 2 ? 200 : (row == 0 ? 300 : 250)
        ctx.setStrokeColor(color(0x5B4A12, row < 2 ? 0.35 : 0.6).cgColor)
        ctx.setLineWidth(18)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: box.maxX + 44, y: box.midY))
        ctx.addLine(to: CGPoint(x: box.maxX + 44 + lineLength, y: box.midY))
        ctx.strokePath()
    }
    ctx.restoreGState()

    // ---- The quill: lying diagonally across, nib touching the sticker ------------------------
    ctx.saveGState()
    // Axis from the nib (lower left, on the sticker) to the feather's top (upper right).
    let nib = CGPoint(x: 360, y: 300)
    let top = CGPoint(x: 900, y: 930)
    let angle = atan2(top.y - nib.y, top.x - nib.x)
    let length = hypot(top.x - nib.x, top.y - nib.y)
    ctx.translateBy(x: nib.x, y: nib.y)
    ctx.rotate(by: angle)
    // Now the quill runs along +x from 0 (nib) to `length` (feather top).

    // Shadow of the whole quill on the sticker.
    ctx.setShadow(offset: CGSize(width: 18, height: -22), blur: 30, color: color(0x000000, 0.35).cgColor)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)

    // Feather vane: an asymmetric leaf shape, wider on one side.
    let vaneStart: CGFloat = 230
    let vane = CGMutablePath()
    vane.move(to: CGPoint(x: vaneStart, y: 0))
    vane.addCurve(to: CGPoint(x: length, y: 4),
                  control1: CGPoint(x: vaneStart + 120, y: 130), control2: CGPoint(x: length - 170, y: 150))
    vane.addCurve(to: CGPoint(x: vaneStart, y: 0),
                  control1: CGPoint(x: length - 150, y: -96), control2: CGPoint(x: vaneStart + 140, y: -78))
    vane.closeSubpath()
    ctx.saveGState()
    ctx.addPath(vane)
    ctx.clip()
    let featherGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                     colors: [color(0x1F4E8C).cgColor, color(0x3E86C9).cgColor, color(0x9CD0F2).cgColor] as CFArray,
                                     locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(featherGradient, start: CGPoint(x: vaneStart, y: 0), end: CGPoint(x: length, y: 0), options: [])
    // Barbs: fine slanted lines across the vane.
    ctx.setStrokeColor(color(0xFFFFFF, 0.28).cgColor)
    ctx.setLineWidth(5)
    var x = vaneStart + 30
    while x < length - 20 {
        ctx.move(to: CGPoint(x: x, y: 0))
        ctx.addLine(to: CGPoint(x: x + 70, y: 160))
        ctx.move(to: CGPoint(x: x, y: 0))
        ctx.addLine(to: CGPoint(x: x + 60, y: -120))
        x += 34
    }
    ctx.strokePath()
    // Two small notches in the vane, like a real feather.
    ctx.setBlendMode(.clear)
    for notch in [(CGFloat(0.55), CGFloat(1)), (0.78, -1)] {
        let nx = vaneStart + (length - vaneStart) * notch.0
        let wedge = CGMutablePath()
        wedge.move(to: CGPoint(x: nx, y: 150 * notch.1))
        wedge.addLine(to: CGPoint(x: nx + 34, y: 150 * notch.1))
        wedge.addLine(to: CGPoint(x: nx - 6, y: 30 * notch.1))
        wedge.closeSubpath()
        ctx.addPath(wedge)
        ctx.fillPath()
    }
    ctx.restoreGState()

    // Shaft (rachis): from the nib through the whole feather.
    ctx.setStrokeColor(color(0xF4F1E8).cgColor)
    ctx.setLineCap(.round)
    ctx.setLineWidth(16)
    ctx.move(to: CGPoint(x: 120, y: 0))
    ctx.addLine(to: CGPoint(x: length - 10, y: 2))
    ctx.strokePath()

    // Nib: a dark metal point at the writing end.
    let nibPath = CGMutablePath()
    nibPath.move(to: CGPoint(x: 0, y: 0))
    nibPath.addQuadCurve(to: CGPoint(x: 140, y: 26), control: CGPoint(x: 70, y: 30))
    nibPath.addLine(to: CGPoint(x: 140, y: -26))
    nibPath.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: 70, y: -30))
    nibPath.closeSubpath()
    ctx.addPath(nibPath)
    let nibGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                 colors: [color(0x2B2B2E).cgColor, color(0x6E6E75).cgColor] as CFArray, locations: [0, 1])!
    ctx.saveGState()
    ctx.clip()
    ctx.drawLinearGradient(nibGradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 140, y: 0), options: [])
    ctx.restoreGState()
    // Slit in the nib.
    ctx.setStrokeColor(color(0xD9D9DE, 0.8).cgColor)
    ctx.setLineWidth(4)
    ctx.move(to: CGPoint(x: 6, y: 0))
    ctx.addLine(to: CGPoint(x: 70, y: 0))
    ctx.strokePath()

    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // A short ink stroke where the nib meets the sticker.
    ctx.setStrokeColor(color(0x1F4E8C, 0.85).cgColor)
    ctx.setLineWidth(12)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: nib.x - 4, y: nib.y - 2))
    ctx.addCurve(to: CGPoint(x: nib.x - 150, y: nib.y - 40),
                 control1: CGPoint(x: nib.x - 40, y: nib.y - 40), control2: CGPoint(x: nib.x - 100, y: nib.y + 10))
    ctx.strokePath()
}

func render(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    let ctx = context.cgContext
    ctx.scaleBy(x: CGFloat(pixels) / size, y: CGFloat(pixels) / size)
    drawIcon(in: ctx)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let iconset = out.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
try render(1024).write(to: out.appendingPathComponent("icon_1024.png"))
for base in [16, 32, 128, 256, 512] {
    try render(base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
print("Wrote \(out.path)/icon_1024.png and AppIcon.iconset")
