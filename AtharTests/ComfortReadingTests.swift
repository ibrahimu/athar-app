import XCTest
@testable import Athar

/// «القراءة المريحة»: السرعاتُ ومقياسُ الخطّ وحدودُهما.
final class ComfortReadingTests: XCTestCase {

    private func freshStore() -> AtharStore {
        let name = "athar.tests.comfort.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return AtharStore(defaults: d)
    }

    func testSpeedsRiseWithLevel() {
        let speeds = (1...ComfortPace.levels).map { ComfortPace.pointsPerSecond(level: $0, scale: ComfortPace.defaultScale) }
        XCTAssertEqual(speeds, speeds.sorted())
        XCTAssertEqual(Set(speeds).count, ComfortPace.levels, "كل درجةٍ سرعةٌ غير أختها")
        XCTAssertGreaterThan(speeds.first!, 0)
    }

    func testSpeedFollowsFontScale() {
        let small = ComfortPace.pointsPerSecond(level: 3, scale: ComfortPace.minScale)
        let big = ComfortPace.pointsPerSecond(level: 3, scale: ComfortPace.maxScale)
        XCTAssertLessThan(small, big, "الخطّ الأكبر سطرُه أطول، فالنقاطُ في الثانية تزيد معه")
    }

    func testOutOfRangeLevelIsClamped() {
        XCTAssertEqual(ComfortPace.pointsPerSecond(level: 0, scale: 1.7), ComfortPace.pointsPerSecond(level: 1, scale: 1.7))
        XCTAssertEqual(ComfortPace.pointsPerSecond(level: 99, scale: 1.7),
                       ComfortPace.pointsPerSecond(level: ComfortPace.levels, scale: 1.7))
    }

    func testStoreDefaultsAndClamping() {
        let store = freshStore()
        XCTAssertEqual(store.comfortSpeed, ComfortPace.defaultLevel)
        XCTAssertEqual(store.comfortScale, ComfortPace.defaultScale, accuracy: 0.0001)

        store.comfortSpeed = 50
        XCTAssertEqual(store.comfortSpeed, ComfortPace.levels)
        store.comfortSpeed = -3
        XCTAssertEqual(store.comfortSpeed, 1)

        store.comfortScale = 9
        XCTAssertEqual(store.comfortScale, ComfortPace.maxScale, accuracy: 0.0001)
        store.comfortScale = 0.2
        XCTAssertEqual(store.comfortScale, ComfortPace.minScale, accuracy: 0.0001)
    }

    func testComfortIsAModeOfItsOwn() {
        XCTAssertTrue(ReadingMode.allCases.contains(.comfort))
        XCTAssertFalse(ReadingMode.pageModes.contains(.comfort), "بلاطتُها وحدها تحت شبكة الأوضاع الأربعة")
        XCTAssertEqual(ReadingMode.pageModes.count, 4)
        XCTAssertFalse(ReadingMode.comfort.title.isEmpty)
        XCTAssertFalse(ReadingMode.comfort.hint.isEmpty)
    }

    func testComfortModePersists() {
        let store = freshStore()
        store.readingMode = .comfort
        XCTAssertEqual(store.readingMode, .comfort)
    }
}
