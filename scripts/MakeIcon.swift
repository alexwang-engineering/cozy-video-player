import Cocoa

let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)

func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> NSRect {
    NSRect(x: x, y: y, width: width, height: height)
}

func rounded(_ rect: NSRect, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func drawPetalFlower(center: NSPoint, petal: NSColor, core: NSColor, scale: CGFloat) {
    petal.setFill()
    for angle in stride(from: 0.0, to: 360.0, by: 72.0) {
        let radians = angle * .pi / 180
        NSBezierPath(ovalIn: rect(
            center.x + cos(radians) * 18 * scale - 11 * scale,
            center.y + sin(radians) * 18 * scale - 11 * scale,
            22 * scale,
            22 * scale
        )).fill()
    }
    core.setFill()
    NSBezierPath(ovalIn: rect(center.x - 8 * scale, center.y - 8 * scale, 16 * scale, 16 * scale)).fill()
}

func drawLeaf(center: NSPoint, angle: CGFloat, color: NSColor, scale: CGFloat) {
    let path = NSBezierPath(ovalIn: rect(center.x - 18 * scale, center.y - 8 * scale, 36 * scale, 16 * scale))
    let transform = AffineTransform(translationByX: center.x, byY: center.y)
    var rotate = AffineTransform()
    rotate.rotate(byDegrees: angle)
    let moveBack = AffineTransform(translationByX: -center.x, byY: -center.y)
    path.transform(using: moveBack)
    path.transform(using: rotate)
    let moveForward = transform
    path.transform(using: moveForward)
    color.setFill()
    path.fill()
}

image.lockFocus()

let canvas = rect(0, 0, 1024, 1024)

let iconShape = rounded(canvas.insetBy(dx: 42, dy: 42), 218)
NSGradient(
    starting: NSColor(calibratedRed: 1.00, green: 0.92, blue: 0.73, alpha: 1),
    ending: NSColor(calibratedRed: 0.72, green: 0.30, blue: 0.15, alpha: 1)
)?.draw(in: iconShape, angle: -42)

NSColor(calibratedRed: 0.18, green: 0.10, blue: 0.06, alpha: 0.25).setStroke()
iconShape.lineWidth = 22
iconShape.stroke()

// Soft sun/lamp glow behind the video screen.
for radiusValue in stride(from: 720, through: 120, by: -70) {
    let radius = CGFloat(radiusValue)
    NSColor(calibratedRed: 1.0, green: 0.67, blue: 0.23, alpha: radius / 9000).setFill()
    NSBezierPath(ovalIn: rect(682 - radius / 2, 292 - radius / 2, radius, radius)).fill()
}

// Tiny countryside window at the top, so the icon keeps the warm storybook feeling.
let windowFrame = rounded(rect(182, 602, 660, 224), 68)
NSColor(calibratedRed: 0.24, green: 0.14, blue: 0.08, alpha: 0.18).setFill()
windowFrame.fill()

let windowPane = rounded(rect(208, 626, 608, 176), 52)
NSGradient(
    starting: NSColor(calibratedRed: 0.55, green: 0.78, blue: 0.92, alpha: 1),
    ending: NSColor(calibratedRed: 0.98, green: 0.79, blue: 0.49, alpha: 1)
)?.draw(in: windowPane, angle: 90)

let farHill = NSBezierPath()
farHill.move(to: NSPoint(x: 208, y: 662))
farHill.curve(
    to: NSPoint(x: 816, y: 668),
    controlPoint1: NSPoint(x: 370, y: 778),
    controlPoint2: NSPoint(x: 620, y: 592)
)
farHill.line(to: NSPoint(x: 816, y: 626))
farHill.line(to: NSPoint(x: 208, y: 626))
farHill.close()
NSColor(calibratedRed: 0.43, green: 0.63, blue: 0.32, alpha: 0.68).setFill()
farHill.fill()

let nearHill = NSBezierPath()
nearHill.move(to: NSPoint(x: 208, y: 630))
nearHill.curve(
    to: NSPoint(x: 816, y: 642),
    controlPoint1: NSPoint(x: 360, y: 706),
    controlPoint2: NSPoint(x: 610, y: 576)
)
nearHill.line(to: NSPoint(x: 816, y: 626))
nearHill.line(to: NSPoint(x: 208, y: 626))
nearHill.close()
NSColor(calibratedRed: 0.23, green: 0.43, blue: 0.24, alpha: 0.72).setFill()
nearHill.fill()

// Main video player, deliberately bold so the Desktop icon is readable.
let screenShadow = rounded(rect(172, 206, 680, 396), 92)
NSColor(calibratedRed: 0.13, green: 0.07, blue: 0.04, alpha: 0.24).setFill()
screenShadow.fill()

let screen = rounded(rect(154, 228, 680, 396), 92)
NSGradient(
    starting: NSColor(calibratedRed: 0.12, green: 0.08, blue: 0.07, alpha: 1),
    ending: NSColor(calibratedRed: 0.26, green: 0.17, blue: 0.12, alpha: 1)
)?.draw(in: screen, angle: -28)

NSColor(calibratedRed: 1.00, green: 0.83, blue: 0.50, alpha: 0.44).setStroke()
screen.lineWidth = 9
screen.stroke()

let innerScreen = rounded(rect(190, 268, 608, 316), 60)
NSColor(calibratedRed: 0.08, green: 0.06, blue: 0.06, alpha: 0.76).setFill()
innerScreen.fill()

let playBack = NSBezierPath(ovalIn: rect(392, 330, 220, 220))
NSColor(calibratedRed: 1.0, green: 0.83, blue: 0.50, alpha: 0.16).setFill()
playBack.fill()

let play = NSBezierPath()
play.move(to: NSPoint(x: 454, y: 366))
play.line(to: NSPoint(x: 454, y: 516))
play.line(to: NSPoint(x: 590, y: 441))
play.close()
NSColor(calibratedRed: 1.00, green: 0.86, blue: 0.55, alpha: 1).setFill()
play.fill()

NSColor(calibratedRed: 0.20, green: 0.11, blue: 0.07, alpha: 0.40).setStroke()
play.lineWidth = 7
play.stroke()

// Lamp and botanical details echo the reference mood without copying it.
let lamp = rounded(rect(652, 210, 86, 184), 42)
NSGradient(
    starting: NSColor(calibratedRed: 1.00, green: 0.76, blue: 0.31, alpha: 1),
    ending: NSColor(calibratedRed: 0.84, green: 0.36, blue: 0.13, alpha: 1)
)?.draw(in: lamp, angle: 88)
NSColor(calibratedRed: 0.28, green: 0.14, blue: 0.07, alpha: 0.44).setStroke()
lamp.lineWidth = 6
lamp.stroke()

drawLeaf(center: NSPoint(x: 276, y: 236), angle: 22, color: NSColor(calibratedRed: 0.25, green: 0.45, blue: 0.24, alpha: 0.9), scale: 1.1)
drawLeaf(center: NSPoint(x: 310, y: 210), angle: -30, color: NSColor(calibratedRed: 0.42, green: 0.60, blue: 0.31, alpha: 0.9), scale: 1.0)
drawLeaf(center: NSPoint(x: 748, y: 590), angle: -18, color: NSColor(calibratedRed: 0.34, green: 0.55, blue: 0.29, alpha: 0.78), scale: 0.9)
drawLeaf(center: NSPoint(x: 764, y: 624), angle: 25, color: NSColor(calibratedRed: 0.47, green: 0.66, blue: 0.36, alpha: 0.78), scale: 0.86)
drawPetalFlower(
    center: NSPoint(x: 254, y: 190),
    petal: NSColor(calibratedRed: 0.77, green: 0.47, blue: 0.71, alpha: 0.95),
    core: NSColor(calibratedRed: 0.94, green: 0.70, blue: 0.25, alpha: 1),
    scale: 1.1
)
drawPetalFlower(
    center: NSPoint(x: 792, y: 590),
    petal: NSColor(calibratedRed: 0.96, green: 0.78, blue: 0.54, alpha: 0.88),
    core: NSColor(calibratedRed: 0.72, green: 0.38, blue: 0.18, alpha: 1),
    scale: 0.78
)

image.unlockFocus()

guard
    let tiff = image.tiffRepresentation,
    let bitmap = NSBitmapImageRep(data: tiff),
    let png = bitmap.representation(using: .png, properties: [:])
else {
    fatalError("Could not render icon PNG")
}

try png.write(to: URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("CozyIcon_1024.png"))
