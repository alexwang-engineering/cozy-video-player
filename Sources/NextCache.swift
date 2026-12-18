import Foundation

extension Series {
    private static var recent: (url: URL, at: Date, next: URL?)?

    /// For the menu check, which runs on every Space or arrow key press: the folder is listed
    /// at most once every 10 seconds, so a slow or sleeping drive doesn't stall each key.
    static func nextForMenu(after url: URL, now: Date = Date()) -> URL? {
        if let recent, recent.url == url, now.timeIntervalSince(recent.at) < 10 { return recent.next }
        let found = next(after: url)
        recent = (url, now, found)
        return found
    }
}
