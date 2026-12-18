import AppKit
import AVFoundation
import CoreImage

/// Takes a small, soft copy of the picture four times a second, so the window around the video
/// can be filled with the picture's own light.
final class AmbientSampler {
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        // the decoder hands over a small frame: only a 96×54 copy is made of it
        kCVPixelBufferWidthKey as String: 192, kCVPixelBufferHeightKey as String: 108,
    ])
    private weak var item: AVPlayerItem?
    private var timer: Timer?
    var onFrame: ((CGImage) -> Void)?

    private static let context = CIContext(options: [.cacheIntermediates: false])

    func attach(to newItem: AVPlayerItem) {
        detach()
        newItem.add(output)
        item = newItem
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
              let field = Self.field(from: CIImage(cvPixelBuffer: buffer)) else { return }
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
