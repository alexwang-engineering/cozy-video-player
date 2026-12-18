extension Subtitles {
    /// Self-test: two cues with the same times both show; a long cue shows with a short one inside it.
    static func overlapSample() -> Bool {
        let cues = parse("1\n00:00:01,000 --> 00:00:03,000\n你好\n\n2\n00:00:01,000 --> 00:00:03,000\nHello\n\n"
                         + "3\n00:00:10,000 --> 00:00:20,000\n♪ La la la ♪\n\n4\n00:00:12,000 --> 00:00:13,000\nLook out!\n")
        return cue(at: 2, in: cues)?.text == "你好\nHello"
            && cue(at: 12.5, in: cues)?.text == "♪ La la la ♪\nLook out!"
            && cue(at: 15, in: cues)?.text == "♪ La la la ♪"
            && cue(at: 5, in: cues) == nil
    }
}
