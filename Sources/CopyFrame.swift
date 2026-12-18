import AppKit
import AVFoundation

extension RootView {
    /// Puts the picture on screen on the clipboard, at the video's full size and the right way up.
    func copyFrame(to pasteboard: NSPasteboard = .general) {
        guard let item = player.currentItem else { return }
        let time = item.currentTime()
        let generator = AVAssetImageGenerator(asset: item.asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        Task { @MainActor [weak self] in
            do {
                let image = try await generator.image(at: time).image
                pasteboard.clearContents()
                pasteboard.writeObjects([NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))])
                self?.note("Picture at \(formatTime(time.seconds)) copied")
            } catch {
                self?.note("This picture could not be copied")
            }
        }
    }
}
