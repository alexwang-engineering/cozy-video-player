import Foundation

extension Subtitles {
    /// Puts back the blank line some converters leave out between cues. Without it the next cue's
    /// number and times showed on screen inside the cue before ("First 2 00:00:03,000 -- …"),
    /// and that next cue never showed at all.
    static func separatingCues(_ text: String) -> String {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            // A "blank" line holding spaces or a tab still ends a cue.
            .map { $0.trimmingCharacters(in: .whitespaces).isEmpty ? "" : $0 }
        let isWebVTT = lines.first?.hasPrefix("WEBVTT") == true || lines.first?.hasPrefix("\u{FEFF}WEBVTT") == true
        var out: [String] = []
        for line in lines {
            if isTiming(line), let last = out.last, !last.trimmingCharacters(in: .whitespaces).isEmpty {
                // The cue number, if any, goes with the times it stands above. In a WebVTT file
                // a number there is more likely the last line of the cue before.
                let isNumber = !isWebVTT && last.trimmingCharacters(in: .whitespaces).allSatisfy(\.isNumber)
                let number = isNumber ? out.removeLast() : nil
                if let previous = out.last, !previous.trimmingCharacters(in: .whitespaces).isEmpty { out.append("") }
                if let number { out.append(number) }
            }
            out.append(line)
        }
        return out.joined(separator: "\n")
    }

    /// "00:00:03,000 --> 00:00:04,000" or "00:03.000 --> 00:04.000 line:90%", not a line of dialogue with an arrow in it.
    static func isTiming(_ line: String) -> Bool {
        line.range(of: #"^\s*[\d:.,]+\s*-->\s*[\d:.,]+"#, options: .regularExpression) != nil
    }

    /// Self-test: cues run together with no blank lines come apart.
    static func missingBlankLinesSample() -> Bool {
        let text = "1\n00:00:01,000 --> 00:00:02,000\nFirst\n2\n00:00:03,000 --> 00:00:04,000\nSecond\n\n3\n00:00:05,000 --> 00:00:06,000\nThird\n"
        let cues = parse(separatingCues(text)).map(\.text)
        let webVTT = parse(separatingCues("WEBVTT\n\n00:01.000 --> 00:02.000\nOne\n00:03.000 --> 00:04.000\nTwo\n")).map(\.text)
        let spaces = parse(separatingCues("1\n00:00:01,000 --> 00:00:02,000\nFirst\n \n2\n00:00:03,000 --> 00:00:04,000\nSecond\n")).map(\.text)
        let arrow = parse(separatingCues("1\n00:00:01,000 --> 00:00:02,000\nFirst\nA --> B\n")).map(\.text)
        return cues == ["First", "Second", "Third"] && webVTT == ["One", "Two"] && spaces == ["First", "Second"] && arrow.count == 1 && arrow[0].hasPrefix("First\nA --")
    }
}
