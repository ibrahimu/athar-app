import XCTest
import CoreText
@testable import Athar

/// مصحف المدينة: الجدول المضمَّن يُتحقَّق منه على مصحف التطبيق المدقَّق حرفًا
/// حرفًا وصفحةً صفحة، والرصّ يُتحقَّق أنه لا يُخرج كلمةً عن الصفحة ولا يُضيع نقرة.
final class MadinahMushafTests: XCTestCase {

    private func book() throws -> MadinahBook { try XCTUnwrap(MadinahMushaf.book) }

    /// هيكل الحروف: بلا تشكيلٍ ولا علامات، والياء المقصورة ياءً — فالترميزان
    /// (تنزيل والمجمع) يختلفان في الضبط لا في الحروف.
    private func skeleton(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars
        where scalar.properties.generalCategory == .otherLetter {
            out.append(scalar.value == 0x0649 ? Unicode.Scalar(0x064A)! : scalar)
        }
        return String(out)
    }

    func testFontIsTheComplexHafsFont() {
        XCTAssertTrue(MadinahMushaf.fontReady, "خطّ المجمع غير مسجَّل: الصفحة ستُرسم بغير رسم المصحف")
    }

    func testBookHasAllPagesWithFifteenLines() throws {
        let book = try book()
        XCTAssertEqual(book.pages.count, 604)
        XCTAssertEqual(book.titles.count, 114)
        for page in book.pages {
            if page.isOpening {
                XCTAssertEqual(page.lines.count, 8, "صفحة \(page.number)")
            } else {
                XCTAssertEqual(page.lines.map(\.number), Array(1...15), "صفحة \(page.number)")
            }
        }
    }

    func testPageStartsMatchTheAppMushaf() throws {
        let book = try book()
        for page in book.pages {
            XCTAssertEqual(AyahRef(surah: page.firstSurah, ayah: page.firstAyah),
                           Quran.firstAyah(ofPage: page.number), "صفحة \(page.number)")
            XCTAssertEqual(page.juz, Quran.juz(of: Quran.firstAyah(ofPage: page.number)), "جزء صفحة \(page.number)")
        }
    }

    func testAyahCountsAndHeaders() throws {
        let book = try book()
        XCTAssertEqual(book.ayahCounts, Quran.surahs.map(\.ayahCount))
        let lines = book.pages.flatMap(\.lines)
        XCTAssertEqual(lines.filter { $0.kind == .header }.map(\.surah), Array(1...114))
        // كل سورةٍ لها بسملة إلا الفاتحة (بسملتها آيتها الأولى) والتوبة.
        XCTAssertEqual(Set(lines.filter { $0.kind == .basmala }.map(\.surah)),
                       Set(1...114).subtracting([1, 9]))
        XCTAssertEqual(lines.flatMap(\.words).filter(\.isEnd).count, Quran.totalAyahs)
        XCTAssertEqual(book.pages.flatMap(\.marks).count, 240, "أرباع الأحزاب")
    }

    /// النصّ المرسوم هو نصّ المصحف: حروف كل آيةٍ في الجدول هي حروفها في مصحف
    /// التطبيق المدقَّق، آيةً آية، وعدد كلماتها محفوظ.
    func testEveryAyahMatchesTheVerifiedTextLetterByLetter() throws {
        let book = try book()
        var words: [Int: [String]] = [:]
        for page in book.pages {
            for line in page.lines {
                for w in line.words where !w.isEnd {
                    words[MadinahBook.key(w.surah, w.ayah), default: []].append(w.text)
                }
            }
        }
        var mismatched: [String] = []
        for surah in Quran.surahs {
            for (i, verse) in surah.verses.enumerated() {
                let ours = (words[MadinahBook.key(surah.id, i + 1)] ?? []).joined(separator: " ")
                if skeleton(ours) != skeleton(verse) { mismatched.append("\(surah.id):\(i + 1)") }
                XCTAssertEqual(book.wordCount(surah: surah.id, ayah: i + 1),
                               (words[MadinahBook.key(surah.id, i + 1)] ?? []).count)
            }
        }
        // البقرة ٧٢: «فَٱدَّٰرَٰءۡتُمۡ» همزتها حرفٌ مستقلّ في ترميز المجمع وعلامةٌ في ترميز تنزيل.
        XCTAssertEqual(mismatched, ["2:72"])
    }

    func testLinesStayInsideThePageAtEveryWidth() throws {
        let book = try book()
        for width in [300.0, 337.0, 420.0, 620.0] as [CGFloat] {
            let size = CGSize(width: width, height: width * 1.62)
            for n in [1, 2, 3, 50, 187, 293, 440, 531, 596, 604] {
                let layout = MadinahTypesetter.layout(page: try XCTUnwrap(book.page(n)), book: book, size: size)
                for line in layout.lines {
                    var right = CGFloat.greatestFiniteMagnitude
                    for w in line.words {
                        XCTAssertGreaterThanOrEqual(w.rect.minX, -0.5, "صفحة \(n) عرض \(width)")
                        XCTAssertLessThanOrEqual(w.rect.maxX, width + 0.5, "صفحة \(n) عرض \(width)")
                        // من اليمين إلى اليسار بلا تراكب.
                        XCTAssertLessThanOrEqual(w.rect.maxX, right + 0.5, "تراكب في صفحة \(n)")
                        right = w.rect.minX
                    }
                    XCTAssertGreaterThanOrEqual(line.rect.minY, -0.5)
                    XCTAssertLessThanOrEqual(line.rect.maxY, size.height + 0.5)
                }
            }
        }
    }

    func testFullLinesReachBothEdges() throws {
        let book = try book()
        let size = CGSize(width: 337, height: 560)
        let layout = MadinahTypesetter.layout(page: try XCTUnwrap(book.page(3)), book: book, size: size)
        for line in layout.lines where line.source.kind == .text {
            let minX = try XCTUnwrap(line.words.map(\.rect.minX).min())
            let maxX = try XCTUnwrap(line.words.map(\.rect.maxX).max())
            XCTAssertEqual(maxX, size.width, accuracy: 0.6, "السطر \(line.source.number) لا يبلغ اليمين")
            XCTAssertEqual(minX, 0, accuracy: 0.6, "السطر \(line.source.number) لا يبلغ اليسار")
        }
    }

    func testTapFindsTheWordAndBandsCoverTheAyah() throws {
        let book = try book()
        let layout = MadinahTypesetter.layout(page: try XCTUnwrap(book.page(293)), book: book,
                                              size: CGSize(width: 337, height: 560))
        for line in layout.lines {
            for w in line.words {
                XCTAssertEqual(layout.word(at: CGPoint(x: w.rect.midX, y: w.rect.midY)), w.word)
            }
        }
        // الكهف تبدأ في هذه الصفحة: آيتها الأولى لها شريطٌ ولها علامة.
        XCTAssertFalse(layout.bands(surah: 18, ayah: 1).isEmpty)
        XCTAssertNotNil(layout.endMarker(surah: 18, ayah: 1))
        XCTAssertNil(layout.word(at: CGPoint(x: 100, y: -40)))
    }

    func testPageFitsThePhoneAndScrollsWhenTooShort() {
        let phone = MadinahPageMetrics.fit(available: CGSize(width: 402, height: 660))
        XCTAssertFalse(phone.scrolls)
        XCTAssertLessThanOrEqual(phone.pageSize.width, 402)
        XCTAssertLessThanOrEqual(phone.pageSize.height, 660.5)
        XCTAssertGreaterThan(phone.fontSize, 18, "الخطّ على الهاتف القائم يبقى مقروءًا")

        let landscape = MadinahPageMetrics.fit(available: CGSize(width: 800, height: 300))
        XCTAssertTrue(landscape.scrolls, "الهاتف المائل أقصر من الصفحة: تُمرَّر ولا تُسحق")
        XCTAssertGreaterThan(landscape.fontSize, 18)

        let pad = MadinahPageMetrics.fit(available: CGSize(width: 1024, height: 1200))
        XCTAssertLessThanOrEqual(pad.textSize.width, MadinahPageMetrics.maxTextWidth)
        XCTAssertFalse(pad.scrolls)
    }

    func testHizbLabels() {
        XCTAssertTrue(MadinahPageView.hizbLabel(1).contains("الحزب"))
        XCTAssertTrue(MadinahPageView.hizbLabel(2).hasPrefix("ربع"))
        XCTAssertTrue(MadinahPageView.hizbLabel(3).hasPrefix("نصف"))
        XCTAssertTrue(MadinahPageView.hizbLabel(4).hasPrefix("ثلاثة أرباع"))
        XCTAssertEqual(MadinahPageView.hizbLabel(5), MadinahPageView.hizbLabel(1).replacingOccurrences(of: 1.counterText, with: 2.counterText))
    }

    /// الآية خارج صفحتها (بطاقة الخيارات والتفسير) هي آيتها نفسها، ولو امتدّت على صفحتين.
    func testAyahTextOutsideItsPage() throws {
        let book = try book()
        for ref in [AyahRef(surah: 1, ayah: 1), AyahRef(surah: 2, ayah: 282), AyahRef(surah: 17, ayah: 107),
                    AyahRef(surah: 95, ayah: 1), AyahRef(surah: 114, ayah: 6)] {
            let text = try XCTUnwrap(book.text(surah: ref.surah, ayah: ref.ayah), ref.id)
            // البقرة ٧٢ وحدها تخالف في ترميز همزة، وليست هنا.
            XCTAssertEqual(skeleton(text), skeleton(Quran.text(ref) ?? ""), ref.id)
            let marked = try XCTUnwrap(book.text(surah: ref.surah, ayah: ref.ayah, withMarker: true))
            XCTAssertTrue(marked.hasPrefix(text))
            XCTAssertEqual(marked.unicodeScalars.filter { $0.value == 0x06DD }.count, 1)
        }
        XCTAssertNil(book.text(surah: 1, ayah: 8))
    }

    func testMadinahIsTheDefaultReadingMode() {
        XCTAssertEqual(ReadingMode.allCases.first, .madinah)
    }
}
