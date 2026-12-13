import XCTest
@testable import Athar

/// وضع رمضان: تنبيهُ أول الشهر في يومه، والسحور قبل الفجر بما اختير، وانقضاءُ الوضع
/// بانقضاء رمضانه، وعودةُ الطابع الذي كان قبله.
@MainActor
final class RamadanModeTests: XCTestCase {
    private let zone = TimeZone(identifier: "Asia/Riyadh")!

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c
    }

    private func at(_ date: Date, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: calendar.startOfDay(for: date))!
    }

    private func makeStore() -> AtharStore {
        AtharStore(defaults: UserDefaults(suiteName: "athar.tests.ramadanMode.\(UUID().uuidString)")!)
    }

    // MARK: تنبيه أول الشهر

    /// من شهر جمادى (ديسمبر ٢٠٢٦) رمضانُ القادم هو رمضان ١٤٤٨ في فبراير ٢٠٢٧،
    /// وتنبيهه صباحَ يومه الأول — التاسعة، لا قبل الفجر.
    func testOfferFiresOnTheFirstOfNextRamadan() throws {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 12))!
        let year = RamadanCalendar.year(now: now, zone: zone, offset: 0)
        XCTAssertEqual(year, 1448)
        let first = try XCTUnwrap(RamadanCalendar.start(year: year, zone: zone, offset: 0))
        XCTAssertGreaterThan(first, now)

        let offer = try XCTUnwrap(RamadanMode.offerTime(firstDay: first, fajr: at(first, 5, 10), calendar: calendar))
        XCTAssertEqual(offer, at(first, 9))

        var hijri = Calendar(identifier: .islamicUmmAlQura); hijri.timeZone = zone
        let parts = hijri.dateComponents([.year, .month, .day], from: offer)
        XCTAssertEqual(parts.year, 1448)
        XCTAssertEqual(parts.month, 9)
        XCTAssertEqual(parts.day, 1)
        XCTAssertEqual(calendar.component(.year, from: offer), 2027)
    }

    /// فجرٌ يتأخّر عن التاسعة: التنبيه بعده بنصف ساعة.
    func testOfferWaitsForFajrWhenItIsLate() throws {
        let first = try XCTUnwrap(RamadanCalendar.start(year: 1448, zone: zone, offset: 0))
        let offer = RamadanMode.offerTime(firstDay: first, fajr: at(first, 8, 50), calendar: calendar)
        XCTAssertEqual(offer, at(first, 9, 20))
        XCTAssertEqual(RamadanMode.offerTime(firstDay: first, fajr: nil, calendar: calendar), at(first, 9))
    }

    // MARK: السحور

    func testSuhoorIsFajrMinusTheChosenMinutes() {
        let fajr = at(Date(timeIntervalSince1970: 1_800_000_000), 4, 50)
        for minutes in RamadanMode.suhoorChoices {
            XCTAssertEqual(RamadanMode.suhoorTime(fajr: fajr, minutes: minutes),
                           fajr.addingTimeInterval(-Double(minutes) * 60))
        }
        XCTAssertEqual(RamadanMode.suhoorTime(fajr: fajr, minutes: 45), at(fajr, 4, 5))
    }

    func testSuhoorMinutesDefaultAndSnapToChoices() {
        let store = makeStore()
        XCTAssertEqual(store.ramadanSuhoorMinutes, 45)
        XCTAssertTrue(store.ramadanIftar)
        XCTAssertFalse(store.ramadanMode)
        store.ramadanSuhoorMinutes = 50
        XCTAssertEqual(store.ramadanSuhoorMinutes, 45)
        store.ramadanSuhoorMinutes = 90
        XCTAssertEqual(store.ramadanSuhoorMinutes, 90)
    }

    // MARK: الانقضاء

    func testModeEndsOnlyAfterItsOwnRamadan() {
        // أيامَ الشهر لا ينقضي.
        XCTAssertFalse(RamadanMode.hasEnded(isRamadanToday: true, shownYear: 1448, activatedYear: 1448))
        // فُعّل في شعبان لرمضانَ القادم: لم يبدأ بعد، فلا ينقضي.
        XCTAssertFalse(RamadanMode.hasEnded(isRamadanToday: false, shownYear: 1448, activatedYear: 1448))
        // انقضى رمضانُه والمعروضُ رمضانُ السنة التالية.
        XCTAssertTrue(RamadanMode.hasEnded(isRamadanToday: false, shownYear: 1449, activatedYear: 1448))
    }

    func testStoreTurnsModeOffAndRestoresThemeAfterRamadan() throws {
        let store = makeStore()
        try XCTSkipIf(store.isRamadanDay(Date()), "اليوم من رمضان")
        let saved = store.appTheme
        defer { store.appTheme = saved }

        store.appTheme = RamadanMode.theme
        store.ramadanPreviousTheme = .rose
        store.ramadanMode = true
        // فُعّل لرمضان السنة الماضية.
        store.ramadanOfferedYear = store.ramadanModeYear - 1

        XCTAssertTrue(store.endRamadanModeIfOver())
        XCTAssertFalse(store.ramadanMode)
        XCTAssertEqual(store.appTheme, .rose)
        XCTAssertNil(store.ramadanPreviousTheme)
        XCTAssertFalse(store.endRamadanModeIfOver())
    }

    func testModeActivatedAheadOfRamadanSurvivesUntilItBegins() throws {
        let store = makeStore()
        try XCTSkipIf(store.isRamadanDay(Date()), "اليوم من رمضان")
        store.ramadanMode = true
        store.ramadanOfferedYear = store.ramadanModeYear
        XCTAssertFalse(store.endRamadanModeIfOver())
        XCTAssertTrue(store.ramadanMode)
    }

    // MARK: الطابع

    func testThemeRestoreRespectsAThemeChosenDuringRamadan() {
        XCTAssertEqual(RamadanMode.themeToRestore(current: RamadanMode.theme, previous: .green), .green)
        XCTAssertNil(RamadanMode.themeToRestore(current: .sea, previous: .green))
        XCTAssertNil(RamadanMode.themeToRestore(current: RamadanMode.theme, previous: nil))
    }

    func testActivationDressesAndDeactivationRestores() {
        let store = makeStore()
        let saved = store.appTheme
        defer { store.appTheme = saved }

        store.appTheme = .rose
        store.activateRamadanMode()
        XCTAssertTrue(store.ramadanMode)
        XCTAssertEqual(store.appTheme, RamadanMode.theme)
        XCTAssertEqual(store.ramadanPreviousTheme, .rose)
        XCTAssertEqual(store.ramadanOfferedYear, store.ramadanModeYear)

        store.deactivateRamadanMode()
        XCTAssertFalse(store.ramadanMode)
        XCTAssertEqual(store.appTheme, .rose)
        XCTAssertNil(store.ramadanPreviousTheme)

        // بدّل طابعه بيده أثناء الشهر: يبقى اختياره.
        store.activateRamadanMode()
        store.appTheme = .sea
        store.deactivateRamadanMode()
        XCTAssertEqual(store.appTheme, .sea)
    }

    // MARK: الشريط

    func testRamadanTabIsInsertedAfterPrayerWithoutExceedingTheBar() {
        let tabs: [AppTab] = [.home, .mushaf, .prayer, .tasbih]
        XCTAssertEqual(RamadanMode.barTabs(tabs, ramadanActive: false), tabs)
        XCTAssertEqual(RamadanMode.barTabs(tabs, ramadanActive: true), [.home, .mushaf, .prayer, .ramadan, .tasbih])

        let full = AppTab.defaultOrder   // [.home, .mushaf, .adhkar, .prayer, .tasbih]
        let shown = RamadanMode.barTabs(full, ramadanActive: true)
        XCTAssertEqual(shown, [.home, .mushaf, .adhkar, .prayer, .ramadan])
        XCTAssertLessThanOrEqual(shown.count, AppTab.maxVisible)

        let already: [AppTab] = [.home, .ramadan, .prayer]
        XCTAssertEqual(RamadanMode.barTabs(already, ramadanActive: true), already)
    }
}
