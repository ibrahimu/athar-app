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
    func testAyahFontKeyDoesNotCollideWithAudioKeys() {
        XCTAssertFalse("athar.ayahFont".hasPrefix("athar.ayahAudio."))
        XCTAssertNotEqual("athar.ayahFont", "athar.ayahSoundMode")
    }
}
