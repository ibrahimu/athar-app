import XCTest
import UserNotifications
@testable import Athar

/// تغطية الأذان: كم يومًا تسعه الميزانية، وألّا تمرّ لحظةٌ والنظامُ خالٍ من النداء.
final class AthanCoverageTests: XCTestCase {

    private func freshStore() -> AtharStore {
        let name = "athar.tests.coverage.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        let store = AtharStore(defaults: d)
        store.athanAlerts = true
        return store
    }

    private func isAthan(_ r: UNNotificationRequest) -> Bool {
        r.identifier.hasPrefix(Reminders.athanPrefix)
            && !r.identifier.hasPrefix(Reminders.athanPrefix + "pre.")
            && !r.identifier.hasPrefix(Reminders.athanPrefix + "iq.")
    }

    private func fire(_ r: UNNotificationRequest) -> Date? {
        (r.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
    }

    @MainActor
    func testAthanOnlyUserIsCoveredForTenDaysOrMore() {
        let store = freshStore()
        let now = Date()
        let plan = Reminders.makePlan(store: store, now: now)
        let athans = plan.filter(isAthan)
        XCTAssertGreaterThanOrEqual(athans.count, 50, "عشرة أيام من الأذان على الأقل لمن لم يفعّل غيره")
        let last = athans.compactMap(fire).max()!
        XCTAssertGreaterThan(last.timeIntervalSince(now), 10 * 86400)
    }

    @MainActor
    func testPlanNeverExceedsTheBudget() {
        let store = freshStore()
        store.iqamahMinutes = 15
        store.preAthanMinutes = 10
        store.remindersEnabled = true
        store.jumuahAlert = true
        store.fastingAlert = true
        store.whiteDaysAlert = true
        store.givingReminder = .daily
        let plan = Reminders.makePlan(store: store)
        XCTAssertLessThanOrEqual(plan.count, Reminders.plannerBudget)
        XCTAssertEqual(Set(plan.map(\.identifier)).count, plan.count, "لا معرّف مكرّر — وإلا استبدل تنبيهٌ أخاه")
        // خمسة أيام من الأذان محجوزة مهما تزاحمت البقيّة.
        XCTAssertGreaterThanOrEqual(plan.filter(isAthan).count, 25)
    }

    @MainActor
    func testTwoCoverageNoticesBracketTheLastAthan() {
        let store = freshStore()
        let plan = Reminders.makePlan(store: store)
        let last = plan.filter(isAthan).compactMap(fire).max()!
        let before = plan.first { $0.identifier == Reminders.coverageId }
        let after = plan.first { $0.identifier == Reminders.coverageId + ".after" }
        XCTAssertNotNil(before)
        XCTAssertNotNil(after)
        XCTAssertLessThan(fire(before!)!, last)
        XCTAssertGreaterThan(fire(after!)!, last)
    }

    @MainActor
    func testNoCoverageNoticeWithoutAthan() {
        let store = freshStore()
        store.athanAlerts = false
        let plan = Reminders.makePlan(store: store)
        XCTAssertFalse(plan.contains { $0.identifier.hasPrefix(Reminders.coverageId) })
    }

    @MainActor
    func testFarAthansAreNotReportedAsDropped() {
        let store = freshStore()
        _ = Reminders.makePlan(store: store)
        XCTAssertEqual(store.defaults.integer(forKey: Reminders.droppedKey), 0,
                       "أذانُ ما بعد الأسبوع أفقٌ يُمدّ لا تنبيهٌ ساقط")
    }

    @MainActor
    func testReplanKeepsWhatStaysAndRemovesOnlyWhatLeft() {
        let pending = ["athar.athan.0.fajr", "athar.athan.6.isha", "athar.hadith.3",
                       NotificationDelegate.snoozePrefix + "fajr", Reminders.testId, "other.app.thing"]
        let planned = ["athar.athan.0.fajr", "athar.athan.1.fajr"]
        let stale = Reminders.staleIdentifiers(pending: pending, planned: planned)
        XCTAssertEqual(Set(stale), ["athar.athan.6.isha", "athar.hadith.3"])
        XCTAssertFalse(stale.contains("athar.athan.0.fajr"), "ما بقي في الخطة يُستبدل في مكانه ولا يُمحى")
    }

    @MainActor
    func testIdenticalReplanRemovesNothing() {
        let store = freshStore()
        let now = Date()
        let ids = Reminders.makePlan(store: store, now: now).map(\.identifier)
        let again = Reminders.makePlan(store: store, now: now).map(\.identifier)
        XCTAssertTrue(Reminders.staleIdentifiers(pending: ids, planned: again).isEmpty)
    }
}
