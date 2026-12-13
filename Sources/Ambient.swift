import AppKit
import AVFoundation
import CoreImage

/// Reads the colour at the left and right edges of the picture four times a second,
/// so the wall around the screen can glow with it.
final class AmbientSampler {
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    ])
    private weak var item: AVPlayerItem?
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let sRGB = CGColorSpace(name: CGColorSpace.sRGB)
    private var timer: Timer?
    var onColour: ((NSColor) -> Void)?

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
              let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        let extent = image.extent
        let strip = extent.width * 0.18
        guard let left = average(image, CGRect(x: extent.minX, y: extent.minY, width: strip, height: extent.height)),
              let right = average(image, CGRect(x: extent.maxX - strip, y: extent.minY, width: strip, height: extent.height))
        else { return }
        onColour?(Self.glow(red: (left.0 + right.0) / 2, green: (left.1 + right.1) / 2, blue: (left.2 + right.2) / 2))
    }

    private func average(_ image: CIImage, _ rect: CGRect) -> (CGFloat, CGFloat, CGFloat)? {
        guard let filter = CIFilter(name: "CIAreaAverage",
                                    parameters: [kCIInputImageKey: image, kCIInputExtentKey: CIVector(cgRect: rect)]),
              let result = filter.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(result, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: sRGB)
        return (CGFloat(pixel[0]) / 255, CGFloat(pixel[1]) / 255, CGFloat(pixel[2]) / 255)
    }

    /// Light on a wall is softer than the picture: a little more colour, never black, never glaring.
    static func glow(red: CGFloat, green: CGFloat, blue: CGFloat) -> NSColor {
        let colour = NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        colour.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return NSColor(hue: hue, saturation: min(1, saturation * 1.25),
                       brightness: min(0.92, max(0.38, brightness * 1.2)), alpha: 1)
    }
}
