import Foundation

/// Settings kept in memory only, for the self-test. A real settings store left an empty
/// "tonight-selftest-….plist" in ~/Library/Preferences after every run, and so after every build:
/// removing its domain empties it, and the system writes the empty file back even if it is deleted.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    // Every reader and writer is overridden, so nothing can fall through to the real settings.
    override func object(forKey key: String) -> Any? { values[key] }
    override func value(forKey key: String) -> Any? { values[key] }
    override func register(defaults registrationDictionary: [String: Any]) {
        for (key, value) in registrationDictionary where values[key] == nil { values[key] = value }
    }
    override func set(_ value: Float, forKey key: String) { values[key] = value }
    override func set(_ url: URL?, forKey key: String) { values[key] = url }
    override func float(forKey key: String) -> Float { (values[key] as? NSNumber)?.floatValue ?? 0 }
    override func url(forKey key: String) -> URL? { values[key] as? URL }
    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Int, forKey key: String) { values[key] = value }
    override func set(_ value: Double, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
    override func removeObject(forKey key: String) { values[key] = nil }
    override func dictionary(forKey key: String) -> [String: Any]? { values[key] as? [String: Any] }
    override func array(forKey key: String) -> [Any]? { values[key] as? [Any] }
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func double(forKey key: String) -> Double { (values[key] as? NSNumber)?.doubleValue ?? 0 }
    override func integer(forKey key: String) -> Int { (values[key] as? NSNumber)?.intValue ?? 0 }
    override func bool(forKey key: String) -> Bool { (values[key] as? NSNumber)?.boolValue ?? false }
    override func removePersistentDomain(forName domainName: String) { values = [:] }

    static func make() -> MemoryDefaults { MemoryDefaults(suiteName: nil)! }
}
