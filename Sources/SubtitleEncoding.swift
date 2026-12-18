import Foundation

extension Subtitles {
    /// Lets Foundation pick the encoding of a subtitle file that is not UTF-8, hinted towards the
    /// Chinese ones. Without it, Big5 (Traditional Chinese) and Shift JIS (Japanese) files were read
    /// as GB18030, which accepts almost any bytes, and the subtitles came out as nonsense.
    static func detected(_ data: Data) -> String? {
        let gb18030 = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        let big5 = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.big5.rawValue))
        let eucKR = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.EUC_KR.rawValue))   // Korean
        var text: NSString?
        var lossy = ObjCBool(false)
        let found = NSString.stringEncoding(for: data, encodingOptions: [.suggestedEncodingsKey: [gb18030, big5, eucKR], .allowLossyKey: false],
                                            convertedString: &text, usedLossyConversion: &lossy)
        guard found != 0, !lossy.boolValue else { return nil }
        return text as String?
    }
}

extension Subtitles {
    /// Self-test samples: the same subtitle saved in each encoding comes back as the same text.
    static func encodingSamples() -> [(ok: Bool, name: String)] {
        func enc(_ cf: CFStringEncodings) -> String.Encoding {
            String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(cf.rawValue)))
        }
        let samples: [(String, String.Encoding, String)] = [
            ("我們今天要聊的是一個非常有意思的話題", enc(.big5), "Traditional Chinese subtitles saved as Big5"),
            ("今日はとても良い天気ですね", .shiftJIS, "Japanese subtitles saved as Shift JIS"),
            ("我们今天要聊的是一个非常有意思的话题", enc(.GB_18030_2000), "a longer GB18030 subtitle"),
            ("Café crème, déjà vu à Noël", .windowsCP1252, "French subtitles saved as Windows-1252"),
            ("안녕하세요 오늘 날씨가 정말 좋네요", enc(.EUC_KR), "Korean subtitles saved as EUC-KR"),
        ]
        return samples.map { text, encoding, name in
            let file = "1\n00:00:01,000 --> 00:00:02,000\n\(text)\n"
            let back = file.data(using: encoding).flatMap(decode).map(parse)?.first?.text
            return (back == text, name)
        }
    }
}
