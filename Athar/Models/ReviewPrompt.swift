import Foundation
import StoreKit
import SwiftUI

/// طلب التقييم: يُسأل المستخدم عند لحظة إنجاز فقط — ختم القرآن، أو سبعة أيام متتالية
/// بالفرائض الخمس، أو إتمام أذكار الصباح/المساء — وبشروط تحفظ له هدوءه:
/// - مرةً واحدة على الأكثر لكل إصدار (يُحفظ آخر إصدار سُئل فيه).
/// - لا في الأيام الثلاثة الأولى بعد أول تشغيل.
/// - لا عقب فتح التطبيق من إشعار: من جاء لأذانٍ أو تذكير جاء لشأنه.
/// والنظام نفسه يحدّ العرض (ثلاث مرات في السنة)، فهذه شروطنا فوقه لا بدلًا منه.
@MainActor
enum ReviewPrompt {
    enum Moment { case khatmah, prayerWeek, adhkarSession }

    private static let lastVersionKey = "athar.review.lastVersion"
    private static let firstLaunchKey = "athar.review.firstLaunch"

    private static let graceDays: Double = 3
    /// مهلة ما بعد فتحٍ من إشعار تُعدّ «عقبه».
    private static let notificationQuiet: TimeInterval = 10 * 60
    /// بعد أن تستقرّ حركة الإتمام.
    static let delay: Double = 1.5

    private static var notificationOpenedAt: Date?

    private static var defaults: UserDefaults { .standard }

    private static var marketingVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    /// يُستدعى عند كل إقلاع: يحفظ تاريخ أول تشغيل إن لم يُحفظ.
    static func registerLaunch(now: Date = Date()) {
        if defaults.object(forKey: firstLaunchKey) == nil {
            defaults.set(now, forKey: firstLaunchKey)
        }
    }

    /// يُستدعى حين يُفتح التطبيق بنقرة إشعار.
    static func noteNotificationOpen(now: Date = Date()) {
        notificationOpenedAt = now
    }

    static func isEligible(now: Date = Date()) -> Bool {
        registerLaunch(now: now)
        if defaults.string(forKey: lastVersionKey) == marketingVersion { return false }
        if let first = defaults.object(forKey: firstLaunchKey) as? Date,
           now.timeIntervalSince(first) < graceDays * 86_400 { return false }
        if let opened = notificationOpenedAt,
           now.timeIntervalSince(opened) < notificationQuiet { return false }
        return true
    }

    /// يطلب التقييم بعد مهلة قصيرة إن تحقّقت الشروط، ويُعيد الفحص عند حلول المهلة.
    static func request(_ moment: Moment, using requestReview: RequestReviewAction) {
        guard isEligible() else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard isEligible() else { return }
            defaults.set(marketingVersion, forKey: lastVersionKey)
            requestReview()
        }
    }
}
