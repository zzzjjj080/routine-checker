import Foundation

public struct Item: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    /// この項目と一緒に開くページ（ストレッチの YouTube など）。あれば行の右に「開く」ボタンが出る。
    /// 前の版のデータには無いが、Optional なので無ければ nil で読める。
    public var link: URL?

    public init(id: UUID = UUID(), title: String, link: URL? = nil) {
        self.id = id
        self.title = title
        self.link = link
    }
}

/// 時刻で通知する。
public struct TimeTrigger: Codable, Hashable, Sendable {
    public var weekdays: Set<Int>
    public var times: [TimeOfDay]

    public init(weekdays: Set<Int> = Weekdays.weekdays, times: [TimeOfDay] = [TimeOfDay(7)]) {
        self.weekdays = weekdays
        self.times = times
    }
}

/// 家にいる間、決まった間隔で通知する。
public struct HomeTrigger: Codable, Hashable, Sendable {
    public static let intervalChoices = [30, 60, 120]

    public var weekdays: Set<Int>
    public var start: TimeOfDay
    /// 鳴らす最後の時刻（この時刻ちょうどは鳴る）。`start` より前なら翌日の時刻とみなす。
    public var end: TimeOfDay
    public var intervalMinutes: Int

    public init(weekdays: Set<Int> = Weekdays.weekdays,
                start: TimeOfDay = TimeOfDay(18),
                end: TimeOfDay = TimeOfDay(23),
                intervalMinutes: Int = 60) {
        self.weekdays = weekdays
        self.start = start
        self.end = end
        self.intervalMinutes = intervalMinutes
    }
}

public enum Trigger: Codable, Hashable, Sendable {
    case none
    case times(TimeTrigger)
    case atHome(HomeTrigger)

    public var needsHome: Bool {
        if case .atHome = self { return true }
        return false
    }
}

public enum RoutineLayout: String, Codable, CaseIterable, Sendable {
    case tiles   // マス
    case list    // 縦に並ぶ
    case cards   // 1つずつ大きく
}

public enum Celebration: String, Codable, CaseIterable, Sendable {
    case glow
    case confetti
    case subtle
    case none
}

public struct RoutineStyle: Codable, Hashable, Sendable {
    public var layout: RoutineLayout
    public var themeID: Int
    public var celebration: Celebration

    public init(layout: RoutineLayout = .list, themeID: Int = 0, celebration: Celebration = .glow) {
        self.layout = layout
        self.themeID = themeID
        self.celebration = celebration
    }
}

public struct Routine: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var items: [Item]
    public var trigger: Trigger
    public var style: RoutineStyle

    /// チェックはこの日のものだけ有効。日が変われば自然に空になる（消しに行かなくてよい）。
    public var checked: Set<UUID>
    public var checkedDay: DayKey?
    public var lastCompletedAt: Date?

    /// やり残したまま家を出たら知らせるか。
    public var leaveCheck: Bool
    /// 家を出た知らせを最後に出した日（1日1回まで）。
    public var leaveAlertedDay: DayKey?

    public init(id: UUID = UUID(), name: String, items: [Item] = [], trigger: Trigger = .none,
                style: RoutineStyle = RoutineStyle()) {
        self.id = id
        self.name = name
        self.items = items
        self.trigger = trigger
        self.style = style
        self.checked = []
        self.checkedDay = nil
        self.lastCompletedAt = nil
        self.leaveCheck = false
        self.leaveAlertedDay = nil
    }

    enum CodingKeys: String, CodingKey {
        case id, name, items, trigger, style, checked, checkedDay, lastCompletedAt, leaveCheck, leaveAlertedDay
    }

    /// 前の版（2026-12-06 の b24）はリンクをリスト全体に1つ持っていた。読むときに項目へ移す。
    private enum LegacyKeys: String, CodingKey { case link }

    /// 後から足した項目は、前の版で保存したデータに無い。無ければ既定の値で読む（データを捨てない）。
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        items = try c.decode([Item].self, forKey: .items)
        trigger = try c.decode(Trigger.self, forKey: .trigger)
        style = try c.decode(RoutineStyle.self, forKey: .style)
        checked = try c.decode(Set<UUID>.self, forKey: .checked)
        checkedDay = try c.decodeIfPresent(DayKey.self, forKey: .checkedDay)
        lastCompletedAt = try c.decodeIfPresent(Date.self, forKey: .lastCompletedAt)
        leaveCheck = try c.decodeIfPresent(Bool.self, forKey: .leaveCheck) ?? false
        leaveAlertedDay = try c.decodeIfPresent(DayKey.self, forKey: .leaveAlertedDay)
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        if let old = try legacy.decodeIfPresent(URL.self, forKey: .link),
           !items.isEmpty, !items.contains(where: { $0.link != nil }) {
            items[0].link = old
        }
    }

    public init(name: String, text: String, trigger: Trigger = .none, style: RoutineStyle = RoutineStyle(),
                leaveCheck: Bool = false) {
        self.init(name: name, trigger: trigger, style: style)
        self.leaveCheck = leaveCheck
        setText(text)
    }

    // MARK: チェック

    public func checkedIDs(on day: DayKey) -> Set<UUID> {
        guard checkedDay == day else { return [] }
        return checked.intersection(items.map(\.id))
    }

    public func isChecked(_ id: UUID, on day: DayKey) -> Bool {
        checkedIDs(on: day).contains(id)
    }

    public func isComplete(on day: DayKey) -> Bool {
        !items.isEmpty && checkedIDs(on: day).count == items.count
    }

    /// 押した項目のチェックを切り替える。そろったら記録する。
    /// - Returns: この操作で「そろった」に変わったら true（祝うのはこの時だけ）。
    @discardableResult
    public mutating func toggle(_ id: UUID, on day: DayKey, at now: Date) -> Bool {
        let wasComplete = isComplete(on: day)
        if checkedDay != day {
            checked = []
            checkedDay = day
        }
        if checked.contains(id) { checked.remove(id) } else { checked.insert(id) }
        let complete = isComplete(on: day)
        if complete { lastCompletedAt = now }
        return complete && !wasComplete
    }

    public mutating func clearChecks() {
        checked = []
    }

    // MARK: テキスト

    /// 1行 = 1項目。空行は無視する。リンクのある項目は「名前 アドレス」の1行。
    public var text: String {
        items.map { item in item.link.map { "\(item.title) \($0.absoluteString)" } ?? item.title }
            .joined(separator: "\n")
    }

    /// 書き直したテキストを反映する。同じ名前の項目は ID とチェックを引き継ぐ。
    /// 行の中のアドレスはその項目のリンクになる。アドレスだけの行は、すぐ上の項目のリンクにする。
    public mutating func setText(_ text: String) {
        var unused = items
        var next: [Item] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let (title, link) = Routine.splitLine(String(line))
            if title.isEmpty {
                guard let link else { continue }
                if let last = next.indices.last, next[last].link == nil {
                    next[last].link = link
                } else {
                    next.append(Item(title: Routine.isVideo(link) ? "動画" : "リンク", link: link))
                }
                continue
            }
            if let i = unused.firstIndex(where: { $0.title == title }) {
                var item = unused.remove(at: i)
                item.link = link
                next.append(item)
            } else {
                next.append(Item(title: title, link: link))
            }
        }
        items = next
        checked.formIntersection(next.map(\.id))
    }

    /// 複製。書いた内容・きっかけ・見た目だけ写し、チェックと記録は持ち越さない。
    public func duplicated(name: String) -> Routine {
        var copy = Routine(name: name, items: items.map { Item(title: $0.title, link: $0.link) }, trigger: trigger, style: style)
        copy.leaveCheck = leaveCheck
        return copy
    }

    // MARK: リンク

    /// 貼り付けた文字をリンクにする。前後の空白や改行は取り、`https://` が無ければ足す。
    /// 空なら nil（リンクを外す）。ページのアドレスとして読めない文字も nil。
    public static func link(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        let withScheme = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: withScheme),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host, host.contains(".") else { return nil }
        return url
    }

    /// YouTube のアドレスか（ボタンの絵を ▶ にする）。
    public static func isVideo(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return host == "youtube.com" || host.hasSuffix(".youtube.com") || host == "youtu.be"
    }

    /// 1行を「名前」と「リンク」に分ける。行の中のアドレスらしい語（`://` を含むか www. / youtu.be/ などで始まる）を
    /// 1つ取り出してリンクにし、残りを名前にする。アドレスが無ければリンクは nil。
    public static func splitLine(_ line: String) -> (title: String, link: URL?) {
        let words = line.split(whereSeparator: \.isWhitespace)
        for word in words.reversed() {
            let w = String(word)
            let lower = w.lowercased()
            let looksLikeURL = lower.contains("://")
                || ["www.", "youtu.be/", "youtube.com/", "m.youtube.com/"].contains { lower.hasPrefix($0) }
            guard looksLikeURL, let url = link(from: w) else { continue }
            let rest = words.filter { $0.startIndex != word.startIndex }.joined(separator: " ")
            return (rest, url)
        }
        return (line.trimmingCharacters(in: .whitespaces), nil)
    }
}
