import Foundation
import UserNotifications

/// «فيه تحديث»: يسأل متجر التطبيقات عن آخر إصدارٍ منشور ويقارنه بالمُشغَّل الآن.
///
/// لماذا: المتجر لا يُخبر إلا من فتحه، ومن أطفأ التحديث التلقائي يبقى على نسخته
/// أشهرًا — فتُصلَح العلّة عندنا ولا تصل إليه. فيُقال له في التطبيق نفسه مرّةً،
/// بلطف: بطاقةٌ تُغلق ولا تعود، لا جدارٌ يمنعه من الاستعمال.
///
/// وما يخرج من الجهاز: معرّفُ التطبيق وحده إلى واجهة متجر Apple — لا شيء عن صاحبه.
/// والفشل صامت: التطبيق يعمل بلا إنترنت، فغيابُ الشبكة ليس خبرًا يُزعَج به.
@MainActor
final class UpdateCheck: ObservableObject {
    static let shared = UpdateCheck()

    /// الإصدار المنشور في المتجر إن كان أحدث من المُشغَّل — وإلا nil.
    @Published private(set) var available: String?

    private enum Key {
        static let lastCheck = "athar.update.lastCheck"
        static let seen      = "athar.update.dismissed"   // آخر إصدارٍ أُغلقت بطاقته
        static let seenAt    = "athar.update.dismissedAt" // ومتى أُغلقت
    }

    /// «لاحقًا» تؤجّل ولا تُسكت: تعود البطاقةُ بعد ثلاثة أيامٍ ما دام التحديثُ لم يُنزَّل —
    /// فالغايةُ أن تصل الإصلاحاتُ إلى صاحبها، لا أن يُسأل مرّةً ثم يُنسى.
    static let snooze: TimeInterval = 3 * 24 * 60 * 60

    /// مرّة كل يوم على الأكثر: السؤال رخيص لكنّه شبكة، ولا جديد في المتجر كل ساعة.
    private static let interval: TimeInterval = 24 * 60 * 60

    private var fetching = false
    nonisolated static let notificationID = "athar.update.available"

    private var defaults: UserDefaults { UserDefaults(suiteName: AtharStore.appGroup) ?? .standard }

    var current: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    /// أُجّلت بطاقةُ هذا الإصدار: تغيب ثلاثةَ أيامٍ ثم تعود، حتى يُنزَّل التحديث.
    var dismissed: Bool {
        guard let v = available else { return true }
        guard defaults.string(forKey: Key.seen) == v else { return false }
        // إغلاقٌ قديمٌ بلا تاريخ (من إصدارٍ سابق) يُعدّ منتهيَ الأجل.
        guard let at = defaults.object(forKey: Key.seenAt) as? Date else { return false }
        return Date().timeIntervalSince(at) < Self.snooze
    }

    func dismiss() {
        guard let v = available else { return }
        defaults.set(v, forKey: Key.seen)
        defaults.set(Date(), forKey: Key.seenAt)
        objectWillChange.send()
    }

    /// يُنادى عند تنشيط التطبيق. لا يرمي ولا ينتظر: ما لم يصل جوابٌ صالح لم يتغيّر شيء.
    func refresh(force: Bool = false) {
        guard !fetching else { return }
        let last = defaults.object(forKey: Key.lastCheck) as? Date
        if !force, let last, Date().timeIntervalSince(last) < Self.interval { return }
        fetching = true
        Task { await fetch(); fetching = false }
    }

    /// نسخةٌ تُنتظَر — لمهمّة تجديد الخلفية. `refresh()` تطلق المهمّة وتعود، والنظام
    /// يُجمِّد التطبيق فور `setTaskCompleted` فيموت السؤالُ قبل أن يصل جوابه.
    /// وهنا يُنتظر الجواب، والمهلةُ في الطلب نفسه ثماني ثوانٍ فلا يُستنفد عمر المهمّة.
    func refreshInBackground() async {
        guard !fetching else { return }
        let last = defaults.object(forKey: Key.lastCheck) as? Date
        if let last, Date().timeIntervalSince(last) < Self.interval { return }
        fetching = true
        await fetch()
        fetching = false
    }

    private func fetch() async {
        let id = Bundle.main.bundleIdentifier ?? "com.ibrahim.athar"
        // بلا معرّف بلد: المتجر يستنتجه، والسؤال عن الإصدار لا عن السعر.
        guard let url = URL(string: "https://itunes.apple.com/lookup?bundleId=\(id)") else { return }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]],
              let store = results.first?["version"] as? String
        else { return }

        defaults.set(Date(), forKey: Key.lastCheck)
        available = Self.isNewer(store, than: current) ? store : nil
        if let available { await notify(version: available) }
    }

    private func notify(version: String) async {
        let key = "athar.update.notified"
        guard defaults.string(forKey: key) != version, !dismissed else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        // Do not displace a prayer reminder when the system queue is full.
        guard await center.pendingNotificationRequests().count < Reminders.systemLimit else { return }
        let content = Self.notificationContent(version: version)
        do {
            try await center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: nil))
            defaults.set(version, forKey: key)
        } catch { /* Retry on a later successful store check. */ }
    }

    nonisolated static func notificationContent(version: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "يوجد تحديث جديد لأثر"
        content.body = "الإصدار \(version.localizedDigits) متاح الآن — حدّثه لتستفيد من تصحيح الأخطاء والتحسينات الجديدة."
        content.categoryIdentifier = NotificationDelegate.updateCategory
        content.threadIdentifier = "athar.updates"
        content.interruptionLevel = .passive
        return content
    }

    /// مقارنة إصدارين عددًا عددًا: «١٫١٠» أحدث من «١٫٩»، والمقارنة النصّية تقول العكس.
    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0
            let r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }
}
