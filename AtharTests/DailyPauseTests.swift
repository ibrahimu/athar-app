import XCTest
@testable import Athar

/// «وقفة اليوم»: نصٌّ واحد يختاره السياق — الجمعة للكهف، ورمضان لآيات الصيام، وإلا
/// فالنهار لآية والعصر لدعاء والليل لحديث. والاختيار بالمراجع وحدها.
final class DailyPauseTests: XCTestCase {

    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }()

    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    /// مواقيت تقريبية ليومٍ ما: الفجر ٥، الظهر ١٢، العصر ١٥، المغرب ١٧:٣٠، العشاء ١٩.
    private func times(_ y: Int, _ m: Int, _ d: Int) -> [Prayer: Date] {
        [.fajr: at(y, m, d, 5), .sunrise: at(y, m, d, 6, 30), .dhuhr: at(y, m, d, 12),
         .asr: at(y, m, d, 15), .maghrib: at(y, m, d, 17, 30), .isha: at(y, m, d, 19)]
    }

    func testRefsStayInsideTheirRanges() {
        XCTAssertTrue(DailyContent.kahfRefs.allSatisfy { $0.surah == 18 && (1...110).contains($0.ayah) })
        XCTAssertTrue(DailyContent.ramadanRefs.allSatisfy { $0.surah == 2 && (183...186).contains($0.ayah) })
        XCTAssertEqual(Set(DailyContent.kahfRefs).count, DailyContent.kahfRefs.count)
    }

    func testMomentFollowsPrayers() {
        let t = times(2026, 12, 14)
        XCTAssertEqual(DailyContent.moment(at: at(2026, 12, 14, 9), times: t, calendar: cal), .day)
        XCTAssertEqual(DailyContent.moment(at: at(2026, 12, 14, 16), times: t, calendar: cal), .afterAsr)
        XCTAssertEqual(DailyContent.moment(at: at(2026, 12, 14, 21), times: t, calendar: cal), .night)
        XCTAssertEqual(DailyContent.moment(at: at(2026, 12, 14, 3), times: t, calendar: cal), .night)
        // بلا مواقيت: بالساعة.
        XCTAssertEqual(DailyContent.moment(at: at(2026, 12, 14, 16), times: nil, calendar: cal), .afterAsr)
    }

    func testFridayIsKahf() {
        // ١١ ديسمبر ٢٠٢٦ جمعة.
        let date = at(2026, 12, 11, 16)
        XCTAssertEqual(cal.component(.weekday, from: date), 6)
        guard case .kahf(let ref)? = DailyContent.pause(at: date, times: times(2026, 12, 11),
                                                       isRamadan: true, calendar: cal) else {
            return XCTFail("يوم الجمعة آيةٌ من الكهف ولو في رمضان")
        }
        XCTAssertEqual(ref.surah, 18)
    }

    func testConsecutiveFridaysDiffer() {
        func ref(_ d: Date) -> AyahRef? {
            if case .kahf(let r)? = DailyContent.pause(at: d, times: nil, isRamadan: false, calendar: cal) { return r }
            return nil
        }
        let a = ref(at(2026, 12, 11, 9)), b = ref(at(2026, 12, 18, 9))
        XCTAssertNotNil(a)
        XCTAssertNotEqual(a, b, "الجمعات بينها سبعة أيام فلا يُختار برقم اليوم")
    }

    func testRamadanIsFastingAyah() {
        guard case .ramadan(let ref)? = DailyContent.pause(at: at(2026, 12, 14, 21), times: times(2026, 12, 14),
                                                          isRamadan: true, calendar: cal) else {
            return XCTFail("رمضان: آية من آيات الصيام")
        }
        XCTAssertEqual(ref.surah, 2)
    }

    func testOrdinaryDayFollowsTheHour() {
        let t = times(2026, 12, 14)
        if case .ayah? = DailyContent.pause(at: at(2026, 12, 14, 9), times: t, isRamadan: false, calendar: cal) {} else {
            XCTFail("النهار لآية اليوم")
        }
        if case .dua? = DailyContent.pause(at: at(2026, 12, 14, 16), times: t, isRamadan: false, calendar: cal) {} else {
            XCTFail("بعد العصر لدعاء اليوم")
        }
        if case .hadith? = DailyContent.pause(at: at(2026, 12, 14, 21), times: t, isRamadan: false, calendar: cal) {} else {
            XCTFail("الليل لحديث اليوم")
        }
    }
}
