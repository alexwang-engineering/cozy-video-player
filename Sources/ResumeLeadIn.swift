extension ResumeStore {
    /// Carrying on starts a few seconds before where you stopped, so the sentence you were in
    /// is heard again from its start instead of from the middle of a word.
    static let leadIn: Double = 5

    static func startPoint(_ position: Double) -> Double { max(0, position - leadIn) }

    /// Self-test: 5 seconds back, never before the start.
    static func leadInSample() -> Bool { startPoint(723) == 718 && startPoint(3) == 0 }
}
