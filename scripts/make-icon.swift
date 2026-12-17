// Draws the TouchSnap logo: a trackpad with a tap ripple on a blue squircle.
// Usage: swift scripts/make-icon.swift <out.png>   (1024x1024)
import AppKit

let size = 1024.0
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Body on Apple's 824 pt icon grid, with a soft drop shadow.
let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.3)
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.shadowBlurRadius = 28
shadow.set()
NSColor(srgbRed: 0.12, green: 0.23, blue: 0.54, alpha: 1).setFill()
body.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(starting: NSColor(srgbRed: 0.15, green: 0.39, blue: 0.92, alpha: 1),
           ending: NSColor(srgbRed: 0.12, green: 0.23, blue: 0.54, alpha: 1))!.draw(in: body, angle: -90)

// Trackpad.
let pad = NSBezierPath(roundedRect: NSRect(x: 222, y: 250, width: 580, height: 420), xRadius: 48, yRadius: 48)
NSColor(white: 1, alpha: 0.14).setFill()
pad.fill()
NSColor(white: 1, alpha: 0.55).setStroke()
pad.lineWidth = 10
pad.stroke()

// Tap point and ripples.
let c = NSPoint(x: 512, y: 460)
for (r, a) in [(150.0, 0.28), (100.0, 0.6)] {
    let ring = NSBezierPath(ovalIn: NSRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    NSColor(white: 1, alpha: a).setStroke()
    ring.lineWidth = 14
    ring.stroke()
}
NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: c.x - 52, y: c.y - 52, width: 104, height: 104)).fill()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
