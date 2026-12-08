import XCTest
@testable import Athar

final class HadithLibraryTests: XCTestCase {
    func testLibraryLoads() {
        XCTAssertEqual(HadithLibrary.books.count, 2)
        XCTAssertEqual(HadithLibrary.book(id: "riyad")?.count, 1896)
        XCTAssertEqual(HadithLibrary.book(id: "nawawi40")?.count, 42)
    }

    /// شارة الصحيحين لا تُعلَّق على ما قيل فيه «على شرطهما» ولا على ما رواه غيرهما.
    func testSahihaynBadgeOnlyForRealTakhrij() {
        for h in HadithLibrary.all where h.isSahihayn {
            XCTAssertFalse(h.source.contains("شرط"), h.id)
            XCTAssertTrue(h.source.hasPrefix("متفق") || h.source.contains("رواه البخاري") || h.source.contains("رواه مسلم")
                          || h.source.hasPrefix("حديث صحيح رواه مسلم") || h.source.hasPrefix("حديث صحيح رواه البخاري"), "\(h.id): \(h.source)")
        }
    }

    /// الشارة بلفظ العزو: «في الصحيحين» للمتفق عليه، وباسم الصحيح لما انفرد به أحدهما.
    func testSahihBadgeNamesTheBookTheAuthorCited() {
        var seen: Set<String> = []
        for h in HadithLibrary.all {
            guard h.isSahihayn else { XCTAssertNil(h.sahihBadge, h.id); continue }
            let badge = h.sahihBadge ?? ""
            seen.insert(badge)
            XCTAssertTrue(["في الصحيحين", "في صحيح البخاري", "في صحيح مسلم"].contains(badge), "\(h.id): \(h.source)")
            if h.source.hasPrefix("متفق عليه") { XCTAssertEqual(badge, "في الصحيحين", h.id) }
            if h.source == "رواه مسلم" { XCTAssertEqual(badge, "في صحيح مسلم", h.id) }
            if h.source == "رواه البخاري" { XCTAssertEqual(badge, "في صحيح البخاري", h.id) }
            // لا تُسمّى الشارة بصحيحٍ لم يذكره العزو.
            if badge == "في صحيح مسلم" { XCTAssertFalse(h.source.contains("البخاري"), h.id) }
            if badge == "في صحيح البخاري" { XCTAssertFalse(h.source.contains("مسلم"), h.id) }
        }
        XCTAssertEqual(seen.count, 3)
    }

    func testDailyHadithIsStableWithinADayAndSahihayn() {
        // ظهرُ يومٍ ثابت: «الآن» قبيل منتصف الليل يضع الدقيقةَ التالية في يومٍ آخر فيسقط الاختبار والحديثُ صحيح.
        let noon = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12))!
        let a = HadithLibrary.daily(for: noon)
        let b = HadithLibrary.daily(for: noon.addingTimeInterval(60))
        XCTAssertNotNil(a)
        XCTAssertEqual(a?.id, b?.id)
        XCTAssertTrue(a?.isSahihayn ?? false)
    }

    func testSearchNormalisesArabic() {
        XCTAssertFalse(HadithLibrary.search("انما الاعمال").isEmpty)
        XCTAssertFalse(HadithLibrary.search("إنما الأعمال").isEmpty)
    }
}
