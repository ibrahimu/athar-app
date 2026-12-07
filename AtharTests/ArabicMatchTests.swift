import XCTest
@testable import Athar

final class ArabicMatchTests: XCTestCase {
    func testNormalizeStripsDiacriticsAndUnifiesLetters() {
        XCTAssertEqual(ArabicMatch.normalize("ٱلْحَمْدُ"), "الحمد")
        XCTAssertEqual(ArabicMatch.normalize("إِنَّ"), "ان")
        XCTAssertEqual(ArabicMatch.normalize("رَحْمَةٌ"), "رحمه")
    }

    func testPerfectRecitationIsAllCorrect() {
        let target = "ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ".ayahWords
        let states = ArabicMatch.align(target: target, spoken: ["الحمد", "لله", "رب", "العالمين"])
        XCTAssertEqual(states, Array(repeating: .correct, count: target.count))
        XCTAssertEqual(ArabicMatch.score(states), 1, accuracy: 0.001)
    }

    func testMissedWordIsFlaggedAndTailStaysPending() {
        let target = ["الحمد", "لله", "رب", "العالمين"]
        let states = ArabicMatch.align(target: target, spoken: ["الحمد", "رب"])
        XCTAssertEqual(states[0], .correct)
        XCTAssertEqual(states[1], .missed)
        XCTAssertEqual(states[2], .correct)
        XCTAssertEqual(states[3], .pending)
    }

    func testNearMissIsTolerated() {
        XCTAssertTrue(ArabicMatch.similar("العالمين", "العالمين"))
        XCTAssertTrue(ArabicMatch.similar("العالمين", "العلمين"))
        XCTAssertFalse(ArabicMatch.similar("رب", "لله"))
    }

    /// الرسم العثماني منسوخٌ من quran.json كما هو؛ والمنطوق بالإملاء الذي يُخرجه المتعرِّف.
    func testDaggerAlifAndSmallYehMatchStandardSpelling() {
        let pairs = [("ٱلسَّمَٰوَٰتِ", "السماوات"), ("ٱلصَّٰلِحَٰتِ", "الصالحات"),
                     ("إِبْرَٰهِـۧمَ", "إبراهيم"), ("ذَٰلِكَ", "ذلك")]
        for (uthmani, spoken) in pairs {
            XCTAssertEqual(ArabicMatch.align(target: [uthmani], spoken: [spoken]), [.correct], spoken)
        }
        XCTAssertEqual(ArabicMatch.normalizeFull("ٱلسَّمَٰوَٰتِ"), "السماوات")
        XCTAssertEqual(ArabicMatch.normalizeFull("إِبْرَٰهِـۧمَ"), "ابراهيم")
    }

    /// علامة الوقف تلتصق بالكلمة قبلها عند التقطيع، فلا تُفسد مطابقتها.
    func testWaqfMarkGluedToWordStillMatches() {
        XCTAssertEqual(ArabicMatch.align(target: ["هُوَ ۖ"], spoken: ["هو"]), [.correct])
    }

    func testStandaloneMarkIsNeitherReadNorMissed() {
        let states = ArabicMatch.align(target: ["الحمد", "\u{06E9}", "لله"], spoken: ["الحمد", "لله"])
        XCTAssertEqual(states, [.correct, .mark, .correct])
        XCTAssertEqual(ArabicMatch.score(states), 1, accuracy: 0.001)
    }

    /// ٢:١٩٦ فيها ثماني علامات وقف، و٧:٢٠٦ تُختم بعلامة السجدة قائمةً وحدها.
    func testAyahsWithMarksRecitedPerfectlyScoreFull() throws {
        for ref in [AyahRef(surah: 2, ayah: 196), AyahRef(surah: 7, ayah: 206)] {
            let target = try XCTUnwrap(Quran.text(ref)).ayahWords
            let spoken = target.map { ArabicMatch.normalize($0).filter { !$0.isWhitespace } }.filter { !$0.isEmpty }
            let states = ArabicMatch.align(target: target, spoken: spoken)
            XCTAssertEqual(states.count, target.count, ref.id)
            XCTAssertFalse(states.contains(.missed), ref.id)
            XCTAssertFalse(states.contains(.pending), ref.id)
            XCTAssertEqual(ArabicMatch.score(states), 1, accuracy: 0.001, ref.id)
        }
        let sajdah = try XCTUnwrap(Quran.text(AyahRef(surah: 7, ayah: 206))).ayahWords
        XCTAssertEqual(ArabicMatch.align(target: sajdah, spoken: []).last, .mark)
    }
}
