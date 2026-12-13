import Cocoa

/// The colours of the app. There is one set: an evening sky for the start screen,
/// and while a video plays the colours come from the picture itself.
enum Palette {
    static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    /// The night sky behind the start screen, from its lit top-left corner to the dark bottom.
    static let skyGlow = rgb(0x1A2A4C)
    static let sky = rgb(0x101B33)
    static let skyDeep = rgb(0x0B1426)
    /// Text and the most recent bar.
    static let ink = rgb(0xE9EDF3)
    static let softInk = rgb(0xE9EDF3, 0.64)
    static let faint = rgb(0xE9EDF3, 0.14)
    static let barFill = rgb(0xE9EDF3, 0.22)
    /// "Now": the only warm colour in the app. It marks the present moment and nothing else.
    static let now = rgb(0xF5B65A)
}

enum CozyType {
    static func serif(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return NSFont(descriptor: descriptor, size: size) ?? base
    }

    static func text(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
        .systemFont(ofSize: size, weight: weight)
    }

    /// Clock times and durations: figures of equal width so the columns do not shift.
    static func figures(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
        .monospacedDigitSystemFont(ofSize: size, weight: weight)
    }
}

/// The evening sky behind the start screen. Drawn with a gradient so it also appears in snapshots.
final class SkyView: NSView {
    override var isOpaque: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        Palette.skyDeep.setFill()
        bounds.fill()
        let gradient = NSGradient(colors: [Palette.skyGlow, Palette.sky, Palette.skyDeep],
                                  atLocations: [0, 0.55, 1], colorSpace: .sRGB)
        let centre = NSPoint(x: bounds.width * 0.3, y: bounds.maxY)
        gradient?.draw(fromCenter: centre, radius: 0, toCenter: centre, radius: max(bounds.width, bounds.height) * 1.05,
                       options: [.drawsAfterEndingLocation])
    }
}
