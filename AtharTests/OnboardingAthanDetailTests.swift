import XCTest
@testable import Athar

/// الترحيب يُسقط رمز الرخصة من وصف الأذان، والعزو باقٍ في «المصادر» وفي منتقي الإعدادات.
final class OnboardingAthanDetailTests: XCTestCase {
    func testLicenceCodeDroppedOnlyInOnboarding() {
        XCTAssertEqual(OnboardingView.detailWithoutLicence("أذان مرتّل — CC BY-SA"), "أذان مرتّل")
        XCTAssertEqual(OnboardingView.detailWithoutLicence("تسجيل متاح للعموم — CC0"), "تسجيل متاح للعموم")
        XCTAssertEqual(OnboardingView.detailWithoutLicence("تسجيل قديم بصوته رحمه الله"), "تسجيل قديم بصوته رحمه الله")
        for sound in AthanSound.allCases {
            XCTAssertFalse(OnboardingView.detailWithoutLicence(sound.detail).contains("CC"))
        }
    }
}
