import Foundation

/// The subtitle file you picked or dropped for a video, so it comes back when you carry on with it.
/// Files found next to the video need no remembering: they are picked up by themselves.
struct SubtitleChoices {
    static let key = "chosenSubtitles"
    static let limit = 200
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// Newest last: [video path, subtitle path].
    private var pairs: [[String]] { (defaults.array(forKey: Self.key) as? [[String]]) ?? [] }

    func file(for video: URL) -> URL? {
        let videoKey = ResumeStore.key(video)
        guard let path = pairs.last(where: { $0.count == 2 && $0[0] == videoKey })?[1],
              FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Whether you turned subtitles off for this video (so files next to it are not used either).
    func isOff(for video: URL) -> Bool {
        pairs.last(where: { $0.count == 2 && $0[0] == ResumeStore.key(video) })?[1] == ""
    }

    func turnOff(for video: URL) { store("", for: video) }

    /// Remembers `subtitle` for `video`; nil forgets it.
    func remember(_ subtitle: URL?, for video: URL) { store(subtitle?.path, for: video) }

    private func store(_ path: String?, for video: URL) {
        let videoKey = ResumeStore.key(video)
        var kept = pairs.filter { $0.first != videoKey }
        if let path { kept.append([videoKey, path]) }
        defaults.set(Array(kept.suffix(Self.limit)), forKey: Self.key)
    }
}
