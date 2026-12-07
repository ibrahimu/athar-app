import XCTest
@testable import Athar

/// النسخة الاحتياطية: ما كتبه صاحبُه يُصدَّر، وافتراضُ التطبيق لا يُصدَّر على أنه اختيارُه،
/// والمكانُ يُستعاد وحدةً متّسقة، ودفاترُ المزامنة لا تسافر مع الملف.
final class DataExportTests: XCTestCase {
    private var suites: [String] = []

    override func tearDown() {
        for suite in suites { UserDefaults.standard.removePersistentDomain(forName: suite) }
        suites = []
        super.tearDown()
    }

    private func makeSuite() -> (name: String, defaults: UserDefaults) {
        let name = "athar.tests.export.\(UUID().uuidString)"
        suites.append(name)
        return (name, UserDefaults(suiteName: name)!)
    }

    private func exportedKeys(_ url: URL) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        return try XCTUnwrap(object?["keys"] as? [String: Any])
    }

    /// المسار الحقيقي: مخزنُ مجموعة التطبيق يُقرأ بما كُتب فيه فعلًا.
    func testTheAppGroupSuiteExposesWhatWasWritten() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: AtharStore.appGroup))
        let probe = "athar.tests.exportProbe"
        defaults.set(7, forKey: probe)
        defer { defaults.removeObject(forKey: probe) }
        let stored = try XCTUnwrap(defaults.persistentDomain(forName: AtharStore.appGroup))
        XCTAssertEqual(stored[probe] as? Int, 7)
    }

    func testRegisteredDefaultsAreNotExportedAsChoices() throws {
        let (name, defaults) = makeSuite()
        let store = AtharStore(defaults: defaults)   // يسجّل الافتراضات: مكة ومنطقتها…
        store.setDeviceLocation(.init(latitude: 51.5072, longitude: -0.1276), name: "لندن")

        let keys = try exportedKeys(DataExport.export(from: defaults, suite: name))

        XCTAssertEqual(keys["athar.latitude"] as? Double ?? 0, 51.5072, accuracy: 0.0001)
        XCTAssertEqual(keys["athar.placeName"] as? String, "لندن")
        XCTAssertNil(keys["athar.cityId"], "«مكة» افتراضُ التطبيق لا اختيارُ صاحب الموقع")
        XCTAssertNil(keys["athar.placeTimeZone"])
        XCTAssertNil(keys["athar.tasbihTarget"], "وما لم يغيّره لا يُكتب له اختيارًا")
    }

    func testSyncBooksAreNotExported() throws {
        let (name, defaults) = makeSuite()
        defaults.set(["h1"], forKey: "athar.hadith.favorites")
        defaults.set(["h1"], forKey: "athar.hadith.favorites.synced")
        defaults.set(RemovalLedger.encode(["h2": 10]), forKey: "athar.hadith.favorites.removed")
        defaults.set(RemovalLedger.encode(["h3": 20]), forKey: "athar.hadith.favorites.readded")

        let keys = try exportedKeys(DataExport.export(from: defaults, suite: name))

        XCTAssertNotNil(keys["athar.hadith.favorites"])
        XCTAssertNil(keys["athar.hadith.favorites.synced"])
        XCTAssertNil(keys["athar.hadith.favorites.removed"])
        XCTAssertNil(keys["athar.hadith.favorites.readded"])
    }

    /// نسخةُ موقع جهازٍ تُستورد على جهازٍ اختار مدينتَه بيده: لا تبقى مدينتُه ومنطقتُها
    /// فوق إحداثيّ غيرها.
    func testADeviceLocationBackupDoesNotKeepTheOldCityAndZone() throws {
        let (fromName, from) = makeSuite()
        AtharStore(defaults: from).setDeviceLocation(.init(latitude: 51.5072, longitude: -0.1276), name: "لندن")
        let url = try DataExport.export(from: from, suite: fromName)

        let (_, into) = makeSuite()
        let target = AtharStore(defaults: into)
        let city = try XCTUnwrap(City.all.first)
        target.setCity(city)
        DataExport.apply(try DataExport.inspect(url), into: into)

        XCTAssertTrue(target.usesDeviceLocation)
        XCTAssertNil(into.persistentDomain(forName: suites[1])?["athar.cityId"])
        XCTAssertEqual(target.placeTimeZone, .current, "منطقةُ موقع الجهاز منطقةُ الجهاز")
        XCTAssertEqual(target.coordinate.latitude, 51.5072, accuracy: 0.0001)
        XCTAssertEqual(target.placeName, "لندن")
    }

    /// ونسخُ الإصدارات السابقة تحمل «مكة» ومنطقتها فوق إحداثيّ جهازٍ في بلدٍ آخر.
    func testAnOldBackupWithTheDefaultCityOverForeignCoordinatesIsReadAsDeviceLocation() throws {
        let wrapper: [String: Any] = ["app": "athar", "version": 1, "keys": [
            "athar.latitude": 51.5072, "athar.longitude": -0.1276, "athar.placeName": "لندن",
            "athar.cityId": "makkah", "athar.placeTimeZone": "Asia/Riyadh",
        ]]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("athar-old-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: wrapper).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let (name, into) = makeSuite()
        let target = AtharStore(defaults: into)
        DataExport.apply(try DataExport.inspect(url), into: into)

        XCTAssertTrue(target.usesDeviceLocation)
        XCTAssertNil(into.persistentDomain(forName: name)?["athar.cityId"])
        XCTAssertNil(into.persistentDomain(forName: name)?["athar.placeTimeZone"])
    }

    func testAManualCityBackupRestoresTheCityWithItsZone() throws {
        let (fromName, from) = makeSuite()
        let city = try XCTUnwrap(City.all.first { $0.tz != TimeZone.current.identifier } ?? City.all.first)
        AtharStore(defaults: from).setCity(city)
        let url = try DataExport.export(from: from, suite: fromName)

        let (_, into) = makeSuite()
        let target = AtharStore(defaults: into)
        target.setDeviceLocation(.init(latitude: 1, longitude: 1), name: nil)
        DataExport.apply(try DataExport.inspect(url), into: into)

        XCTAssertFalse(target.usesDeviceLocation)
        XCTAssertEqual(target.cityId, city.id)
        XCTAssertEqual(target.placeTimeZone.identifier, city.tz)
        XCTAssertEqual(target.coordinate.latitude, city.latitude, accuracy: 0.0001)
    }

    /// ما في النسخة أعاده صاحبُه بيده: شاهدُ رفعٍ في الجهاز لا يمحوه في المزامنة التالية.
    func testImportedItemsOutliveALocalRemovalRecord() throws {
        let (fromName, from) = makeSuite()
        from.set(["h1", "h2"], forKey: "athar.hadith.favorites")
        let url = try DataExport.export(from: from, suite: fromName)

        let (_, into) = makeSuite()
        into.set(["h2"], forKey: "athar.hadith.favorites")
        into.set(["h2"], forKey: "athar.hadith.favorites.synced")
        into.set(RemovalLedger.encode(["h1": 10]), forKey: "athar.hadith.favorites.removed")
        DataExport.apply(try DataExport.inspect(url), into: into)

        XCTAssertNil(into.object(forKey: "athar.hadith.favorites.synced"), "أوّلُ لقاءٍ بعد الاستيراد اتحاد")
        let removed = RemovalLedger.decode(into.object(forKey: "athar.hadith.favorites.removed"))
        let readded = RemovalLedger.decode(into.object(forKey: "athar.hadith.favorites.readded"))
        XCTAssertFalse(RemovalLedger.effective(removed, readded: readded).contains("h1"))
    }
}
