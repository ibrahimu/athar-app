import XCTest
import CoreLocation
@testable import Athar

/// «فترة الأذان»: نصفُ ساعةٍ بعد دخول الوقت تبقى فيها الشاشاتُ على الصلاة التي حانت،
/// ولا تقفز إلى التي بعدها. طلبُ صاحب التطبيق: «خل فترة الأذان شوي تطول، مو على طول
/// تروح للي بعدها».
final class AthanWindowTests: XCTestCase {

    private func riyadh(_ y: Int, _ m: Int, _ d: Int) throws -> PrayerTimes {
        let tz = try XCTUnwrap(TimeZone(identifier: "Asia/Riyadh"))
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let noon = try XCTUnwrap(cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12)))
        return try XCTUnwrap(PrayerTimes(date: noon,
                                         coordinate: CLLocationCoordinate2D(latitude: 24.633, longitude: 46.717),
                                         timeZone: tz, method: .ummAlQura, asr: .standard))
    }

    func testThePrayerThatJustEnteredStaysForHalfAnHour() throws {
        let t = try riyadh(2026, 12, 7)
        let dhuhr = try XCTUnwrap(t[.dhuhr])
        XCTAssertEqual(t.athanInProgress(at: dhuhr)?.prayer, .dhuhr, "لحظةَ الأذان")
        XCTAssertEqual(t.athanInProgress(at: dhuhr.addingTimeInterval(29 * 60))?.prayer, .dhuhr, "بعد 29 دقيقة")
        XCTAssertNil(t.athanInProgress(at: dhuhr.addingTimeInterval(30 * 60)), "انقضت الفترة")
        XCTAssertNil(t.athanInProgress(at: dhuhr.addingTimeInterval(-1)), "قبل الأذان بثانية")
    }

    /// الشروقُ ليس صلاة: لا «حان وقت الشروق»، ولا يقطع فترةَ الفجر إن وقع فيها.
    func testSunriseIsNotAnAthan() throws {
        let t = try riyadh(2026, 12, 7)
        let sunrise = try XCTUnwrap(t[.sunrise])
        let fajr = try XCTUnwrap(t[.fajr])
        if sunrise.timeIntervalSince(fajr) >= PrayerTimes.athanWindow {
            XCTAssertNil(t.athanInProgress(at: sunrise.addingTimeInterval(60)))
        }
        XCTAssertNotEqual(t.athanInProgress(at: sunrise)?.prayer, .sunrise)
    }

    /// الصلاةُ القادمة لم تتغيّر: العدُّ إليها كما كان، والفترةُ طبقةٌ فوقه لا بديلٌ عنه.
    func testNextPrayerIsUntouched() throws {
        let t = try riyadh(2026, 12, 7)
        let dhuhr = try XCTUnwrap(t[.dhuhr])
        XCTAssertEqual(t.nextPrayer(after: dhuhr.addingTimeInterval(60))?.prayer, .asr)
    }

    /// لحظاتُ التبدّل التي تُبنى عليها مداخلُ الودجة: مرتّبة، في المستقبل، وفيها
    /// انقضاءُ فترة كل صلاة.
    @MainActor
    func testWidgetTransitionsAreOrderedAndIncludeWindowEnds() throws {
        let store = AtharStore.shared
        let now = Date()
        let moments = store.prayerTransitions(from: now, hours: 36)
        XCTAssertFalse(moments.isEmpty)
        XCTAssertEqual(moments, moments.sorted())
        XCTAssertTrue(moments.allSatisfy { $0 > now && $0 <= now.addingTimeInterval(36 * 3600) })
        // خمسُ صلواتٍ في اليوم، لكلٍّ دخولٌ وانقضاء، وشروق: أحدَ عشرَ في اليوم على الأقل.
        XCTAssertGreaterThanOrEqual(moments.count, 11)
    }
}
