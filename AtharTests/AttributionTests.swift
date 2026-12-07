import XCTest
@testable import Athar

/// العزوُ بين قوسين لا بعد شرطة — «بدل الشرطة يصير (متفق عليه) أو غيره».
final class AttributionTests: XCTestCase {

    func testSourceIsWrappedInParentheses() {
        XCTAssertEqual(Attribution.wrapped("متفق عليه"), "(متفق عليه)")
        XCTAssertEqual(Attribution.wrapped("  رواه مسلم "), "(رواه مسلم)")
        XCTAssertEqual(Attribution.wrapped(""), "")
    }

    /// لا يُقوَّس المقوَّس مرّتين.
    func testAlreadyWrappedIsLeftAlone() {
        XCTAssertEqual(Attribution.wrapped("(رواه البخاري)"), "(رواه البخاري)")
    }

    /// ما في البيانات من بيانٍ بعد شرطة يتقدّم، والعزوُ وحده بين القوسين.
    func testNoteAfterDashMovesInFront() {
        XCTAssertEqual(Attribution.wrapped("رواه البخاري — سيد الاستغفار"), "سيد الاستغفار (رواه البخاري)")
    }

    /// قوسان من أصل العزو يصيران «» فلا يتداخل قوسان.
    func testInnerParenthesesBecomeGuillemets() {
        let out = Attribution.wrapped("رواه الترمذي، وقال: (حديث حسن)")
        XCTAssertEqual(out, "(رواه الترمذي، وقال: «حديث حسن»)")
    }

    func testCitedJoinsTextAndSource() {
        XCTAssertEqual(Attribution.cited("«نصّ»", "رواه مسلم"), "«نصّ» (رواه مسلم)")
        XCTAssertEqual(Attribution.cited("«نصّ»", ""), "«نصّ»", "لا يُخترع عزو")
    }

    /// لا شرطةَ عزوٍ في أيّ ذكرٍ ولا حديثٍ يُعرض: كلُّ عزوٍ في البيانات يخرج مقوَّسًا.
    func testEveryBundledHadithCitationUsesParentheses() {
        for h in HadithLibrary.all where !h.source.isEmpty {
            XCTAssertTrue(h.citation.hasSuffix(")"), h.citation)
            XCTAssertFalse(h.citation.contains(" — "), h.citation)
        }
    }
}
