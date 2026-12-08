import AppKit

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let size: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: NSColor.black.withAlphaComponent(0.35).cgColor)
color(0x0B1026).setFill()
bodyPath.fill()
ctx.restoreGState()

ctx.saveGState()
bodyPath.addClip()
NSGradient(colors: [color(0x1B2A6B), color(0x0A0F2C)])!.draw(in: body, angle: -90)
NSGradient(colors: [color(0x3D7BFF, 0.55), color(0x3D7BFF, 0)])!.draw(fromCenter: NSPoint(x: 512, y: 760), radius: 0, toCenter: NSPoint(x: 512, y: 760), radius: 560, options: [])
ctx.restoreGState()

let pad = NSRect(x: 222, y: 302, width: 580, height: 420)
let padPath = NSBezierPath(roundedRect: pad, xRadius: 54, yRadius: 54)
color(0xFFFFFF, 0.07).setFill()
padPath.fill()
padPath.lineWidth = 6
color(0xFFFFFF, 0.28).setStroke()
padPath.stroke()

func glowBar(_ rect: NSRect, _ hex: UInt32) {
    let path = NSBezierPath(roundedRect: rect, xRadius: min(rect.width, rect.height) / 2, yRadius: min(rect.width, rect.height) / 2)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 34, color: color(hex, 0.95).cgColor)
    color(hex).setFill()
    path.fill()
    ctx.restoreGState()
}

let inset: CGFloat = 34
let thickness: CGFloat = 22
glowBar(NSRect(x: pad.minX + inset, y: pad.minY + 92, width: thickness, height: pad.height - 184), 0xFFC53D)
glowBar(NSRect(x: pad.maxX - inset - thickness, y: pad.minY + 92, width: thickness, height: pad.height - 184), 0x3DDBFF)
glowBar(NSRect(x: pad.minX + 120, y: pad.maxY - inset - thickness, width: pad.width - 240, height: thickness), 0xB57BFF)
glowBar(NSRect(x: pad.minX + 120, y: pad.minY + inset, width: pad.width - 240, height: thickness), 0xFF5E8A)

let dotCenter = NSPoint(x: pad.maxX - inset - thickness / 2, y: pad.midY + 54)
let trail = NSBezierPath()
trail.move(to: NSPoint(x: dotCenter.x, y: dotCenter.y - 150))
trail.line(to: dotCenter)
trail.lineWidth = 46
trail.lineCapStyle = .round
ctx.saveGState()
ctx.setAlpha(0.35)
color(0xFFFFFF).setStroke()
trail.stroke()
ctx.restoreGState()

ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 30, color: NSColor.white.withAlphaComponent(0.9).cgColor)
NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: dotCenter.x - 38, y: dotCenter.y - 38, width: 76, height: 76)).fill()
ctx.restoreGState()

ctx.saveGState()
bodyPath.addClip()
NSGradient(colors: [NSColor.white.withAlphaComponent(0.16), NSColor.white.withAlphaComponent(0)])!.draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
ctx.restoreGState()
bodyPath.lineWidth = 3
NSColor.white.withAlphaComponent(0.12).setStroke()
bodyPath.stroke()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
