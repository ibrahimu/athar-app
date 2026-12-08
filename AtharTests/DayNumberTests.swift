import XCTest
@testable import Athar

/// رقم اليوم وختمه: الأيام تتتابع أيًّا كانت المنطقة والتوقيت الصيفي، وما خُزّن
/// قبل الإصلاح يبقى على معناه، وتقويم الجهاز لا يغيّر ختمَ اليوم.
final class DayNumberTests: XCTestCase {
    private let london = TimeZone(identifier: "Europe/London")!
    private let casablanca = TimeZone(identifier: "Africa/Casablanca")!
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    private let newYork = TimeZone(identifier: "America/New_York")!
    private var suites: [String] = []

    override func tearDown() {
        for suite in suites { UserDefaults.standard.removePersistentDomain(forName: suite) }
        suites = []
        // الفرق المثبَّت مشتركٌ بين الاختبارات كلّها: يُعاد إلى مخزن التطبيق.
        AtharStore.settleDayNumberBias(in: UserDefaults(suiteName: AtharStore.appGroup) ?? .standard)
        super.tearDown()
    }

    private func makeSuite() -> UserDefaults {
        let name = "athar.tests.daynumber.\(UUID().uuidString)"
        suites.append(name)
        return UserDefaults(suiteName: name)!
    }

    private func noon(_ y: Int, _ m: Int, _ d: Int, _ zone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testCalendarDaysAreConsecutiveThroughEveryClockChange() {
        for zone in [london, casablanca, riyadh, newYork] {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = zone
            var date = noon(2026, 1, 1, zone)
            var previous = AtharStore.calendarDayNumber(date, in: zone)
            for _ in 0..<730 {
                date = cal.date(byAdding: .day, value: 1, to: date)!
                let number = AtharStore.calendarDayNumber(date, in: zone)
                XCTAssertEqual(number, previous + 1, "\(zone.identifier) \(date)")
                previous = number
            }
        }
    }

    /// العيب الذي أُصلح: في لندن كان يومان يحملان رقمًا واحدًا، ويُتخطّى رقمٌ في الخريف.
    func testTheOldCountRepeatedAndSkippedDaysInLondon() {
        XCTAssertEqual(AtharStore.legacyDayNumber(noon(2026, 3, 29, london), in: london),
                       AtharStore.legacyDayNumber(noon(2026, 3, 30, london), in: london))
        XCTAssertEqual(AtharStore.legacyDayNumber(noon(2026, 10, 26, london), in: london)
                       - AtharStore.legacyDayNumber(noon(2026, 10, 25, london), in: london), 2)
        XCTAssertEqual(AtharStore.calendarDayNumber(noon(2026, 3, 30, london), in: london)
                       - AtharStore.calendarDayNumber(noon(2026, 3, 29, london), in: london), 1)
    }

    /// المسافر عبر غرينتش: التاريخ المحلي الواحد رقمٌ واحد في كل منطقة.
    func testTheSameLocalDateHasOneNumberEverywhere() {
        let numbers = [riyadh, london, newYork].map { AtharStore.calendarDayNumber(noon(2026, 12, 8, $0), in: $0) }
        XCTAssertEqual(Set(numbers).count, 1)
    }

    func testAnyHourOfTheDayHasTheSameNumber() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = riyadh
        let start = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 0, minute: 0, second: 1))!
        let end = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 23, minute: 59, second: 59))!
        XCTAssertEqual(AtharStore.calendarDayNumber(start, in: riyadh), AtharStore.calendarDayNumber(end, in: riyadh))
        XCTAssertEqual(AtharStore.calendarDayNumber(end.addingTimeInterval(2), in: riyadh),
                       AtharStore.calendarDayNumber(end, in: riyadh) + 1)
    }

    /// شرقَ غرينتش كان الرقم القديم ينقص واحدًا عن التقويمي، وغربَها يساويه — والفرق
    /// يُحفظ مرةً واحدة فلا تتبدّل أرقامُ ما خُزّن.
    func testBiasKeepsWhatTheOldCountRead() {
        let east = makeSuite()
        let day = noon(2026, 12, 8, riyadh)
        XCTAssertEqual(AtharStore.settleDayNumberBias(in: east, now: day, zone: riyadh), -1)
        XCTAssertEqual(east.object(forKey: AtharStore.dayNumberBiasKey) as? Int, -1)
        XCTAssertEqual(AtharStore.calendarDayNumber(day, in: riyadh) + AtharStore.dayNumberBias,
                       AtharStore.legacyDayNumber(day, in: riyadh))
        // المحفوظ يغلب ولو تغيّرت المنطقة بعده: السفر لا يحرّك الأرقام.
        XCTAssertEqual(AtharStore.settleDayNumberBias(in: east, now: day, zone: newYork), -1)

        let west = makeSuite()
        XCTAssertEqual(AtharStore.settleDayNumberBias(in: west, now: noon(2026, 12, 8, newYork), zone: newYork), 0)
    }

    func testDayNumberOnThisDeviceStillReadsWhatItReadBeforeTheFix() {
        let fresh = makeSuite()
        let now = Date()
        AtharStore.settleDayNumberBias(in: fresh, now: now)
        XCTAssertEqual(AtharStore.dayNumber(now), AtharStore.legacyDayNumber(now))
        // أربعون يومًا بالتقويم لا بالثواني: تبدّلُ التوقيت الصيفي في بلدٍ يعمل به يزحزح 86400×40 يومًا قرب منتصف الليل.
        let later = Calendar.current.date(byAdding: .day, value: 40, to: now)!
        XCTAssertEqual(AtharStore.dayNumber(later) - AtharStore.dayNumber(now), 40)
    }

    // MARK: ختم اليوم

    func testDayStampIsGregorianWhateverTheDeviceCalendar() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 12))!
        XCTAssertEqual(AtharStore.dayStamp(for: date), "2026-12-8")

        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = .current
        let old = AtharStore.legacyDayStamp(for: date, calendar: hijri)
        XCTAssertNotEqual(old, AtharStore.dayStamp(for: date))
        // ختمٌ كتبته نسخةٌ سابقة على جهازٍ هجريّ ما زال ختمَ يومه — لا يوم غيره.
        XCTAssertTrue(AtharStore.isDayStamp(old, for: date, deviceCalendar: hijri))
        XCTAssertFalse(AtharStore.isDayStamp(old, for: AtharStore.dayBefore(date), deviceCalendar: hijri))
        XCTAssertFalse(AtharStore.isDayStamp(nil, for: date))
    }

    func testStreakContinuesFromYesterdayAndRestartsAfterAGap() {
        let defaults = makeSuite()
        let store = AtharStore(defaults: defaults)
        let now = Date()
        defaults.set(AtharStore.dayStamp(for: AtharStore.dayBefore(now)), forKey: "athar.lastActiveDay")
        defaults.set(5, forKey: "athar.streak")
        XCTAssertEqual(store.displayStreak, 5)
        store.touchStreak()
        XCTAssertEqual(store.streak, 6)
        store.touchStreak()
        XCTAssertEqual(store.streak, 6, "اليوم لا يُحسب مرتين")

        defaults.set(AtharStore.dayStamp(for: now.addingTimeInterval(-3 * 86400)), forKey: "athar.lastActiveDay")
        XCTAssertEqual(store.displayStreak, 0)
        store.touchStreak()
        XCTAssertEqual(store.streak, 1)
    }
}
