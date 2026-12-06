import SwiftUI
import RoutineCore

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension Theme {
    var accentColor: Color { Color(hex: accent) }

    /// ライト / ダークで切り替わる地の色。
    var background: Color {
        Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? backgroundDark : backgroundLight
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }

    func tile(_ index: Int) -> Color { Color(hex: tileColor(at: index)) }
}

extension Trigger {
    var isOff: Bool {
        if case .none = self { return true }
        return false
    }
}

enum Labels {
    static let weekdaySymbols = ["日", "月", "火", "水", "木", "金", "土"]   // Calendar の 1〜7 に対応
    /// 月曜始まりで並べる。
    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    static func weekdays(_ set: Set<Int>) -> String {
        if set == Weekdays.everyday { return "毎日" }
        if set == Weekdays.weekdays { return "平日" }
        if set == Weekdays.weekends { return "土日" }
        if set.isEmpty { return "曜日なし" }
        return weekdayOrder.filter(set.contains).map { weekdaySymbols[$0 - 1] }.joined()
    }

    static func time(_ t: TimeOfDay) -> String { String(format: "%d:%02d", t.hour, t.minute) }

    static func interval(_ minutes: Int) -> String {
        minutes % 60 == 0 ? "\(minutes / 60)時間ごと" : "\(minutes)分ごと"
    }

    static func trigger(_ trigger: Trigger) -> String {
        switch trigger {
        case .none:
            return "通知なし"
        case .times(let t):
            let times = t.times.sorted().map(time).joined(separator: "・")
            return "\(weekdays(t.weekdays)) \(times)"
        case .atHome(let h):
            return "\(weekdays(h.weekdays)) \(time(h.start))〜\(time(h.end)) 家にいる間 \(interval(h.intervalMinutes))"
        }
    }

    static func layout(_ l: RoutineLayout) -> String {
        switch l {
        case .tiles: return "マス"
        case .list: return "リスト"
        case .cards: return "カード"
        }
    }

    static func celebration(_ c: Celebration) -> String {
        switch c {
        case .glow: return "光る"
        case .confetti: return "紙吹雪"
        case .subtle: return "控えめ"
        case .none: return "なし"
        }
    }
}

/// DatePicker と TimeOfDay をつなぐ。
extension Binding where Value == TimeOfDay {
    var asDate: Binding<Date> {
        Binding<Date>(
            get: {
                Calendar.current.date(bySettingHour: wrappedValue.hour, minute: wrappedValue.minute,
                                      second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                wrappedValue = TimeOfDay(c.hour ?? 0, c.minute ?? 0)
            }
        )
    }
}

/// 曜日を選ぶ7つのボタン。
struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Labels.weekdayOrder, id: \.self) { day in
                let on = selection.contains(day)
                Button {
                    Haptics.tap()
                    if on { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(Labels.weekdaySymbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(on ? Color.accentColor : Color.secondary.opacity(0.15),
                                    in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(on ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// 項目に貼ったリンクを開くボタン。行き先に合わせた印を出す（YouTube なら赤い角丸に白い再生マーク）。
/// 入っていれば iOS がそのアプリで開く。`color` は行き先の分からないリンクのときの色。
struct RoutineLinkButton: View {
    let url: URL
    let color: Color
    var size: CGFloat = 44
    @Environment(\.openURL) private var openURL

    var body: some View {
        let kind = LinkKind(url)
        Button {
            Haptics.tap()
            openURL(url)
        } label: {
            LinkMark(kind: kind, fallback: color, size: size)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.openLabel)
        .accessibilityIdentifier("routineLink")
    }
}

/// 行き先ごとの印。ロゴそのものは使わず、色と SF Symbols で「それっぽく」見せる。
struct LinkMark: View {
    let kind: LinkKind
    let fallback: Color
    let size: CGFloat

    private func symbol(_ name: String, _ scale: CGFloat = 0.42) -> some View {
        Image(systemName: name)
            .font(.system(size: size * scale, weight: .bold))
            .foregroundStyle(.white)
    }

    private func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }

    var body: some View {
        switch kind {
        case .youtube:
            // 横長の赤い角丸に白い三角
            RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                .fill(rgb(255, 0, 0))
                .frame(width: size, height: size * 0.7)
                .overlay(symbol("play.fill", 0.36))
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
        case .instagram:
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(LinearGradient(colors: [rgb(254, 218, 117), rgb(250, 126, 30), rgb(214, 41, 118), rgb(150, 47, 191), rgb(79, 91, 213)],
                                     startPoint: .bottomLeading, endPoint: .topTrailing))
                .frame(width: size * 0.86, height: size * 0.86)
                .overlay(symbol("camera", 0.4))
        case .tiktok:
            Circle().fill(Color.black)
                .overlay(symbol("music.note", 0.46).shadow(color: rgb(37, 244, 238), radius: 0, x: -1.5, y: -1.5)
                    .shadow(color: rgb(254, 44, 85), radius: 0, x: 1.5, y: 1.5))
        case .x:
            Circle().fill(Color.black)
                .overlay(Text("𝕏").font(.system(size: size * 0.48, weight: .bold)).foregroundStyle(.white))
        case .spotify:
            Circle().fill(rgb(30, 215, 96)).overlay(symbol("waveform", 0.44))
        case .appleMusic:
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(LinearGradient(colors: [rgb(250, 87, 113), rgb(250, 35, 59)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.86, height: size * 0.86)
                .overlay(symbol("music.note", 0.44))
        case .podcast:
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(LinearGradient(colors: [rgb(243, 119, 253), rgb(135, 41, 210)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.86, height: size * 0.86)
                .overlay(symbol("mic.fill", 0.42))
        case .maps:
            Circle().fill(rgb(52, 168, 83)).overlay(symbol("map.fill", 0.42))
        case .amazon:
            Circle().fill(rgb(35, 47, 62))
                .overlay(Image(systemName: "cart.fill").font(.system(size: size * 0.4, weight: .bold)).foregroundStyle(rgb(255, 153, 0)))
        case .web:
            Circle().fill(fallback).overlay(symbol("link", 0.4))
        }
    }
}
