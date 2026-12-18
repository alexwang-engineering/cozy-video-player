import Foundation

extension Subtitles {
    /// Puts back the blank line some converters leave out between cues. Without it the next cue's
    /// number and times showed on screen inside the cue before ("First 2 00:00:03,000 -- …"),
    /// and that next cue never showed at all.
    static func separatingCues(_ text: String) -> String {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
        var out: [String] = []
        for line in lines {
            if line.contains("-->"), let last = out.last, !last.trimmingCharacters(in: .whitespaces).isEmpty {
                // The cue number, if any, goes with the times it stands above.
                let number = last.trimmingCharacters(in: .whitespaces).allSatisfy(\.isNumber) ? out.removeLast() : nil
                if let previous = out.last, !previous.trimmingCharacters(in: .whitespaces).isEmpty { out.append("") }
                if let number { out.append(number) }
            }
            out.append(line)
        }
        return out.joined(separator: "\n")
    }

    /// Self-test: cues run together with no blank lines come apart.
    static func missingBlankLinesSample() -> Bool {
        let text = "1\n00:00:01,000 --> 00:00:02,000\nFirst\n2\n00:00:03,000 --> 00:00:04,000\nSecond\n\n3\n00:00:05,000 --> 00:00:06,000\nThird\n"
        let cues = parse(separatingCues(text)).map(\.text)
        let webVTT = parse(separatingCues("WEBVTT\n\n00:01.000 --> 00:02.000\nOne\n00:03.000 --> 00:04.000\nTwo\n")).map(\.text)
        return cues == ["First", "Second", "Third"] && webVTT == ["One", "Two"]
    }
}
