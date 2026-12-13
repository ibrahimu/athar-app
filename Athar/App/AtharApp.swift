import SwiftUI
import CoreSpotlight
import WidgetKit
import StoreKit

@main
struct AtharApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store: AtharStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // خط «ثمانية» يُسجَّل قبل بناء المخزن وأي واجهة، حتى تجده Font.custom من أول رسم
        // (المخزن يضبط AppFont.current من المحفوظ في applyStoredTheme).
        FontLoader.registerAll()
        let store = AtharStore.shared
        // الخط المحفوظ قبل أول رسم — المخزن يضبط الطابع والنقش في init ولا يعرف الخط.
        store.applyStoredTheme()
        // Preserve the pre-update position before any deep link opens another passage.
        store.prepareReadingPaths()
        // جدول مصحف المدينة يُفكّ في الخلفية، فلا يتعثّر فتح المصحف أول مرّة.
        MadinahMushaf.warmUp()
        // والمصحف (١٫٣ م.ب) والحديث (١٫١ م.ب) كذلك: أوّل لمسٍ لهما كان يفكّهما على الخيط
        // الرئيس — المصحف في تذييل «اليوم» من أوّل إطار. الثوابت الكسولة آمنة بين الخيوط.
        Task.detached(priority: .userInitiated) { _ = Quran.surahs; _ = HadithLibrary.books }
        WalletRedraw.applyAtLaunch()
        // نافذة التقييم لا تُفتح في الأيام الأولى: يُحفظ أول تشغيل من هنا.
        ReviewPrompt.registerLaunch()
        // أسماء السور في عبارات «سيري» تُبنى من الكيان نفسه، فتُحدَّث مرة عند الإقلاع.
        AtharShortcuts.updateAppShortcutParameters()
        _store = StateObject(wrappedValue: store)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // تغيير اللغة يعيد بناء الجذر وحده — قبل غطاء الترحيب لا فوقه، وإلا هُدم الغطاء
                // وأُعيد عرضه من أوّله. أما خط الواجهة فتُعاد به مفاتيح التبويبات داخل RootView
                // لا الجذر كله، حتى لا تُطوى «الإعدادات» ولا يُهدم الترحيب مع كل بلاطة خط.
                .id(AppConfig.arabicOnly ? AppLanguage.ar.rawValue : store.appLanguage.rawValue)
                .fullScreenCover(isPresented: Binding(
                    get: { !store.didOnboard },
                    set: { if !$0 { store.didOnboard = true } }
                )) {
                    // الشاشة المعروضة لا ترث اتجاه الواجهة ولا صبغتها من الجذر، فنفرضهما صراحةً.
                    OnboardingView()
                        .appAppearance()
                        .environmentObject(store)
                        .environment(\.layoutDirection, AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection)
                        .environment(\.locale, Digits.locale(for: store.digitStyle))
                        .tint(Theme.accent)
                }
                .environmentObject(store)
                .environment(\.layoutDirection, AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection)
                // صيغة الأرقام: Text والتواريخ وأرقام القوالب تتبعها في كل شاشة.
                .environment(\.locale, Digits.locale(for: store.digitStyle))
                .tint(Theme.accent)
                // القارئ الظاهر يفرض سِمة ورقه على شريط الحالة أيضًا.
                // بحث iOS واختصارات الودجات: كلاهما يصبّ في وجهة معلّقة يعرضها الجذر.
                .onContinueUserActivity("com.apple.corespotlightitem") { activity in
                    if let id = activity.userInfo?["kCSSearchableItemActivityIdentifier"] as? String, let r = AppRoute(spotlightId: id) { store.pendingRoute = r }
                }
                .onOpenURL { url in if let r = AppRoute(url: url) { store.pendingRoute = r } }
                .preferredColorScheme(preferredScheme)
                .modifier(ShownSchemeProbe())
                .modifier(KhatmahReviewHook())
                // المرآة على النافذة نفسها — من أول رسم ومع كل تبدّل (فتح القارئ الليلي، تغيير المظهر).
                .onChange(of: preferredScheme, initial: true) { _, scheme in WindowStyle.apply(scheme) }

        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // النافذة قد تُنشأ بعد أول onChange، وقد يعبث النظام بنمطها عند لقطات الخلفية —
                // فتُعاد كتابته مع كل عودة.
                WindowStyle.apply(preferredScheme)
                // لباس الجمعة: دخل عليه الليلُ والتطبيقُ في الخلفية، فيُلبَس عند
                // العودة لا عند الإقلاع التالي. والودجات تُعاد إن تبدّل وحده.
                if store.refreshDress() { WidgetCenter.shared.reloadAllTimelines() }
                SpotlightIndexer.indexIfNeeded()  // مرة لكل إصدار من الفهرس
                // سؤالُ المتجر عن آخر إصدار — مرّة كل يوم على الأكثر، وفشلُه صامت.
                UpdateCheck.shared.refresh()
                // موقعُ الجهاز يُحدَّث من نفسه لمن اختاره: كان لا يُطلب إلا بضغطة،
                // فمن سافر بقيت مواقيتُه على مدينته الأولى وهو لا يدري.
                LocationProvider.refreshIfNeeded(store: store)
                store.startCloudSync()            // لا يفعل شيئًا إن كانت المزامنة مطفأة
                WatchSync.shared.activate()       // الساعة تأخذ مدينتك وطريقة حسابك من هنا
                WatchSync.shared.push(store: store)
                // Prayer alerts are only scheduled a week out; top them up on every launch.
                Task { await Reminders.rescheduleAll(store: store) }
                // النشاط الحيّ يُزامَن مع كل عودة: يُنهي ما انقضى ويطلب الصلاة القادمة —
                // وإن عطّله المستخدم أُنهي ما كان قائمًا حتى لا يبقى عدّ يتيم على شاشة القفل.
                if store.liveActivityEnabled {
                    LiveActivityManager.sync(store: store)
                } else {
                    LiveActivityManager.endAll()
                }
            case .background:
                store.pushCloudSync()
                WidgetCenter.shared.reloadAllTimelines()
            default:
                break
            }
        }
    }

    private var preferredScheme: ColorScheme? { store.preferredScheme }
}

/// الختم يقع في المخزن من أي شاشة (القارئ، زرّ الورد)، فطلب التقييم على الجذر لا على
/// شاشة الختمة — وإلا فات من ختم في المصحف ولم يفتحها.
private struct KhatmahReviewHook: ViewModifier {
    @Environment(\.requestReview) private var requestReview
    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: .atharKhatmahCompleted)) { _ in
            ReviewPrompt.request(.khatmah, using: requestReview)
        }
    }
}

extension AtharStore {
    /// سِمة الواجهة المفروضة: ورق القارئ الظاهر أوّلًا، ثم مظهر التطبيق (فاتح/داكن/النظام).
    var preferredScheme: ColorScheme? {
        switch readerScheme {
        case .light: return .light
        case .dark:  return .dark
        case .none:  return appearance.colorScheme
        }
    }
}

/// السِمة التي يُرسم بها الجذر الآن: المختارة إن اختيرت، وسِمة الجهاز مع «حسب الجهاز».
/// الجذر وحده يتابع الجهاز بلا تجاوز، فمنه تأخذ الأغطية.
@MainActor private final class ShownScheme: ObservableObject {
    static let shared = ShownScheme()
    @Published var value: ColorScheme?
}

private struct ShownSchemeProbe: ViewModifier {
    @Environment(\.colorScheme) private var shown
    func body(content: Content) -> some View {
        content.onChange(of: shown, initial: true) { _, now in
            if ShownScheme.shared.value != now { ShownScheme.shared.value = now }
        }
    }
}

/// الغطاء المعروض (الإعدادات، الأقسام، وجهات البحث، الترحيب) يعلن سِمته لنفسه، وصريحةً دائمًا.
/// بغير إعلانٍ يرثها من الجذر متأخرةً تبديلةً واحدة: من اختار «داكن» ثم «فاتح» وهو في
/// الإعدادات رأى ساعة شريط الحالة بيضاء على ورقٍ صار فاتحًا، لأن متحكّم الغطاء يحسب لون
/// الشريط من سِمةٍ سبقت التبديل. وبإعلان «لا شيء» مع «حسب الجهاز» يبقى على آخر ما أُعلن له
/// (SwiftUI لا يمسحه)، فيُعطى سِمة الجذر الظاهرة نفسها: صريحةً، وتتبع الجهاز لأن الجذر يتبعه.
private struct AppAppearance: ViewModifier {
    @EnvironmentObject private var store: AtharStore
    @ObservedObject private var root = ShownScheme.shared
    func body(content: Content) -> some View {
        content.preferredColorScheme(store.preferredScheme ?? root.value)
    }
}

extension View {
    /// يوضع داخل ‎`.environmentObject(store)` لكل غطاء بملء الشاشة.
    func appAppearance() -> some View { modifier(AppAppearance()) }
}

/// مرآة UIKit لـpreferredColorScheme: النمط يُكتب على النافذة نفسها أيضًا. لقطتا مبدّل
/// التطبيقات (فاتحة وداكنة) تُلتقطان عند الانتقال إلى الخلفية بتراث النظام لا بتفضيل SwiftUI،
/// فكان القارئ الليلي على جهازٍ فاتح يظهر في المبدّل — وبعد لحظة من مغادرة التطبيق —
/// نهاريًّا. تجاوز النافذة يُحترم في اللقطتين وفي كل مرور تراثيّ عابر.
private enum WindowStyle {
    @MainActor static func apply(_ scheme: ColorScheme?) {
        let style: UIUserInterfaceStyle
        switch scheme {
        case .light: style = .light
        case .dark:  style = .dark
        default:     style = .unspecified
        }
        write(style)
        // SwiftUI يكتب تفضيله بعد هذا السطر في الدورة نفسها أحيانًا؛ فتُعاد الكتابة في الدورة التالية.
        DispatchQueue.main.async { write(style) }
    }

    @MainActor private static func write(_ style: UIUserInterfaceStyle) {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                if window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
                // الأوراق المعروضة يكتب SwiftUI النمط على متحكّمها هي، ولا يمسحه حين يعود التفضيل
                // إلى «حسب الجهاز»: من بدّل والورقة أمامه بقيت على سِمتها القديمة والتطبيق خلفها
                // قد تبدّل، حتى يُغلقها. فتُكتب السلسلة كلها. (الأغطية بملء الشاشة تعلن سِمتها
                // لنفسها — انظر AppAppearance — وهذه الكتابة لا تخالف ما أعلنته.)
                var presented = window.rootViewController?.presentedViewController
                while let controller = presented {
                    if controller.overrideUserInterfaceStyle != style { controller.overrideUserInterfaceStyle = style }
                    presented = controller.presentedViewController
                }
            }
        }
    }
}
