// Draws the app icon and fills AppIcon.iconset with every size macOS needs.
// Run from the project folder:  swift scripts/MakeIcon.swift
//
// The icon is the Tonight screen in miniature: an evening sky, the amber "Now" line,
// and three bars as long as the time each video has left. The first bar is the one you would carry on with.
import Cocoa

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func draw(pixels: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(pixels) / 1024
    NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)

    // The macOS icon grid: an 824-point rounded square with room for its shadow.
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    rgb(0x0B1426).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    let sky = NSGradient(colors: [rgb(0x2A4272), rgb(0x142243), rgb(0x0A1224)], atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
    let corner = NSPoint(x: tile.minX + 180, y: tile.maxY)
    sky.draw(fromCenter: corner, radius: 0, toCenter: corner, radius: 1050, options: [.drawsAfterEndingLocation])
    for (x, y, r) in [(690.0, 800.0, 7.0), (775.0, 735.0, 5.0), (610.0, 760.0, 4.0)] {
        rgb(0xE9EDF3, 0.55).setFill()
        NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
    }

    // Now, and the three bars that start from it.
    let nowX: CGFloat = 318
    let bars: [(y: CGFloat, length: CGFloat, colour: NSColor)] = [
        (560, 420, rgb(0xE9EDF3)),
        (430, 230, rgb(0xE9EDF3, 0.34)),
        (300, 320, rgb(0xE9EDF3, 0.34)),
    ]
    for bar in bars {
        bar.colour.setFill()
        NSBezierPath(roundedRect: NSRect(x: nowX + 8, y: bar.y, width: bar.length, height: 74), xRadius: 37, yRadius: 37).fill()
    }
    rgb(0xF5B65A).setFill()
    NSBezierPath(roundedRect: NSRect(x: nowX - 14, y: 240, width: 28, height: 470), xRadius: 14, yRadius: 14).fill()
    NSGraphicsContext.restoreGraphicsState()

    // A fine light edge so the icon holds on a dark Dock.
    rgb(0xFFFFFF, 0.12).setStroke()
    let edge = NSBezierPath(roundedRect: tile.insetBy(dx: 1.5, dy: 1.5), xRadius: 184, yRadius: 184)
    edge.lineWidth = 3
    edge.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let folder = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let name = factor == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        let data = draw(pixels: points * factor).representation(using: .png, properties: [:])!
        try data.write(to: folder.appendingPathComponent(name))
    }
}
print("Wrote \(folder.path)")
