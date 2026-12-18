import Foundation

extension Series {
    /// Episode names written with Chinese numerals (第一集, 第二集 … 第十一集) sort by their number:
    /// the numerals after 第 become digits, and the usual Finder order does the rest.
    static func orderKey(_ name: String) -> String {
        let name = partNumbered(name)
        guard name.contains("第") else { return name }
        var out = ""
        var run = ""
        var afterDi = false
        func flush() {
            if !run.isEmpty { out += chineseNumber(run).map(String.init) ?? run; run = "" }
        }
        for ch in name {
            if afterDi, numeralValue[ch] != nil || unitValue[ch] != nil {
                run.append(ch)
                continue
            }
            flush()
            out.append(ch)
            afterDi = ch == "第"
        }
        flush()
        return out
    }

    /// A film in parts: 上/中/下 or 前/中/后 at the end of the name ("电影（上）", "电影 中集",
    /// "电影.后篇") become 1, 2, 3, since by character 中 sorts after 下 and before 前.
    static func partNumbered(_ name: String) -> String {
        let ext = (name as NSString).pathExtension
        let stem = ext.isEmpty ? name : String(name.dropLast(ext.count + 1))
        let ns = stem as NSString
        guard let match = partPattern.firstMatch(in: stem, range: NSRange(location: 0, length: ns.length)) else { return name }
        let separator = ns.substring(with: match.range(at: 2)), marker = ns.substring(with: match.range(at: 3))
        let suffix = match.range(at: 4).location == NSNotFound ? "" : ns.substring(with: match.range(at: 4))
        // "天上", "山下": a part marker needs a separator before it or 集/部/篇 after it
        guard !separator.isEmpty || !suffix.isEmpty || match.range(at: 1).length == 0 else { return name }
        let number = "上前".contains(marker) ? "1" : marker == "中" ? "2" : "3"
        let key = ns.replacingCharacters(in: match.range(at: 3), with: number)
        return ext.isEmpty ? key : key + "." + ext
    }

    private static let partPattern = try! NSRegularExpression(pattern: #"^(.*?)([\s._\-(（\[【]?)([上中下前后後])(集|部|篇)?([)）\]】]?)$"#)

    private static let numeralValue: [Character: Int] = ["零": 0, "〇": 0, "一": 1, "二": 2, "两": 2, "兩": 2, "三": 3, "四": 4,
                                                         "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
    private static let unitValue: [Character: Int] = ["十": 10, "百": 100, "千": 1000]

    /// 十一 → 11, 二十 → 20, 一百零五 → 105; nil for anything else.
    static func chineseNumber(_ s: String) -> Int? {
        var total = 0, digit = 0
        for ch in s {
            if let d = numeralValue[ch] { digit = d }
            else if let u = unitValue[ch] { total += (digit == 0 ? 1 : digit) * u; digit = 0 }
            else { return nil }
        }
        return total + digit
    }
}

extension Series {
    /// Self-test cases for Chinese episode numbers.
    static func chineseSamples() -> [(ok: Bool, name: String)] {
        let folder = ["第十集.mp4", "第一集.mp4", "第三集.mp4", "第十一集.mp4", "第二集.mp4", "第二十集.mp4"]
        return [
            (next(after: "第一集.mp4", in: folder) == "第二集.mp4", "第二集 follows 第一集"),
            (next(after: "第三集.mp4", in: folder) == "第十集.mp4", "第十集 follows 第三集"),
            (next(after: "第十一集.mp4", in: folder) == "第二十集.mp4", "第二十集 follows 第十一集"),
            (chineseNumber("一百零五") == 105 && chineseNumber("十") == 10 && chineseNumber("两") == 2, "Chinese numerals read as numbers"),
            (orderKey("我的第一次.mp4") == "我的第1次.mp4" && orderKey("一个人.mp4") == "一个人.mp4", "only numerals after 第 change"),
            (next(after: "电影（上）.mp4", in: ["电影（下）.mp4", "电影（中）.mp4", "电影（上）.mp4"]) == "电影（中）.mp4"
             && next(after: "片 中集.mkv", in: ["片 下集.mkv", "片 中集.mkv", "片 上集.mkv"]) == "片 下集.mkv"
             && next(after: "故事.前篇.mp4", in: ["故事.后篇.mp4", "故事.中篇.mp4", "故事.前篇.mp4"]) == "故事.中篇.mp4"
             && next(after: "上.mp4", in: ["下.mp4", "中.mp4", "上.mp4"]) == "中.mp4"
             && orderKey("天上.mp4") == "天上.mp4" && orderKey("山下.mp4") == "山下.mp4", "parts 上/中/下 and 前/中/后 in order"),
        ]
    }
}
