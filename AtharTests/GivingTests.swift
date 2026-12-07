import XCTest
import UserNotifications
@testable import Athar

/// «العطاء»: اختيار اليوم، وأبوابه، وروابطه، وتذكيره الهادئ.
final class GivingTests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        return c
    }()

    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private func freshStore() -> AtharStore {
        let name = "athar.tests.giving.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return AtharStore(defaults: d)
    }

    func testReferenceDayIsSaturday() {
        XCTAssertEqual(cal.component(.weekday, from: day(2026, 1, 3)), 7, "العدّ يبدأ من سبت")
    }

    /// تقويم الجهاز الهجري لا يغيّر الاختيار: كان المرجع «2026/1/3» يُقرأ فيه يومًا آخر
    /// فيتكرّر بابٌ يومين ويسقط بابٌ من الدورة.
    func testPickIsTheSameUnderAHijriDeviceCalendar() {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = cal.timeZone
        var previous: String?
        for offset in 0..<60 {
            let date = cal.date(byAdding: .day, value: offset, to: day(2026, 12, 5))!
            let a = Giving.pick(on: date, calendar: cal)
            let b = Giving.pick(on: date, calendar: hijri)
            XCTAssertEqual(a.id, b.id, "اليوم \(offset)")
            if !Giving.isFriday(date, calendar: hijri), let previous, previous != Giving.general.id {
                XCTAssertNotEqual(b.id, previous, "لا يتكرّر الباب في يومين متتاليين")
            }
            previous = b.id
        }
    }

    func testFridayIsAlwaysGeneralSadaqah() {
        // 11 ديسمبر 2026 جمعة.
        XCTAssertEqual(cal.component(.weekday, from: day(2026, 12, 11)), 6)
        XCTAssertEqual(Giving.pick(on: day(2026, 12, 11), calendar: cal), Giving.general)
        XCTAssertEqual(Giving.pick(on: day(2027, 3, 5), calendar: cal), Giving.general)
    }

    func testPickIsStableWithinADay() {
        XCTAssertEqual(Giving.pick(on: day(2026, 12, 8, hour: 0), calendar: cal),
                       Giving.pick(on: day(2026, 12, 8, hour: 23), calendar: cal))
    }

    func testRotationVisitsEveryDoorAndNeverRepeatsNextDay() {
        var seen = Set<String>()
        var previous: GivingDoor?
        var date = day(2026, 12, 5)   // سبت
        for _ in 0..<60 {
            let door = Giving.pick(on: date, calendar: cal)
            if !Giving.isFriday(date, calendar: cal) {
                seen.insert(door.id)
                XCTAssertNotEqual(door, Giving.general, "الصدقة العامة للجمعة وحدها")
            }
            if let previous { XCTAssertNotEqual(previous, door, "لا يتكرّر الباب يومين متتاليين") }
            previous = door
            date = cal.date(byAdding: .day, value: 1, to: date)!
        }
        XCTAssertEqual(seen, Set(Giving.rotation.map(\.id)))
    }

    func testSameWeekdayDiffersWeekToWeek() {
        let monday = day(2026, 12, 7)
        let next = cal.date(byAdding: .day, value: 7, to: monday)!
        XCTAssertNotEqual(Giving.pick(on: monday, calendar: cal), Giving.pick(on: next, calendar: cal))
    }

    func testPickWorksBeforeReferenceDate() {
        // تاريخٌ قبل المرجع (ساعة جهازٍ مضبوطة خطأً) لا يُسقط التطبيق.
        let door = Giving.pick(on: day(2020, 6, 1), calendar: cal)
        XCTAssertTrue(Giving.rotation.contains(door) || door == Giving.general)
    }

    func testDoorsAreUniqueSecureAndOnEhsan() {
        XCTAssertEqual(Set(Giving.doors.map(\.id)).count, Giving.doors.count)
        XCTAssertEqual(Set(Giving.doors.map(\.url)).count, Giving.doors.count)
        for door in Giving.doors {
            XCTAssertEqual(door.url.scheme, "https")
            XCTAssertEqual(door.url.host, "ehsan.sa", door.id)
            XCTAssertFalse(door.title.isEmpty)
            XCTAssertFalse(door.detail.isEmpty)
        }
        for door in Giving.rotation + [Giving.general] { XCTAssertTrue(Giving.doors.contains(door)) }
    }

    func testEveryDoorAyahExistsInTheBundledMushaf() {
        for door in Giving.doors {
            XCTAssertNotNil(Quran.text(door.ayah), "آية الباب \(door.id) من المصحف المضمَّن")
            XCTAssertFalse(door.ayahReference.isEmpty)
        }
    }

    func testPlatformsAreSecureAndDistinct() {
        XCTAssertEqual(Set(Giving.platforms.map(\.id)).count, Giving.platforms.count)
        let hosts = Giving.platforms.compactMap(\.url.host)
        XCTAssertEqual(Set(hosts).count, Giving.platforms.count)
        for platform in Giving.platforms {
            XCTAssertEqual(platform.url.scheme, "https")
            XCTAssertFalse(platform.owner.isEmpty, "كل منصة تُنسب إلى جهتها")
        }
        XCTAssertFalse(hosts.contains("ehsan.sa"), "إحسان لها قسمها")
    }

    // MARK: التذكير

    @MainActor
    private func givingRequests(_ store: AtharStore, now: Date) -> [UNNotificationRequest] {
        Reminders.makePlan(store: store, now: now).filter { $0.identifier.hasPrefix(Reminders.givingPrefix) }
    }

    @MainActor
    func testReminderIsOffUnlessChosen() {
        let store = freshStore()
        XCTAssertEqual(store.givingReminder, .off)
        XCTAssertTrue(givingRequests(store, now: day(2026, 12, 8)).isEmpty)
    }

    @MainActor
    func testFridayModeUsesOneRepeatingSilentSlot() {
        let store = freshStore()
        store.givingReminder = .friday
        let requests = givingRequests(store, now: day(2026, 12, 8))
        XCTAssertEqual(requests.count, 1)
        let trigger = requests[0].trigger as? UNCalendarNotificationTrigger
        XCTAssertEqual(trigger?.repeats, true)
        XCTAssertEqual(trigger?.dateComponents.weekday, 6)
        XCTAssertEqual(trigger?.dateComponents.hour, GivingReminder.hour)
        XCTAssertNil(requests[0].content.sound, "بلا صوت")
        XCTAssertEqual(requests[0].content.interruptionLevel, .passive)
    }

    @MainActor
    func testDailyModeStaysSmallAndSilent() {
        let store = freshStore()
        store.givingReminder = .daily
        let requests = givingRequests(store, now: day(2026, 12, 8))
        XCTAssertEqual(requests.count, 5, "الجمعة المتكرّرة وأربعة أيام")
        for request in requests {
            XCTAssertNil(request.content.sound)
            XCTAssertEqual(request.content.interruptionLevel, .passive)
            XCTAssertFalse(request.content.body.isEmpty)
        }
        let oneShots = requests.compactMap { $0.trigger as? UNCalendarNotificationTrigger }.filter { !$0.repeats }
        XCTAssertEqual(oneShots.count, 4)
    }

    @MainActor
    func testReminderChoicePersists() {
        let store = freshStore()
        store.givingReminder = .daily
        XCTAssertEqual(store.givingReminder, .daily)
        store.givingReminder = .off
        XCTAssertEqual(store.givingReminder, .off)
    }

    func testGivingIsASectionAndAHomeCard() {
        XCTAssertTrue(AppTab.sections.contains(.giving))
        XCTAssertFalse(AppTab.giving.title.isEmpty)
        let order = HomeCard.defaultOrder
        XCTAssertLessThan(order.firstIndex(of: .sadaqah)!, order.firstIndex(of: .dailyDhikr)!,
                          "بطاقة العطاء في أعلى «اليوم» لا في ذيلها")
    }
}
