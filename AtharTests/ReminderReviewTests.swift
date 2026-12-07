import XCTest
import UserNotifications
@testable import Athar

/// ما أصلحته المراجعة في التنبيهات: قيامُ الليلة القائمة، والحديثُ كاملًا، والأيام
/// البيض بلا ذي الحجة وبإزاحة المطالع، والنداءُ الجامع يحمل الصلاتين.
final class ReminderReviewTests: XCTestCase {
    private var suites: [String] = []

    override func tearDown() {
        for suite in suites { UserDefaults.standard.removePersistentDomain(forName: suite) }
        suites = []
        super.tearDown()
    }

    /// متجرٌ بلا أذان: الخطة لا تحمل إلا ما يُفعَّل في الاختبار.
    private func quietStore() -> AtharStore {
        let name = "athar.tests.reminders.\(UUID().uuidString)"
        suites.append(name)
        let store = AtharStore(defaults: UserDefaults(suiteName: name)!)
        store.athanAlerts = false
        return store
    }

    private func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, zone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    /// موعد المشغّل من مكوّناته نفسها — لا من ساعة الاختبار.
    private func fire(_ request: UNNotificationRequest) -> Date? {
        guard let comps = (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents else { return nil }
        var cal = comps.calendar ?? Calendar.current
        if let zone = comps.timeZone { cal.timeZone = zone }
        return cal.date(from: comps)
    }

    // MARK: قيام الليل

    @MainActor
    func testQiyamCoversTheNightAlreadyInProgress() {
        let store = quietStore()
        store.qiyamAlert = true
        let zone = store.placeTimeZone
        // بعد منتصف الليل وقبل الثلث الأخير: ليلةُ اليوم بدأت بمغرب أمس.
        let now = at(2027, 1, 10, 0, 30, zone: zone)
        let plan = Reminders.makePlan(store: store, now: now).filter { $0.identifier.hasPrefix(Reminders.qiyamPrefix) }
        XCTAssertEqual(Set(plan.map(\.identifier)).count, plan.count)
        let first = plan.compactMap(fire).min()!
        XCTAssertGreaterThan(first, now)
        XCTAssertLessThan(first.timeIntervalSince(now), 6 * 3600, "ثلثُ هذه الليلة لا ثلثُ ليلة الغد")
        let fajr = store.prayerTimes(for: at(2027, 1, 10, 12, 0, zone: zone))![.fajr]!
        XCTAssertLessThan(first, fajr)
    }

    @MainActor
    func testQiyamOfANightWhoseLastThirdBeganIsNotRescheduled() {
        let store = quietStore()
        store.qiyamAlert = true
        let zone = store.placeTimeZone
        let fajr = store.prayerTimes(for: at(2027, 1, 10, 12, 0, zone: zone))![.fajr]!
        let now = fajr.addingTimeInterval(-10 * 60)     // في الثلث الأخير نفسه
        let plan = Reminders.makePlan(store: store, now: now).filter { $0.identifier.hasPrefix(Reminders.qiyamPrefix) }
        let first = plan.compactMap(fire).min()!
        XCTAssertGreaterThan(first.timeIntervalSince(now), 12 * 3600, "الموعد التالي ليلةُ الغد")
        XCTAssertLessThanOrEqual(plan.count, 7)
    }

    // MARK: حديث اليوم

    @MainActor
    func testDailyHadithArrivesWholeAndItsTriggerNamesItsCalendar() throws {
        let store = quietStore()
        store.hadithReminder = true
        let now = at(2027, 1, 10, 6, 0, zone: .current)
        let plan = Reminders.makePlan(store: store, now: now).filter { $0.identifier.hasPrefix(Reminders.hadithPrefix) }
        XCTAssertEqual(plan.count, 4)
        for request in plan {
            let day = try XCTUnwrap(fire(request))
            let hadith = try XCTUnwrap(HadithLibrary.daily(for: day))
            XCTAssertEqual(request.content.body, hadith.text, "المتن كما في البيانات بلا بتر")
            XCTAssertEqual(request.content.subtitle, hadith.citation)
            XCTAssertNotNil((request.trigger as? UNCalendarNotificationTrigger)?.dateComponents.calendar)
        }
        // في المكتبة ما يزيد على حدّ البتر القديم، فالاختبار يمسّ العيب فعلًا.
        XCTAssertTrue(HadithLibrary.all.contains { $0.text.count > 180 })
    }

    // MARK: الأيام البيض

    private func withHijriOffset(_ offset: Int, _ body: () throws -> Void) rethrows {
        let group = UserDefaults(suiteName: AtharStore.appGroup) ?? .standard
        let saved = group.object(forKey: Hijri.offsetKey)
        group.set(offset, forKey: Hijri.offsetKey)
        defer {
            if let saved { group.set(saved, forKey: Hijri.offsetKey) } else { group.removeObject(forKey: Hijri.offsetKey) }
        }
        try body()
    }

    private func hijri(_ year: Int, _ month: Int, _ day: Int, hour: Int) -> Date {
        Hijri.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testWhiteDaysSkipDhulHijjahWithoutLosingASlot() {
        withHijriOffset(0) {
            let now = hijri(1448, 11, 1, hour: 9)       // غرّة ذي القعدة
            let eves = Reminders.whiteDayEves(after: now)
            XCTAssertEqual(eves.count, 3)
            XCTAssertEqual(eves, eves.sorted())
            let months = eves.map { Hijri.calendar.component(.month, from: $0) }
            XCTAssertEqual(months, [11, 1, 2], "ذو الحجة يُتخطّى: ثالث عشره من أيام التشريق")
            for eve in eves {
                XCTAssertGreaterThan(eve, now)
                XCTAssertEqual(Hijri.calendar.component(.day, from: eve), 12)
                XCTAssertEqual(Hijri.calendar.component(.hour, from: eve), 20)
            }
        }
    }

    /// تقويمُ صاحبه متأخّرٌ يومًا: ثاني عشرِه هو الثالث عشر الفلكي، وإعادةُ الجدولة مساءَ
    /// الثاني عشر الفلكي كانت تقفز إلى الشهر القادم فيضيع تذكير الشهر.
    func testWhiteDaysWithALaggingCalendarAreNotLostTheDayBefore() {
        withHijriOffset(-1) {
            let now = hijri(1448, 7, 12, hour: 21)
            let first = Reminders.whiteDayEves(after: now).first!
            XCTAssertGreaterThan(first, now)
            XCTAssertLessThan(first.timeIntervalSince(now), 24 * 3600)
            XCTAssertEqual(Hijri.components(first).day, 12, "ثاني عشر الشهر كما يراه صاحبه")
        }
    }

    /// وتقويمٌ متقدّمٌ يومًا: لا يُجدوَل موعدٌ مضى فيأكل مقعدًا ولا يصل.
    func testWhiteDaysWithALeadingCalendarNeverScheduleThePast() {
        withHijriOffset(1) {
            let now = hijri(1448, 7, 11, hour: 21)
            let eves = Reminders.whiteDayEves(after: now)
            XCTAssertEqual(eves.count, 3)
            for eve in eves {
                XCTAssertGreaterThan(eve, now)
                XCTAssertEqual(Hijri.components(eve).day, 12)
            }
        }
    }

    @MainActor
    func testWhiteDaysTriggerNamesItsCalendar() {
        let store = quietStore()
        store.whiteDaysAlert = true
        let plan = Reminders.makePlan(store: store, now: at(2027, 1, 10, 6, 0, zone: .current))
            .filter { $0.identifier.hasPrefix(Reminders.whitePrefix) }
        XCTAssertEqual(plan.count, 3)
        XCTAssertEqual(Set(plan.map(\.identifier)).count, 3)
        for request in plan {
            XCTAssertNotNil((request.trigger as? UNCalendarNotificationTrigger)?.dateComponents.calendar)
        }
    }

    // MARK: النداء الجامع في السفر

    @MainActor
    func testACombinedAthanCarriesBothPrayers() {
        let store = quietStore()
        store.athanAlerts = true
        store.travelMode = true
        store.travelJoin = .advance
        let plan = Reminders.makePlan(store: store, now: at(2027, 1, 10, 6, 0, zone: store.placeTimeZone))
        let dhuhr = plan.first { $0.identifier.hasPrefix(Reminders.athanPrefix) && $0.identifier.hasSuffix(".dhuhr") }!
        XCTAssertEqual(dhuhr.content.userInfo[NotificationDelegate.prayerKey] as? String, "dhuhr")
        XCTAssertEqual(dhuhr.content.userInfo[NotificationDelegate.pairedPrayerKey] as? String, "asr")
        XCTAssertFalse(plan.contains { $0.identifier.hasPrefix(Reminders.athanPrefix) && $0.identifier.hasSuffix(".asr") },
                       "المضمومة لا نداء لها وحدها")
        let fajr = plan.first { $0.identifier.hasPrefix(Reminders.athanPrefix) && $0.identifier.hasSuffix(".fajr") }!
        XCTAssertNil(fajr.content.userInfo[NotificationDelegate.pairedPrayerKey])

        store.travelJoin = .delay
        let delayed = Reminders.makePlan(store: store, now: at(2027, 1, 10, 6, 0, zone: store.placeTimeZone))
        let isha = delayed.first { $0.identifier.hasPrefix(Reminders.athanPrefix) && $0.identifier.hasSuffix(".isha") }!
        XCTAssertEqual(isha.content.userInfo[NotificationDelegate.pairedPrayerKey] as? String, "maghrib")
    }
}
