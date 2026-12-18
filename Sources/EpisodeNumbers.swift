import Foundation

extension Series {
    /// Episode names written with Chinese numerals (第一集, 第二集 … 第十一集) sort by their number:
    /// the numerals after 第 become digits, and the usual Finder order does the rest.
    static func orderKey(_ name: String) -> String {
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
        ]
    }
}
