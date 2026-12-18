extension ResumeStore {
    /// Films and episodes end with minutes of credits. Stopping there means the video was watched,
    /// so it should leave the Tonight list instead of staying "4 min left" for good.
    static let creditsShare = 0.05
    static let creditsLongest: Double = 5 * 60
    static let creditsFromLength: Double = 20 * 60

    /// The last 5% of a video of 20 minutes or more, but never more than its last 5 minutes.
    static func isInCredits(position: Double, duration: Double) -> Bool {
        duration >= creditsFromLength && position >= duration - min(duration * creditsShare, creditsLongest)
    }

    /// Self-test: a 2-hour film stopped in its last 5 minutes is finished; a 45-minute episode in its
    /// last 2¼; a 3-hour one keeps a place 6 minutes before the end; a short clip keeps the 15-second rule.
    static func creditsSample() -> Bool {
        !isWorthKeeping(position: 7200 - 4 * 60, duration: 7200)
            && isWorthKeeping(position: 7200 - 6 * 60, duration: 7200)
            && !isWorthKeeping(position: 2700 - 2 * 60, duration: 2700)
            && isWorthKeeping(position: 2700 - 3 * 60, duration: 2700)
            && isWorthKeeping(position: 10800 - 6 * 60, duration: 10800)
            && isWorthKeeping(position: 580, duration: 600)
            && !isWorthKeeping(position: 590, duration: 600)
    }
}
