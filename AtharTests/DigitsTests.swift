import XCTest
@testable import Athar

/// صيغة الأرقام الواحدة: غربية أو هندية في الواجهة كلها، والقوالب لا تنكسر.
final class DigitsTests: XCTestCase {
    private var saved: String?

    override func setUp() {
        super.setUp()
        saved = UserDefaults(suiteName: AtharStore.appGroup)?.string(forKey: Digits.key)
    }

    override func tearDown() {
        UserDefaults(suiteName: AtharStore.appGroup)?.set(saved, forKey: Digits.key)
        super.tearDown()
    }

    func testArabicStyleConvertsWesternAndPersianDigits() {
        XCTAssertEqual(Digits.apply("اللوحة 2 من 200", style: .arab), "اللوحة ٢ من ٢٠٠")
        XCTAssertEqual(Digits.apply("0123456789", style: .arab), "٠١٢٣٤٥٦٧٨٩")
        XCTAssertEqual(Digits.apply("۱۲۳", style: .arab), "١٢٣")
    }

    func testLatinStyleConvertsIndicDigits() {
        XCTAssertEqual(Digits.apply("200 / ٢", style: .latn), "200 / 2")
        XCTAssertEqual(Digits.apply("٠١٢٣٤٥٦٧٨٩", style: .latn), "0123456789")
        XCTAssertEqual(Digits.apply("۴۴", style: .latn), "44")
    }

    func testTextWithoutDigitsIsUntouched() {
        let s = "سُبْحَانَ اللهِ وَبِحَمْدِهِ"
        XCTAssertEqual(Digits.apply(s, style: .arab), s)
        XCTAssertEqual(Digits.apply(s, style: .latn), s)
        XCTAssertEqual(Digits.apply("", style: .arab), "")
    }

    func testSeparatorsBetweenDigitsFollowStyle() {
        XCTAssertEqual(Digits.apply("1,234.5", style: .arab), "١٬٢٣٤٫٥")
        XCTAssertEqual(Digits.apply("١٬٢٣٤٫٥", style: .latn), "1,234.5")
        XCTAssertEqual(Digits.apply("نعم، 3. لا", style: .arab), "نعم، ٣. لا")
        XCTAssertEqual(Digits.apply("%.1f م", style: .arab), "%.1f م")
    }

    func testFormatSpecifiersSurvive() {
        XCTAssertEqual(Digits.apply("صفحة %1$@ من %2$@ (12)", style: .arab), "صفحة %1$@ من %2$@ (١٢)")
        XCTAssertEqual(Digits.apply("أدِر الجهاز %.0f° %@", style: .arab), "أدِر الجهاز %.0f° %@")
        XCTAssertEqual(Digits.apply("%02d:%lld 5", style: .arab), "%02d:%lld ٥")
    }

    func testPreferenceDrivesHelpersAndLocale() {
        Digits.style = .arab
        XCTAssertEqual(Digits.string(604), "٦٠٤")
        XCTAssertEqual(604.digits, "٦٠٤")
        XCTAssertEqual("ص 12".localizedDigits, "ص ١٢")
        XCTAssertEqual(1234.counterText, "١٢٣٤")
        XCTAssertEqual(loc("صفحة %1$@ من %2$@", "3", Quran.pageCount.counterText), "صفحة ٣ من ٦٠٤")
        XCTAssertEqual(Digits.locale.identifier, "ar_SA@numbers=arab")

        Digits.style = .latn
        XCTAssertEqual(Digits.string(604), "604")
        XCTAssertEqual("ص ١٢".localizedDigits, "ص 12")
        XCTAssertEqual(1234.counterText, "1234")
        XCTAssertEqual(Digits.locale.identifier, "ar_SA@numbers=latn")
    }

    func testMissingPreferenceDefaultsToWestern() {
        UserDefaults(suiteName: AtharStore.appGroup)?.removeObject(forKey: Digits.key)
        XCTAssertEqual(Digits.style, .latn)
        XCTAssertEqual(7.digits, "7")
    }
}
