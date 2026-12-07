import XCTest
import CoreLocation
@testable import Athar

/// «إذا نقلت مكان يطلع: أشعر أنك غيّرت موقعك… ويكتب اسم المدينة بالعربي، مو مثل ما طلع
/// معي: طلع لي اسمها بالتايلندي».
final class PlaceMoveTests: XCTestCase {

    // MARK: الاسمُ عربيٌّ أو لا يُعرض

    func testOnlyArabicScriptNamesAreAccepted() {
        XCTAssertTrue(LocationProvider.isArabic("الرياض"))
        XCTAssertTrue(LocationProvider.isArabic("مكة المكرمة"))
        XCTAssertTrue(LocationProvider.isArabic("حي 12"), "الأرقامُ لا تُسقط الاسم")
        XCTAssertFalse(LocationProvider.isArabic("กรุงเทพมหานคร"), "التايلندية لا تُعرض")
        XCTAssertFalse(LocationProvider.isArabic("Bangkok"))
        XCTAssertFalse(LocationProvider.isArabic("الرياض Riyadh"), "المخلوطُ ليس عربيًّا")
        XCTAssertFalse(LocationProvider.isArabic("12"), "رقمٌ بلا حرف ليس اسمًا")
        XCTAssertFalse(LocationProvider.isArabic(""))
    }

    func testWorldCitiesAreNamedInArabic() {
        XCTAssertEqual(WorldCitiesAr.name(forEnglish: "Bangkok"), "بانكوك")
        XCTAssertEqual(WorldCitiesAr.name(forEnglish: "Phuket"), "بوكيت")
        XCTAssertEqual(WorldCitiesAr.name(forEnglish: "Kuala Lumpur"), "كوالالمبور")
        XCTAssertEqual(WorldCitiesAr.name(forEnglish: "İstanbul"), "إسطنبول", "العلاماتُ لا تُضلّ البحث")
        XCTAssertEqual(WorldCitiesAr.name(forEnglish: "Phuket Province"), "بوكيت", "الزوائدُ تُسقَط")
        XCTAssertEqual(WorldCitiesAr.name(forEnglish: "City of London"), "لندن")
        XCTAssertNil(WorldCitiesAr.name(forEnglish: "Nowhereville"))
    }

    /// كلُّ اسمٍ في الجدول عربيُّ الحروف — وإلا عاد ما نهرب منه.
    func testEveryTableNameIsArabic() {
        for english in ["Bangkok", "Tokyo", "London", "New York", "Sarajevo", "Zanzibar", "Sydney", "Baku"] {
            let name = WorldCitiesAr.name(forEnglish: english)
            XCTAssertNotNil(name, english)
            XCTAssertTrue(LocationProvider.isArabic(name ?? ""), english)
        }
    }

    // MARK: المسافة: مدينةٌ أخرى لا حيٌّ آخر

    func testCityThresholdSeparatesCitiesNotNeighbourhoods() {
        let riyadh = CLLocationCoordinate2D(latitude: 24.633, longitude: 46.717)
        let northRiyadh = CLLocationCoordinate2D(latitude: 24.85, longitude: 46.72)
        let jeddah = CLLocationCoordinate2D(latitude: 21.543, longitude: 39.173)
        let kharj = CLLocationCoordinate2D(latitude: 24.148, longitude: 47.305)
        XCTAssertLessThan(PlaceWatcher.distanceKm(riyadh, northRiyadh), PlaceWatcher.cityKm, "شمالُ الرياض ما زال الرياض")
        XCTAssertGreaterThan(PlaceWatcher.distanceKm(riyadh, jeddah), PlaceWatcher.cityKm)
        XCTAssertGreaterThan(PlaceWatcher.distanceKm(riyadh, kharj), PlaceWatcher.cityKm, "الخرجُ مدينةٌ أخرى")
    }

    // MARK: اللافتة

    @MainActor
    func testDismissedSuggestionIsNotRepeatedInTheSamePlace() {
        let watcher = PlaceWatcher.shared
        let jeddah = CLLocationCoordinate2D(latitude: 21.543, longitude: 39.173)
        let nearJeddah = CLLocationCoordinate2D(latitude: 21.60, longitude: 39.20)
        let abha = CLLocationCoordinate2D(latitude: 18.216, longitude: 42.505)

        watcher.suggest(name: "جدة", coordinate: jeddah)
        XCTAssertEqual(watcher.suggestion?.name, "جدة")
        watcher.dismissSuggestion()
        XCTAssertNil(watcher.suggestion)

        watcher.suggest(name: "جدة", coordinate: nearJeddah)
        XCTAssertNil(watcher.suggestion, "قال «ليس الآن» وهو هنا: لا يُعاد عليه")

        watcher.suggest(name: "أبها", coordinate: abha)
        XCTAssertEqual(watcher.suggestion?.name, "أبها", "انتقل إلى غيرها فيُعرض من جديد")
        watcher.dismissSuggestion()
        // نظافة: لا يبقى أثرُ الاختبار في المخزن المشترك.
        let d = UserDefaults(suiteName: AtharStore.appGroup) ?? .standard
        d.removeObject(forKey: "athar.move.dismissedLat"); d.removeObject(forKey: "athar.move.dismissedLon")
    }
}
