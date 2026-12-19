import XCTest
@testable import RoutineCore

final class RoutineTests: XCTestCase {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return c
    }()

    func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h, minute: m))!
    }

    func day(_ date: Date) -> DayKey { cal.routineDay(of: date, resetAt: TimeOfDay(3)) }

    func test区切りの3時まではチェックが残る() {
        var r = Routine(name: "帰り", text: "a\nb")
        r.toggle(r.items[0].id, on: day(at(16, 23, 30)), at: at(16, 23, 30))
        XCTAssertTrue(r.isChecked(r.items[0].id, on: day(at(17, 1))))
        XCTAssertFalse(r.isChecked(r.items[0].id, on: day(at(17, 4))))
    }

    func test新しい日に押すと前の日のチェックは消える() {
        var r = Routine(name: "朝", text: "a\nb")
        r.toggle(r.items[0].id, on: day(at(16, 7)), at: at(16, 7))
        r.toggle(r.items[1].id, on: day(at(17, 7)), at: at(17, 7))
        XCTAssertEqual(r.checkedIDs(on: day(at(17, 7))), [r.items[1].id])
    }

    func testそろった瞬間だけtrue() {
        var r = Routine(name: "朝", text: "a\nb")
        let d = day(at(16, 7))
        XCTAssertFalse(r.toggle(r.items[0].id, on: d, at: at(16, 7)))
        XCTAssertTrue(r.toggle(r.items[1].id, on: d, at: at(16, 7, 5)))
        XCTAssertEqual(r.lastCompletedAt, at(16, 7, 5))
        XCTAssertFalse(r.toggle(r.items[1].id, on: d, at: at(16, 7, 6)))
        XCTAssertFalse(r.isComplete(on: d))
    }

    func test書き直しても同じ名前はチェックを引き継ぐ() {
        var r = Routine(name: "朝", text: "薬\n顔\n歯")
        let d = day(at(16, 7))
        let kusuri = r.items[0].id
        let ha = r.items[2].id
        r.toggle(kusuri, on: d, at: at(16, 7))
        r.toggle(ha, on: d, at: at(16, 7))
        r.setText("  薬 \n\n水\n顔")
        XCTAssertEqual(r.items.map(\.title), ["薬", "水", "顔"])
        XCTAssertEqual(r.items[0].id, kusuri)
        XCTAssertEqual(r.checkedIDs(on: d), [kusuri])
    }

    func test複製はチェックを持ち越さない() {
        var r = Routine(name: "朝", text: "a")
        r.toggle(r.items[0].id, on: day(at(16, 7)), at: at(16, 7))
        let copy = r.duplicated(name: "休日の朝")
        XCTAssertNotEqual(copy.id, r.id)
        XCTAssertEqual(copy.text, "a")
        XCTAssertNil(copy.lastCompletedAt)
        XCTAssertTrue(copy.checkedIDs(on: day(at(16, 7))).isEmpty)
    }

    func test保存して読み戻せる() throws {
        var data = AppData.starter
        data.home = Home(latitude: 38.26, longitude: 140.87)
        let r = data.routines[0]
        data.routines[0].toggle(r.items[0].id, on: day(at(16, 7)), at: at(16, 7))
        XCTAssertEqual(try AppData.decoded(from: data.encoded()), data)
        XCTAssertTrue(data.needsHome)
    }

    func testテーマの色は繰り返す() {
        let t = Theme.theme(id: 2)
        XCTAssertEqual(t.tileColor(at: t.tiles.count), t.tiles[0])
        XCTAssertEqual(Theme.theme(id: 999).id, 0)
    }
}

final class LinkTests: XCTestCase {
    func test貼り付けたYouTubeのアドレスをそのまま使う() {
        let url = Routine.link(from: "  https://youtu.be/abc123?si=xyz \n")
        XCTAssertEqual(url?.absoluteString, "https://youtu.be/abc123?si=xyz")
    }

    func testhttpsが無ければ足す() {
        XCTAssertEqual(Routine.link(from: "www.youtube.com/watch?v=abc")?.absoluteString,
                       "https://www.youtube.com/watch?v=abc")
    }

    func test空やアドレスでない文字はリンクにしない() {
        XCTAssertNil(Routine.link(from: ""))
        XCTAssertNil(Routine.link(from: "   "))
        XCTAssertNil(Routine.link(from: "ストレッチ"))
        XCTAssertNil(Routine.link(from: "寝る前 の動画"))
        XCTAssertNil(Routine.link(from: "javascript:alert(1)"))
    }

    func test行の後ろのアドレスはその項目のリンクになる() {
        let r = Routine(name: "夜", text: "ストレッチ https://youtu.be/abc123\nなな")
        XCTAssertEqual(r.items.map(\.title), ["ストレッチ", "なな"])
        XCTAssertEqual(r.items[0].link?.absoluteString, "https://youtu.be/abc123")
        XCTAssertNil(r.items[1].link)
        XCTAssertEqual(r.text, "ストレッチ https://youtu.be/abc123\nなな")
    }

    func test全角の空白やhttpsなしでもよい() {
        let r = Routine(name: "夜", text: "ストレッチ　youtu.be/abc")
        XCTAssertEqual(r.items[0].title, "ストレッチ")
        XCTAssertEqual(r.items[0].link?.absoluteString, "https://youtu.be/abc")
    }

    func testアドレスだけの行はすぐ上の項目のリンクにする() {
        let r = Routine(name: "夜", text: "ストレッチ\nhttps://youtu.be/abc\nなな")
        XCTAssertEqual(r.items.map(\.title), ["ストレッチ", "なな"])
        XCTAssertEqual(r.items[0].link?.absoluteString, "https://youtu.be/abc")
    }

    func testアドレスでない語は名前のまま() {
        let r = Routine(name: "朝", text: "薬 2錠\n水.com")
        XCTAssertEqual(r.items.map(\.title), ["薬 2錠", "水.com"])
        XCTAssertTrue(r.items.allSatisfy { $0.link == nil })
    }

    func testリンクを足してもチェックは残る() {
        var r = Routine(name: "夜", text: "ストレッチ\nなな")
        let day = DayKey(year: 2026, month: 12, day: 6)
        r.toggle(r.items[0].id, on: day, at: Date())
        r.setText("ストレッチ https://youtu.be/abc\nなな")
        XCTAssertTrue(r.isChecked(r.items[0].id, on: day))
        XCTAssertNotNil(r.items[0].link)
    }

    func testリンクは保存して読み戻せ複製にも写る() throws {
        let r = Routine(name: "寝る前", text: "ストレッチ https://youtu.be/abc123")
        let data = try JSONEncoder().encode(r)
        XCTAssertEqual(try JSONDecoder().decode(Routine.self, from: data).items[0].link, r.items[0].link)
        XCTAssertEqual(r.duplicated(name: "寝る前2").items[0].link, r.items[0].link)
    }

    func testリストに1つ持っていた前の版のリンクは最初の項目に移す() throws {
        let r = Routine(name: "夜", text: "ストレッチ\nなな")
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        json["link"] = "https://youtu.be/abc"
        let old = try JSONSerialization.data(withJSONObject: json)
        let read = try JSONDecoder().decode(Routine.self, from: old)
        XCTAssertEqual(read.items[0].link?.absoluteString, "https://youtu.be/abc")
        XCTAssertNil(read.items[1].link)
    }

    func testリンクの無い前の版のデータも読める() throws {
        let r = Routine(name: "朝", text: "薬")
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        var items = json["items"] as! [[String: Any]]
        items[0].removeValue(forKey: "link")
        json["items"] = items
        let old = try JSONSerialization.data(withJSONObject: json)
        XCTAssertNil(try JSONDecoder().decode(Routine.self, from: old).items[0].link)
    }
}

final class LinkKindTests: XCTestCase {
    private func kind(_ s: String) -> LinkKind { LinkKind(URL(string: s)!) }

    func testアドレスから行き先を決める() {
        XCTAssertEqual(kind("https://youtu.be/abc"), .youtube)
        XCTAssertEqual(kind("https://www.youtube.com/watch?v=abc"), .youtube)
        XCTAssertEqual(kind("https://m.youtube.com/shorts/abc"), .youtube)
        XCTAssertEqual(kind("https://www.instagram.com/p/abc/"), .instagram)
        XCTAssertEqual(kind("https://vt.tiktok.com/abc/"), .tiktok)
        XCTAssertEqual(kind("https://x.com/a/status/1"), .x)
        XCTAssertEqual(kind("https://open.spotify.com/track/abc"), .spotify)
        XCTAssertEqual(kind("https://music.apple.com/jp/album/abc"), .appleMusic)
        XCTAssertEqual(kind("https://podcasts.apple.com/jp/podcast/abc"), .podcast)
        XCTAssertEqual(kind("https://maps.app.goo.gl/abc"), .maps)
        XCTAssertEqual(kind("https://www.google.com/maps/place/abc"), .maps)
        XCTAssertEqual(kind("https://amzn.asia/d/abc"), .amazon)
    }

    func test似た名前の別のサイトは一般のリンク() {
        XCTAssertEqual(kind("https://notyoutube.com/abc"), .web)
        XCTAssertEqual(kind("https://www.google.com/search?q=maps"), .web)
        XCTAssertEqual(kind("https://example.com/"), .web)
    }
}
