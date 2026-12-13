import SwiftUI
import WidgetKit

/// جذر الإعدادات: «التفضيلات» أولًا — بطاقةٌ واحدة بأبواب صفحاتها الأربع (الصلاة،
/// التذكيرات، المصحف، البيانات)، فالموقع والأذان أكثر ما يُفتح له هذا الباب — ثم
/// المظهر والخط في الجذر لأنهما الأكثر لمسًا، ثم التطبيق، فعن أثر (والعطاء فيه).
struct SettingsView: View {
    /// حين تُعرض داخل مكدّس تنقّل قائم، لا نغلّفها بمكدّس آخر.
    var embedded = false

    @EnvironmentObject private var store: AtharStore
    @StateObject private var updates = UpdateCheck.shared

    var body: some View {
        if embedded { content } else { NavigationStack { content } }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 30) {
                if !AppConfig.arabicOnly { languageRow.appearStagger(0) }
                preferences.appearStagger(1)
                appearance.appearStagger(2)
                app.appearStagger(3)
                about.appearStagger(4)
                blessing.appearStagger(5)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 6)
            .padding(.bottom, 34)
            .readableWidth(560)
        }
        .scrollIndicators(.hidden)
        .modifier(PaperTopEdge())
        // الخلفية خلف ScrollView لا حوله في ZStack، فيبقى هو جذر الشاشة الذي
        // يكتشفه شريط العنوان ويعامل حافته العلوية عند التمرير تحته.
        .background {
            ZStack {
                AtharBackground(tint: Theme.accent, secondary: Theme.gold)
                settingsAura
            }
        }
        .navigationTitle(loc("settings"))
        .navigationBarTitleDisplayMode(.inline)
        // ما دامت الإعدادات (أو صفحةٌ من صفحاتها) معروضةً يُؤجَّل تبديل الخط: تطبيقُه
        // يعيد بناء التبويب فيطوي مكدّسه. واختفاؤها وحده لا يعني إغلاقها: يقع أيضًا حين
        // تُدفع فوقها صفحةٌ فرعية (وisPresented جُرِّب فطُوي المكدّس عند فتح «المظهر»).
        // فيُنزَل العلم حين تختفي ومستضيفُها ظاهر — انظر `settingsHost()` للوجه الآخر.
        .onAppear { store.settingsOnScreen = true; store.inSettings = true }
        .onDisappear {
            store.settingsOnScreen = false
            if store.settingsHostVisible, store.inSettings { store.inSettings = false }
        }
    }

    /// شريط نقش الورق الذي اختاره المستخدم، باهتٌ جدًا خلف البطاقات — بلا توهّج
    /// ولا بُقع لون: ورقٌ مسطّح ونقشُه وحده.
    private var settingsAura: some View {
        ZStack {
            PaperMotif(tint: Theme.accent)
                .frame(height: 260)
                .mask(LinearGradient(colors: [.clear, .black, .clear],
                                     startPoint: .top, endPoint: .bottom))
                .opacity(0.6)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }

    /// سهم الصفوف التي تفتح شاشة — واحد للجميع فلا يتفرّق مقاسه.
    private var chevron: some View {
        Image(systemName: "chevron.forward")
            .font(.system(size: Theme.scaled(12), weight: .semibold))
            .foregroundStyle(Theme.inkFaint)
    }

    // MARK: اللغة

    private var languageRow: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("language"))
            SettingsCard {
                SettingsPickerRow(
                    icon: "globe", tint: Theme.accent(for: "sea"),
                    title: loc("language"), options: AppLanguage.allCases,
                    selection: Binding(get: { store.appLanguage },
                                       set: { store.appLanguage = $0 }))
            }
        }
    }

    // MARK: المظهر والخط

    private var appearance: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("المظهر والخط"), tint: Theme.accent(for: "calm"))
            SettingsCard {
                NavigationLink { AppearanceView() } label: {
                    SettingsRow(icon: "paintpalette.fill", tint: Theme.accent(for: "calm"),
                                title: loc("rowAppearance"),
                                subtitle: "\(store.appTheme.title) · \(store.backgroundPattern.title)") {
                        chevron
                    }
                }
                .buttonStyle(.plain)

                SettingsDivider()
                fontChips

                SettingsDivider()
                ayahFontChips

                SettingsDivider()
                digitChips

                SettingsDivider()
                lighting

                // الحجم آخرًا: لا يمسّ الواجهة ولا المصحف، بل نصّ الأذكار والحديث وحده.
                SettingsDivider()
                fontScale
            }
        }
    }

    /// خط الواجهة: ثلاث رقاقات، كلٌّ منها مكتوبة بخطّها هي — فما تراه هو ما ستختاره.
    private var fontChips: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconChip(icon: "textformat", tint: Theme.accent(for: "dusk"), size: .md)
                Text(loc("خط الواجهة"))
                    .font(Theme.display(16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            HStack(spacing: 8) {
                ForEach(AppFont.allCases) { font in fontChip(font) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(loc("خط الواجهة"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func fontChip(_ font: AppFont) -> some View {
        let on = store.uiFont == font
        return Button {
            // العلم يُرفع لحظةَ التبديل نفسها: الخط لا يُبدَّل إلا من هنا، فلا يتوقف
            // التأجيل على ترتيب onAppear مع تبديل تبويبٍ أو إغلاق غطاءٍ سبق فأنزله.
            store.inSettings = true
            withAnimation(Motion.gentle) { store.uiFont = font }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 3) {
                // العيّنة بالخط نفسه لا بخط الواجهة الحالي.
                // ولكل خطٍّ ارتفاعُ سطره، فيُثبَّت إطار العيّنة والرقاقة حتى تستوي الثلاث.
                Text("أثر")
                    .font(font.font(size: Theme.scaled(19), weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .frame(height: Theme.scaled(32))
                Text(font.title)
                    .font(Theme.display(11, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
                    .frame(height: Theme.scaled(16))
            }
            .frame(maxWidth: .infinity, minHeight: Theme.scaled(64))
            .padding(.vertical, 8)
            .settingsInkChoice(on)
        }
        .pressable()
        .accessibilityLabel(font.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// خط الآيات خارج صفحة المصحف: العثماني أصلًا والنسخ لمن أراده. العيّنة البسملة
    /// نفسها من بياناتها — بنصّ المجمع لخطّه وبنصّ التطبيق للنسخ — لا حرفٌ يُكتب هنا.
    private var ayahFontChips: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconChip(icon: "book.closed", tint: Theme.accent(for: "green"), size: .md)
                Text(loc("خط الآيات"))
                    .font(Theme.display(16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            HStack(spacing: 8) {
                ForEach(AyahFont.allCases) { font in ayahFontChip(font) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(loc("خط الآيات"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func ayahFontChip(_ font: AyahFont) -> some View {
        let on = store.ayahFont == font
        let uthmaniSample = font == .uthmani && MadinahMushaf.isAvailable ? MadinahMushaf.book?.basmala : nil
        return Button {
            withAnimation(Motion.gentle) { store.ayahFont = font }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 3) {
                Group {
                    if let uthmaniSample {
                        Text(uthmaniSample)
                            .font(.custom(AyahTypography.uthmaniFontName,
                                          fixedSize: Theme.scaled(15) * AyahTypography.uthmaniScale))
                    } else {
                        Text(Quran.basmalah)
                            .font(Theme.dhikrFont(fixed: Theme.scaled(15)))
                    }
                }
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: Theme.scaled(34))
                .accessibilityHidden(true)
                Text(font.title)
                    .font(Theme.display(11, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
                    .frame(height: Theme.scaled(16))
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: Theme.scaled(64))
            .padding(.vertical, 8)
            .settingsInkChoice(on)
        }
        .pressable()
        .accessibilityLabel(loc("%1$@ — %2$@", font.title, font.detail))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// صيغة الأرقام في التطبيق كله: رقاقتان، كلٌّ منها مكتوبة بأرقامها.
    private var digitChips: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconChip(icon: "number", tint: Theme.accent(for: "gold"), size: .md)
                Text(loc("صيغة الأرقام"))
                    .font(Theme.display(16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            HStack(spacing: 8) {
                ForEach(DigitStyle.allCases) { style in digitChip(style) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(loc("صيغة الأرقام"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func digitChip(_ style: DigitStyle) -> some View {
        let on = store.digitStyle == style
        return Button {
            // كالخط: الشاشات تُعاد بالصيغة الجديدة عند مغادرة «الإعدادات» لا في وسطها.
            store.inSettings = true
            withAnimation(Motion.gentle) { store.digitStyle = style }
            // الودجات والساعة تقرأ الصيغة نفسها: تُنعَش الآن لا في دورتها التالية.
            WidgetCenter.shared.reloadAllTimelines()
            WatchSync.shared.push(store: store)
            if store.liveActivityEnabled { LiveActivityManager.sync(store: store) }
            Task { await Reminders.rescheduleAll(store: store) }   // نصوص التنبيهات تُكتب عند الجدولة
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            // كرقائق الخطّين فوقها: العيّنة بخطٍّ واحد وحجمٍ واحد في الحالين، وتحتها اسمها.
            VStack(spacing: 3) {
                Text(verbatim: style.sample)
                    .font(.system(size: Theme.scaled(16), weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .environment(\.layoutDirection, .leftToRight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: Theme.scaled(34))
                    .accessibilityHidden(true)
                Text(style == .latn ? loc("عربية") : loc("هندية"))
                    .font(Theme.display(11, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
                    .frame(height: Theme.scaled(16))
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: Theme.scaled(64))
            .padding(.vertical, 8)
            .settingsInkChoice(on)
        }
        .pressable()
        .accessibilityLabel(style.sample)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var fontScale: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconChip(icon: "textformat.size", tint: Theme.accent(for: "sea"), size: .md)
                Text(loc("rowFont"))
                    .font(Theme.display(16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
                SettingsValue(text: Int((store.fontScale * 100).rounded()).percentText)
            }

            HStack(spacing: 10) {
                Text("أ").font(.system(size: Theme.scaled(13))).foregroundStyle(Theme.inkFaint)
                Slider(
                    value: Binding(get: { store.fontScale }, set: { store.fontScale = $0 }),
                    in: 0.85...1.6, step: 0.05
                )
                .tint(Theme.mark)
                .accessibilityLabel(loc("rowFont"))
                .accessibilityValue(Int((store.fontScale * 100).rounded()).percentText)
                Text("أ").font(.system(size: Theme.scaled(21))).foregroundStyle(Theme.inkFaint)
            }

            Text(loc("سُبْحَانَ اللهِ وَبِحَمْدِهِ"))
                .font(Theme.dhikrFont(size: 19, scale: store.fontScale))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .fill(Theme.surfaceAlt)
                )
                .animation(Motion.snappy, value: store.fontScale)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    /// الإضاءة (حسب الجهاز / فاتح / داكن) — المفتاح نفسه الذي في شاشة المظهر، لكنه
    /// هنا في الجذر لأنه يُلمس أكثر من أي إعداد مظهر آخر.
    private var lighting: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconChip(icon: "circle.lefthalf.filled", tint: Theme.accent(for: "night"), size: .md)
                Text(loc("lighting"))
                    .font(Theme.display(16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            HStack(spacing: 8) {
                ForEach(AppearanceMode.allCases) { mode in lightingChip(mode) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(loc("lighting"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func lightingChip(_ mode: AppearanceMode) -> some View {
        let on = store.appearance == mode
        return Button {
            withAnimation(Motion.smooth) { store.appearance = mode }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: mode == .system ? "circle.lefthalf.filled"
                                : mode == .light ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: Theme.scaled(13)))
                Text(mode.title).font(Theme.display(13, weight: on ? .semibold : .regular))
            }
            .foregroundStyle(Theme.choiceInk(on))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .settingsInkChoice(on)
        }
        .pressable()
        .accessibilityLabel(mode.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: التفضيلات

    /// أبواب الصفحات الأربع في بطاقة واحدة: عنوان كل صفٍّ هو عنوان الصفحة التي يفتحها،
    /// فلا يقرأ المستخدم اسمًا هنا ويجد غيره هناك.
    private var preferences: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("التفضيلات"), tint: Theme.accent(for: "night"))
            SettingsCard {
                NavigationLink { PrayerSettingsView() } label: {
                    SettingsRow(icon: "moon.stars.fill", tint: Theme.accent(for: "night"),
                                title: loc("الصلاة والمواقيت"),
                                subtitle: "\(store.placeName) · \(store.calculationMethod.shortTitle)") {
                        chevron
                    }
                }
                .buttonStyle(.plain)

                SettingsDivider()
                NavigationLink { RemindersSettingsView() } label: {
                    SettingsRow(icon: "bell.badge.fill", tint: Theme.accent(for: "gold"),
                                title: loc("التذكيرات"),
                                subtitle: remindersSubtitle) {
                        chevron
                    }
                }
                .buttonStyle(.plain)

                SettingsDivider()
                NavigationLink { ReadingSettingsView() } label: {
                    SettingsRow(icon: "book.closed.fill", tint: Theme.accent(for: "green"),
                                title: loc("المصحف والقراءة"),
                                subtitle: "\(store.readingMode.title) · \(store.readingTheme.title)") {
                        chevron
                    }
                }
                .buttonStyle(.plain)

                SettingsDivider()
                NavigationLink { DataSettingsView() } label: {
                    SettingsRow(icon: "externaldrive.fill.badge.icloud", tint: Theme.accent(for: "sea"),
                                title: loc("بياناتك"),
                                subtitle: store.cloudSyncEnabled ? loc("مزامنة iCloud مفعّلة") : nil) {
                        chevron
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// عدد التذكيرات المفعّلة — تنبيه الأذان ليس منها؛ مكانه صفحة الصلاة. وتذكير
    /// الختمة يُعدّ ما دامت ختمةٌ قائمة لم تتمّ، فبلاها لا يُجدوَل ولو بقي مفتاحه مرفوعًا.
    private var activeReminders: Int {
        [store.remindersEnabled, store.hadithReminder, store.wirdEnabled, store.qiyamAlert,
         store.istighfarAlerts, store.jumuahAlert, store.fastingAlert, store.whiteDaysAlert,
         store.givingReminder != .off, store.khatmahReminderLive]
            .filter { $0 }.count
    }

    private var remindersSubtitle: String {
        switch activeReminders {
        case 0:  return loc("لا تذكيرات مفعّلة")
        case 1:  return loc("تذكير واحد مفعّل")
        case 2:  return loc("تذكيران مفعّلان")
        default: return loc("%1$@ تذكيرات مفعّلة", activeReminders.counterText)
        }
    }

    // MARK: التطبيق

    private var app: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("التطبيق"), tint: Theme.accent(for: "dusk"))
            SettingsCard {
                SettingsPickerRow(
                    icon: "hand.point.up.left.fill", tint: Theme.accent(for: "calm"),
                    title: loc("منطقة العدّ"), options: CountTapArea.allCases,
                    selection: Binding(
                        get: { store.countTapArea },
                        set: { store.countTapArea = $0 }))
                SettingsDivider()
                SettingsRow(icon: "iphone.radiowaves.left.and.right", tint: Theme.accent(for: "gold"), title: loc("rowHaptics")) {
                    Toggle("", isOn: Binding(
                        get: { store.hapticsEnabled },
                        set: { store.hapticsEnabled = $0 }
                    ))
                    .labelsHidden()
                    .accessibilityLabel(loc("rowHaptics"))
                }
                SettingsDivider()
                // الساعة هنا مع ما يضبط التطبيق نفسه، لا صفًّا يتيمًا بين المجموعات.
                NavigationLink { WatchSetupView() } label: {
                    SettingsRow(icon: "applewatch", tint: Theme.accent(for: "night"),
                                title: loc("أثر على الساعة")) {
                        chevron
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: عن أثر

    /// ما يُسأل عنه مرةً لا ما يُضبط: المصادر، ثم العطاء والمشاركة، فالدعم والخصوصية،
    /// والإصدار آخرًا كما يُتوقَّع.
    private var about: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("عن أثر"), tint: Theme.accent(for: "green"))
            SettingsCard {
                NavigationLink { SourcesView() } label: {
                    SettingsRow(icon: "checkmark.seal.fill", tint: Theme.accent(for: "green"),
                                title: loc("المصادر والحقوق")) {
                        chevron
                    }
                }
                .buttonStyle(.plain)
                SettingsDivider()
                // العطاء: بابٌ إلى منصّات رسمية لا يمرّ منه شيءٌ بأثر — صفٌّ في «عن أثر»
                // قبل المشاركة، لا بطاقةٌ وحيدة.
                NavigationLink { GivingView() } label: { sadaqahRow }
                    .buttonStyle(.plain)
                SettingsDivider()
                ShareLink(item: Self.appStoreURL,
                          message: Text(loc("تطبيق أثر — أذكار وأوقات الصلاة ومسبحة. مجاني بدون إعلانات، ويعمل بدون إنترنت."))) {
                    // يفتح ورقة المشاركة لا شاشة، والرقاقة تحمل رمز المشاركة أصلًا؛ فلا سهم.
                    SettingsRow(icon: "square.and.arrow.up.fill", tint: Theme.accent,
                                title: loc("rowShare"))
                }
                .buttonStyle(.plain)
                SettingsDivider()
                linkRow("lifepreserver.fill", Theme.accent(for: "sea"), loc("rowSupport"),
                        "https://ibrahimu.github.io/athar-app/support.html")
                SettingsDivider()
                linkRow("hand.raised.fill", Theme.accent(for: "calm"), loc("rowPrivacy"),
                        "https://ibrahimu.github.io/athar-app/privacy.html")
                SettingsDivider()
                // الإصدار وحاله: من فتح «عن التطبيق» يسأل عن نسخته، فيُقال له معها
                // أهي الأحدث أم في المتجر ما بعدها — وبابُ التحديث معها لا في شاشة أخرى.
                if let v = updates.available {
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        UIApplication.shared.open(SettingsView.appStoreURL)
                    } label: {
                        SettingsRow(icon: "arrow.down.circle.fill", tint: Theme.ornament,
                                    title: loc("rowVersion"),
                                    subtitle: loc("الإصدار %1$@ في المتجر", v)) {
                            SettingsValue(text: appVersion)
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    SettingsRow(icon: "info.circle.fill", tint: Theme.accent(for: "dusk"), title: loc("rowVersion")) {
                        SettingsValue(text: appVersion)
                    }
                }
            }
        }
    }

    /// صفّ إحسان: كصفّ الإعداد نفسه، لكن الرقاقة تحمل شعار المنصة بدل رمز النظام —
    /// بألوانه الأصلية، وقالبًا بلون واحد حين تُوحَّد الأيقونات.
    private var sadaqahRow: some View {
        // الشعار في رقاقة الأيقونة نفسها (دائرةٌ خفيفة من اللون) كبقية الصفوف: قالبًا بلون
        // العلامة حين تُوحَّد الأيقونات، وبألوانه الأصلية لمن اختار «متعدّد».
        let chip = IconChip.Size.md.rawValue
        let tint = Theme.iconTint(Theme.accent(for: "gold"))
        return HStack(spacing: 12) {
            Image("EhsanLogo")
                .renderingMode(store.unifyIcons ? .template : .original)
                .resizable()
                .scaledToFit()
                .foregroundStyle(tint)
                .frame(width: chip * 0.52, height: chip * 0.52)
                .frame(width: chip, height: chip)
                .background(Circle().fill(Theme.chipFill(tint)))
                .accessibilityHidden(true)

            Text(loc("العطاء"))
                .font(Theme.display(16, weight: .regular))
                .foregroundStyle(Theme.ink)

            Spacer(minLength: 8)
            chevron
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func linkRow(_ icon: String, _ tint: Color, _ title: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            SettingsRow(icon: icon, tint: tint, title: title) {
                Image(systemName: "arrow.up.forward")
                    .font(.system(size: Theme.scaled(11), weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: الخاتمة

    private static let blessingRef = AyahRef(surah: 2, ayah: 110)

    private static func uthmaniClause(_ ref: AyahRef, _ index: Int) -> String? {
        AyahTypography.uthmaniClause(ref, index)
    }

    private var blessing: some View {
        // ما بين الوقفين من البقرة 110 مقروءًا من بيانات المصحف لا مكتوبًا باليد، ومعه مرجعه —
        // بخطّ المجمع دائمًا (خاتمةٌ زخرفية)، وبين خطّين دقيقين عن يمينه ويساره.
        VStack(spacing: 8) {
            if let plain = AyahTypography.plainClause(Self.blessingRef, 1) {
                let uthmani = Self.uthmaniClause(Self.blessingRef, 1)
                AyahFlourish(rule: Theme.inkFaint.opacity(0.5),
                             glyphSize: uthmani != nil ? 16 * AyahTypography.uthmaniScale : 15) {
                    if let uthmani {
                        Text(uthmani)
                            .font(.custom(AyahTypography.uthmaniFontName,
                                          size: 16 * AyahTypography.uthmaniScale, relativeTo: .body))
                    } else {
                        Text(plain)
                            .font(Theme.dhikrFont(size: 15))
                    }
                }
                .foregroundStyle(Theme.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(plain)
                Text(loc("البقرة: 110"))
                    .font(Theme.display(10))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: Helpers

    /// App Store page for أثر (Apple ID 6806411693).
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6806411693")!

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return Digits.string("\(v) (\(b))")
    }
}

extension View {
    /// الشاشة التي تُفتح منها «الإعدادات» («اليوم»). ظهورُها وحده ليس مغادرة: سحبةُ
    /// الرجوع تُظهرها من أول لمسة ثم قد تُلغى والإعدادات باقية — فلو أُنزل العلم هنا
    /// لطُبِّق الخط في منتصف السحبة وطُوي المكدّس. فتُسجَّل ظاهرةً فحسب، والعلم يُنزله
    /// اختفاءُ الإعدادات نفسها وهي ظاهرة (اكتمل الرجوع). والاستثناء: الإعدادات ليست
    /// على الواجهة أصلًا (قفزةٌ إلى الجذر من صفحةٍ أعمق) فلا اختفاءَ يُنتظر.
    func settingsHost(_ store: AtharStore) -> some View {
        onAppear {
            store.settingsHostVisible = true
            if !store.settingsOnScreen, store.inSettings { store.inSettings = false }
        }
        .onDisappear { store.settingsHostVisible = false }
    }
}
