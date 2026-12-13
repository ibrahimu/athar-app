import XCTest
import UserNotifications
@testable import Athar

/// يوم الجمعة: سننه وعلاماته، والكهف في يومه وليلته، وتذكيراته الثلاثة.
final class FridayTests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }()

    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12, minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: hour, minute: minute))!
    }

    private func freshStore() -> AtharStore {
        let name = "athar.tests.friday.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return AtharStore(defaults: d)
    }

    // 10 ديسمبر 2026 خميس، و11 جمعة، و12 سبت.
    private var thursday: Date { day(2026, 12, 10) }
    private var friday: Date { day(2026, 12, 11) }
    private var saturday: Date { day(2026, 12, 12) }

    func testCalendarAnchors() {
        XCTAssertEqual(cal.component(.weekday, from: thursday), 5)
        XCTAssertEqual(cal.component(.weekday, from: friday), 6)
    }

    func testDaysUntilFriday() {
        XCTAssertEqual(AtharStore.daysUntilFriday(friday), 0)
        XCTAssertEqual(AtharStore.daysUntilFriday(thursday), 1)
        XCTAssertEqual(AtharStore.daysUntilFriday(saturday), 6)
    }

    func testWeekKeyPointsAtComingFriday() {
        XCTAssertEqual(AtharStore.fridayKey(thursday), AtharStore.fridayKey(friday))
        XCTAssertNotEqual(AtharStore.fridayKey(saturday), AtharStore.fridayKey(friday), "السبت يبدأ أسبوع الجمعة القادمة")
    }

    func testSunnahMarksAndClearsAndResetsNextWeek() {
        let store = freshStore()
        XCTAssertFalse(store.isFridaySunnahDone("ghusl", on: friday))
        store.setFridaySunnah(true, id: "ghusl", on: friday)
        XCTAssertTrue(store.isFridaySunnahDone("ghusl", on: friday))
        XCTAssertTrue(store.isFridaySunnahDone("ghusl", on: thursday), "الخميس يرى جمعته نفسها")
        XCTAssertFalse(store.isFridaySunnahDone("ghusl", on: saturday), "الأسبوع الجديد يبدأ خاليًا")
        store.setFridaySunnah(false, id: "ghusl", on: friday)
        XCTAssertFalse(store.isFridaySunnahDone("ghusl", on: friday))
    }

    func testKahfCannotBeTickedByHand() {
        let store = freshStore()
        store.setFridaySunnah(true, id: FridaySunan.kahfId, on: friday)
        XCTAssertFalse(store.isFridaySunnahDone(FridaySunan.kahfId, on: friday))
    }

    func testKahfReadOnFridayCounts() {
        let store = freshStore()
        store.noteKahfReadIfDue(at: friday)
        XCTAssertTrue(store.isKahfRead(on: friday))
        XCTAssertTrue(store.ledger(for: friday).kahf)
        XCTAssertFalse(store.isKahfRead(on: saturday))
    }

    func testKahfReadOnThursdayNightCountsForFriday() {
        let store = freshStore()
        let night = day(2026, 12, 10, hour: 22)
        XCTAssertNotNil(store.kahfFriday(at: night))
        store.noteKahfReadIfDue(at: night)
        XCTAssertTrue(store.isKahfRead(on: night), "ليلة الجمعة من جمعتها")
        XCTAssertTrue(store.isKahfRead(on: friday), "وتظهر صباح الجمعة مقروءة")
        XCTAssertTrue(store.ledger(for: friday).kahf)
        XCTAssertFalse(store.ledger(for: thursday).kahf, "تُكتب في دفتر الجمعة لا الخميس")
    }

    func testKahfWindowClosesAtFridayMaghrib() {
        let store = freshStore()
        let evening = day(2026, 12, 11, hour: 22)
        XCTAssertNil(store.kahfFriday(at: evening), "بغروب شمس الجمعة دخل ليل السبت")
        XCTAssertTrue(store.kahfWindowClosed(at: evening))
        store.noteKahfReadIfDue(at: evening)
        XCTAssertFalse(store.isKahfRead(on: evening))
        XCTAssertFalse(store.kahfWindowClosed(at: friday), "ظهر الجمعة وقتها قائم")
        XCTAssertFalse(store.kahfWindowClosed(at: thursday))
        XCTAssertFalse(store.kahfWindowClosed(at: saturday))
    }

    func testKahfReadEarlierStaysReadAfterMaghrib() {
        let store = freshStore()
        store.noteKahfReadIfDue(at: friday)
        XCTAssertTrue(store.isKahfRead(on: day(2026, 12, 11, hour: 22)), "ما قُرئ في وقته يبقى مقروءًا مساءً")
    }

    func testKahfReadBeforeThursdayMaghribDoesNotCount() {
        let store = freshStore()
        let morning = day(2026, 12, 10, hour: 9)
        XCTAssertNil(store.kahfFriday(at: morning))
        store.noteKahfReadIfDue(at: morning)
        XCTAssertFalse(store.isKahfRead(on: friday))
    }

    func testKahfOnOtherDaysDoesNotCount() {
        let store = freshStore()
        store.noteKahfReadIfDue(at: day(2026, 12, 8))
        XCTAssertFalse(store.isKahfRead(on: day(2026, 12, 8)))
    }

    func testProgressCountsEverySunnah() {
        let store = freshStore()
        XCTAssertEqual(store.fridayProgress.total, FridaySunan.count)
        XCTAssertEqual(FridaySunan.count, 7)
        XCTAssertEqual(Set(FridaySunan.all.map(\.id)).count, FridaySunan.count)
    }

    func testEvidenceAndDhikrComeFromBundledData() {
        for sunnah in FridaySunan.all {
            guard let id = sunnah.hadith else { continue }
            XCTAssertNotNil(HadithLibrary.hadith(id: id), "دليل «\(sunnah.id)» من hadith.json")
        }
        XCTAssertNotNil(AdhkarLibrary.category(id: "salawat")?.items.first { $0.id == "sl02" })
        XCTAssertFalse(SurahExtras.virtues(of: 18).isEmpty)
    }

    func testSalawatCountIsPerDay() {
        let store = freshStore()
        store.addFridaySalawat()
        store.addFridaySalawat(9)
        XCTAssertEqual(store.fridaySalawatCount, 10)
        store.fridaySalawatCount = 0
        XCTAssertEqual(store.fridaySalawatCount, 0)
    }

    @MainActor
    func testFridayAlertsCoverTheDayForTwoWeeks() {
        let store = freshStore()
        store.jumuahAlert = true
        let plan = Reminders.makePlan(store: store, now: day(2026, 12, 8))
            .filter { $0.identifier.hasPrefix(Reminders.jumuahId) }
        XCTAssertEqual(plan.count, 6, "ثلاثة مواقيت لجمعتين")
        for moment in ["dawn", "before", "saah"] {
            XCTAssertEqual(plan.filter { $0.identifier.hasSuffix(moment) }.count, 2, moment)
        }
        // التاريخ من مكوّنات المنبّه نفسه لا من «الآن» الحقيقي — فلا يفشل الاختبار إذا مضت الجمعة.
        for request in plan {
            let parts = (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents
            XCTAssertNotNil(parts?.year)
            XCTAssertNotNil(parts?.day)
            XCTAssertNotNil(parts?.hour)
        }
    }

    @MainActor
    func testFridayAlertsAreOffUnlessEnabled() {
        let store = freshStore()
        XCTAssertFalse(store.jumuahAlert)
        let plan = Reminders.makePlan(store: store, now: day(2026, 12, 8))
            .filter { $0.identifier.hasPrefix(Reminders.jumuahId) }
        XCTAssertTrue(plan.isEmpty)
    }

    // MARK: ودجة الجمعة: يومُها وما بقي إليه بساعةٍ واحدة

    /// الخميس ٢٤ سبتمبر ٢٠٢٦ الساعة ٢٢:٠٠ بمكة هو الجمعة ٢٥ الساعة ٠٢:٠٠ بجاكرتا. ودجة
    /// الجمعة تعرف اليوم بساعة المكان، فلو عدّت الأيام بساعة الجهاز لقالت «الجمعة اليوم»
    /// وهو خميسٌ عند المكان.
    func testDaysUntilFridayFollowsTheGivenCalendar() throws {
        var makkah = Calendar(identifier: .gregorian), jakarta = Calendar(identifier: .gregorian)
        makkah.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Riyadh"))
        jakarta.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Jakarta"))
        let moment = try XCTUnwrap(makkah.date(from: DateComponents(year: 2026, month: 9, day: 24, hour: 22)))

        XCTAssertFalse(AtharStore.isFriday(moment, calendar: makkah))
        XCTAssertTrue(AtharStore.isFriday(moment, calendar: jakarta))
        XCTAssertEqual(AtharStore.daysUntilFriday(moment, calendar: makkah), 1)
        XCTAssertEqual(AtharStore.daysUntilFriday(moment, calendar: jakarta), 0)
        // وبلا تقويمٍ يبقى العدّ بساعة الجهاز — شاشة الجمعة في التطبيق عليه.
        XCTAssertEqual(AtharStore.daysUntilFriday(moment), AtharStore.daysUntilFriday(moment, calendar: cal))
    }
}
