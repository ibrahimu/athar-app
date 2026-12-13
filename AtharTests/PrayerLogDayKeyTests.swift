import XCTest
@testable import Athar

/// سجل الصلاة يُعدّ أيامه بتوقيت المكان لا بتوقيت الجهاز — كما يُعدّ خطّ اليوم والمواقيت.
/// الجهاز هنا في الرياض والمكان في سان فرانسيسكو: بين منتصف ليل الرياض ومنتصف ليل
/// سان فرانسيسكو يختلف «اليوم» بين الاثنين، وتعليمُ صلاةٍ من «خط اليوم» يجب أن يُكتب
/// في يوم المدينة ويُقرأ منه.
final class PrayerLogDayKeyTests: XCTestCase {

    private let placeZone = TimeZone(identifier: "America/Los_Angeles")!
    private let deviceZone = TimeZone(identifier: "Asia/Riyadh")!
    private var deviceZoneBeforeTest: TimeZone?
    private var suiteName = ""

    override func setUp() {
        super.setUp()
        deviceZoneBeforeTest = NSTimeZone.default
        NSTimeZone.default = deviceZone
        suiteName = "athar.tests.prayerlog.\(UUID().uuidString)"
    }

    override func tearDown() {
        if let zone = deviceZoneBeforeTest { NSTimeZone.default = zone }
        UserDefaults().removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func store(placeZone zone: TimeZone?) -> AtharStore {
        let d = UserDefaults(suiteName: suiteName)!
        d.removePersistentDomain(forName: suiteName)
        let s = AtharStore(defaults: d)
        if let zone {
            d.set(false, forKey: "athar.usesDeviceLocation")
            d.set(zone.identifier, forKey: "athar.placeTimeZone")
        }
        return s
    }

    /// ١٢ ديسمبر ٢٠٢٦ الساعة ٤ عصرًا في سان فرانسيسكو = ١٣ ديسمبر الساعة ٣ فجرًا في الرياض.
    private var betweenMidnights: Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = placeZone
        return cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 16))!
    }

    func testDayKeyFormatIsUnchanged() {
        // الصيغة نفسها لما خُزِّن من قبل: yyyy-MM-dd بأرقام غربية.
        XCTAssertEqual(AtharStore.dayKey(betweenMidnights, in: placeZone), "2026-12-12")
        XCTAssertEqual(AtharStore.dayKey(betweenMidnights, in: deviceZone), "2026-12-13")
        XCTAssertEqual(AtharStore.dayKey(betweenMidnights), "2026-12-13", "الافتراضي منطقة الجهاز كما كان")
    }

    func testPrayerDayKeyFollowsPlaceZone() {
        let s = store(placeZone: placeZone)
        XCTAssertEqual(s.prayerDayKey(betweenMidnights), "2026-12-12")
    }

    func testInkingBetweenMidnightsLandsOnThePlaceDay() {
        let s = store(placeZone: placeZone)
        s.setPrayerStatus(.onTime, for: .asr, on: betweenMidnights)

        XCTAssertEqual(s.loggedDayKeys, ["2026-12-12"], "يُكتب في يوم المدينة لا في يوم الجهاز")
        XCTAssertEqual(s.prayerStatus(.asr, on: betweenMidnights), .onTime)

        // صباح اليوم نفسه في سان فرانسيسكو — وهو مساء ١٢ في الرياض — يقرأ التعليم ذاته.
        let sameDayMorning = betweenMidnights.addingTimeInterval(-8 * 3600)
        XCTAssertEqual(s.prayerStatus(.asr, on: sameDayMorning), .onTime)

        // وغدُ المدينة لا يرثه.
        let nextPlaceDay = betweenMidnights.addingTimeInterval(9 * 3600)
        XCTAssertEqual(s.prayerStatus(.asr, on: nextPlaceDay), .none)
    }

    func testPlaceNoonStaysOnTheSameCalendarDay() {
        let s = store(placeZone: placeZone)
        let noon = s.placeNoon(of: betweenMidnights)
        XCTAssertEqual(s.prayerDayKey(noon), "2026-12-12")
        XCTAssertEqual(s.placeCalendar.component(.hour, from: noon), 12)
    }

    func testOnTimeLedgerIsCreditedToThePrayerDay() {
        let s = store(placeZone: placeZone)
        s.setPrayerStatus(.onTime, for: .asr, on: betweenMidnights)

        var device = Calendar(identifier: .gregorian)
        device.timeZone = deviceZone
        let dec12 = device.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12))!
        let dec13 = device.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 12))!
        XCTAssertEqual(s.ledger(for: dec12).prayersOnTime, 1)
        XCTAssertEqual(s.ledger(for: dec13).prayersOnTime, 0)

        s.setPrayerStatus(.none, for: .asr, on: betweenMidnights)
        XCTAssertEqual(s.ledger(for: dec12).prayersOnTime, 0)
    }

    func testDeviceLocationKeysInDeviceZoneAsBefore() {
        // بموقع الجهاز يتّحد المكان والجهاز، فيبقى المفتاح كما كان تمامًا.
        let s = store(placeZone: nil)
        s.usesDeviceLocation = true
        XCTAssertEqual(s.prayerDayKey(betweenMidnights), AtharStore.dayKey(betweenMidnights))
    }
}
