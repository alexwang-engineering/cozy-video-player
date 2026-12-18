import Foundation

extension ResumeStore {
    /// Self-test: a hand-edited entry of the wrong shape does not lose every other saved place.
    static func badEntrySample() -> Bool {
        let suite = "tonight-selftest-bad-entry"
        guard let defaults = UserDefaults(suiteName: suite) else { return false }
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["/tmp/good.mp4": ["position": 120.0, "duration": 600.0, "savedAt": 1.0],
                      "/tmp/bad.mp4": ["position": "two minutes"]], forKey: key)
        let store = ResumeStore(defaults: defaults)
        let keptBefore = store.position(for: URL(fileURLWithPath: "/tmp/good.mp4")) == 120
        store.save(position: 60, duration: 600, for: URL(fileURLWithPath: "/tmp/other.mp4"))
        return keptBefore && store.position(for: URL(fileURLWithPath: "/tmp/good.mp4")) == 120
    }
}
