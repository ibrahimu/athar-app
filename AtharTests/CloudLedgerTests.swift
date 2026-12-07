import XCTest
@testable import Athar

/// جهازان على سحابةٍ واحدة: ما رُفع يبقى مرفوعًا، وما أُعيد بعد رفعه يبقى مُعادًا —
/// في الجهازين، وبعد أي ترتيبٍ للدفع والسحب.
final class CloudLedgerTests: XCTestCase {
    private let favorites = "athar.hadith.favorites"
    private let bookmarks = "athar.mushaf.bookmarks"

    private final class Cloud: NSObject, CloudKeyValueStorage {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values.removeValue(forKey: key) }
        func synchronize() -> Bool { true }
    }

    /// جهازٌ: تفضيلاتُه ومزامنتُه ومركزُ إشعاراته — يُوقَظ للسحب كما توقظه السحابة.
    private final class Device {
        let defaults: UserDefaults
        let sync: CloudKV
        private let center = NotificationCenter()
        private let cloud: Cloud
        private let suite: String

        init(cloud: Cloud) {
            self.cloud = cloud
            suite = "athar.tests.ledger.\(UUID().uuidString)"
            defaults = UserDefaults(suiteName: suite)!
            sync = CloudKV(kv: cloud, notifications: center)
            sync.start(defaults: defaults) {}
        }

        deinit {
            sync.stop()
            defaults.removePersistentDomain(forName: suite)
        }

        func push() { sync.push(from: defaults) }

        func pull(_ keys: [String]) {
            center.post(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud,
                        userInfo: [NSUbiquitousKeyValueStoreChangedKeysKey: keys])
        }
    }

    private func favoritesOf(_ device: Device) -> Set<String> {
        Set(device.defaults.stringArray(forKey: favorites) ?? [])
    }

    private func bookmarksOf(_ device: Device) -> Set<String> {
        CloudKV.ids(bookmarks, device.defaults.object(forKey: bookmarks))
    }

    private func setBookmarks(_ refs: [AyahRef], on device: Device) throws {
        device.defaults.set(try JSONEncoder().encode(refs.sorted()), forKey: bookmarks)
    }

    // MARK: الشواهد

    func testAReAddBeatsAnOlderRemovalAndLosesToANewerOne() {
        XCTAssertEqual(RemovalLedger.effective(["x": 10], readded: [:]), ["x"])
        XCTAssertEqual(RemovalLedger.effective(["x": 10], readded: ["x": 20]), [])
        XCTAssertEqual(RemovalLedger.effective(["x": 30], readded: ["x": 20]), ["x"])
    }

    func testAStampIsLaterThanEverythingKnownEvenIfAnotherClockRanAhead() {
        XCTAssertEqual(RemovalLedger.stamp(after: nil, nil, now: 100), 100)
        XCTAssertEqual(RemovalLedger.stamp(after: 500, 200, now: 100), 501)
        XCTAssertEqual(RemovalLedger.stamp(after: 200, 900, now: 100), 901)
    }

    func testNotingChangesStampsRemovalsAndReAdds() {
        var removed: [String: Double] = ["b": 50]
        var readded: [String: Double] = [:]
        // «a» غاب فرُفع، و«b» عاد وله شاهدُ رفع فأُعيد، و«c» جديدٌ لا شاهد له فلا يُقيَّد.
        RemovalLedger.note(before: ["a"], now: ["b", "c"], removed: &removed, readded: &readded, at: 100)
        XCTAssertEqual(removed, ["a": 100])
        XCTAssertEqual(readded, ["b": 100])
        XCTAssertEqual(RemovalLedger.effective(removed, readded: readded), ["a"])
    }

    // MARK: جهازان

    func testARemovalReachesTheOtherDevice() {
        let cloud = Cloud()
        let a = Device(cloud: cloud), b = Device(cloud: cloud)
        a.defaults.set(["h1", "h2"], forKey: favorites)
        a.push()
        b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), ["h1", "h2"])

        a.defaults.set(["h2"], forKey: favorites)
        a.push()
        b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), ["h2"])
        b.push()
        a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h2"], "ولا يعود المرفوعُ من الجهاز الآخر")
    }

    /// كان الجهازُ الآخر يحفظ نسخته من شاهد الرفع، فيعيده إلى السحابة ويمحو المُعاد
    /// في الجهازين — كل مرة.
    func testAReAddedFavouriteSurvivesOnBothDevices() {
        let cloud = Cloud()
        let a = Device(cloud: cloud), b = Device(cloud: cloud)
        a.defaults.set(["h1", "h2"], forKey: favorites)
        a.push(); b.pull([favorites])

        a.defaults.set(["h2"], forKey: favorites)            // رُفع
        a.push(); b.pull([favorites]); b.push(); a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h2"])
        XCTAssertEqual(favoritesOf(b), ["h2"])

        a.defaults.set(["h2", "h1"], forKey: favorites)      // أُعيد
        a.push(); b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), ["h1", "h2"], "المُعاد يبلغ الجهازَ الآخر")
        b.push(); a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h1", "h2"], "ولا يمحوه دفعُ الجهاز الآخر")
        a.push(); b.pull([favorites]); b.push(); a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h1", "h2"])
        XCTAssertEqual(favoritesOf(b), ["h1", "h2"])
    }

    func testAReAddedBookmarkSurvivesOnBothDevices() throws {
        let cloud = Cloud()
        let a = Device(cloud: cloud), b = Device(cloud: cloud)
        let kursi = AyahRef(surah: 2, ayah: 255), kahf = AyahRef(surah: 18, ayah: 10)
        try setBookmarks([kursi, kahf], on: a)
        a.push(); b.pull([bookmarks])
        XCTAssertEqual(bookmarksOf(b), [kursi.id, kahf.id])

        try setBookmarks([kahf], on: a)
        a.push(); b.pull([bookmarks]); b.push(); a.pull([bookmarks])
        XCTAssertEqual(bookmarksOf(a), [kahf.id])

        try setBookmarks([kursi, kahf], on: a)
        a.push(); b.pull([bookmarks]); b.push(); a.pull([bookmarks])
        XCTAssertEqual(bookmarksOf(a), [kursi.id, kahf.id])
        XCTAssertEqual(bookmarksOf(b), [kursi.id, kahf.id])
    }

    /// ثم رُفع مرةً ثانية بعد الإعادة: الرفعُ الأحدث يغلب الإعادة.
    func testRemovingAgainAfterAReAddStillRemoves() {
        let cloud = Cloud()
        let a = Device(cloud: cloud), b = Device(cloud: cloud)
        a.defaults.set(["h1"], forKey: favorites)
        a.push(); b.pull([favorites])
        a.defaults.set([String](), forKey: favorites)
        a.push(); b.pull([favorites])
        a.defaults.set(["h1"], forKey: favorites)
        a.push(); b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), ["h1"])

        b.defaults.set([String](), forKey: favorites)        // الجهاز الآخر يرفعه الآن
        b.push(); a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), [])
        a.push(); b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), [])
    }

    /// الدفعُ عند الذهاب إلى الخلفية وحده. وسحبٌ يسبقه كان يعيد ما رُفع للتوّ ويثبّته.
    func testARemovalNotYetPushedSurvivesAPull() {
        let cloud = Cloud()
        let a = Device(cloud: cloud), b = Device(cloud: cloud)
        a.defaults.set(["h1", "h2"], forKey: favorites)
        a.push(); b.pull([favorites])

        a.defaults.set(["h2"], forKey: favorites)            // رُفع ولم يُدفع
        b.defaults.set(["h1", "h2", "h3"], forKey: favorites)
        b.push()                                             // السحابة ما زال فيها h1
        a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h2", "h3"], "جديدُ الجهاز الآخر يصل، والمرفوعُ لا يعود")
        a.push(); b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), ["h2", "h3"])
    }

    /// والإعادةُ التي لم تُدفع كذلك: سحبٌ يسبق الدفع لا يمحوها بشاهد رفعها القديم.
    func testAReAddNotYetPushedSurvivesAPull() {
        let cloud = Cloud()
        let a = Device(cloud: cloud), b = Device(cloud: cloud)
        a.defaults.set(["h1"], forKey: favorites)
        a.push(); b.pull([favorites])
        a.defaults.set([String](), forKey: favorites)
        a.push(); b.pull([favorites])

        a.defaults.set(["h1"], forKey: favorites)            // أُعيد ولم يُدفع
        b.defaults.set(["h9"], forKey: favorites)
        b.push()
        a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h1", "h9"])
        a.push(); b.pull([favorites])
        XCTAssertEqual(favoritesOf(b), ["h1", "h9"])
    }

    /// أوّلُ مزامنةٍ بلا لقطة: اتحادٌ خالص — لا يُقرأ ما عند الجهاز إعادةً ولا ما غاب عنه رفعًا.
    func testFirstSyncIsAPlainUnion() {
        let cloud = Cloud()
        let a = Device(cloud: cloud)
        a.defaults.set(["h1"], forKey: favorites)
        a.push()

        let suite = "athar.tests.ledger.fresh.\(UUID().uuidString)"
        let fresh = UserDefaults(suiteName: suite)!
        defer { fresh.removePersistentDomain(forName: suite) }
        fresh.set(["h7"], forKey: favorites)
        let sync = CloudKV(kv: cloud, notifications: NotificationCenter())
        sync.start(defaults: fresh) {}
        defer { sync.stop() }
        XCTAssertEqual(Set(fresh.stringArray(forKey: favorites) ?? []), ["h1", "h7"])
        sync.push(from: fresh)
        a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h1", "h7"])
    }

    /// جهازٌ لم يُزامَن قطّ وفيه ما رُفع قديمًا من جهازٍ آخر: لقاؤه الأول اتحادٌ لا يمحو
    /// ما بيده، وحضورُه إعادةٌ أحدثُ من ذلك الرفع فتبلغ الجهازَ الآخر.
    func testFirstSyncKeepsWhatTheDeviceHasOverAnOldCloudRemoval() {
        let cloud = Cloud()
        let a = Device(cloud: cloud)
        a.defaults.set(["h1", "h2"], forKey: favorites)
        a.push()
        a.defaults.set(["h1"], forKey: favorites)
        a.push()
        XCTAssertEqual(favoritesOf(a), ["h1"])

        let suite = "athar.tests.ledger.fresh.\(UUID().uuidString)"
        let fresh = UserDefaults(suiteName: suite)!
        defer { fresh.removePersistentDomain(forName: suite) }
        fresh.set(["h2", "h7"], forKey: favorites)
        let sync = CloudKV(kv: cloud, notifications: NotificationCenter())
        sync.start(defaults: fresh) {}
        defer { sync.stop() }
        XCTAssertEqual(Set(fresh.stringArray(forKey: favorites) ?? []), ["h1", "h2", "h7"])
        sync.push(from: fresh)
        a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h1", "h2", "h7"])
    }

    /// رفعٌ في الجلسة لم يُدفع بعد، ثم استيرادُ نسخةٍ ليس فيها المرفوع: لا تعيده السحابة.
    /// وما حملته النسخةُ ممّا رُفع يعود ويبقى.
    func testAnUnpushedRemovalSurvivesAnImportThatLacksIt() throws {
        let cloud = Cloud()
        let a = Device(cloud: cloud)
        a.defaults.set(["h1", "h2", "h3"], forKey: favorites)
        a.push()
        a.defaults.set(["h1"], forKey: favorites)                 // رفع h2 و h3 ولم يدفع

        let from = "athar.tests.ledger.backup.\(UUID().uuidString)"
        let backup = UserDefaults(suiteName: from)!
        defer { backup.removePersistentDomain(forName: from) }
        backup.set(["h1", "h3", "h9"], forKey: favorites)         // النسخة: فيها h3 وليس فيها h2
        let url = try DataExport.export(from: backup, suite: from)
        DataExport.apply(try DataExport.inspect(url), into: a.defaults)

        a.pull([favorites])
        XCTAssertEqual(favoritesOf(a), ["h1", "h3", "h9"])
        a.push()
        XCTAssertEqual(Set(cloud.values[favorites] as? [String] ?? []), ["h1", "h3", "h9"])
    }
}
