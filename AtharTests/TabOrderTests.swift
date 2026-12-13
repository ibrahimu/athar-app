import XCTest
@testable import Athar

/// ترتيب الأقسام وبطاقات «اليوم»: لا قسم يضيع، ولا بطاقة تسقط من ترتيبٍ قديم.
final class TabOrderTests: XCTestCase {

    private func freshStore() -> AtharStore {
        let name = "athar.tests.taborder.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return AtharStore(defaults: d)
    }

    /// كل قسم في قائمة الاقتراح مرّةً واحدة — وإلا صار قسمٌ لا يُبلغ من «أقسام أخرى».
    func testSuggestedCoversEverySectionOnce() {
        XCTAssertEqual(Set(AppTab.suggested), Set(AppTab.sections))
        XCTAssertEqual(AppTab.suggested.count, AppTab.sections.count)
    }

    /// الجديد بالشريط والبطاقات الافتراضية: القبلة والختمة والحديث وسجل الصلاة —
    /// لا الإذاعة وبطاقتُها فوقها، ولا البثّ والحج.
    func testDefaultMoreSections() {
        let shown = HomeCard.defaultOrder.filter { $0 != .friday && $0 != .ramadan }
        XCTAssertEqual(AppTab.moreSections(visibleTabs: AppTab.defaultOrder, shownCards: shown),
                       [.qibla, .khatmah, .hadith, .prayerLog])
    }

    /// ما له بطاقةٌ ظاهرة لا يُقترح، وما أُخرج من الشريط يعود مقترحًا.
    func testMoreSectionsSkipsShownCardsAndRefillsFromBar() {
        let all = AppTab.moreSections(visibleTabs: [.home], shownCards: [.radio, .sadaqah], limit: 99)
        XCTAssertFalse(all.contains(.radio))
        XCTAssertFalse(all.contains(.giving))
        XCTAssertEqual(all.first, .mushaf)
        let noCards = AppTab.moreSections(visibleTabs: AppTab.defaultOrder, shownCards: [], limit: 99)
        XCTAssertTrue(noCards.contains(.radio))
    }

    /// العائلات بالترتيب المطلوب، والشريط الافتراضي على حاله.
    func testSectionFamiliesOrder() {
        func family(_ g: AppTab.Group) -> [AppTab] { AppTab.sections.filter { $0.group == g } }
        XCTAssertEqual(family(.quran), [.mushaf, .khatmah, .wird, .recitation, .radio, .hifz])
        XCTAssertEqual(family(.worship), [.prayer, .qibla, .prayerLog, .sunan, .friday, .ramadan, .hajj, .live])
        XCTAssertEqual(family(.knowledge), [.adhkar, .tasbih, .names, .hadith, .ahkam, .phrases])
        XCTAssertEqual(family(.tools), [.calendar, .zakat, .giving, .wallet])
        XCTAssertEqual(AppTab.defaultOrder, [.home, .mushaf, .adhkar, .prayer, .tasbih])
        XCTAssertNotEqual(AppTab.sunan.icon, AppTab.friday.icon)
    }

    /// أذكار الوقت وأبوابها قبل الإحصاءات في الترتيب الافتراضي، ولا بطاقة مكرّرة أو غائبة.
    func testDefaultCardsPutAdhkarBeforeStats() {
        let order = HomeCard.defaultOrder
        XCTAssertEqual(Set(order), Set(HomeCard.allCases))
        XCTAssertEqual(order.count, HomeCard.allCases.count)
        XCTAssertEqual(Array(order.prefix(4)), [.prayer, .checkin, .continueReading, .dailyDhikr])
        XCTAssertLessThan(order.firstIndex(of: .suggestion)!, order.firstIndex(of: .stats)!)
        XCTAssertLessThan(order.firstIndex(of: .quickGrid)!, order.firstIndex(of: .stats)!)
    }

    /// ترتيبٌ مخزونٌ قديم: يبقى كما هو، والبطاقة التي لم يعرفها تُدرج بعد سابقتها
    /// الافتراضية، والمخفيّة صراحةً تبقى مخفيّة.
    func testStoredOrderKeptAndNewCardsInsertedNearTheirPlace() {
        let stored: [HomeCard] = [.stats, .prayer, .suggestion, .sections]
        let merged = HomeCard.merged(stored: stored, hidden: ["occasion"])
        XCTAssertEqual(Array(merged.filter(stored.contains)), stored)
        XCTAssertFalse(merged.contains(.occasion))
        XCTAssertEqual(Set(merged), Set(HomeCard.allCases).subtracting([.occasion]))
        XCTAssertEqual(merged[merged.firstIndex(of: .prayer)! + 1], .checkin)
        XCTAssertLessThan(merged.firstIndex(of: .quickGrid)!, merged.firstIndex(of: .sections)!)
    }

    /// بطاقة «اليوم والتاريخ» سقطت: اسمها الخام في مخزونٍ قديم يُهمَل وحده، ولا يُسقط
    /// ما حوله من الترتيب ولا يُعيده إلى الافتراضيّ.
    func testRemovedDayCardInStoredOrderIsIgnored() {
        let store = freshStore()
        store.homeCards = [.stats, .prayer]
        store.defaults.set(["stats", "day", "prayer", "checkin"], forKey: "athar.home.cards")
        let cards = store.homeCards
        XCTAssertEqual(Array(cards.prefix(3)), [.stats, .prayer, .checkin])
        XCTAssertNil(HomeCard(rawValue: "day"))
    }

    /// من لم يخصّص شيئًا يرى الافتراضيّ الجديد، ومن خصّص يبقى على ترتيبه.
    func testStoreKeepsCustomisedOrder() {
        let store = freshStore()
        XCTAssertEqual(store.homeCards, HomeCard.defaultOrder)
        let mine: [HomeCard] = [.stats, .prayer]
        store.homeCards = mine
        XCTAssertEqual(store.homeCards, mine)
    }
}
