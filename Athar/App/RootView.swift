import SwiftUI
import WidgetKit

struct RootView: View {
    @EnvironmentObject private var store: AtharStore
    @State private var selection: AppTab = .home
    @Environment(\.scenePhase) private var scenePhase
    /// قسم طلبه «سيري» أو اختصار وليس في الشريط — يُعرض غطاءً كاملًا بزرّ إغلاق.
    @State private var coveredTab: AppTab?
    @State private var coveredRoute: AppRoute?
    /// «ما الجديد» تراكبٌ فوق التبويبات كلها: الأوراق المطلوبة لحظة الإقلاع كانت تُهدم فور ظهورها.
    @State private var showWhatsNew = false
    /// مفتاح خط الواجهة الذي تُبنى به التبويبات: الخط يُقرأ من Theme.display لا من حالة مراقَبة،
    /// فالأوراق المتساوية قيمةً لا تُعاد بغير تبديل الهوية. يلحق بـ store.uiFont فورًا ما دام
    /// المستخدم خارج «الإعدادات»، ويُؤجَّل حتى مغادرتها إن بدّله منها — إعادة البناء تطوي
    /// مكدّسها فكانت تُخرجه من شاشة «المظهر» مع كل بلاطة.
    ///
    /// والتأجيل بحال الشاشة لا باسم التبويب: «الإعدادات» ليست تبويبًا في الشريط، بل تُدفَع
    /// في مكدّس «اليوم» من ترسه — فكان الحارسُ القديم (selection != .settings) يمرّ دائمًا،
    /// وتُطوى الشاشة مع كل رقاقة خطّ، فلا يُجرَّب خطٌّ إلا بإعادة فتح الإعدادات.
    @State private var fontKey: AppFont = AppFont.current
    /// صيغة الأرقام كالخط: الأرقام تُكتب نصوصًا في أجسام الشاشات لا من حالةٍ مراقَبة،
    /// فلا تُعاد إلا بتبديل الهوية — ويُؤجَّل التبديل حتى مغادرة «الإعدادات» كالخط.
    @State private var digitsKey: DigitStyle = Digits.style

    @ViewBuilder
    private func icon(for tab: AppTab) -> some View {
        switch tab {
        case .prayer: AtharIconRenderer.prayerMat
        case .hajj:   AtharIconRenderer.kaaba
        default:      Image(systemName: tab.icon)
        }
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(store.barTabs) { tab in
                view(for: tab)
                    .id("\(fontKey.rawValue)-\(digitsKey.rawValue)")
                    .tabItem { Label { Text(tab.title) } icon: { icon(for: tab) } }
                    .tag(tab)
            }
        }
        .onChange(of: store.uiFont) { _, font in
            if !store.inSettings { fontKey = font }
        }
        .onChange(of: store.inSettings) { _, inside in
            if !inside, fontKey != store.uiFont { fontKey = store.uiFont }
            if !inside, digitsKey != store.digitStyle { digitsKey = store.digitStyle }
        }
        .onChange(of: store.digitStyle) { _, style in
            if !store.inSettings { digitsKey = style }
        }
        // تبديل التبويب مغادرةٌ للإعدادات حيثما كانت (جذرَ تبويبها أو مدفوعةً في مكدّس):
        // يُنزَل العلم ويُطبَّق الخط المؤجَّل. ولا ضرر إن عاد إليها والعلم نازل: رقاقةُ
        // الخط ترفعه لحظةَ التبديل.
        .onChange(of: selection) { _, _ in
            store.inSettings = false
            if fontKey != store.uiFont { fontKey = store.uiFont }
            if digitsKey != store.digitStyle { digitsKey = store.digitStyle }
        }
        // والغطاءان (قسمٌ فتحه «سيري»، ووجهةٌ فتحها رابط أو بحث iOS) ليسا داخل التبويبات،
        // فلا مستضيف يشهد إغلاقهما غير الجذر: متى خلت الواجهة منهما فقد غودرت الإعدادات.
        .onChange(of: coveredTab == nil && coveredRoute == nil) { _, clear in
            if clear { store.inSettings = false }
        }
        // تغيّر المنطقة الزمنية (سفر): تُعاد جدولة التنبيهات وتُحدَّث الودجات فورًا،
        // وإلا بقيت تنبيهات الأذان على توقيت البلد السابق حتى الفتح التالي.
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            store.timeZoneChangePending = true      // «الصلاة» تسأل: أنحدّث موقعك؟
            Task { await Reminders.rescheduleAll(store: store) }
            WidgetCenter.shared.reloadAllTimelines()
            if store.liveActivityEnabled { LiveActivityManager.sync(store: store) }
        }
        .task {
            guard store.didOnboard,
                  CommandLine.arguments.contains("-whatsnew") || store.whatsNewShownVersion != WhatsNewView.version
            else { return }
            // تراكبٌ لا ورقة، فلا حاجة لتأخير: يظهر مع أول إطار (التأخير على المحاكي المثقل
            // كان يمتدّ ثواني لأن متابعة النوم تنتظر دورها على الخيط الرئيس).
            withAnimation(Motion.smooth) { showWhatsNew = true }
        }
        .overlay {
            if showWhatsNew {
                ZStack {
                    Color.black.opacity(0.4).ignoresSafeArea()
                        .onTapGesture { closeWhatsNew() }
                    WhatsNewView(onClose: closeWhatsNew, onOpen: { tab in
                        if store.barTabs.contains(tab) { selection = tab } else { store.pendingTab = tab }
                    })
                    .environmentObject(store)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 0.75))
                    .padding(.horizontal, 10)
                    .padding(.top, 58)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .zIndex(10)
            }
        }
        // وضع رمضان ينقضي بانقضاء الشهر: مع كل عودةٍ إلى التطبيق يُسأل، فإن انقضى أُطفئ
        // وعاد الطابعُ السابق وسقط تبويبُ رمضان من الشريط، وأُعيدت الجدولة بلا سحورٍ ولا إفطار.
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active, store.endRamadanModeIfOver() else { return }
            Task { await Reminders.rescheduleAll(store: store) }
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: store.barTabs) { _, tabs in
            // لو حُذف التبويب المختار، ارجع لليوم (موجود دائمًا) بدل شاشة فارغة.
            if !tabs.contains(selection) { selection = .home }
        }
        // طلب «سيري» قد يسبق رسم الجذر (إقلاع بارد) أو يأتي والتطبيق حيّ — نستهلكه في الحالين.
        .onAppear { openForcedTab(); consumePendingTab(); consumePendingRoute() }   // اختصار الأيقونة عند الإقلاع البارد يسبق الجذر أيضًا
        .onChange(of: store.pendingTab) { _, _ in consumePendingTab() }
        .onChange(of: store.pendingRoute) { _, _ in consumePendingRoute() }
        .fullScreenCover(item: $coveredRoute) { route in
            NavigationStack {
                // زرّ رجوعٍ في موضع زرّ النظام: الغطاء شاشةٌ كاملة، وكلمة «إغلاق» كانت تغيب
                // بين أزرار الشاشة نفسها فيبدو بلا مخرج.
                RouteDestination(route: route)
                    .coverBackButton { coveredRoute = nil }
            }
            .appAppearance()
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Digits.locale(for: store.digitStyle))
            .tint(Theme.accent)
        }
        .onChange(of: store.didOnboard) { _, done in
            // غطاء الترحيب يُطوى بحركة أولًا؛ عرضٌ فوريّ فوقه يُرفض لأن الجذر ما زال يعرض شيئًا.
            guard done else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { consumePendingTab(); consumePendingRoute() }
        }
        .fullScreenCover(item: $coveredTab) { tab in
            NavigationStack {
                SectionDestination(tab: tab)
                    .coverBackButton { coveredTab = nil }
            }
            // الغطاء لا يرث الاتجاه ولا الصبغة من الجذر، فنفرضهما كما تفعل بقية الأوراق.
            .appAppearance()
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Digits.locale(for: store.digitStyle))
            .tint(Theme.accent)
        }
    }

    private func closeWhatsNew() {
        withAnimation(Motion.smooth) { showWhatsNew = false }
        store.whatsNewShownVersion = WhatsNewView.version
    }

    /// وجهة من بحث iOS أو اختصار الأيقونة أو رابط ودجة: تبويبٌ في الشريط يُختار، وما سواه يُعرض غطاءً.
    private func consumePendingRoute() {
        guard let route = store.pendingRoute, store.didOnboard else { return }
        store.pendingRoute = nil
        if case .tab(let t) = route, store.barTabs.contains(t) { coveredTab = nil; coveredRoute = nil; selection = t; return }
        coveredTab = nil
        coveredRoute = route
    }

    /// يستهلك طلب «سيري»/الاختصار مرة واحدة: تبويبٌ في الشريط يُختار، وما سواه يُعرض غطاءً —
    /// ثم يُصفَّر الطلب حتى لا يُعاد فتحه مع كل تغيّر لاحق في المخزن. يُؤجَّل ما دام
    /// الترحيب معروضًا، لأن الجذر لا يستطيع عرض غطاءين معًا.

    /// فتحُ تبويبٍ بعينه من سطر الأوامر — للقطات المتجر والفحص على المحاكي،
    /// كما يفعل `-whatsnew` هنا و`-screen` في تطبيق التلفاز. لا أثرَ له في
    /// الاستعمال العادي: لا أحد يُطلق تطبيقَ هاتفٍ بوسائط.
    private func openForcedTab() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count,
              let tab = AppTab(rawValue: args[i + 1]), store.barTabs.contains(tab) else { return }
        selection = tab
    }
    private func consumePendingTab() {
        guard let tab = store.pendingTab, store.didOnboard else { return }
        store.pendingTab = nil
        // غطاء وجهةٍ (بحث iOS أو رابط) قد يكون قائمًا: يُطوى أولًا كما في consumePendingRoute،
        // وإلا اختير التبويب خلفه بلا أثر، أو رُفض الغطاء الثاني والطلب قد صُفّر فيضيع.
        let routeShown = coveredRoute != nil
        coveredRoute = nil
        if store.barTabs.contains(tab) {
            coveredTab = nil
            selection = tab
        } else if routeShown {
            // عرضٌ فوق غطاءٍ ما زال يُطوى يُرفض، فيُنتظر انطواؤه كما عند غطاء الترحيب.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { coveredTab = tab }
        } else {
            coveredTab = tab
        }
    }

    @ViewBuilder
    private func view(for tab: AppTab) -> some View {
        switch tab {
        case .home:     HomeView(onOpenTab: { open($0) })
        case .mushaf:   MushafView()
        case .adhkar:   AdhkarIndexView()
        case .prayer:   PrayerView(store: store)
        case .live:     NavigationStack { LiveView(isRootTab: true) }
        case .radio:    NavigationStack { RadioView(isRootTab: true) }
        case .tasbih:   TasbihView()
        case .hajj:     HajjView()
        case .qibla:    NavigationStack { QiblaView(isRootTab: true) }
        case .hifz:     NavigationStack { HifzView(isRootTab: true) }
        case .recitation: NavigationStack { RecitationView(isRootTab: true) }
        case .khatmah:  NavigationStack { KhatmahView(isRootTab: true) }
        case .wird:     NavigationStack { WirdView(isRootTab: true) }
        case .hadith:   NavigationStack { HadithView(isRootTab: true) }
        case .phrases:  NavigationStack { PhrasesView(isRootTab: true) }
        case .names:    NavigationStack { NamesView(isRootTab: true) }
        case .ahkam:    NavigationStack { AhkamView(isRootTab: true) }
        case .prayerLog: NavigationStack { PrayerLogView(isRootTab: true) }
        case .calendar: NavigationStack { HijriCalendarView(isRootTab: true) }
        case .zakat:    NavigationStack { ZakatView(isRootTab: true) }
        case .giving:   NavigationStack { GivingView(isRootTab: true) }
        case .wallet:   NavigationStack { WalletCardsView(isRootTab: true) }
        case .sunan:    NavigationStack { SunanView(isRootTab: true) }
        case .ramadan: NavigationStack { RamadanView(isRootTab: true) }
        case .friday:   NavigationStack { FridayView(isRootTab: true) }
        case .settings: SettingsView()
        }
    }

    /// تنقّل من شاشة اليوم إلى تبويب حاضر في الشريط. أما المخفيّ منه فتدفعه «اليوم»
    /// في مكدّسها كبقيّة الأقسام — لا ورقة كاملة بلا زرّ إغلاق.
    private func open(_ tab: AppTab) {
        if store.barTabs.contains(tab) { selection = tab }
    }
}
