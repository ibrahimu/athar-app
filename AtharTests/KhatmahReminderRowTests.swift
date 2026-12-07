import XCTest
@testable import Athar

/// صفّ تذكير الختمة في صفحة التذكيرات وعدّه في جذر الإعدادات: يتبعان شرط الجدولة
/// نفسه (ختمةٌ قائمة لم تتمّ)، فلا يُعدّ مفتاحٌ مرفوع لا يُجدوِل شيئًا.
final class KhatmahReminderRowTests: XCTestCase {
    private var suites: [String] = []

    override func tearDown() {
        for suite in suites { UserDefaults.standard.removePersistentDomain(forName: suite) }
        suites = []
        super.tearDown()
    }

    private func freshStore() -> AtharStore {
        let name = "athar.tests.khatmahrow.\(UUID().uuidString)"
        suites.append(name)
        return AtharStore(defaults: UserDefaults(suiteName: name)!)
    }

    func testNoKhatmahMeansNotApplicableEvenIfSwitchIsOn() {
        let store = freshStore()
        store.khatmahReminder = true
        XCTAssertFalse(store.khatmahReminderApplies)
        XCTAssertFalse(store.khatmahReminderLive)
    }

    func testActiveKhatmahCountsOnlyWhenSwitchIsOn() {
        let store = freshStore()
        store.startKhatmah(days: 30, mode: .open)
        XCTAssertTrue(store.khatmahReminderApplies)
        store.khatmahReminder = false
        XCTAssertFalse(store.khatmahReminderLive)
        store.khatmahReminder = true
        XCTAssertTrue(store.khatmahReminderLive)
    }

    func testCompletedKhatmahIsNotLive() {
        let store = freshStore()
        store.startKhatmah(days: 30, mode: .open)
        store.khatmahReminder = true
        store.khatmahPagesDone = Quran.pageCount
        XCTAssertFalse(store.khatmahReminderApplies)
        XCTAssertFalse(store.khatmahReminderLive)
    }
}
