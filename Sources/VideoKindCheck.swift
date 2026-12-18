import Foundation

extension VideoKind {
    /// Self-test: phone, DVD and camcorder files are taken as videos.
    static func moreTypesSample() -> Bool {
        ["Holiday.MTS", "clip.m2ts", "rec.ts", "old.mpg", "dvd.mpeg", "phone.3gp"].allSatisfy(isVideoName)
    }
}
