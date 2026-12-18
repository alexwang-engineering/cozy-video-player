import Foundation

/// Settings kept in memory only, for the self-test. A real settings store left an empty
/// "tonight-selftest-….plist" in ~/Library/Preferences after every run, and so after every build:
/// removing its domain empties it, and the system writes the empty file back even if it is deleted.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func object(forKey key: String) -> Any? { values[key] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Int, forKey key: String) { values[key] = value }
    override func set(_ value: Double, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
    override func removeObject(forKey key: String) { values[key] = nil }
    override func dictionary(forKey key: String) -> [String: Any]? { values[key] as? [String: Any] }
    override func array(forKey key: String) -> [Any]? { values[key] as? [Any] }
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func double(forKey key: String) -> Double { values[key] as? Double ?? 0 }
    override func integer(forKey key: String) -> Int { values[key] as? Int ?? 0 }
    override func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    override func removePersistentDomain(forName domainName: String) { values = [:] }

    static func make() -> MemoryDefaults { MemoryDefaults(suiteName: nil)! }
}
