import Foundation

// MARK: - 原生离线拼音工具（iOS 系统 CoreFoundation 转换，无需第三方库）
enum PinyinHelper {
    static func syllables(_ text: String, henanAccent: Bool) -> [String] {
        let mutable = NSMutableString(string: text)
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let latin = mutable as String
        var out: [String] = []
        for part in latin.split(separator: " ") {
            var cleaned = ""
            for ch in String(part).lowercased() where ch.isLetter || ch.isNumber {
                cleaned.append(ch)
            }
            if !cleaned.isEmpty {
                out.append(henanAccent ? normalizeAccent(cleaned) : cleaned)
            }
        }
        return out
    }

    static func normalizeAccent(_ syl: String) -> String {
        var s = syl
        if s.hasPrefix("zh") { s = "z" + String(s.dropFirst(2)) }
        else if s.hasPrefix("ch") { s = "c" + String(s.dropFirst(2)) }
        else if s.hasPrefix("sh") { s = "s" + String(s.dropFirst(2)) }
        if s.hasSuffix("ang") { s = String(s.dropLast(3)) + "an" }
        else if s.hasSuffix("eng") { s = String(s.dropLast(3)) + "en" }
        else if s.hasSuffix("ing") { s = String(s.dropLast(3)) + "in" }
        return s
    }

    static func syllableSimilarity(_ a: String, _ b: String, henanAccent: Bool) -> Float {
        let sa = syllables(a, henanAccent: henanAccent)
        let sb = syllables(b, henanAccent: henanAccent)
        if sa.isEmpty || sb.isEmpty { return 0 }
        if sa == sb { return 1 }
        if sa.count != sb.count { return 0 }
        var sum: Float = 0
        for i in 0..<sa.count {
            let u = sa[i]
            let v = sb[i]
            if u == v {
                sum += 1
            } else {
                let d = Int(editDistance(u, v))
                if u.count >= 3 && v.count >= 3 && d == 1 {
                    sum += 0.7
                } else if u.count == 1 || v.count == 1 {
                    sum += 0
                } else {
                    sum += max(0, 1 - Float(d) / Float(max(u.count, v.count)))
                }
            }
        }
        return sum / Float(sa.count)
    }

    static func editDistance(_ a: String, _ b: String) -> Int {
        let ac = Array(a), bc = Array(b)
        var prev = Array(0...bc.count)
        var curr = [Int](repeating: 0, count: bc.count + 1)
        for i in 1...ac.count {
            curr[0] = i
            for j in 1...bc.count {
                let cost = ac[i - 1] == bc[j - 1] ? 0 : 1
                curr[j] = min(curr[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
            }
            prev = curr
        }
        return prev[bc.count]
    }
}

// MARK: - 空间自动归类
enum RoomClassifier {
    private static let explicitKeywords: [(RoomCategory, [String])] = [
        (.bathroom, ["卫生间", "洗手间", "厕所", "浴室", "洗漱间", "卫浴室"]),
        (.living, ["客厅", "起居室", "会客厅"]),
        (.kitchen, ["厨房", "厨房间", "灶台间"]),
        (.study, ["书房", "工作室", "办公室", "写字间"]),
        (.dining, ["餐厅", "饭厅", "吃饭的地方"]),
        (.balcony, ["阳台", "露台", "飘窗台"]),
        (.entryway, ["玄关", "门口", "入户", "大门旁", "门厅"]),
        (.storage, ["储物间", "储藏室", "杂物间", "储藏间", "储物室", "地下室", "仓库"]),
        (.bedroom, ["卧室", "主卧", "次卧", "儿童房", "老人房", "客房", "房间", "床头"])
    ]

    private static let furnitureKeywords: [(RoomCategory, [String])] = [
        (.living, ["沙发", "茶几", "电视柜", "电视", "边几", "斗柜", "按摩椅", "幕布"]),
        (.bedroom, ["床头柜", "衣柜", "衣橱", "枕头", "枕下", "床上", "床垫", "梳妆台", "床底", "床边", "被子"]),
        (.kitchen, ["冰箱", "冰柜", "灶台", "橱柜", "油烟机", "微波炉", "烤箱", "洗碗机", "水槽", "水池", "电饭煲", "高压锅", "压力锅", "菜板", "刀架", "调味架", "碗柜", "碗筷", "锅架"]),
        (.bathroom, ["马桶", "洗手池", "洗手台", "洗漱台", "淋浴", "花洒", "浴缸", "浴室柜", "洗衣机", "烘干机", "毛巾架", "镜柜"]),
        (.study, ["书桌", "书架", "书柜", "电脑桌", "办公桌", "文件柜", "文件盒", "笔筒", "打印机", "文具"]),
        (.dining, ["餐桌", "饭桌", "餐边柜", "酒柜", "餐台"]),
        (.balcony, ["晾衣架", "晾晒架", "花架", "花盆"]),
        (.entryway, ["鞋柜", "鞋架", "挂钩", "门后", "门把", "钥匙盘", "置物盘"]),
        (.storage, ["收纳箱", "储物箱", "纸箱", "货架", "工具柜"])
    ]

    static func classify(_ location: String) -> RoomCategory {
        let loc = location.replacingOccurrences(of: " ", with: "")
        if loc.isEmpty { return .other }
        for (room, keys) in explicitKeywords where keys.contains(where: { loc.contains($0) }) {
            return room
        }
        for (room, keys) in furnitureKeywords where keys.contains(where: { loc.contains($0) }) {
            return room
        }
        return .other
    }

    static func normalizeLocation(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
        while let last = s.last, "，。！？,.!?的".contains(last) {
            s.removeLast()
        }
        while s.hasSuffix("了") && s.count > 1 {
            s.removeLast()
        }
        return s
    }
}

// MARK: - 河南方言规则与拼音纠错
enum HenanDialect {
    private static let tailParticles = ["中嘞", "中中", "中啊", "嘞", "哩", "咧", "啦"]
    private static let leadingDialect = [
        "恁给俺记一下", "给俺记一下", "恁帮俺记一下", "恁帮俺",
        "帮俺记一下", "帮俺记", "给俺记", "俺给你说", "俺跟你说", "俺跟你说说", "恁听俺说", "给俺说"
    ]
    private static let itemFixes: [(String, String)] = [
        ("要是", "钥匙"), ("药匙", "钥匙"), ("腰匙", "钥匙"), ("眼晴", "眼镜"), ("遥空器", "遥控器")
    ]

    static func normalizeDialectText(_ input: String) -> String {
        var s = input
        var changed = true
        while changed {
            changed = false
            for p in leadingDialect where s.hasPrefix(p) && s.count > p.count {
                s = String(s.dropFirst(p.count))
                changed = true
            }
        }
        if s.hasPrefix("俺的") && s.count > 2 {
            s = "我的" + String(s.dropFirst(2))
        }
        for t in tailParticles where s.hasSuffix(t) && s.count > t.count {
            s = String(s.dropLast(t.count))
            break
        }
        return s
    }

    static func cleanDialectItem(_ input: String) -> String {
        var out = input
        for (from, to) in itemFixes { out = out.replacingOccurrences(of: from, with: to) }
        if out.hasPrefix("俺家") && out.count > 2 { out = String(out.dropFirst(2)) }
        return out
    }

    static func correctLocationPinyin(_ location: String, henanAccent: Bool) -> String {
        if location.count < 2 { return location }
        let vocab = [
            "电视柜", "床头柜", "餐边柜", "储物间", "卫生间", "微波炉", "洗衣机", "电饭煲",
            "洗碗池", "洗手台", "电脑桌", "文件柜", "鞋柜", "茶几", "沙发", "客厅", "卧室",
            "厨房", "书房", "餐厅", "阳台", "玄关", "衣柜", "抽屉", "冰箱", "橱柜", "灶台",
            "马桶", "花洒", "书桌", "书架", "餐桌", "晾衣架"
        ]
        var chars = Array(location)
        var replaced = [Bool](repeating: false, count: chars.count)
        for word in vocab {
            let wl = word.count
            if location.count < wl { continue }
            for i in 0...(location.count - wl) {
                let overlap = (i..<(i + wl)).contains(where: { replaced[$0] })
                if overlap { continue }
                let sub = String(chars[i..<(i + wl)])
                if sub != word && !sub.contains("的") {
                    let sim = PinyinHelper.syllableSimilarity(sub, word, henanAccent: henanAccent)
                    if sim >= 0.80 && isChineseLike(sub) {
                        for k in 0..<wl { chars[i + k] = Array(word)[k] }
                        for k in i..<(i + wl) { replaced[k] = true }
                    }
                }
            }
        }
        return String(chars)
    }

    private static func isChineseLike(_ s: String) -> Bool {
        var count = 0
        for c in s where c.unicodeScalars.first.map({ $0.value >= 0x4E00 && $0.value <= 0x9FFF }) ?? false {
            count += 1
        }
        return count >= s.count - 1
    }
}

// MARK: - 物品模糊与拼音匹配
enum ItemMatcher {
    static func rank(query: String, items: [ItemRecord], henanAccent: Bool) -> [ItemRecord] {
        let q = IntentParser.normalizeItem(query)
        if q.isEmpty { return [] }
        let scored: [(ItemRecord, Int)] = items.compactMap { item in
            let s = scoreOne(q, item.normalizedName, henanAccent)
            return s > 0 ? (item, s) : nil
        }
        return scored.sorted { a, b in
            if a.1 != b.1 { return a.1 > b.1 }
            return a.0.updatedAt > b.0.updatedAt
        }.map { $0.0 }
    }

    private static func scoreOne(_ q: String, _ name: String, _ henanAccent: Bool) -> Int {
        if q == name { return 10000 }
        var score = 0
        if q.count >= 2 && name.contains(q) {
            score = max(score, 2000 - (name.count - q.count) * 20)
        }
        if name.count >= 2 && q.contains(name) {
            score = max(score, 1800 - (q.count - name.count) * 20)
        }
        if q.count >= 2 && name.count >= 2 {
            let dist = levenshtein(q, name, maxDist: 2)
            if dist == 1 { score = max(score, 900) }
            if dist == 2 && max(q.count, name.count) >= 4 { score = max(score, 600) }
            if name.count == q.count {
                let py = PinyinHelper.syllableSimilarity(q, name, henanAccent: henanAccent)
                if py >= 0.999 { score = max(score, 1700) }
                else if henanAccent && py >= 0.80 { score = max(score, 1300) }
            }
        }
        return score
    }

    private static func levenshtein(_ a: String, _ b: String, maxDist: Int) -> Int {
        let ac = Array(a), bc = Array(b)
        var prev = Array(0...bc.count)
        var curr = [Int](repeating: 0, count: bc.count + 1)
        for i in 1...ac.count {
            curr[0] = i
            var rowMin = curr[0]
            for j in 1...bc.count {
                let cost = ac[i - 1] == bc[j - 1] ? 0 : 1
                curr[j] = min(curr[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
                if curr[j] < rowMin { rowMin = curr[j] }
            }
            if rowMin > maxDist { return maxDist + 1 }
            prev = curr
        }
        return prev[bc.count]
    }
}

// MARK: - 意图解析器（与安卓一致）
enum IntentParser {
    private static let placementVerbs = [
        "放在", "放到", "搁在", "搁到", "塞在", "塞进", "收在", "收进", "收到",
        "存在", "存入", "摆在", "摆放", "归置在", "归置到", "放进", "扔到", "丢在",
        "撂在", "撂到", "墩在", "墩到", "擉在", "擉到",
        "放", "搁", "塞", "撂", "墩"
    ]

    private static let leadingPrefixes = [
        "你好小助手", "小助手你好", "小助手", "喂小助手", "你好",
        "帮我记一下", "帮我记住一下", "帮我记住", "帮我记", "帮我记录一下", "帮我记录",
        "请记住一下", "请记住", "请帮我记住", "请帮我记一下", "麻烦记一下",
        "记一下", "记住一下", "记住", "记录一下", "记录下来", "记录", "记好",
        "我告诉你", "告诉你", "跟你说一下", "和你说一下", "听我说",
        "现在", "刚才", "刚刚", "嗯", "那个"
    ]

    private static let queryMarkers = [
        "放在哪里", "放哪里了", "放在哪儿", "放哪儿了", "放到哪里", "放到哪儿",
        "放在哪", "放在哪了", "放哪里", "放哪儿", "放哪了", "放到哪", "搁在哪", "搁哪了",
        "在哪里", "在哪儿", "在哪", "哪里", "哪儿", "的位置在哪里", "的位置在哪", "的位置",
        "去哪里了", "去哪了", "到哪里去了", "去哪儿了", "找不到了", "找不着",
        "搁在哪里", "搁在哪儿", "搁哪儿了", "搁哪里了", "搁在哪", "搁哪儿", "搁哪里", "搁哪了", "搁哪",
        "搁哪儿去了", "搁哪去了", "弄哪儿了", "弄哪里了", "弄哪了", "弄哪儿去了", "弄哪里去了", "弄哪去了",
        "弄哪儿", "弄哪里", "弄哪", "在哪疙瘩", "搁哪疙瘩", "啥地方"
    ]

    private static let queryPrefixes = [
        "请问一下", "请问", "帮我找一下", "帮我找找", "帮我找", "帮我查一下", "帮我查",
        "帮忙找一下", "找找看", "找一下", "查找一下", "查找", "找找", "查一下",
        "你知道", "知不知道", "告诉我", "我想知道", "看看", "查一查", "找"
    ]

    private static let itemLeadingNoise = ["把", "将", "我的", "我家", "那个", "这个", "请", "嗯", "的"]

    private static let roomAliases: [String: RoomCategory] = [
        "客厅": .living, "起居室": .living,
        "卧室": .bedroom, "房间": .bedroom, "主卧": .bedroom, "次卧": .bedroom,
        "厨房": .kitchen,
        "卫生间": .bathroom, "洗手间": .bathroom, "厕所": .bathroom, "浴室": .bathroom,
        "书房": .study, "餐厅": .dining, "阳台": .balcony,
        "玄关": .entryway, "门口": .entryway,
        "储物间": .storage, "储藏室": .storage, "杂物间": .storage
    ]

    static func cleanRaw(_ raw: String, henanDialect: Bool) -> String {
        var s = raw.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "[，。！？、,.!?~～…\"'“”‘’（）()【】\\[\\]]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var changed = true
        while changed {
            changed = false
            for p in leadingPrefixes where s.hasPrefix(p) && s.count > p.count {
                s = String(s.dropFirst(p.count))
                changed = true
            }
        }
        if henanDialect { s = HenanDialect.normalizeDialectText(s) }
        return s
    }

    static func normalizeItem(_ name: String) -> String {
        var s = name.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "，。、,.\"“”"))
        for n in ["我的", "我家"] where s.hasPrefix(n) && s.count > n.count {
            s = String(s.dropFirst(n.count))
        }
        return s.replacingOccurrences(of: "要是", with: "钥匙").lowercased()
    }

    static func parse(_ raw: String, henanDialect: Bool = true) -> ParsedIntent {
        let text = cleanRaw(raw, henanDialect: henanDialect)
        if text.isEmpty { return .help("没有听到内容") }

        if let match = firstRegexGroup(in: text, pattern: "^(?:删除|删掉|忘掉|忘记|移除)(.+)$") {
            let item = cleanItem(match, henanDialect: henanDialect)
            if !item.isEmpty { return .delete(item: item) }
        }

        if let group = firstRegexGroup(in: text, pattern: "^(.{1,8}?)(?:有什么|有啥|有哪些|都有什么|都有啥|有哪些东西|有什么东西|有啥东西|放的啥|放了什么|放着什么).*$" ) {
            var key = group
            if key.hasSuffix("里") { key.removeLast() }
            if key.hasSuffix("内") { key.removeLast() }
            if let room = resolveRoom(key) { return .listRoom(room: room) }
        }

        if let (idx, len) = findQueryMarker(text) {
            var itemPart = prefix(text, idx)
            itemPart = stripQueryPrefixes(itemPart)
            for suffix in ["的位置", "位置", "到底", "究竟", "现在"] where itemPart.hasSuffix(suffix) && itemPart.count > suffix.count {
                itemPart = String(itemPart.dropLast(suffix.count))
            }
            _ = len
            itemPart = cleanItem(itemPart, henanDialect: henanDialect)
            if !itemPart.isEmpty { return .query(item: itemPart) }
        }

        let stripped = stripQueryPrefixes(text)
        if stripped != text && !stripped.isEmpty && !hasPlacementVerb(stripped) {
            var c = stripped
            if c.hasSuffix("呢") || c.hasSuffix("吗") { c.removeLast() }
            let item = cleanItem(c, henanDialect: henanDialect)
            if !item.isEmpty { return .query(item: item) }
        }

        if (text.hasSuffix("呢") || text.hasSuffix("吗")) && text.count <= 12 {
            let item = cleanItem(String(text.dropLast()), henanDialect: henanDialect)
            if !item.isEmpty { return .query(item: item) }
        }

        if let store = parseStore(text, henanDialect: henanDialect) { return store }

        if text.count <= 8 {
            let item = cleanItem(text, henanDialect: henanDialect)
            if !item.isEmpty { return .query(item: item) }
        }
        return .help("没太理解这句话")
    }

    private static func parseStore(_ text: String, henanDialect: Bool) -> ParsedIntent? {
        var bestIdx = -1
        var bestVerb = ""
        for v in placementVerbs {
            if let idx = charIndexOf(text, v), idx > 0 {
                if bestIdx == -1 || idx < bestIdx || (idx == bestIdx && v.count > bestVerb.count) {
                    bestIdx = idx
                    bestVerb = v
                }
            }
        }
        if bestIdx > 0 {
            let rawItem = prefix(text, bestIdx)
            var rawLoc = String(text.dropFirst(bestIdx + bestVerb.count))
            if rawLoc.hasPrefix("了") { rawLoc = String(rawLoc.dropFirst()) }
            if rawLoc.hasPrefix("在") { rawLoc = String(rawLoc.dropFirst()) }
            if rawLoc.hasSuffix("那里") { rawLoc = String(rawLoc.dropLast(2)) }
            if rawLoc.hasSuffix("这里") { rawLoc = String(rawLoc.dropLast(2)) }
            let item = cleanItem(rawItem, henanDialect: henanDialect)
            let loc = finalizeLocation(rawLoc, henanDialect: henanDialect)
            if !item.isEmpty && !loc.isEmpty {
                return .store(item: item, location: loc, room: RoomClassifier.classify(loc))
            }
        }

        if let idx = charIndexOf(text, "位置是"), idx > 0 {
            let item = cleanItem(prefix(text, idx), henanDialect: henanDialect)
            var rawLoc = String(text.dropFirst(idx + 3))
            if rawLoc.hasPrefix("在") { rawLoc = String(rawLoc.dropFirst()) }
            let loc = finalizeLocation(rawLoc, henanDialect: henanDialect)
            if !item.isEmpty && !loc.isEmpty {
                return .store(item: item, location: loc, room: RoomClassifier.classify(loc))
            }
        }

        if let idx = charIndexOf(text, "在"), idx > 0 {
            let item = cleanItem(prefix(text, idx), henanDialect: henanDialect)
            let loc = finalizeLocation(String(text.dropFirst(idx + 1)), henanDialect: henanDialect)
            if !item.isEmpty && !loc.isEmpty {
                return .store(item: item, location: loc, room: RoomClassifier.classify(loc))
            }
        }
        return nil
    }

    private static func finalizeLocation(_ rawLoc: String, henanDialect: Bool) -> String {
        var loc = RoomClassifier.normalizeLocation(rawLoc)
        if loc.hasSuffix("那儿") { loc = String(loc.dropLast(2)) }
        if loc.hasSuffix("这儿") { loc = String(loc.dropLast(2)) }
        while let last = loc.last, last == "的" || last == "了" { loc.removeLast() }
        if henanDialect { loc = HenanDialect.correctLocationPinyin(loc, henanAccent: true) }
        return loc
    }

    private static func findQueryMarker(_ text: String) -> (Int, Int)? {
        var best: (Int, Int)? = nil
        for m in queryMarkers {
            if let idx = charIndexOf(text, m), idx > 0 {
                if best == nil || idx < best!.0 || (idx == best!.0 && m.count > best!.1) {
                    best = (idx, m.count)
                }
            }
        }
        return best
    }

    private static func stripQueryPrefixes(_ s: String) -> String {
        var out = s
        var changed = true
        while changed {
            changed = false
            for p in queryPrefixes where out.hasPrefix(p) && out.count > p.count {
                out = String(out.dropFirst(p.count))
                changed = true
            }
        }
        return out
    }

    private static func hasPlacementVerb(_ text: String) -> Bool {
        placementVerbs.contains(where: { text.contains($0) }) || text.contains("在")
    }

    private static func cleanItem(_ raw: String, henanDialect: Bool) -> String {
        var s = raw.trimmingCharacters(in: CharacterSet(charactersIn: "的、了"))
        var changed = true
        while changed {
            changed = false
            for n in itemLeadingNoise where s.hasPrefix(n) && s.count > n.count {
                s = String(s.dropFirst(n.count))
                changed = true
            }
        }
        for suffix in ["放哪儿了", "放在哪", "的位置", "放在哪里"] where s.hasSuffix(suffix) && s.count > suffix.count {
            s = String(s.dropLast(suffix.count))
        }
        while let last = s.last, last == "的" || last == "了" { s.removeLast() }
        let hom = s.replacingOccurrences(of: "要是", with: "钥匙")
        return henanDialect ? HenanDialect.cleanDialectItem(hom) : hom
    }

    private static func resolveRoom(_ key: String) -> RoomCategory? {
        if let r = roomAliases[key] { return r }
        for (k, r) in roomAliases where key.contains(k) { return r }
        return nil
    }

    private static func prefix(_ s: String, _ n: Int) -> String { String(s.prefix(n)) }

    private static func charIndexOf(_ text: String, _ needle: String) -> Int? {
        guard let range = text.range(of: needle) else { return nil }
        return text.distance(from: text.startIndex, to: range.lowerBound)
    }

    private static func firstRegexGroup(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
              let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: (text as NSString).length)),
              match.numberOfRanges > 1 else { return nil }
        let r = match.range(at: 1)
        if r.location == NSNotFound { return nil }
        return (text as NSString).substring(with: r)
    }
}
