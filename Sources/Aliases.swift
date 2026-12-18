import Foundation

extension VideoKind {
    /// The video a Finder alias or symbolic link points to; any other URL as it is.
    /// A dropped alias ("Film.mp4 alias") used to be refused as "not a video".
    static func resolved(_ url: URL) -> URL {
        guard url.isFileURL,
              let values = try? url.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey]),
              values.isAliasFile == true || values.isSymbolicLink == true,
              let target = try? URL(resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting]) else { return url }
        return target
    }

    /// Self-test: an alias and a symbolic link to a video count as that video.
    static func aliasSample() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("tonight-alias-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let video = dir.appendingPathComponent("Film.mp4")
        fm.createFile(atPath: video.path, contents: Data())
        let alias = dir.appendingPathComponent("Film.mp4 alias")
        let link = dir.appendingPathComponent("Film link")
        guard let bookmark = try? video.bookmarkData(options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil),
              (try? URL.writeBookmarkData(bookmark, to: alias)) != nil,
              (try? fm.createSymbolicLink(at: link, withDestinationURL: video)) != nil else { return false }
        return [alias, link].allSatisfy { isVideo($0) && resolved($0).resolvingSymlinksInPath() == video.resolvingSymlinksInPath() }
            && !isVideo(dir.appendingPathComponent("notes.txt"))
    }
}
