import SwiftUI
import UserNotifications

/// جاهزية التنبيهات: بين ما ضبطه صاحب الجهاز وما يفعله النظام حقًّا فرقٌ لا يُرى —
/// إذنٌ سُحب، أو صوتٌ أُطفئ، أو سقفٌ امتلأ، أو تغطيةٌ انتهت أمس. تعرض هذه الصفحة
/// ذلك كما هو بلا تجميل: من أعياه أذانٌ لا يصل يجد ها هنا سببه، لا طمأنينةً كاذبة.
struct NotificationHealthView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.scenePhase) private var scenePhase

    /// نسخةٌ من حال النظام لا الكائن الحيّ نفسه: الصفحة قراءةٌ للحظةٍ بعينها،
    /// وتجديدها صريحٌ عند الظهور والعودة — فلا يتبدّل ما تحت النظر بلا سبب ظاهر.
    @State private var health: Health?
    @State private var test: TestOutcome = .untried

    private enum TestOutcome: Equatable { case untried, scheduled, refused }

    private struct Health {
        let authorization: UNAuthorizationStatus
        let alert: UNNotificationSetting
        let sound: UNNotificationSetting
        let timeSensitive: UNNotificationSetting
        let summary: UNNotificationSetting
        let pending: Int
    }

    private var tint: Color { Theme.accent(for: "sea") }

    var body: some View {
        ScrollView {
            VStack(spacing: 30) {
                permission
                delivery
                athanSound
                schedule
                trial
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .readableWidth(560)
        }
        .scrollIndicators(.hidden)
        .modifier(PaperTopEdge())
        .background { AtharBackground(tint: tint) }
        .navigationTitle(loc("جاهزية التنبيهات"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await refresh() }
        // العودة من إعدادات الجهاز هي أكثر ما يبدّل هذه الأرقام، ولا إشعار يبلّغنا
        // بتبدّلها — فتُقرأ من جديد مع كل عودة بدل أن تبقى صورةً مضى وقتها.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
        .animation(Motion.smooth, value: test)
    }

    // MARK: الإذن

    private var permission: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("الإذن"), tint: tint)
            SettingsCard {
                SettingsRow(icon: "bell.badge.fill", tint: tint,
                            title: loc("إذن الإشعارات"),
                            subtitle: authorizationNote) {
                    badge(authorizationBadge.text, authorizationBadge.tone)
                }
                .accessibilityElement(children: .combine)

                // الرفض لا يُرفع من داخل التطبيق، والطلب لا يُعاد بعد أن رُدّ مرّة —
                // فالطريق الوحيد إعدادات الجهاز، ويُفتح بزرٍّ لا بوصفٍ لمكانها.
                if health?.authorization == .denied {
                    SettingsDivider()
                    Button { openSystemSettings() } label: {
                        SettingsRow(icon: "gearshape.fill", tint: tint,
                                    title: loc("فتح الإعدادات"),
                                    subtitle: loc("أثر ← الإشعارات ← السماح بالإشعارات"))
                    }
                    .buttonStyle(.plain)
                }

                if health?.authorization == .notDetermined {
                    SettingsDivider()
                    Button {
                        Task {
                            _ = await Reminders.requestAuthorization()
                            await refresh()
                        }
                    } label: {
                        SettingsRow(icon: "hand.raised.fill", tint: tint,
                                    title: loc("اطلب الإذن الآن"),
                                    subtitle: loc("لم يُطلب إذن الإشعارات بعد، وبدونه لن يصلك أي تنبيه"))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var authorizationBadge: (text: String, tone: BadgeTone) {
        guard let health else { return (loc("جارٍ القراءة"), .unknown) }
        switch health.authorization {
        case .authorized:   return (loc("مسموح"), .ok)
        case .provisional:  return (loc("مبدئيّ"), .partial)
        case .ephemeral:    return (loc("مؤقّت"), .partial)
        case .denied:       return (loc("متوقف"), .off)
        case .notDetermined: return (loc("لم يُطلب"), .unknown)
        @unknown default:   return (loc("غير معروف"), .unknown)
        }
    }

    private var authorizationNote: String? {
        guard let health else { return nil }
        switch health.authorization {
        case .provisional, .ephemeral:
            return loc("تصل بهدوء إلى مركز الإشعارات بدون صوت ولا ظهور على الشاشة")
        case .denied:
            return loc("لن يصلك أذان ولا تذكير حتى تسمح بالإشعارات من إعدادات الجهاز")
        default:
            return nil
        }
    }

    // MARK: كيف تصل

    private var delivery: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("كيف تصل"), tint: tint)
            SettingsCard {
                SettingsRow(icon: "clock.badge.exclamationmark.fill", tint: Theme.accent(for: "gold"),
                            title: loc("الحسّاسة للوقت"),
                            subtitle: loc("تجعل الأذان يصلك في وقته حتى لو كان جهازك في وضع التركيز")) {
                    settingBadge(health?.timeSensitive)
                }
                .accessibilityElement(children: .combine)

                SettingsDivider()
                SettingsRow(icon: "speaker.wave.2.fill", tint: Theme.accent(for: "dusk"),
                            title: loc("الصوت"),
                            subtitle: health?.sound == .disabled
                                ? loc("الإشعارات تصل صامتة، فلن تسمع الأذان حتى لو اخترت صوتًا")
                                : nil) {
                    settingBadge(health?.sound)
                }
                .accessibilityElement(children: .combine)

                SettingsDivider()
                SettingsRow(icon: "text.bubble.fill", tint: Theme.accent(for: "night"),
                            title: loc("الظهور على الشاشة")) {
                    settingBadge(health?.alert)
                }
                .accessibilityElement(children: .combine)

                // «الملخّص المجدول» يجمع الإشعارات ويؤخّرها إلى موعده، وهو سببٌ خفيّ
                // لأذانٍ يصل متأخّرًا. لا يُعرض إلا حين يكون قائمًا فلا يزحم من لا يعنيه.
                if health?.summary == .enabled {
                    SettingsDivider()
                    SettingsRow(icon: "tray.full.fill", tint: Theme.accent(for: "gold"),
                                title: loc("الملخّص المجدول"),
                                subtitle: loc("يؤخّر الإشعارات إلى موعد الملخّص، والحسّاسة للوقت تتخطّاه")) {
                        badge(loc("مفعّل"), .partial)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: صوت الأذان

    private var athanSound: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("صوت الأذان"), tint: tint)
            SettingsCard {
                SettingsRow(icon: "music.note", tint: Theme.accent(for: "dusk"),
                            title: loc("الصوت المختار"),
                            subtitle: store.athanAlerts ? nil : loc("تنبيه دخول الوقت متوقف، فلن تسمع هذا الصوت")) {
                    SettingsValue(text: store.athanSound.shortTitle)
                }
                .accessibilityElement(children: .combine)
            }
            footnote(loc("يقطع iOS صوت أي إشعار عند 30 ثانية، فيصلك أول 30 ثانية من الأذان لا الأذان كله."))
        }
    }

    // MARK: الجدولة

    private var schedule: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("الجدولة"), tint: tint)
            SettingsCard {
                SettingsRow(icon: "list.bullet.rectangle.fill", tint: tint,
                            title: loc("تنبيهات مجدولة الآن"),
                            subtitle: loc("حدّ النظام %1$@ تنبيهًا لكل تطبيق", Reminders.systemLimit.counterText)) {
                    SettingsValue(text: pendingText)
                }
                .accessibilityElement(children: .combine)

                SettingsDivider()
                SettingsRow(icon: "arrow.clockwise", tint: Theme.accent(for: "green"),
                            title: loc("آخر تجديد")) {
                    SettingsValue(text: lastRefreshText)
                }
                .accessibilityElement(children: .combine)

                SettingsDivider()
                SettingsRow(icon: "calendar.badge.clock", tint: Theme.accent(for: "night"),
                            title: loc("التغطية حتى"),
                            subtitle: loc("آخر أذان مجدول — بعده تتوقف التنبيهات حتى تفتح أثر")) {
                    // التاريخ الطويل كان يتشظّى سطرين أو ثلاثة ويزاحم العنوان.
                    SettingsValue(text: coverageText)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .combine)

                // الإخفاقات لا تُعرض صفرًا: عدّادٌ ساكن على الصفر يعلّم القارئ تجاهله،
                // فإذا نطق يومًا لم ينتبه له.
                if failures > 0 {
                    SettingsDivider()
                    SettingsRow(icon: "exclamationmark.triangle.fill", tint: Theme.danger,
                                title: loc("تنبيهات رفضها النظام"),
                                subtitle: loc("قد يكون الحد الأقصى امتلأ أو أُلغي الإذن. راجع ما سبق ثم افتح أثر مرة أخرى")) {
                        badge(failures.counterText, .off)
                    }
                    .accessibilityElement(children: .combine)
                }

                // ما ضاق عنه سقف النظام كان يُرمى صامتًا، والأبعدُ موعدًا أوّلُ من يسقط
                // (الأيام البيض، ثم الجمعة والصيام) — فيبقى صاحبه ينتظر تذكيرًا لن يأتي.
                if dropped > 0 {
                    SettingsDivider()
                    SettingsRow(icon: "tray.full.fill", tint: Theme.accent(for: "gold"),
                                title: loc("تنبيهات لم يتّسع لها الحد"),
                                // السقف يُقرأ من `Reminders` لا يُكتب رقمًا: كان مكتوبًا
                                // بالأرقام الهندية وحدها في الشاشة كلّها، ولو تغيّر السقف
                                // يومًا لبقي النصّ يقول غيره.
                                subtitle: loc("حدّ النظام %1$@ تنبيهًا مجدولًا، والأبعد موعدًا يُحذف أولًا. أوقف ما لا تحتاجه ليتّسع المجال لغيره",
                                              Reminders.systemLimit.counterText)) {
                        badge(dropped.counterText, .partial)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            footnote(loc("التنبيهات تُجدَّد كلّما فُتح أثر. سنذكّرك قبل نهاية التغطية بساعات، لكن استمرارها يحتاج فتح التطبيق."))
        }
    }

    private var pendingText: String {
        guard let health else { return loc("جارٍ القراءة") }
        return loc("%1$@ من %2$@", health.pending.counterText, Reminders.systemLimit.counterText)
    }

    private var lastRefreshText: String {
        guard let date = store.defaults.object(forKey: Reminders.lastRefreshKey) as? Date else {
            return loc("لم يُجدَّد بعد")
        }
        // لحظةٌ وقعت بساعة الجهاز لا بساعة المدينة المحسوبة بها المواقيت.
        return Reminders.momentText(date, timeZone: .current)
    }

    private var coverageText: String {
        guard let date = store.defaults.object(forKey: Reminders.coverageKey) as? Date else {
            return loc("لا أذان مجدول")
        }
        return Reminders.momentText(date, timeZone: store.placeTimeZone)
    }

    private var failures: Int {
        store.defaults.integer(forKey: Reminders.failuresKey)
    }

    private var dropped: Int {
        store.defaults.integer(forKey: Reminders.droppedKey)
    }

    // MARK: التجربة

    private var trial: some View {
        VStack(spacing: 10) {
            Button {
                Haptics.tap(enabled: store.hapticsEnabled)
                Task {
                    let scheduled = await Reminders.sendTestNotification(store: store)
                    test = scheduled ? .scheduled : .refused
                    await refresh()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "bell.and.waves.left.and.right.fill")
                    Text(loc("جرّب تنبيهًا الآن"))
                }
                .font(Theme.display(16, weight: .semibold))
                .gradientButton()
            }
            .pressable()
            .disabled(!canTest)
            .opacity(canTest ? 1 : 0.45)

            footnote(trialNote)
        }
    }

    /// بلا إذنٍ لا تصل التجربة، وزرٌّ لا يفعل شيئًا أسوأ من زرٍّ مُطفأ.
    private var canTest: Bool {
        guard let status = health?.authorization else { return false }
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    private var trialNote: String {
        switch test {
        case .scheduled: return loc("سيصلك بعد ثوانٍ. يمكنك إغلاق أثر لتراه كما يصلك عادةً.")
        case .refused:   return loc("تعذّرت جدولة التنبيه التجريبي. راجع الإذن والحد الأقصى أعلاه.")
        case .untried:
            return canTest
                ? loc("تنبيه واحد بعد ثوانٍ بصوت الأذان المختار، ومكتوب فيه أنه تجربة.")
                : loc("التجربة تحتاج إذن الإشعارات أوّلًا.")
        }
    }

    // MARK: لبنات صغيرة

    /// درجة الحال، تُرسم نقطةَ حبرٍ (InkDot) لا لونًا: مسموحٌ قرصٌ مُحبَّر، ومبدئيٌّ
    /// حلقةٌ بقلب، وما لم يُعرف حلقةٌ باهتة. والمتوقّف وحده بلون الخطر لأنه عطلٌ يُصلَح.
    enum BadgeTone { case ok, partial, off, unknown }

    /// شارة الحال: نقطة حبر ثم كلمة. النقطة زينةٌ تُخفى عن قارئ الشاشة، فالشكل
    /// وحده لا يحمل معنًى — الكلمة تقوله كاملًا.
    private func badge(_ text: String, _ tone: BadgeTone) -> some View {
        let state: InkDot.State = switch tone {
        case .ok, .off: .inked
        case .partial:  .current
        case .unknown:  .upcoming
        }
        let color: Color = switch tone {
        case .off:     Theme.danger
        case .unknown: Theme.inkFaint
        default:       Theme.ink
        }
        return HStack(spacing: 6) {
            InkDot(state: state, size: 8, ink: tone == .off ? Theme.danger : Theme.mark)
            Text(text)
                .font(Theme.display(14, weight: .medium))
                .foregroundStyle(color)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func settingBadge(_ setting: UNNotificationSetting?) -> some View {
        if let setting {
            switch setting {
            case .enabled:      badge(loc("مسموح"), .ok)
            case .disabled:     badge(loc("متوقف"), .off)
            case .notSupported: badge(loc("غير متاح"), .unknown)
            @unknown default:   badge(loc("غير معروف"), .unknown)
            }
        } else {
            badge(loc("جارٍ القراءة"), .unknown)
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(Theme.display(11))
            .foregroundStyle(Theme.inkFaint)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
    }

    // MARK: القراءة

    // التقييد بالفاعل الرئيس صراحةً: هنا تُكتب حالة العرض، فلا تُترك لاجتهاد
    // مغلّف `task` في أيّ خيطٍ ينفّذها.
    @MainActor
    private func refresh() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let pending = await Reminders.pendingCount()
        health = Health(authorization: settings.authorizationStatus,
                        alert: settings.alertSetting,
                        sound: settings.soundSetting,
                        timeSensitive: settings.timeSensitiveSetting,
                        summary: settings.scheduledDeliverySetting,
                        pending: pending)
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }
}
