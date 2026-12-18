extension Subtitles {
    /// Self-test: two cues with the same start both show; a cue that runs on into the next one gives way to it.
    static func overlapSample() -> Bool {
        let cues = parse("1\n00:00:01,000 --> 00:00:03,000\n你好\n\n2\n00:00:01,000 --> 00:00:03,000\nHello\n\n"
                         + "3\n00:00:10,000 --> 00:00:12,400\nFirst line\n\n4\n00:00:12,000 --> 00:00:14,000\nNext line\n")
        return cue(at: 2, in: cues)?.text == "你好\nHello"
            && cue(at: 12.2, in: cues)?.text == "Next line"
            && cue(at: 11, in: cues)?.text == "First line"
            && cue(at: 5, in: cues) == nil
    }
}
