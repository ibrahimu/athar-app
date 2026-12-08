import XCTest
@testable import Athar

/// خط الآيات خارج صفحة المصحف: الأصل العثماني والنسخ اختيار، وخط المجمع لا يُعطى
/// إلا نصَّ المجمع المقروء بمرجع الآية، وما يُنسخ ويُقرأ يبقى نصَّ التطبيق المدقَّق.
final class AyahFontTests: XCTestCase {

    private func freshStore() throws -> (AtharStore, UserDefaults) {
        let name = "athar.tests.ayahFont.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return (AtharStore(defaults: defaults), defaults)
    }

    func testUthmaniIsTheDefaultAndOnlyAChoiceIsStored() throws {
        let (store, defaults) = try freshStore()
        XCTAssertEqual(store.ayahFont, .uthmani)
        XCTAssertNil(defaults.string(forKey: "athar.ayahFont"), "الأصل لا يُخزَّن: من لم يختر يتبع الأصل")
        store.ayahFont = .naskh
        XCTAssertEqual(AtharStore(defaults: defaults).ayahFont, .naskh)
        defaults.set("خط-لا-نعرفه", forKey: "athar.ayahFont")
        XCTAssertEqual(store.ayahFont, .uthmani, "قيمةٌ مجهولة تعود إلى الأصل")
    }

    func testUthmaniTextIsTheComplexTextUntouched() throws {
        let book = try XCTUnwrap(MadinahMushaf.book)
        XCTAssertTrue(MadinahMushaf.isAvailable)
        let one = AyahRef(surah: 2, ayah: 255)
        XCTAssertEqual(AyahTypography.uthmani([one]), book.text(surah: 2, ayah: 255, withMarker: true))
        XCTAssertEqual(AyahTypography.uthmani([one], marker: false), book.text(surah: 2, ayah: 255, withMarker: false))
        let two = [AyahRef(surah: 14, ayah: 40), AyahRef(surah: 14, ayah: 41)]
        let joined = try two.map { try XCTUnwrap(book.text(surah: $0.surah, ayah: $0.ayah, withMarker: true)) }.joined(separator: " ")
        XCTAssertEqual(AyahTypography.uthmani(two), joined)
    }

    /// آيةٌ واحدة غائبة تُسقط الكلّ إلى النسخ: لا خطّان في نصٍّ واحد، ولا خط المجمع على غير نصّه.
    func testOneMissingAyahFallsBackWhole() {
        let refs = [AyahRef(surah: 2, ayah: 255), AyahRef(surah: 2, ayah: 999)]
        XCTAssertNil(AyahTypography.uthmani(refs))
        XCTAssertNil(AyahTypography.uthmani([]))
        let r = AyahTypography.resolved(refs, font: .uthmani)
        XCTAssertFalse(r.isUthmani)
        XCTAssertEqual(r.fontName, "NotoNaskhArabic-Regular")
        XCTAssertEqual(r.text, AyahTypography.plain(refs))
    }

    func testResolvedPairsEachTextWithItsOwnFont() throws {
        let ref = AyahRef(surah: 94, ayah: 5)
        let uthmani = AyahTypography.resolved([ref], font: .uthmani)
        XCTAssertTrue(uthmani.isUthmani)
        XCTAssertEqual(uthmani.fontName, MadinahTypesetter.fontName)
        XCTAssertEqual(uthmani.text, AyahTypography.uthmani([ref]))
        let naskh = AyahTypography.resolved([ref], font: .naskh)
        XCTAssertFalse(naskh.isUthmani)
        XCTAssertEqual(naskh.fontName, "NotoNaskhArabic-Regular")
        XCTAssertEqual(naskh.text, Quran.text(ref))
    }

    /// كل آيةٍ يعرضها التطبيق بمرجعها خارج المصحف لها نصٌّ في جدول المجمع، وحروفه حروف نصّ التطبيق.
    func testEveryReferencedAyahResolvesInBothTexts() {
        var refs: [AyahRef] = PhraseLibrary.all.flatMap(\.ayahRefs)
        XCTAssertFalse(refs.isEmpty, "في العبارات آياتٌ بمراجعها")
        refs += Occasions.all.flatMap(\.evidenceRefs)
        refs += KhatmahDua.all.flatMap(\.refs)
        refs += Zakat.evidence.compactMap(\.ref)
        refs.append(Travel.proof)
        for ref in refs {
            let plain = Quran.text(ref)
            XCTAssertNotNil(plain, "\(ref.surah):\(ref.ayah)")
            let complex = AyahTypography.uthmani([ref], marker: false)
            XCTAssertNotNil(complex, "\(ref.surah):\(ref.ayah)")
            XCTAssertEqual(AyahTypography.skeleton(complex ?? ""), AyahTypography.skeleton(plain ?? ""), "\(ref.surah):\(ref.ayah)")
        }
    }

    /// ذيل الرئيسية كلمتان من البقرة 152: مقطع المجمع يُعرض لأن حروفه حروف مقابله.
    /// وحيث تختلف الحروف بين الترميزين (البقرة 72 وحدها) لا يُعرض مقطعٌ بخط المجمع.
    func testPrefixIsShownOnlyWhenItsLettersMatch() throws {
        let ref = AyahRef(surah: 2, ayah: 152)
        let prefix = try XCTUnwrap(AyahTypography.uthmaniPrefix(ref, words: 2))
        XCTAssertEqual(prefix.split(separator: " ").count, 2)
        XCTAssertEqual(AyahTypography.skeleton(prefix), AyahTypography.skeleton(AyahTypography.plainPrefix(ref, words: 2)))
        XCTAssertTrue((AyahTypography.uthmani([ref], marker: false) ?? "").hasPrefix(prefix))
        XCTAssertNil(AyahTypography.uthmaniPrefix(ref, words: 0))
        XCTAssertNil(AyahTypography.uthmaniPrefix(ref, words: 99), "أكثر من كلمات الآية")
        let book = try XCTUnwrap(MadinahMushaf.book)
        XCTAssertNil(AyahTypography.uthmaniPrefix(AyahRef(surah: 2, ayah: 72), words: book.wordCount(surah: 2, ayah: 72)))
    }

    /// خاتمة الإعدادات تعرض ما بين الوقفين من البقرة 110 مقروءًا من البيانات.
    func testClauseIsReadFromTheVerifiedText() throws {
        let ref = AyahRef(surah: 2, ayah: 110)
        let whole = try XCTUnwrap(Quran.text(ref))
        let clause = try XCTUnwrap(AyahTypography.plainClause(ref, 1))
        XCTAssertEqual(clause.unicodeScalars.split(separator: " ").count, 8)
        XCTAssertTrue(whole.contains(clause), "المقطع كلماتٌ متتابعة من الآية كما هي")
        XCTAssertFalse(AyahTypography.skeleton(clause).isEmpty)
        XCTAssertNotEqual(AyahTypography.plainClause(ref, 0), clause)
        XCTAssertNil(AyahTypography.plainClause(ref, 9))
    }

    /// بطاقة القصّة تقيس النصَّ الذي ترسمه: آية العبارة بنصّ المجمع إن اختير، وغيرها بلفظه.
    func testStoryCardDrawsWhatItMeasures() throws {
        let ayah = try XCTUnwrap(PhraseLibrary.all.first { !$0.ayahRefs.isEmpty })
        let uthmani = StoryCard.drawnText(for: ayah, ayahFont: .uthmani)
        XCTAssertTrue(uthmani.isUthmani)
        XCTAssertEqual(uthmani.text, AyahTypography.uthmani(ayah.ayahRefs))
        let naskh = StoryCard.drawnText(for: ayah, ayahFont: .naskh)
        XCTAssertFalse(naskh.isUthmani)
        XCTAssertEqual(naskh.text, AyahTypography.plain(ayah.ayahRefs))
        let other = try XCTUnwrap(PhraseLibrary.all.first { $0.ayahRefs.isEmpty })
        let drawn = StoryCard.drawnText(for: other, ayahFont: .uthmani)
        XCTAssertFalse(drawn.isUthmani, "خط المصحف للآيات وحدها")
        XCTAssertEqual(drawn.text, other.text)
        for phrase in PhraseLibrary.all where !phrase.ayahRefs.isEmpty {
            XCTAssertGreaterThanOrEqual(StoryCard.fittingFontSize(for: phrase, ayahFont: .uthmani), 18, phrase.text)
        }
    }

    /// خط الآيات من «المظهر» في ملخّص النسخة الاحتياطية، لا من «التلاوة».
    /// من الأذكار ما هو آياتٌ تامّة فيُرسم بخط المصحف، ومنها مقطعٌ من آية فيبقى بنصّه:
    /// الحكم بمقابلة الحروف لا بالعزو وحده.
    func testOnlyAdhkarThatAreWholeAyatResolveToAPassage() throws {
        var resolved: [String: DhikrPassage] = [:]
        for category in AdhkarLibrary.categories {
            for dhikr in category.items {
                if let passage = DhikrPassage.resolve(category: category.id, dhikr: dhikr) {
                    resolved[category.id + "/" + dhikr.id] = passage
                }
            }
        }
        XCTAssertEqual(Set(resolved.keys), [
            "morning/m01", "morning/m02", "morning/m03", "morning/m04",
            "evening/e01", "evening/e02", "evening/e03", "evening/e04",
            "prayer/p09", "sleep/s11", "waking/w04",
        ])
        XCTAssertNil(resolved["distress/d02"], "مقطعٌ من آية لا يُستبدل به الآيةُ كاملة")
        XCTAssertNil(resolved["distress/d04"])

        let kursi = try XCTUnwrap(resolved["morning/m01"])
        XCTAssertEqual(kursi.refs, [AyahRef(surah: 2, ayah: 255)])
        guard case .text(let lead) = kursi.lead else { return XCTFail("الاستعاذة تبقى بنصّها") }
        XCTAssertEqual(lead, AdhkarLibrary.category(id: "morning")?.items.first { $0.id == "m01" }?
            .text.components(separatedBy: "\n").first)
        XCTAssertEqual(resolved["morning/m02"]?.lead, .basmala)
        XCTAssertEqual(resolved["morning/m02"]?.refs.count, 4)
        XCTAssertEqual(resolved["sleep/s11"]?.lead, DhikrPassage.Lead.none)
        XCTAssertEqual(resolved["sleep/s11"]?.refs, [AyahRef(surah: 2, ayah: 285), AyahRef(surah: 2, ayah: 286)])
        // وكلّها حاضرةٌ في جدول المجمع، وبسملتُه بسملةُ التطبيق حروفًا.
        for passage in resolved.values { XCTAssertNotNil(AyahTypography.uthmani(passage.refs)) }
        let basmala = try XCTUnwrap(AyahTypography.uthmaniBasmala)
        XCTAssertEqual(AyahTypography.skeleton(basmala), AyahTypography.skeleton(Quran.basmalah))
    }

    func testConsonantsTellAWholeAyahFromAFragment() throws {
        let kursi = try XCTUnwrap(Quran.text(AyahRef(surah: 2, ayah: 255)))
        let firstClause = try XCTUnwrap(AyahTypography.plainClause(AyahRef(surah: 2, ayah: 255), 0))
        XCTAssertNotEqual(AyahTypography.consonants(firstClause), AyahTypography.consonants(kursi))
        XCTAssertFalse(AyahTypography.consonants(kursi).isEmpty)
        // الرسمان يتّفقان بعد إسقاط حروف المدّ: «ٱلَّيْلِ» العثمانية و«اللَّيْلِ» الإملائية.
        let waking = try XCTUnwrap(AdhkarLibrary.category(id: "waking")?.items.first { $0.id == "w04" })
        let ayat = AyahTypography.plain([AyahRef(surah: 3, ayah: 190), AyahRef(surah: 3, ayah: 191)])
        XCTAssertNotEqual(AyahTypography.skeleton(waking.text), AyahTypography.skeleton(ayat))
        XCTAssertEqual(AyahTypography.consonants(waking.text), AyahTypography.consonants(ayat))
    }

    /// البطاقة القرآنية في المحفظة تعرض آياتها بمراجعها — وبطاقة الذكر بلا مراجع.
    func testQuranWalletCardsCarryTheirAyahRefs() throws {
        let kursi = try XCTUnwrap(WalletCardLibrary.cards.first { $0.id == "kursi" })
        XCTAssertEqual(kursi.ayahRefs, [AyahRef(surah: 2, ayah: 255)])
        for card in WalletCardLibrary.cards {
            XCTAssertEqual(card.ayahRefs.isEmpty, !card.isQuran, card.id)
            if card.isQuran { XCTAssertNotNil(AyahTypography.uthmani(card.ayahRefs), card.id) }
        }
    }

    func testAyahFontKeyDoesNotCollideWithAudioKeys() {
        XCTAssertFalse("athar.ayahFont".hasPrefix("athar.ayahAudio."))
        XCTAssertNotEqual("athar.ayahFont", "athar.ayahSoundMode")
    }
}
