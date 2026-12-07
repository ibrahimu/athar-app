import XCTest
@testable import Athar

/// بدايةُ رمضان المضبوطة باليد تخصّ رمضانَ سنتِها: لا تحكم رمضانَ الذي بعده.
final class RamadanManualStartTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Riyadh")!

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testRamadanYearMovesOnOnlyAfterTheMonthEnds() {
        // رمضان 1447 يوافق فبراير–مارس 2026، ورمضان 1448 فبراير–مارس 2027.
        XCTAssertEqual(RamadanCalendar.year(now: day(2026, 1, 10), zone: zone, offset: 0), 1447)
        XCTAssertEqual(RamadanCalendar.year(now: day(2026, 3, 1), zone: zone, offset: 0), 1447)
        XCTAssertEqual(RamadanCalendar.year(now: day(2026, 6, 1), zone: zone, offset: 0), 1448)
        XCTAssertEqual(RamadanCalendar.year(now: day(2026, 12, 8), zone: zone, offset: 0), 1448)
    }

    func testAManualStartServesItsOwnYearOnly() {
        var p = RamadanPreferences()
        let computed1447 = RamadanCalendar.start(now: day(2026, 1, 10), zone: zone, offset: 0)
        p.claim(year: 1447, computedStart: computed1447, now: day(2026, 2, 17))
        p.start = computed1447.addingTimeInterval(86400)
        p.length = 29
        XCTAssertEqual(p.hijriYear, 1447)

        let during = p.manual(year: 1447, computedStart: computed1447, now: day(2026, 3, 1))
        XCTAssertEqual(during.start, p.start)
        XCTAssertEqual(during.length, 29)

        // بعد سنة: الحسابُ على رمضان 1448، وضبطُ 1447 لا يُقرأ.
        let computed1448 = RamadanCalendar.start(now: day(2026, 12, 8), zone: zone, offset: 0)
        let later = p.manual(year: 1448, computedStart: computed1448, now: day(2026, 12, 8))
        XCTAssertNil(later.start)
        XCTAssertNil(later.length)
    }

    /// إعلانٌ تأخّر يومًا: آخرُ صيامه أولُ شوّال الحسابي وقد انتقل الحساب إلى السنة
    /// التالية — يبقى ضبطُه حتى ينقضي شهرُه، ثم يسقط.
    func testTheManualMonthLastsUntilItsOwnLastDay() {
        var p = RamadanPreferences()
        let computed = RamadanCalendar.start(now: day(2026, 1, 10), zone: zone, offset: 0)
        p.hijriYear = 1447
        p.start = computed.addingTimeInterval(86400)
        p.length = 30
        let lastDay = p.start!.addingTimeInterval(29 * 86400)
        let next = RamadanCalendar.start(now: lastDay, zone: zone, offset: 0)
        XCTAssertEqual(p.manual(year: 1448, computedStart: next, now: lastDay).start, p.start)
        XCTAssertNil(p.manual(year: 1448, computedStart: next, now: lastDay.addingTimeInterval(2 * 86400)).start)
    }

    /// من ضبط العدّة وحدها (حُسب تسعةً وعشرين وأُعلن ثلاثين): يبقى ضبطُه يومَه الثلاثين
    /// مربوطًا ببداية رمضانه المحسوبة، ثم يسقط؛ ومن لم يضبط شيئًا لا ذيلَ له.
    func testALengthSetAloneOutlivesTheComputedMonth() throws {
        let start1448 = try XCTUnwrap(RamadanCalendar.start(year: 1448, zone: zone, offset: 0))
        XCTAssertEqual(RamadanCalendar.length(start: start1448.addingTimeInterval(15 * 86400), zone: zone, offset: 0), 29)
        let thirtieth = start1448.addingTimeInterval(29 * 86400)            // أول شوّال الحسابي
        XCTAssertEqual(RamadanCalendar.year(now: thirtieth, zone: zone, offset: 0), 1449)
        let next = RamadanCalendar.start(now: thirtieth, zone: zone, offset: 0)

        var p = RamadanPreferences()
        p.hijriYear = 1448
        p.length = 30
        let tail = p.manual(year: 1449, computedStart: next, previousStart: start1448, now: thirtieth)
        XCTAssertEqual(tail.start, start1448)
        XCTAssertEqual(tail.length, 30)
        let after = p.manual(year: 1449, computedStart: next, previousStart: start1448,
                             now: thirtieth.addingTimeInterval(86400))
        XCTAssertNil(after.start)
        XCTAssertNil(after.length)

        var untouched = RamadanPreferences()
        untouched.hijriYear = 1448
        let none = untouched.manual(year: 1449, computedStart: next, previousStart: start1448, now: thirtieth)
        XCTAssertNil(none.start)
        XCTAssertNil(none.length)
    }

    /// بدايةٌ أُعلنت قبل الحساب بيوم تقع في آخر شعبان: العدّة «حسب التقويم» عدّةُ رمضان لا شعبان.
    func testTheCalendarLengthIsRamadansEvenForAnEarlyStart() {
        let name = "athar.tests.ramadan.length.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = AtharStore(defaults: defaults)
        let computed = RamadanCalendar.start(now: Date(), zone: store.placeTimeZone, offset: store.hijriOffset)
        let ramadans = RamadanCalendar.length(start: computed.addingTimeInterval(5 * 86400),
                                              zone: store.placeTimeZone, offset: store.hijriOffset)
        XCTAssertEqual(store.ramadanLength, ramadans)
        store.setRamadanManual(start: computed.addingTimeInterval(-86400))
        XCTAssertEqual(store.ramadanLength, ramadans)
    }

    /// «أهذا اليوم من رمضان؟» بضبط صاحبه: بطاقة «اليوم» وعدُّ الإمساك يتبعانه لا الحسابَ وحده.
    func testRamadanDaysFollowTheManualWindow() {
        let name = "athar.tests.ramadan.window.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = AtharStore(defaults: defaults)
        let computed = RamadanCalendar.start(now: Date(), zone: store.placeTimeZone, offset: store.hijriOffset)
        XCTAssertTrue(store.isRamadanDay(computed))
        XCTAssertFalse(store.isRamadanDay(computed.addingTimeInterval(-86400)))

        let late = computed.addingTimeInterval(86400)
        store.setRamadanManual(start: late)
        store.setRamadanManual(length: 29)
        XCTAssertFalse(store.isRamadanDay(computed))
        XCTAssertTrue(store.isRamadanDay(late))
        XCTAssertTrue(store.isRamadanDay(late.addingTimeInterval(28 * 86400)))
        XCTAssertFalse(store.isRamadanDay(late.addingTimeInterval(29 * 86400)))      // ليلةُ عيده لا إمساك بعدها
        store.setRamadanManual(length: 30)
        XCTAssertTrue(store.isRamadanDay(late.addingTimeInterval(29 * 86400)))       // ومن أُعلن له ثلاثون يصوم الثلاثين
    }

    /// ضبطٌ من نسخةٍ سابقة بلا سنة: القريبُ من البداية المحسوبة يُقبل، والبعيدُ من رمضان مضى.
    func testALegacyStartIsKeptOnlyNearTheComputedStart() {
        let computed1448 = RamadanCalendar.start(now: day(2026, 12, 8), zone: zone, offset: 0)
        var stale = RamadanPreferences()
        stale.start = RamadanCalendar.start(now: day(2026, 1, 10), zone: zone, offset: 0)   // رمضان 1447
        stale.length = 29
        XCTAssertNil(stale.manual(year: 1448, computedStart: computed1448, now: day(2026, 12, 8)).start)
        XCTAssertNil(stale.manual(year: 1448, computedStart: computed1448, now: day(2026, 12, 8)).length)

        var near = RamadanPreferences()
        near.start = computed1448.addingTimeInterval(-86400)
        XCTAssertEqual(near.manual(year: 1448, computedStart: computed1448, now: day(2026, 12, 8)).start, near.start)

        // وضبطٌ جديد فوق قديمٍ بائت يمحو القديم ولا ينسبه إلى هذه السنة.
        stale.claim(year: 1448, computedStart: computed1448, now: day(2026, 12, 8))
        XCTAssertNil(stale.start)
        XCTAssertNil(stale.length)
        XCTAssertEqual(stale.hijriYear, 1448)
    }

    func testPreferencesWrittenBeforeTheYearFieldStillDecode() throws {
        var old = RamadanPreferences()
        old.length = 30
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        object.removeValue(forKey: "hijriYear")
        let decoded = try JSONDecoder().decode(RamadanPreferences.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(decoded.length, 30)
        XCTAssertNil(decoded.hijriYear)
    }

    func testTheStoreShowsTheComputedStartWhenNothingIsSetByHand() {
        let name = "athar.tests.ramadan.manual.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = AtharStore(defaults: defaults)
        let computed = RamadanCalendar.start(now: Date(), zone: store.placeTimeZone, offset: store.hijriOffset)
        XCTAssertEqual(store.ramadanStart, computed)

        store.setRamadanManual(start: computed.addingTimeInterval(86400))
        XCTAssertEqual(store.ramadanStart, computed.addingTimeInterval(86400))
        XCTAssertNotNil(store.ramadanPreferences.hijriYear)
        store.setRamadanManual(length: 29)
        XCTAssertEqual(store.ramadanLength, 29)

        store.clearRamadanManual()
        XCTAssertEqual(store.ramadanStart, computed)
        XCTAssertNil(store.ramadanPreferences.hijriYear)
    }
}
