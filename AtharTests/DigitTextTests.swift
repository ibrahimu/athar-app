import XCTest
@testable import Athar

/// أرقام البيانات الوصفية تُعرض غربيةً كسائر الواجهة، ومصدر الحديث بلا اسم المستودع.
final class DigitTextTests: XCTestCase {
    func testArabicIndicAndPersianDigitsBecomeWestern() {
        XCTAssertEqual("سورة البقرة: ٢٥٥".westernDigits, "سورة البقرة: 255")
        XCTAssertEqual("(ت ٦٧٦هـ)".westernDigits, "(ت 676هـ)")
        XCTAssertEqual("۰۱۲۳۴۵۶۷۸۹".westernDigits, "0123456789")
        XCTAssertEqual("٠١٢٣٤٥٦٧٨٩".westernDigits, "0123456789")
    }

    func testTextWithoutEasternDigitsIsUntouched() {
        let s = "رواه البخاري 1234 — بابٌ"
        XCTAssertEqual(s.westernDigits, s)
        XCTAssertEqual("".westernDigits, "")
    }

    func testHadithSourceDropsRepositorySuffixOnly() {
        XCTAssertEqual(hadithReadableSource("نصوص رياض الصالحين، من بيانات sunnah.com (مجموعة hadith-json v1.2.0)"),
                       "نصوص رياض الصالحين، من بيانات sunnah.com")
        XCTAssertEqual(hadithReadableSource("نصوص بلا لاحقة"), "نصوص بلا لاحقة")
        XCTAssertEqual(hadithReadableSource(""), "")
    }
}
