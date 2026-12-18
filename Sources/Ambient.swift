import AppKit
import AVFoundation
import CoreImage
import ImageIO

/// Takes a small, soft copy of the picture four times a second, so the window around the video
/// can be filled with the picture's own light.
final class AmbientSampler {
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    ])
    private weak var item: AVPlayerItem?
    /// Frames come out as recorded; a phone video filmed upright is turned only when shown.
    private var orientation = CGImagePropertyOrientation.up
    private var timer: Timer?
    var onFrame: ((CGImage) -> Void)?

    private static let context = CIContext(options: [.cacheIntermediates: false])

    func attach(to newItem: AVPlayerItem) {
        detach()
        newItem.add(output)
        item = newItem
        orientation = .up
        let asset = newItem.asset
        Task { @MainActor [weak self] in
            guard let track = try? await asset.loadTracks(withMediaType: .video).first,
                  let transform = try? await track.load(.preferredTransform),
                  let self, self.item === newItem else { return }
            self.orientation = Self.orientation(of: transform)
        }
    }

    /// The turn a video track's transform makes: upright, a quarter turn either way, or upside down.
    static func orientation(of transform: CGAffineTransform) -> CGImagePropertyOrientation {
        switch (transform.a.rounded(), transform.b.rounded(), transform.c.rounded(), transform.d.rounded()) {
        case (0, 1, -1, 0): return .right
        case (0, -1, 1, 0): return .left
        case (-1, 0, 0, -1): return .down
        default: return .up
        }
    }

    func detach() {
        stop()
        item?.remove(output)
        item = nil
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.sample() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func sample() {
        let time = output.itemTime(forHostTime: CACurrentMediaTime())
        guard output.hasNewPixelBuffer(forItemTime: time),
              let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil),
              let field = Self.field(from: CIImage(cvPixelBuffer: buffer).oriented(orientation)) else { return }
        onFrame?(field)
    }

    /// A 96×54 blurred, slightly richer copy of a frame. Shown stretched over the whole window,
    /// the smooth scaling does the rest of the softening at no cost.
    static func field(from image: CIImage) -> CGImage? {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return nil }
        let small = image.transformed(by: CGAffineTransform(scaleX: 96 / extent.width, y: 54 / extent.height))
        let target = CGRect(x: small.extent.minX, y: small.extent.minY, width: 96, height: 54)
        let soft = small.clampedToExtent()
            .applyingGaussianBlur(sigma: 4)
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.45, kCIInputBrightnessKey: -0.04])
            .cropped(to: target)
        return context.createCGImage(soft, from: target, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
    }

    static func field(from image: CGImage) -> CGImage? {
        field(from: CIImage(cgImage: image))
    }
}

/// The window's background while a video is on: the picture's own light, stretched and softened,
/// with a little shade at the bottom so the controls stay readable.
final class LightField: NSView {
    private let lightLayer = CALayer()
    private let shade = CAGradientLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        lightLayer.contentsGravity = .resizeAspectFill
        lightLayer.magnificationFilter = .linear
        lightLayer.minificationFilter = .linear
        lightLayer.opacity = 0.9
        // Bottom first (layers count up from the bottom): shade under the controls and under the title.
        shade.colors = [NSColor.black.withAlphaComponent(0.4).cgColor, NSColor.black.withAlphaComponent(0.05).cgColor,
                        NSColor.black.withAlphaComponent(0.05).cgColor, NSColor.black.withAlphaComponent(0.45).cgColor]
        shade.locations = [0, 0.3, 0.75, 1]
        layer?.addSublayer(lightLayer)
        layer?.addSublayer(shade)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // A little larger than the window, so the softened edges of the copy never show.
        lightLayer.frame = bounds.insetBy(dx: -bounds.width * 0.08, dy: -bounds.height * 0.08)
        shade.frame = bounds
        CATransaction.commit()
    }

    func show(_ image: CGImage?, animated: Bool) {
        if animated {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.6
            lightLayer.add(fade, forKey: "fade")
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lightLayer.contents = image
        CATransaction.commit()
    }
}
