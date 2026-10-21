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

    // ---- The sticker fills the whole square ----------------------------------------------
    // macOS (26 and later) rounds a full square icon itself; anything with transparent space
    // around it gets shrunk onto a white plate instead. So the paper covers every pixel.
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let paperGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                   colors: [color(0xFFF1A1).cgColor, color(0xFFD94F).cgColor] as CFArray,
                                   locations: [0, 1])!
    ctx.drawLinearGradient(paperGradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

    // Folded-over bottom-right corner: the corner flips up onto the page along a diagonal.
    let fold: CGFloat = 330
    let edgeA = CGPoint(x: size - fold, y: 0)     // fold line, bottom edge
    let edgeB = CGPoint(x: size, y: fold)         // fold line, right edge
    let tip = CGPoint(x: size - fold, y: fold)    // where the corner lands on the page
    // What shows where the corner used to be.
    let gap = CGMutablePath()
    gap.move(to: edgeA); gap.addLine(to: CGPoint(x: size, y: 0)); gap.addLine(to: edgeB); gap.closeSubpath()
    ctx.addPath(gap)
    ctx.setFillColor(color(0xC9961A).cgColor)
    ctx.fillPath()
    // The flap, with a soft shadow on the paper and a light-to-dark curl.
    let flap = CGMutablePath()
    flap.move(to: edgeA)
    flap.addQuadCurve(to: tip, control: CGPoint(x: size - fold + 18, y: fold * 0.55))
    flap.addQuadCurve(to: edgeB, control: CGPoint(x: size - fold * 0.55, y: fold - 18))
    flap.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: -14, height: 16), blur: 30, color: color(0x6B5000, 0.45).cgColor)
    ctx.addPath(flap)
    ctx.setFillColor(color(0xFFE88F).cgColor)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(flap)
    ctx.clip()
    let curl = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [color(0xFFF6C8).cgColor, color(0xF3C83A).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(curl, start: tip, end: CGPoint(x: size - fold / 2, y: fold / 2), options: [])
    ctx.restoreGState()

    // Checklist: three big rows, the first two ticked.
    let ink = color(0x5B4A12, 0.75)
    for row in 0..<3 {
        let y = size - 280 - CGFloat(row) * 175
        let box = CGRect(x: 170, y: y - 50, width: 100, height: 100)
        ctx.setStrokeColor(ink.cgColor)
        ctx.setLineWidth(16)
        ctx.addPath(CGPath(roundedRect: box, cornerWidth: 20, cornerHeight: 20, transform: nil))
        ctx.strokePath()
        if row < 2 {
            ctx.setStrokeColor(color(0x2E9E4F).cgColor)
            ctx.setLineWidth(22)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: box.minX + 20, y: box.midY + 4))
            ctx.addLine(to: CGPoint(x: box.minX + 44, y: box.minY + 22))
            ctx.addLine(to: CGPoint(x: box.maxX + 6, y: box.maxY + 12))
            ctx.strokePath()
        }
        let lineLength: CGFloat = row == 2 ? 280 : (row == 0 ? 470 : 390)
        ctx.setStrokeColor(color(0x5B4A12, row < 2 ? 0.35 : 0.6).cgColor)
        ctx.setLineWidth(26)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: box.maxX + 60, y: box.midY))
        ctx.addLine(to: CGPoint(x: box.maxX + 60 + lineLength, y: box.midY))
        ctx.strokePath()
    }
    _ = rect

    // ---- The quill: lying diagonally across, nib touching the sticker ------------------------
    ctx.saveGState()
    // Axis from the nib (lower left, on the sticker) to the feather's top (upper right).
    let nib = CGPoint(x: 300, y: 200)
    let top = CGPoint(x: 1010, y: 1010)
    let angle = atan2(top.y - nib.y, top.x - nib.x)
    let length = hypot(top.x - nib.x, top.y - nib.y)
    ctx.translateBy(x: nib.x, y: nib.y)
    ctx.rotate(by: angle)
    // Now the quill runs along +x from 0 (nib) to `length` (feather top).

    // Shadow of the whole quill on the sticker.
    ctx.setShadow(offset: CGSize(width: 18, height: -22), blur: 30, color: color(0x000000, 0.35).cgColor)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)

    // Feather vane: an asymmetric leaf shape, wider on one side.
    let vaneStart: CGFloat = 270
    let vane = CGMutablePath()
    vane.move(to: CGPoint(x: vaneStart, y: 0))
    vane.addCurve(to: CGPoint(x: length, y: 4),
                  control1: CGPoint(x: vaneStart + 140, y: 170), control2: CGPoint(x: length - 200, y: 195))
    vane.addCurve(to: CGPoint(x: vaneStart, y: 0),
                  control1: CGPoint(x: length - 170, y: -125), control2: CGPoint(x: vaneStart + 160, y: -100))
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
        ctx.addLine(to: CGPoint(x: x + 90, y: 210))
        ctx.move(to: CGPoint(x: x, y: 0))
        ctx.addLine(to: CGPoint(x: x + 75, y: -150))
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
    ctx.setLineWidth(20)
    ctx.move(to: CGPoint(x: 130, y: 0))
    ctx.addLine(to: CGPoint(x: length - 10, y: 2))
    ctx.strokePath()

    // Nib: a dark metal point at the writing end.
    let nibPath = CGMutablePath()
    nibPath.move(to: CGPoint(x: 0, y: 0))
    nibPath.addQuadCurve(to: CGPoint(x: 160, y: 32), control: CGPoint(x: 80, y: 36))
    nibPath.addLine(to: CGPoint(x: 160, y: -32))
    nibPath.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: 80, y: -36))
    nibPath.closeSubpath()
    ctx.addPath(nibPath)
    let nibGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                 colors: [color(0x2B2B2E).cgColor, color(0x6E6E75).cgColor] as CFArray, locations: [0, 1])!
    ctx.saveGState()
    ctx.clip()
    ctx.drawLinearGradient(nibGradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 160, y: 0), options: [])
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
    ctx.setLineWidth(16)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: nib.x - 4, y: nib.y - 2))
    ctx.addCurve(to: CGPoint(x: nib.x - 120, y: nib.y - 30),
                 control1: CGPoint(x: nib.x - 40, y: nib.y - 40), control2: CGPoint(x: nib.x - 85, y: nib.y + 10))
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
