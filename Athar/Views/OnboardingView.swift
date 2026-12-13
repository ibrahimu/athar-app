import SwiftUI
import CoreLocation
import UserNotifications
import WidgetKit

/// تظهر مرة واحدة عند أول تشغيل، في ست خطوات: ترحيب، مظهر، مصحف، موقع، تنبيهات، أذان.
/// التخصيص أولًا: يرى المستخدم التطبيق بشكله الذي يحبّه من أول دقيقة، وكل اختيار
/// يُطبَّق لحظة الضغط وتعاينه بطاقةٌ حيّة من مكوّنات التطبيق نفسها. كل خطوة تُتخطّى
/// بلا أثر (الافتراضي يبقى كما هو)، ولا شيء يُفعّل دون علم المستخدم.
struct OnboardingView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    // مشغّل الاستماع لخطوة الأذان — بالنمط نفسه الذي يراقب به AthanSoundPicker المفرد المشترك.
    @StateObject private var preview = AthanPreview.shared

    /// ترتيب الخطوات هو ترتيب الحالات؛ «التالي» يزيد الرقم واحدًا.
    private enum Step: Int, CaseIterable { case welcome, appearance, mushaf, location, reminders, athan }
    @State private var step: Step = .welcome
    /// الرجوع خطوةً يعكس اتجاه الانتقال: الصفحة السابقة تعود من حيث خرجت.
    @State private var goingBack = false

    @State private var wantAdhkar = true
    @State private var wantAthan = true
    @State private var wantQiyam = false
    @State private var wantIstighfar = false
    @State private var wantWird = false
    @State private var showCityPicker = false
    @State private var working = false
    @State private var denied = false
    /// حالة إذن الإشعارات كما يراها نظام التشغيل — تُقرأ عند دخول خطوة الأذان وعند العودة من
    /// إعدادات الجهاز، حتى لا يوهم مفتاح مفعّل بأذان لن يصل لأن الإذن لم يُمنح.
    @State private var notifStatus: UNAuthorizationStatus = .notDetermined
    /// الأيقونة والنقش يُختاران هنا كما يُختار الطابع، لكنّ الأيقونة لا تُلبَس إلا عند
    /// «ابدأ»: تبديلها يُطلق تنبيه النظام «تم تغيير أيقونة التطبيق»، فلو طُبّق مع كل
    /// ضغطة لقاطع التنبيهُ الترحيبَ مرّةً بعد مرّة. تُجمع النيّة هنا وتُنفَّذ مرّة واحدة.
    /// هل بلغ المستخدمُ خطوةَ المظهر فرأى قسم الأيقونة؟
    @State private var sawAppearance = false
    @State private var iconMode: AppIconMode = .theme
    @State private var pickedIcon: AppIconChoice = .original

    var body: some View {
        ZStack {
            AtharBackground()

            VStack(spacing: 0) {
                chrome
                // ZStack مع switch لا TabView: جذر التطبيق RTL، والصفحات المنزلقة تعكس
                // ترتيبها هناك؛ الانتقال الصريح من الأزرار أضمن ولا يسمح بالسحب فوق خطوة.
                ZStack {
                    switch step {
                    case .welcome:
                        page { welcome }
                    case .location:
                        page { OnboardingLocationStep(store: store) { showCityPicker = true } }
                    case .reminders:
                        page { reminders }
                    case .athan:
                        page { athan }
                    case .appearance:
                        page { appearance }
                            .onAppear { sawAppearance = true }
                    case .mushaf:
                        page { mushaf }
                    }
                }
            }

            VStack {
                Spacer()
                actions
            }
        }
        .alert(loc("الإشعارات متوقفة"), isPresented: $denied) {
            Button(loc("فتح الإعدادات")) { openSystemSettings() }
            // «لاحقًا» تُكمل إلى الخطوة التالية لا تُنهي التدفّق: رفض الإشعارات لا يعني رفض الباقي.
            Button(loc("later"), role: .cancel) { advance() }
        } message: {
            Text(loc("لتصلك التذكيرات، اسمح للتطبيق بالإشعارات من إعدادات الجهاز. يمكنك تفعيلها لاحقًا من إعدادات أثر."))
        }
        .sheet(isPresented: $showCityPicker) {
            // الكسوة الموحّدة تثبّت اتجاه الكتابة وتوحّد شكل الورقة مع الإعدادات.
            OnboardingLocationHost(store: store)
                .atharSheetChrome()
        }
        // مغادرة خطوة الأذان توقف الاستماع: لا يبقى أذان يعمل خلف خطوة أخرى.
        .onChange(of: step) { _, _ in preview.stop() }
        // الخلفية وحدها توقف الاستماع — لا «غير نشط» العابر (مركز التحكّم، إشعار، مكالمة)،
        // وإلا انقطع الأذان لمجرّد سحبةٍ من أعلى الشاشة. والعودة تعيد قراءة الإذن:
        // ربّما سمح به من إعدادات الجهاز.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { preview.stopIfBackgrounded() }
            else if phase == .active, step == .athan { refreshNotifStatus() }
        }
        // دخول خطوة الأذان يقرأ الإذن الذي حسمته خطوة التذكيرات للتوّ (أو لم تحسمه).
        .task(id: step) { if step == .athan { refreshNotifStatus() } }
    }

    private func refreshNotifStatus() {
        Task { notifStatus = await Reminders.authorizationStatus() }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    // MARK: الإطار العلوي — مؤشّر الخطوات و«تخطّي»

    private var chrome: some View {
        ZStack {
            // الخطوات نقاط حبرٍ على خطٍّ شعريّ كخطّ اليوم: ما مضى مُحبَّر، والحاضرة حلقةٌ بقلب،
            // والقادمة حلقةٌ باهتة — لا كبسولات ملوّنة.
            ZStack {
                Rectangle().fill(Theme.hairline).frame(width: CGFloat(Step.allCases.count - 1) * 18, height: 0.5)
                HStack(spacing: 10) {
                    ForEach(Step.allCases, id: \.rawValue) { s in
                        InkDot(state: s == step ? .current : (s.rawValue < step.rawValue ? .inked : .upcoming),
                               size: 8, paper: Theme.canvas)
                    }
                }
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: step)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loc("الخطوة %1$@ من %2$@",
                                    (step.rawValue + 1).counterText, Step.allCases.count.counterText))

            HStack {
                // الرجوع خطوةً: من اختار طابعًا أو وضع مصحفٍ ثم بدا له، لا يُلجأ إلى «تخطّي».
                if step != .welcome {
                    Button(action: back) {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Theme.surface))
                            .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 0.75))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(loc("رجوع"))
                }
                Spacer()
                // الترحيب بلا «تخطّي»: خطوته الأولى قراءة لا قرار.
                // في خطوتَي التخصيص «تخطّي» يقفز إلى الموقع لا إلى نهاية التدفّق:
                // من لم يُرد تخصيص الشكل لا يُحرم بذلك خطوات الموقع والتنبيهات.
                // ولا في الأخيرة: ليس بعدها ما يُتخطّى إليه.
                if step != .welcome, step != Step.allCases.last {
                    Button(loc("تخطّي")) { skip() }
                        .font(Theme.display(14, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(minWidth: 60, minHeight: 44)   // هدف لمس كامل لا سطر نص وحده
                        .contentShape(Rectangle())
                }
            }
        }
        .frame(height: 44)
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 6)
        .readableWidth(520)
    }

    /// صفحة خطوة: تمرير خاص بها (ارتفاعات الخطوات مختلفة) وانتقال مكاني واحد.
    private func page<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ScrollView {
            content()
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 12)
                .padding(.bottom, 170)
                .readableWidth(520)
        }
        .scrollIndicators(.hidden)
        // ما يُمرَّر يتلاشى تحت النقاط و«تخطّي» بدل أن يُقصّ عند حدٍّ حادّ.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 14)
                Color.black
            }
        }
        .transition(pageTransition)
    }

    /// الجديد يدخل من الحافة الختامية (يسار العربية) والقديم يخرج من البادئة —
    /// اتجاه القراءة نفسه. و«تقليل الحركة» يكتفي بالتلاشي.
    private var pageTransition: AnyTransition {
        let ahead = Edge.trailing, behind = Edge.leading
        return reduceMotion
            ? .opacity
            : .asymmetric(insertion: .move(edge: goingBack ? behind : ahead).combined(with: .opacity),
                          removal: .move(edge: goingBack ? ahead : behind).combined(with: .opacity))
    }

    // MARK: ١ — الترحيب

    private var welcome: some View {
        VStack(spacing: 22) {
            VStack(spacing: 10) {
                ZStack {
                    // نجمة ثمانية مخطوطة بلون الزخرفة (يتبع الطابع) خلف الاسم — زخرفة لا تنافس، بلا تعبئة.
                    EightPointStar()
                        .stroke(Theme.ornament.opacity(0.7), lineWidth: 0.9)
                        .frame(width: 104, height: 104)
                    Text("أثر")
                        .font(Theme.display(34, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }
                .frame(height: 116)
                .accessibilityHidden(true)

                Text(loc("مرحبًا بك في أثر"))
                    .font(Theme.display(22, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }

            SettingsCard {
                feature("book.closed.fill", Theme.accent, loc("المصحف والتفسير"))
                SettingsDivider()
                feature("bell.and.waves.left.and.right.fill", Theme.accent(for: "dawn"), loc("مواقيت الصلاة والأذان"))
                SettingsDivider()
                feature("sparkles", Theme.accent(for: "calm"), loc("الأذكار والحديث"))
                SettingsDivider()
                feature("dot.radiowaves.left.and.right", Theme.accent(for: "sea"), loc("التلاوة والبث المباشر"))
                SettingsDivider()
                feature("applewatch", Theme.accent(for: "night"), loc("الساعة والويدجت"))
            }
        }
    }

    private func feature(_ icon: String, _ tint: Color, _ title: String) -> some View {
        SettingsRow(icon: icon, tint: tint, title: title)
    }

    // MARK: ٥ — التنبيهات

    private var reminders: some View {
        VStack(spacing: 22) {
            Text(loc("التذكيرات"))
                .font(Theme.display(22, weight: .bold))
                .foregroundStyle(Theme.ink)

            SettingsCard {
                row("sunrise.fill", Theme.accent(for: "dawn"), loc("أذكار الصباح والمساء"), $wantAdhkar)
                SettingsDivider()
                row("bell.and.waves.left.and.right.fill", Theme.accent, loc("أوقات الصلاة"), $wantAthan)
                SettingsDivider()
                row("moon.stars.fill", Theme.accent(for: "night"), loc("قيام الليل"), $wantQiyam)
                SettingsDivider()
                row("drop.fill", Theme.accent(for: "sea"), loc("الاستغفار والتسبيح"), $wantIstighfar)
                SettingsDivider()
                row("book.pages.fill", Theme.accent(for: "gold"), loc("ورد القرآن"), $wantWird)
            }
        }
    }

    private func row(_ icon: String, _ tint: Color, _ title: String,
                     _ on: Binding<Bool>) -> some View {
        SettingsRow(icon: icon, tint: tint, title: title) {
            // المفتاح بلا عنوان مرئي، فيقرأ VoiceOver اسم الصف بدل «مفتاح» فقط.
            Toggle("", isOn: on).labelsHidden()
                .accessibilityLabel(title)
        }
    }

    /// تلميح خافت أسفل البطاقة؛ يقبل زرًّا اختياريًا تحت النص (كزرّ «فتح الإعدادات» في خطوة الموقع).
    private func hint(_ icon: String, _ text: String,
                      action: (title: String, run: () -> Void)? = nil) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: Theme.scaled(12)))
                .foregroundStyle(Theme.mark)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 8) {
                Text(text)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                if let action {
                    Button(action.title, action: action.run)
                        .font(Theme.display(13, weight: .semibold))
                        .foregroundStyle(Theme.mark)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .settingsInkChoice(false)
    }

    // MARK: ٦ — الأذان

    /// لون الخطوة — لون «صوت الأذان» نفسه في الإعدادات.
    private var athanTint: Color { Theme.accent(for: "dusk") }

    /// الخطوة كلها على شاشة واحدة بلا تمرير (ستة أصوات): مسافات أضيق من خطوة التذكيرات،
    /// والتلميح تحت مفتاحه مباشرةً لا في ذيل الصفحة حيث يختفي خلف الأزرار.
    private var athan: some View {
        VStack(spacing: 14) {
            Text(loc("الأذان"))
                .font(Theme.display(22, weight: .bold))
                .foregroundStyle(Theme.ink)

            // المتغيّر نفسه الذي تكتبه خطوة التذكيرات في «أوقات الصلاة»، فالمفتاحان متزامنان.
            SettingsCard {
                row("bell.and.waves.left.and.right.fill", athanTint, loc("الأذان عند دخول وقت الصلاة"), $wantAthan)
            }

            // المفتاح بلا إذن إشعارات لا يفعل شيئًا، فالتلميح يقول ذلك صراحةً — تحت المفتاح لا آخر الصفحة.
            if wantAthan, notifStatus == .notDetermined {
                // لم يُطلب الإذن (ضغط «لاحقًا» في خطوة التذكيرات)، ولا نطلبه هنا: التفعيل من الإعدادات.
                hint("bell.badge",
                     loc("لم يُطلب إذن الإشعارات بعد؛ فعّل الأذان لاحقًا من الإعدادات ← الصلاة."))
            } else if wantAthan, notifStatus != .authorized {
                hint("bell.slash.fill",
                     loc("الإشعارات متوقفة. اسمح بها من إعدادات الجهاز ليصلك الأذان."),
                     action: (loc("فتح الإعدادات"), openSystemSettings))
            }

            VStack(spacing: 6) {
                SettingsGroupTitle(text: loc("صوت الأذان"), tint: athanTint)
                SettingsCard {
                    ForEach(Array(AthanSound.allCases.enumerated()), id: \.element.id) { i, sound in
                        soundRow(sound)
                        if i < AthanSound.allCases.count - 1 { SettingsDivider(inset: 44) }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: wantAthan)
        .animation(reduceMotion ? nil : Motion.smooth, value: notifStatus)
    }

    /// صف مؤذّن بأسلوب AthanSoundPicker: الاختيار يُكتب فورًا، والاستماع لا يغيّر الاختيار.
    private func soundRow(_ sound: AthanSound) -> some View {
        let selected = store.athanSound == sound
        let isPlaying = preview.playing == sound

        // صفٌّ مضغوط (سطران بلا فراغ زائد) حتى تتّسع الأصوات الستة مع المفتاح والتلميح في شاشة واحدة.
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Button {
                    guard !selected else { return }
                    store.athanSound = sound
                    Haptics.tap(enabled: store.hapticsEnabled)
                    // الإشعارات المجدولة تحمل الصوت وقت جدولتها، فإن كان التنبيه مفعّلًا
                    // أعدنا الجدولة فورًا — كما يفعل AthanSoundPicker عبر onChange — حتى لا
                    // يصدح الأذان التالي بالصوت القديم لو خرج المستخدم بـ«تخطّي».
                    if store.athanAlerts { Task { await Reminders.rescheduleAll(store: store) } }
                } label: {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: Theme.scaled(18)))
                            .foregroundStyle(selected ? Theme.mark : Theme.inkFaint)   // المختار بلون العلامة؛ وhairline يكاد يختفي

                        Text(sound.title)
                            .font(Theme.display(15, weight: selected ? .semibold : .regular))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])

                // نغمة النظام لا ملفّ لها فلا زرّ استماع.
                if sound != .system {
                    Button { preview.toggle(sound) } label: {
                        // رمزٌ مخطوط لا قرصٌ مصمت — بلون العلامة وهو يعمل، كمنتقي صوت الأذان في الإعدادات.
                        Image(systemName: isPlaying ? "stop.circle" : "play.circle")
                            .font(.system(size: 24, weight: .light))
                            .foregroundStyle(isPlaying ? Theme.mark : Theme.inkSoft)
                            .frame(width: 40, height: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isPlaying ? loc("إيقاف الاستماع إلى %1$@", sound.title)
                                                  : loc("استمع إلى %1$@", sound.title))
                } else {
                    // يُحفظ موضع الزرّ فيبقى الصفّ بارتفاع إخوته.
                    Color.clear.frame(width: 40, height: 36)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .animation(reduceMotion ? nil : Motion.snappy, value: isPlaying)
    }

    // MARK: ٢ — المظهر

    /// البطاقة الحيّة فوق الاختيارات: «خطّ اليوم» نفسه من الرئيسية بمواقيت اليوم،
    /// فيُرى الطابع والإضاءة وصيغة الأرقام عليه لحظة الضغط. للعرض فقط: نقاطه لا تُحبَّر هنا.
    private var appearance: some View {
        VStack(spacing: 22) {
            Text(loc("المظهر"))
                .font(Theme.display(22, weight: .bold))
                .foregroundStyle(Theme.ink)

            HomeDayLineCard(now: Date())
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("colorTheme"), tint: Theme.accent(for: "gold"))
                // الطوابع الاثنا عشر كلّها في صفّين: الشريط الأفقي كان يُظهر خمسة منها بلا
                // أثرٍ للتمرير، فظُنّ أن الألوان خمسة.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6),
                          spacing: 12) {
                    ForEach(AppTheme.allCases) { themeDot($0) }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(loc("colorTheme"))
            }

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("lighting"))
                HStack(spacing: 10) {
                    ForEach(AppearanceMode.allCases) { modeTile($0) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(loc("lighting"))
            }

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("صيغة الأرقام"), tint: Theme.accent(for: "noon"))
                HStack(spacing: 10) {
                    ForEach(DigitStyle.allCases) { digitTile($0) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(loc("صيغة الأرقام"))
            }

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("خط الواجهة"), tint: Theme.accent(for: "dusk"))
                HStack(spacing: 10) {
                    ForEach(AppFont.allCases) { fontTile($0) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(loc("خط الواجهة"))
            }

            backgroundSection

            iconSection
        }
    }

    /// رقاقة صيغة الأرقام: العيّنة هي الاسم، مكتوبةً من اليسار كما تُقرأ الأرقام.
    private func digitTile(_ style: DigitStyle) -> some View {
        let on = store.digitStyle == style
        return Button {
            guard !on else { return }
            withAnimation(Motion.gentle) { store.digitStyle = style }
            // الودجات والساعة تقرأ الصيغة نفسها: تُنعَش الآن لا في دورتها التالية.
            WidgetCenter.shared.reloadAllTimelines()
            WatchSync.shared.push(store: store)
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            Text(verbatim: style.sample)
                .font(Theme.display(15, weight: on ? .semibold : .regular))
                .foregroundStyle(Theme.choiceInk(on))
                .environment(\.layoutDirection, .leftToRight)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: Theme.scaled(44))
                .padding(.horizontal, 8)
                .settingsInkChoice(on)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.sample)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: ٣ — المصحف

    /// الفاتحة من ثانيتها إلى رابعتها — من بيانات المصحف المضمّنة بمراجعها، لا نصٌّ مكتوب هنا.
    private static let previewRefs = (2...4).map { AyahRef(surah: 1, ayah: $0) }

    private var mushaf: some View {
        VStack(spacing: 22) {
            Text(loc("mushaf"))
                .font(Theme.display(22, weight: .bold))
                .foregroundStyle(Theme.ink)

            mushafPreview

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("displayMode"), tint: Theme.accent(for: "green"))
                ReadingModePicker()
            }

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("pageTheme"), tint: Theme.accent(for: "dawn"))
                HStack(spacing: 10) {
                    ForEach(ReadingTheme.allCases) { paperTile($0) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(loc("pageTheme"))
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: store.readingMode)
        .animation(reduceMotion ? nil : Motion.smooth, value: store.readingTheme)
    }

    /// ورقة المصحف مصغّرة: لون الورق المختار وخطّ طريقة العرض نفسها (`AyahText` بقاعدة
    /// القارئ)، ورقم الصفحة في ذيلها بصيغة الأرقام المختارة.
    private var mushafPreview: some View {
        let palette = ReadingPalette.of(store.readingTheme)
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous)
        return VStack(spacing: 14) {
            Text(Quran.surah(1)?.name ?? "")
                .font(Theme.display(13, weight: .semibold))
                .foregroundStyle(palette.secondary)

            Group {
                if store.readingMode == .ayah {
                    VStack(spacing: 12) {
                        ForEach(Self.previewRefs, id: \.id) { ref in
                            AyahText(ref: ref, size: 20, color: palette.ink, rule: .reader)
                        }
                    }
                } else {
                    AyahText(refs: Self.previewRefs,
                             size: store.readingMode == .comfort ? 26 : 20,
                             color: palette.ink, rule: .reader)
                }
            }
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)

            Text(verbatim: 1.counterText)
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(palette.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(shape.fill(palette.paper))
        // «مؤطَّر» يُرى إطارًا رفيعًا داخل الورقة كما في القارئ؛ وغيره حافّةٌ شعرية فقط.
        .overlay {
            if store.readingMode == .framed {
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .strokeBorder(palette.accent.opacity(0.6), lineWidth: 1)
                    .padding(7)
            }
        }
        .overlay(shape.strokeBorder(palette.hairline, lineWidth: 0.75))
        .accessibilityHidden(true)
    }

    /// بلاطة لون الصفحة: الورق بلونه وثلاثة أسطر من حبره — ما سيراه في القارئ.
    private func paperTile(_ theme: ReadingTheme) -> some View {
        ReadingThemeChip(theme: theme, on: store.readingTheme == theme) {
            withAnimation(Motion.gentle) { store.readingTheme = theme }
            Haptics.tap(enabled: store.hapticsEnabled)
        }
    }

    // MARK: النقش والأيقونة

    /// نقش الورق: يُختار من أول تشغيل كما يُختار اللون، فالخلفية نصف ما تراه العين.
    private var backgroundSection: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("خلفية التطبيق"), tint: Theme.accent(for: "sea"))
            // النقش المختار يُساق إلى العين عند الظهور — كان آخرَ الصفّ خارج الشاشة.
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(BackgroundPattern.allCases) { patternTile($0).id($0) }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
                // البلاطات تمتدّ إلى حافة الشاشة لا تُقصّ عند هامش الصفحة.
                .scrollClipDisabled()
                .task {
                    await Task.yield()
                    proxy.scrollTo(store.backgroundPattern, anchor: .center)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(loc("خلفية التطبيق"))
        }
    }

    private func patternTile(_ pattern: BackgroundPattern) -> some View {
        let on = store.backgroundPattern == pattern
        return Button {
            withAnimation(Motion.gentle) { store.backgroundPattern = pattern }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(Theme.canvas)
                    PaperMotif(tint: Theme.accent, pattern: pattern, intensity: 9)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
                    if on {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Theme.mark)
                            .background(Circle().fill(Theme.surface).padding(2))
                    }
                }
                .frame(width: 76, height: 60)
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .strokeBorder(on ? Theme.mark : Theme.hairline, lineWidth: on ? 1.5 : 0.75))
                Text(pattern.title)
                    .font(Theme.display(12, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pattern.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// أيقونة التطبيق: إمّا أن تمشي مع الطابع المختار، وإمّا أن يخصّها باختيار.
    /// وتُطوى حيث يمنع النظام البدائل — خيارٌ لا يُنفَّذ خُلفٌ للوعد.
    @ViewBuilder private var iconSection: some View {
        if AppIconManager.supported {
            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("أيقونة التطبيق"), tint: Theme.accent(for: "dusk"))
                // رقاقتان بحافّة الاختيار نفسها التي في سائر الخطوة، لا مقسَّم النظام.
                HStack(spacing: 10) {
                    ForEach(AppIconMode.allCases) { mode in
                        let on = iconMode == mode
                        Button {
                            withAnimation(Motion.gentle) { iconMode = mode }
                            Haptics.tap(enabled: store.hapticsEnabled)
                        } label: {
                            Text(mode.title)
                                .font(Theme.display(13, weight: on ? .semibold : .regular))
                                .foregroundStyle(Theme.choiceInk(on))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .settingsInkChoice(on)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(loc("أيقونة التطبيق"))

                if iconMode != .theme {
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(AppIconChoice.allCases) { iconChoiceTile($0) }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 7)
                    }
                    .scrollIndicators(.hidden)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(loc("أيقونة التطبيق"))
                }
            }
            .animation(reduceMotion ? nil : Motion.smooth, value: iconMode)
        }
    }

    private func iconChoiceTile(_ choice: AppIconChoice) -> some View {
        let on = pickedIcon == choice
        let side: CGFloat = 54
        let corner = side * 0.22
        return Button {
            withAnimation(Motion.gentle) { pickedIcon = choice }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 6) {
                Group {
                    if let image = UIImage(named: choice.previewAsset) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        RoundedRectangle(cornerRadius: corner, style: .continuous).fill(Theme.surfaceAlt)
                    }
                }
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Theme.hairline.opacity(0.7), lineWidth: 0.5))
                .overlay(RoundedRectangle(cornerRadius: corner + 5, style: .continuous)
                    .strokeBorder(Theme.mark, lineWidth: 1.5)
                    .padding(-5)
                    .opacity(on ? 1 : 0))
                Text(choice.title)
                    .font(Theme.display(11, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// بلاطة خط: العيّنة بالخط نفسه لا بخط الواجهة الحالي — هذا ما سيراه المستخدم إن اختاره.
    private func fontTile(_ font: AppFont) -> some View {
        let on = store.uiFont == font
        return Button {
            withAnimation(Motion.gentle) { store.uiFont = font }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 6) {
                // ارتفاعٌ ثابت للعيّنة والاسم: لكل خطٍّ ارتفاع سطره، فتفاوتت البلاطات طولًا.
                Text("أثر")
                    .font(font.font(size: Theme.scaled(30), weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(height: Theme.scaled(48))
                Text(font.title)
                    .font(font.font(size: Theme.scaled(13), weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(height: Theme.scaled(22))
            }
            .frame(maxWidth: .infinity, minHeight: Theme.scaled(76))
            .padding(.vertical, 14)
            .settingsInkChoice(on, radius: Theme.Radius.md)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(font.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// كرة لون الطابع: ألوان الطابع نفسه لا الطابع الفعّال، حتى يرى المستخدم ما سيختاره.
    private func themeDot(_ theme: AppTheme) -> some View {
        let on = store.appTheme == theme
        let accent  = Color.adaptive(light: Color(hex: theme.accent.light),  dark: Color(hex: theme.accent.dark))
        let canvas  = Color.adaptive(light: Color(hex: theme.canvas.light),  dark: Color(hex: theme.canvas.dark))
        return Button {
            withAnimation(Motion.gentle) { store.appTheme = theme }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    // الكرة تأخذ عرض عمودها حتى 44 نقطة: ستّة أعمدة على شاشة 320 تضيق عن 44.
                    // اللون هنا هو المحتوى، لكنه قرصٌ مصمت مسطّح بلا تدرّج ولا ظلّ.
                    Circle()
                        .fill(accent)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 44)
                    if on {
                        // لون الورق لا الأبيض: بعض الطوابع لها لون فاتح في الوضع الداكن،
                        // فالأبيض عليه يختفي. الورق دائمًا نقيض اللون.
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(canvas)
                    }
                }
                // حلقة الاختيار بلون العلامة — وهو لون هذا الطابع نفسه ما دام مختارًا.
                .overlay(Circle().strokeBorder(on ? Theme.mark : .clear, lineWidth: 1.5).padding(-4))
                .padding(.horizontal, 5)   // متّسعٌ لحلقة الاختيار فلا تمسّ الكرة المجاورة
                Text(theme.title)
                    .font(Theme.display(11, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func modeTile(_ mode: AppearanceMode) -> some View {
        let on = store.appearance == mode
        return Button {
            withAnimation(Motion.smooth) { store.appearance = mode }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: mode == .system ? "circle.lefthalf.filled"
                                : mode == .light ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: Theme.scaled(17)))
                Text(mode.title).font(Theme.display(12, weight: on ? .semibold : .regular))
            }
            .foregroundStyle(Theme.choiceInk(on))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .settingsInkChoice(on)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: الأزرار السفلية

    private var actions: some View {
        VStack(spacing: 10) {
            switch step {
            case .welcome, .appearance, .mushaf:
                // الاختيار طُبّق لحظة الضغط، فلا «حفظ» هنا.
                primary(loc("التالي")) { advance() }
            case .location:
                // الأساسيّ في هذه الخطوة زرّ السماح بالموقع فوق؛ «التالي» هنا ثانويّ، ولا
                // «لاحقًا» معه لأنها تفعل ما يفعله «التالي» بعينه.
                secondary(loc("التالي")) { advance() }
            case .reminders:
                // بلا اختيار لا يوجد ما يُفعَّل، فيصدق الزر ويقول «التالي».
                primary(anySelected ? loc("فعّل التذكيرات") : loc("التالي"), busy: working) { enable() }
                later { advance() }
            case .athan:
                // آخر الخطوات، والاختيار كُتب فورًا في الصفوف — فلا «تفعيل» ولا «لاحقًا».
                primary(loc("ابدأ باستخدام التطبيق")) { finish() }
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 18)
        .padding(.top, 14)
        .readableWidth(520)
        // ورقٌ مصمت بخطٍّ شعريّ فوقه، لا تلاشٍ متدرّج.
        .background(
            Theme.canvasDeep
                .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
                .ignoresSafeArea()
        )
    }

    private func primary(_ title: String, busy: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(Theme.onAccent) }
                Text(title)
            }
            .font(Theme.display(16, weight: .semibold))
            // الزر الأساسي الموحّد: حبرٌ مصمت كما في كل الشاشات.
            .gradientButton()
        }
        .pressable()
        .disabled(busy)
    }

    private func secondary(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.display(16, weight: .semibold))
                .softButton()
        }
        .pressable()
    }

    private func later(_ action: @escaping () -> Void) -> some View {
        Button(loc("later"), action: action)
            .font(Theme.display(14))
            .foregroundStyle(Theme.inkSoft)
            .frame(minWidth: 88, minHeight: 44)     // هدف لمس كامل لا سطر نص وحده
            .contentShape(Rectangle())
    }

    /// رمز الرخصة («CC BY-SA») رطانةٌ في ترحيبٍ أوّل؛ والعزو كاملًا بمصدره ورخصته
    /// باقٍ في صفحة «المصادر»، وفي منتقي الأذان في الإعدادات.
    static func detailWithoutLicence(_ detail: String) -> String {
        guard let r = detail.range(of: " — CC") else { return detail }
        return String(detail[..<r.lowerBound])
    }

    private var anySelected: Bool {
        wantAdhkar || wantAthan || wantQiyam || wantIstighfar || wantWird
    }

    // MARK: المنطق

    private func advance() {
        if step == .athan { commitAthan() }
        guard let next = Step(rawValue: step.rawValue + 1) else { finish(); return }
        goingBack = false
        withAnimation(reduceMotion ? nil : Motion.smooth) { step = next }
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    /// مغادرة خطوة الأذان بأي زرّ («التالي»، «لاحقًا»، «تخطّي»): المفتاح قد تبدّل بعد أن كتبته
    /// خطوة التذكيرات، فنثبّته ونعيد الجدولة إن تبدّل فقط — تبدّل الصوت أُعيدت جدولته لحظة
    /// اختياره. بلا طلب إذن جديد؛ الإذن شأن خطوة التذكيرات وحدها، ومن لم يمنحه بعد لا يُكتب
    /// له شيء (كما لو ضغط «لاحقًا» هناك). المخزن مفرد مشترك، فتُكمل المهمة بعد الإغلاق أيضًا.
    private func commitAthan() {
        Task {
            guard await Reminders.authorizationStatus() == .authorized else { return }
            guard store.athanAlerts != wantAthan else { return }
            store.athanAlerts = wantAthan
            await Reminders.rescheduleAll(store: store)
        }
    }

    private func enable() {
        guard anySelected else { advance(); return }
        working = true
        Task {
            let granted = await Reminders.requestAuthorization()
            guard granted else {
                working = false
                denied = true
                return
            }
            store.remindersEnabled  = wantAdhkar
            store.athanAlerts       = wantAthan
            store.qiyamAlert        = wantQiyam
            store.istighfarAlerts   = wantIstighfar
            store.wirdEnabled       = wantWird
            await Reminders.rescheduleAll(store: store)
            working = false
            Haptics.done(enabled: store.hapticsEnabled)
            advance()
        }
    }

    /// خطوةٌ إلى الوراء. مغادرة الأذان تحفظ ما قلبه فيها كسائر المغادرات.
    private func back() {
        guard let prev = Step(rawValue: step.rawValue - 1) else { return }
        if step == .athan { commitAthan() }
        goingBack = true
        withAnimation(reduceMotion ? nil : Motion.smooth) { step = prev }
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    /// «تخطّي»: من خطوتَي التخصيص إلى الموقع، ومن غيرهما إلى النهاية.
    private func skip() {
        guard step == .appearance || step == .mushaf else { finish(); return }
        goingBack = false
        withAnimation(reduceMotion ? nil : Motion.smooth) { step = .location }
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    private func finish() {
        preview.stop()
        // «تخطّي» من خطوة الأذان يحترم ما قلبه المستخدم في المفتاح كما تفعل «لاحقًا».
        if step == .athan { commitAthan() }
        commitIcon()
        store.didOnboard = true
        // من لم يعرف إصدارًا قبل هذا لا يُعرض عليه «ما الجديد» يعدّد عليه جديدًا هو
        // عنده قديم: تُختم نسخته هنا، فلا يفاجئه الغطاء في فتحه الثاني.
        store.whatsNewShownVersion = WhatsNewView.version
        dismiss()
    }

    /// تُلبَس الأيقونة مرّةً واحدة عند الخروج من الترحيب لا مع كل ضغطة، فتنبيه النظام
    /// «تم تغيير أيقونة التطبيق» يقع مرّةً بعد أن يفرغ المستخدم، لا في وجهه وهو يختار.
    /// ويُمهَل لحظة بعد انزياح الغطاء: تنبيهُ نظامٍ يُطلَق على شاشةٍ تُغادر قد يضيع.
    private func commitIcon() {
        // خطوةٌ تُتخطّى لا تترك أثرًا: من ضغط «تخطّي» قبل «المظهر» لم يرَ قسم الأيقونة
        // قطّ، فلا تُقلَب نيّتُه نيابةً عنه فتتبدّل أيقونتُه لاحقًا بلا أن يطلب.
        guard sawAppearance else { return }
        guard AppIconManager.supported else { return }
        store.appIconMode = iconMode
        let wanted = iconMode == .theme ? AppIconChoice.matching(store.appTheme) : pickedIcon
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            try? await AppIconManager.set(wanted)
        }
    }
}

// MARK: - ٤ — خطوة الموقع

/// تملك مزوّد الموقع طوال عمر الخطوة (لا داخل زرّ) حتى لا ينقطع التتبّع في منتصفه
/// مع إعادة رسم الشاشة عند تبدّل الخط أو الطابع.
private struct OnboardingLocationStep: View {
    @EnvironmentObject private var store: AtharStore
    @StateObject private var location: LocationProvider
    let onManual: () -> Void

    init(store: AtharStore, onManual: @escaping () -> Void) {
        _location = StateObject(wrappedValue: LocationProvider(store: store))
        self.onManual = onManual
    }

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 12) {
                illustration
                Text(loc("حدّد موقعك"))
                    .font(Theme.display(22, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }

            VStack(spacing: 10) {
                Button {
                    location.request()
                    Haptics.tap(enabled: store.hapticsEnabled)
                } label: {
                    HStack(spacing: 8) {
                        if location.isResolving {
                            ProgressView().tint(Theme.onAccent)
                        } else {
                            Image(systemName: store.usesDeviceLocation ? "checkmark.circle.fill" : "location.fill")
                                .font(.system(size: Theme.scaled(15), weight: .semibold))
                        }
                        Text(store.usesDeviceLocation ? loc("تم تحديد موقعك") : loc("السماح بالوصول للموقع"))
                    }
                    .font(Theme.display(16, weight: .semibold))
                    .gradientButton()
                }
                .pressable()
                .disabled(location.isResolving)

                Button { onManual() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "list.bullet")
                            .font(.system(size: Theme.scaled(14), weight: .semibold))
                        Text(loc("التحديد يدويًا"))
                    }
                    .font(Theme.display(15, weight: .semibold))
                    .softButton()
                }
                .pressable()
            }

            SettingsCard {
                SettingsRow(icon: "mappin.and.ellipse", tint: Theme.accent(for: "calm"),
                            title: loc("الموقع الحالي: %1$@", store.placeName),
                            subtitle: placeDetail)

                if location.failed {
                    SettingsDivider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text(loc("تعذّر تحديد الموقع. تأكد من السماح للتطبيق بالوصول للموقع، أو اختر مدينتك يدويًا."))
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        // الرفض الصريح لا يُرفع إلا من إعدادات النظام، فنفتحها كما في مسار الإشعارات.
                        if location.status == .denied {
                            Button(loc("فتح الإعدادات")) {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.mark)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
        }
    }

    /// من أين جاء الاسم المعروض: موقع الجهاز، مدينة اختارها، أو الافتراضي (مكة) الذي لم يُبدَّل بعد.
    private var placeDetail: String {
        if store.usesDeviceLocation { return loc("حسب موقع جهازك") }
        if store.cityId != nil { return loc("مدينة اخترتها يدويًا") }
        return loc("الافتراضي حتى تحدّد موقعك")
    }

    /// تركيب دوائر بسيط بدل صورة: حلقتان شعريّتان، ثم قرصٌ خفيف من لون العلامة (كرقاقة
    /// الأيقونة مكبّرة) فيه الرمز بلونها — مسطّح بلا تدرّج ولا ظلّ.
    private var illustration: some View {
        ZStack {
            Circle().stroke(Theme.hairline, lineWidth: 0.5).frame(width: 184, height: 184)
            Circle().stroke(Theme.hairline, lineWidth: 0.75).frame(width: 156, height: 156)
            Circle().fill(Theme.chipFill(Theme.mark)).frame(width: 128, height: 128)
            Image(systemName: "location.fill")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Theme.mark)
        }
        .frame(height: 190)
        .accessibilityHidden(true)
    }
}

// MARK: - ورقة اختيار المدينة

/// مضيف صغير يملك مزوّد الموقع طوال عمر الورقة: LocationPickerView يستقبله
/// كـ@ObservedObject أي أنه لا يملكه، فلو أُنشئ داخل مغلِّف الورقة لضاع مع كل
/// إعادة رسم وانقطع تتبّع الموقع في منتصفه.
private struct OnboardingLocationHost: View {
    @StateObject private var location: LocationProvider
    /// طلب موقع الجهاز تلقائيًا عند الفتح. صار الافتراضي «لا»: الورقة تُفتح من زر
    /// «التحديد يدويًا»، فلا نفاجئ من اختار اليدوي بطلب إذن — وزر الموقع في الورقة يبقى له.
    private let autoRequest: Bool

    init(store: AtharStore, autoRequest: Bool = false) {
        _location = StateObject(wrappedValue: LocationProvider(store: store))
        self.autoRequest = autoRequest
    }

    var body: some View {
        LocationPickerView(location: location)
            .onAppear { if autoRequest, location.status == .notDetermined { location.request() } }
    }
}
