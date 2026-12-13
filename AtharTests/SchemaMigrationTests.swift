import XCTest
@testable import Athar

/// ترحيل المخطّط: التنصيب الجديد يُختم، والإعادة لا تفعل شيئًا، وما حُفظ لا يُمسّ.
final class SchemaMigrationTests: XCTestCase {
    private var suites: [String] = []

    override func tearDown() {
        for suite in suites { UserDefaults.standard.removePersistentDomain(forName: suite) }
        suites = []
        super.tearDown()
    }

    private func makeSuite() -> (name: String, defaults: UserDefaults) {
        let name = "athar.tests.schema.\(UUID().uuidString)"
        suites.append(name)
        return (name, UserDefaults(suiteName: name)!)
    }

    private func stored(_ name: String, _ d: UserDefaults) -> [String: Any] {
        d.persistentDomain(forName: name) ?? [:]
    }

    func testFreshInstallStampsCurrent() {
        let (name, d) = makeSuite()
        XCTAssertEqual(SchemaMigration.storedVersion(in: d), 0)
        let from = SchemaMigration.migrate(d)
        XCTAssertEqual(from, 0)
        XCTAssertEqual(SchemaMigration.current, 1)
        XCTAssertEqual(d.integer(forKey: SchemaMigration.key), 1)
        XCTAssertEqual(Set(stored(name, d).keys), [SchemaMigration.key])
    }

    func testRerunIsNoOp() {
        let (name, d) = makeSuite()
        SchemaMigration.migrate(d)
        let before = stored(name, d) as NSDictionary
        let from = SchemaMigration.migrate(d)
        XCTAssertEqual(from, SchemaMigration.current)
        XCTAssertEqual(stored(name, d) as NSDictionary, before)
    }

    func testExistingKeysUntouched() {
        let (name, d) = makeSuite()
        d.set(1234, forKey: "athar.totalDhikrCount")
        d.set("riyadh", forKey: "athar.cityId")
        d.set(true, forKey: "athar.didOnboard")
        d.set(Data([1, 2, 3]), forKey: "athar.someBlob")
        let before = stored(name, d) as NSDictionary
        SchemaMigration.migrate(d)
        var after = stored(name, d)
        XCTAssertEqual(after.removeValue(forKey: SchemaMigration.key) as? Int, 1)
        XCTAssertEqual(after as NSDictionary, before)
    }

    func testNewerStampIsNotDowngraded() {
        let (name, d) = makeSuite()
        d.set(SchemaMigration.current + 5, forKey: SchemaMigration.key)
        let before = stored(name, d) as NSDictionary
        SchemaMigration.migrate(d)
        XCTAssertEqual(stored(name, d) as NSDictionary, before)
    }

    func testRunsInHostApp() {
        XCTAssertTrue(SchemaMigration.runsInThisProcess)
    }

    func testInjectedStoreIsNotMigrated() {
        let (name, d) = makeSuite()
        _ = AtharStore(defaults: d)
        XCTAssertNil(stored(name, d)[SchemaMigration.key])
    }
}
