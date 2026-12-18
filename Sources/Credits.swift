extension ResumeStore {
    /// Films and episodes end with minutes of credits. Stopping there means the video was watched,
    /// so it should leave the Tonight list instead of staying "4 min left" for good.
    static let creditsShare = 0.95
    static let creditsFromLength: Double = 20 * 60

    static func isInCredits(position: Double, duration: Double) -> Bool {
        duration >= creditsFromLength && position >= duration * creditsShare
    }

    /// Self-test: a 2-hour film stopped in its last 6 minutes is finished; a short clip keeps the 15-second rule.
    static func creditsSample() -> Bool {
        !isWorthKeeping(position: 7200 - 4 * 60, duration: 7200)
            && isWorthKeeping(position: 7200 - 8 * 60, duration: 7200)
            && isWorthKeeping(position: 580, duration: 600)
            && !isWorthKeeping(position: 590, duration: 600)
    }
}
