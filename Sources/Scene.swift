import Cocoa

/// The colours of the room. There are two sets: daytime, and evening when the Mac is in Dark Mode.
struct Palette {
    let wallTop, wallBottom, ink, softInk, frame, frameEdge, wood: NSColor

    static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    static func current(evening: Bool) -> Palette {
        evening
            ? Palette(wallTop: rgb(0x2E2638), wallBottom: rgb(0x1C1823), ink: rgb(0xF6E9D2), softInk: rgb(0xC9B9A6),
                      frame: rgb(0x0E0C12), frameEdge: rgb(0xE9A85A, 0.35), wood: rgb(0x6A4A33))
            : Palette(wallTop: rgb(0xFFF7E8), wallBottom: rgb(0xF1DDBF), ink: rgb(0x33200F), softInk: rgb(0x6B5341),
                      frame: rgb(0x1A1512), frameEdge: rgb(0x94613A, 0.45), wood: rgb(0x8A5E3C))
    }
}

/// Paints the room behind the player: wall, a window with hills, a hanging lamp, a plant and a mug.
/// Everything is drawn with shapes in code, so there are no image files to load.
enum RoomPainter {
    static func paint(in bounds: NSRect, evening: Bool) {
        let palette = Palette.current(evening: evening)
        wall(bounds, palette)
        lamp(at: NSPoint(x: bounds.maxX - 300, y: bounds.maxY), evening: evening, palette)
        window(NSRect(x: bounds.maxX - 34 - 196, y: bounds.maxY - 28 - 104, width: 196, height: 104), evening: evening, palette)
        mug(at: NSPoint(x: bounds.maxX - 292, y: 12), evening: evening)
        plant(at: NSPoint(x: bounds.maxX - 232, y: 12), evening: evening)
    }

    private static func wall(_ bounds: NSRect, _ palette: Palette) {
        NSGradient(starting: palette.wallTop, ending: palette.wallBottom)?.draw(in: bounds, angle: -90)
        // Faint brush marks so the wall is not perfectly flat.
        palette.ink.withAlphaComponent(0.035).setStroke()
        var x: CGFloat = -40
        var step = 0
        while x < bounds.width {
            let stroke = NSBezierPath()
            stroke.move(to: NSPoint(x: x, y: 0))
            stroke.curve(to: NSPoint(x: x + 70, y: bounds.height),
                         controlPoint1: NSPoint(x: x + 30, y: bounds.height * 0.3),
                         controlPoint2: NSPoint(x: x + 20, y: bounds.height * 0.7))
            stroke.lineWidth = step % 3 == 0 ? 2 : 1
            stroke.stroke()
            x += 26 + CGFloat(step % 4) * 7
            step += 1
        }
    }

    private static func window(_ rect: NSRect, evening: Bool, _ palette: Palette) {
        let frame = NSBezierPath(roundedRect: rect.insetBy(dx: -8, dy: -8), xRadius: 16, yRadius: 16)
        palette.wood.setFill()
        frame.fill()

        let pane = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        NSGraphicsContext.saveGraphicsState()
        pane.addClip()

        let sky = evening
            ? NSGradient(colors: [Palette.rgb(0x1B2148), Palette.rgb(0x4A3A6B), Palette.rgb(0xC97A5A)])
            : NSGradient(colors: [Palette.rgb(0x8CC6E8), Palette.rgb(0xCDE7F2), Palette.rgb(0xFBE6B8)])
        sky?.draw(in: rect, angle: -90)

        if evening {
            Palette.rgb(0xFFF4D6, 0.9).setFill()
            for (dx, dy, size) in [(22.0, 84.0, 2.0), (61.0, 92.0, 1.6), (98.0, 80.0, 2.2), (141.0, 90.0, 1.5), (120.0, 66.0, 1.4), (38.0, 64.0, 1.4)] {
                NSBezierPath(ovalIn: NSRect(x: rect.minX + dx, y: rect.minY + dy, width: size, height: size)).fill()
            }
            // A crescent: a pale disc with a sky-coloured disc over part of it.
            Palette.rgb(0xFFF1C9).setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.maxX - 52, y: rect.maxY - 42, width: 22, height: 22)).fill()
            Palette.rgb(0x242852).setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.maxX - 45, y: rect.maxY - 38, width: 20, height: 20)).fill()
        } else {
            Palette.rgb(0xFFE08A, 0.35).setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.minX + 26, y: rect.maxY - 50, width: 38, height: 38)).fill()
            Palette.rgb(0xFFD866).setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.minX + 34, y: rect.maxY - 42, width: 22, height: 22)).fill()
            Palette.rgb(0xFFFFFF, 0.85).setFill()
            for (dx, dy, w) in [(96.0, 74.0, 34.0), (112.0, 80.0, 30.0), (126.0, 73.0, 26.0)] {
                NSBezierPath(ovalIn: NSRect(x: rect.minX + dx, y: rect.minY + dy, width: w, height: w * 0.5)).fill()
            }
        }

        hill(rect, base: 44, lift: 26, colour: evening ? Palette.rgb(0x3B3F66) : Palette.rgb(0xA9CF9A))
        hill(rect, base: 28, lift: -18, colour: evening ? Palette.rgb(0x2A3352) : Palette.rgb(0x79B36B))
        hill(rect, base: 12, lift: 14, colour: evening ? Palette.rgb(0x1C2540) : Palette.rgb(0x4F9150))

        // A small house on the near hill; its window is lit in the evening.
        let house = NSRect(x: rect.minX + 128, y: rect.minY + 20, width: 22, height: 14)
        (evening ? Palette.rgb(0x3A2F3A) : Palette.rgb(0xF6EBDD)).setFill()
        NSBezierPath(rect: house).fill()
        let roof = NSBezierPath()
        roof.move(to: NSPoint(x: house.minX - 3, y: house.maxY))
        roof.line(to: NSPoint(x: house.midX, y: house.maxY + 10))
        roof.line(to: NSPoint(x: house.maxX + 3, y: house.maxY))
        roof.close()
        (evening ? Palette.rgb(0x241C26) : Palette.rgb(0xC0563B)).setFill()
        roof.fill()
        (evening ? Palette.rgb(0xFFC860) : Palette.rgb(0x6FA6C9)).setFill()
        NSBezierPath(rect: NSRect(x: house.minX + 8, y: house.minY + 4, width: 6, height: 6)).fill()

        NSGraphicsContext.restoreGraphicsState()

        // Glazing bars.
        palette.wood.setStroke()
        let bars = NSBezierPath()
        bars.move(to: NSPoint(x: rect.midX, y: rect.minY)); bars.line(to: NSPoint(x: rect.midX, y: rect.maxY))
        bars.move(to: NSPoint(x: rect.minX, y: rect.midY)); bars.line(to: NSPoint(x: rect.maxX, y: rect.midY))
        bars.lineWidth = 4
        bars.stroke()

        // The sill.
        palette.wood.blended(withFraction: 0.25, of: .black)?.setFill()
        NSBezierPath(roundedRect: NSRect(x: rect.minX - 14, y: rect.minY - 14, width: rect.width + 28, height: 8), xRadius: 4, yRadius: 4).fill()
    }

    private static func hill(_ rect: NSRect, base: CGFloat, lift: CGFloat, colour: NSColor) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: rect.minX, y: rect.minY + base))
        path.curve(to: NSPoint(x: rect.maxX, y: rect.minY + base + lift * 0.3),
                   controlPoint1: NSPoint(x: rect.minX + rect.width * 0.3, y: rect.minY + base + lift),
                   controlPoint2: NSPoint(x: rect.minX + rect.width * 0.7, y: rect.minY + base - lift))
        path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
        path.line(to: NSPoint(x: rect.minX, y: rect.minY))
        path.close()
        colour.setFill()
        path.fill()
    }

    private static func lamp(at top: NSPoint, evening: Bool, _ palette: Palette) {
        let shadeTop = top.y - 46
        let glowCentre = NSPoint(x: top.x, y: shadeTop - 30)
        let glow = NSGradient(colors: [Palette.rgb(0xFFC56B, evening ? 0.42 : 0.16), Palette.rgb(0xFFC56B, 0)])
        let radius: CGFloat = evening ? 190 : 120
        glow?.draw(in: NSBezierPath(ovalIn: NSRect(x: glowCentre.x - radius, y: glowCentre.y - radius, width: radius * 2, height: radius * 2)),
                   relativeCenterPosition: .zero)

        palette.ink.withAlphaComponent(0.55).setStroke()
        let cord = NSBezierPath()
        cord.move(to: top); cord.line(to: NSPoint(x: top.x, y: shadeTop))
        cord.lineWidth = 1.5
        cord.stroke()

        let shade = NSBezierPath()
        shade.move(to: NSPoint(x: top.x - 9, y: shadeTop))
        shade.line(to: NSPoint(x: top.x + 9, y: shadeTop))
        shade.curve(to: NSPoint(x: top.x + 30, y: shadeTop - 26),
                    controlPoint1: NSPoint(x: top.x + 20, y: shadeTop - 4), controlPoint2: NSPoint(x: top.x + 28, y: shadeTop - 14))
        shade.line(to: NSPoint(x: top.x - 30, y: shadeTop - 26))
        shade.curve(to: NSPoint(x: top.x - 9, y: shadeTop),
                    controlPoint1: NSPoint(x: top.x - 28, y: shadeTop - 14), controlPoint2: NSPoint(x: top.x - 20, y: shadeTop - 4))
        shade.close()
        Palette.rgb(0xD9793A).setFill()
        shade.fill()
        Palette.rgb(0xFFE3A6, evening ? 1 : 0.8).setFill()
        NSBezierPath(ovalIn: NSRect(x: top.x - 8, y: shadeTop - 33, width: 16, height: 12)).fill()
    }

    private static func mug(at base: NSPoint, evening: Bool) {
        let body = NSBezierPath(roundedRect: NSRect(x: base.x, y: base.y, width: 26, height: 24), xRadius: 5, yRadius: 5)
        Palette.rgb(evening ? 0xB9C7D9 : 0xF7F1E6).setFill()
        body.fill()
        Palette.rgb(0x5D7FA3).setFill()
        NSBezierPath(rect: NSRect(x: base.x, y: base.y + 8, width: 26, height: 5)).fill()
        let handle = NSBezierPath()
        handle.appendArc(withCenter: NSPoint(x: base.x + 26, y: base.y + 12), radius: 7, startAngle: -80, endAngle: 80)
        handle.lineWidth = 3.5
        Palette.rgb(evening ? 0xB9C7D9 : 0xF7F1E6).setStroke()
        handle.stroke()
        Palette.rgb(evening ? 0xF6E9D2 : 0x6B5341, 0.35).setStroke()
        for offset in [7.0, 14.0, 20.0] {
            let steam = NSBezierPath()
            steam.move(to: NSPoint(x: base.x + offset, y: base.y + 28))
            steam.curve(to: NSPoint(x: base.x + offset + 1, y: base.y + 42),
                        controlPoint1: NSPoint(x: base.x + offset - 6, y: base.y + 34),
                        controlPoint2: NSPoint(x: base.x + offset + 7, y: base.y + 40))
            steam.lineWidth = 1.5
            steam.lineCapStyle = .round
            steam.stroke()
        }
    }

    private static func plant(at base: NSPoint, evening: Bool) {
        let leaves: [(CGFloat, CGFloat, CGFloat, UInt32)] = [
            (-22, 26, -38, 0x4F9150), (-8, 36, -12, 0x79B36B), (9, 34, 14, 0x4F9150),
            (23, 24, 40, 0x79B36B), (0, 24, 0, 0x3F7A45),
        ]
        for (dx, height, tilt, hex) in leaves {
            let leaf = NSBezierPath()
            let root = NSPoint(x: base.x + 20, y: base.y + 24)
            let tip = NSPoint(x: root.x + dx, y: root.y + height)
            leaf.move(to: root)
            leaf.curve(to: tip, controlPoint1: NSPoint(x: root.x + tilt * 0.2 - 8, y: root.y + height * 0.5),
                       controlPoint2: NSPoint(x: tip.x - 6, y: tip.y - 8))
            leaf.curve(to: root, controlPoint1: NSPoint(x: tip.x + 8, y: tip.y - 10),
                       controlPoint2: NSPoint(x: root.x + tilt * 0.2 + 8, y: root.y + height * 0.4))
            Palette.rgb(hex, evening ? 0.8 : 1).setFill()
            leaf.fill()
        }
        let pot = NSBezierPath()
        pot.move(to: NSPoint(x: base.x + 2, y: base.y + 26))
        pot.line(to: NSPoint(x: base.x + 38, y: base.y + 26))
        pot.line(to: NSPoint(x: base.x + 32, y: base.y))
        pot.line(to: NSPoint(x: base.x + 8, y: base.y))
        pot.close()
        Palette.rgb(evening ? 0x9A4E36 : 0xC96B46).setFill()
        pot.fill()
        Palette.rgb(0x000000, 0.12).setFill()
        NSBezierPath(rect: NSRect(x: base.x + 2, y: base.y + 21, width: 36, height: 5)).fill()
    }
}

/// Draws the room. It only redraws when the window changes size or the light changes,
/// so playing a video costs nothing here.
final class RoomCanvas: NSView {
    var evening = false { didSet { if evening != oldValue { needsDisplay = true } } }

    override func draw(_ dirtyRect: NSRect) {
        RoomPainter.paint(in: bounds, evening: evening)
    }
}

/// Light from the screen spilling onto the wall: a soft halo that hugs the frame's edges
/// and takes the picture's colour. The frame itself covers the middle, so only the spill shows.
final class GlowView: NSView {
    private let halo = CALayer()
    /// How far this view reaches past the frame on each side (left, top, right, bottom).
    var reach = NSEdgeInsets(top: 130, left: 150, bottom: 110, right: 150) { didSet { needsLayout = true } }
    var cornerRadius: CGFloat = 20 { didSet { needsLayout = true } }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        halo.shadowOffset = .zero
        halo.shadowRadius = 70
        halo.shadowOpacity = 1
        layer?.addSublayer(halo)
        setColour(Palette.rgb(0xFFC56B), animated: false)
        alphaValue = 0
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        halo.frame = bounds
        // In a flipped-or-not layer the inner rectangle is the same: bottom inset is measured from y = 0.
        let inner = CGRect(x: reach.left, y: reach.bottom,
                           width: max(0, bounds.width - reach.left - reach.right),
                           height: max(0, bounds.height - reach.top - reach.bottom))
        halo.shadowPath = CGPath(roundedRect: inner.insetBy(dx: 8, dy: 8), cornerWidth: cornerRadius,
                                 cornerHeight: cornerRadius, transform: nil)
        CATransaction.commit()
    }

    func setColour(_ colour: NSColor, animated: Bool) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(animated ? 0.8 : 0)
        CATransaction.setDisableActions(!animated)
        halo.shadowColor = colour.withAlphaComponent(0.85).cgColor
        CATransaction.commit()
    }
}
