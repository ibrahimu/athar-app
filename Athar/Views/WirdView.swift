import SwiftUI

/// الورد اليومي: مقدار ثابت من الآيات كل يوم، مع تتبّع وتذكير.
struct WirdView: View {
    /// حين يكون تبويبًا في الشريط السفلي يبقى الشريط ظاهرًا.
    var isRootTab = false
    @EnvironmentObject private var store: AtharStore
    @State private var showTargetPicker = false
    @State private var confirmReset = false
    @State private var permissionDenied = false

    private var progress: Double {
        min(1, Double(store.wirdDoneToday) / Double(max(1, store.wirdTarget)))
    }
    private var done: Bool { store.wirdDoneToday >= store.wirdTarget }

    /// لون القسم (فجريّ كهرماني في الوضع المتعدّد، ولون الطابع في الموحّد): للخلفية
    /// الزخرفية ولعلامات الورد — الحلقة والعلامات والعدد والرقاقات.
    private var dawn: Color { Theme.accent(for: AppTab.wird.accentKey) }
    /// لون العلامة المقروء على الورق من لون القسم.
    private var ink: Color { Theme.iconTint(dawn) }
    /// لون النصّ الصغير بلون الورد: يُعمَّق حتى ٤٫٥:١ (الفجر الخام يقصر عنه في الفاتح).
    private var inkText: Color { Theme.markText(dawn) }

    private var reminderBinding: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: store.wirdReminderMinutes / 60,
                                         minute: store.wirdReminderMinutes % 60,
                                         second: 0, of: Date()) ?? Date() },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                store.wirdReminderMinutes = (c.hour ?? 20) * 60 + (c.minute ?? 0)
                Task { await Reminders.rescheduleWird(store: store) }
            }
        )
    }

    var body: some View {
        ZStack {
            AtharBackground(tint: dawn, secondary: Theme.gold)
            ScrollView {
                VStack(spacing: 22) {
                    ring.appearStagger(0)
                    actions.appearStagger(1)
                    settings.appearStagger(2)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("الورد اليومي"))
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        // رفض الإذن لا يُترك صامتًا: التذكير يرتدّ موقوفًا ونقول له لماذا، كما في الإعدادات.
        .alert(loc("الإشعارات متوقفة"), isPresented: $permissionDenied) {
            Button(loc("فتح الإعدادات")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button(loc("later"), role: .cancel) {}
        } message: {
            Text(loc("لتفعيل التذكير، اسمح للتطبيق بالإشعارات من إعدادات الجهاز."))
        }
    }

    private var ring: some View {
        // حلقةٌ رفيعة بلون الورد كحلقة الختمة: مسارٌ شعري، وقوسٌ لما قُرئ، وعلامةٌ لكل آية
        // من مقدار اليوم كوجه الساعة — يمتلئ منها بلون الورد ما قُرئ وتبقى البقيّة باهتة.
        ZStack {
            // تمام الورد: يتشرّب حبرُه في الورق ويبقى خطُّ جفافه حول الحلقة.
            ProgressRing(progress: progress, color: ink, lineWidth: 3)
            WirdTicks(count: store.wirdTarget, done: store.wirdDoneToday,
                      ink: ink, faint: Theme.inkFaint)
                .padding(9)
            VStack(spacing: 4) {
                // الصفر الهنديّ نقطةٌ وسط الحلقة لا تُقرأ عددًا: قبل أول آية «لم تبدأ».
                // السطر بارتفاع الرقم في الحالين، فلا يقفز ما تحته بين «لم تبدأ» والعدد.
                ZStack {
                    Text(verbatim: "0")
                        .font(.system(size: Theme.scaled(46, cap: 1.35), weight: .bold, design: Digits.design))
                        .hidden()
                    if store.wirdDoneToday == 0 {
                        Text(loc("لم تبدأ"))
                            .font(Theme.display(24, weight: .bold))
                            .foregroundStyle(ink)
                    } else {
                        Text(store.wirdDoneToday.counterText)
                            .font(.system(size: Theme.scaled(46, cap: 1.35), weight: .bold, design: Digits.design))
                            .foregroundStyle(ink)
                            .contentTransition(.numericText())
                    }
                }
                // «من ٥ آيات» لا «من ٥ آية»: تمييز العدد في Int.ayahCountText.
                Text(verbatim: "من \(store.wirdTarget.ayahCountText)")
                    .font(Theme.display(13)).foregroundStyle(Theme.inkFaint)
                // حاضرٌ في التخطيط دائمًا (خفيًّا قبل التمام) فلا تنزاح الكتلة عند ظهوره.
                Text(loc("تمّ وردك اليوم"))
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(inkText)
                    .padding(.top, 2)
                    .opacity(done ? 1 : 0)
                    .accessibilityHidden(!done)
            }
        }
        .frame(width: 210, height: 210)
        // تمام الورد: يتشرّب حبرُه في الورق ويبقى خطُّ جفافه حول الحلقة —
        // خلفيةٌ خارج التخطيط، فلا تكبر الحلقة عند التمام.
        .background {
            if done {
                InkSoak(tint: ink, mark: 0, ring: 244)
                    .frame(width: 250, height: 250)
            }
        }
        .padding(.top, 8)
        // أثر التشرّب يمتدّ خارج الحلقة: مسافةٌ تفصلها عن زرّ «قرأت آية» فلا تلتصق به.
        .padding(.bottom, 22)
        .animation(Motion.smooth, value: done)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                store.advanceWird(by: 1)
                Haptics.step(enabled: store.hapticsEnabled)
            } label: {
                Label(loc("قرأت آية"), systemImage: "plus")
                    .font(Theme.display(15, weight: .semibold))
                    .gradientButton()
            }
            .pressable()

            // التصفير يمحو عدّ اليوم كله بلا رجعة، فيُستأذن قبله كما في «إنهاء التحدي»،
            // ويُعطَّل حين لا شيء يُصفَّر.
            Button {
                confirmReset = true
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: Theme.scaled(15), weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 52).padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).stroke(Theme.hairline))
                    .opacity(store.wirdDoneToday == 0 ? 0.5 : 1)
            }
            .pressable()
            .disabled(store.wirdDoneToday == 0)
            .accessibilityLabel(loc("تصفير ورد اليوم"))
            // على الزرّ نفسه لا على الصفّ: فيشير سهم النافذة إليه لا إلى «قرأت آية».
            .confirmationDialog(loc("تصفير ورد اليوم؟"), isPresented: $confirmReset, titleVisibility: .visible) {
                Button(loc("تصفير"), role: .destructive) {
                    store.wirdDoneToday = 0
                    Haptics.tap(enabled: store.hapticsEnabled)
                }
                Button(loc("cancel"), role: .cancel) {}
            }
        }
    }

    private var settings: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("الإعداد"), tint: dawn)
            SettingsCard {
                SettingsRow(icon: "target", tint: dawn, title: loc("ورد اليوم")) {
                    HStack(spacing: 2) {
                        ForEach([5, 10, 20, 50], id: \.self) { n in
                            let on = store.wirdTarget == n
                            Button {
                                store.wirdTarget = n
                                Haptics.tap(enabled: store.hapticsEnabled)
                            } label: {
                                Text(n.counterText)
                                    .font(.system(size: Theme.scaled(14), weight: on ? .bold : .medium, design: Digits.design))
                                    .foregroundStyle(on ? inkText : Theme.inkSoft)
                                    .frame(width: 36, height: 32)
                                    // المختار حدُّه ونصّه بلون الورد على صبغةٍ خفيفة منه، وغيره بحدٍّ شعري.
                                    .background(
                                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                            .fill(on ? Theme.chipFill(ink) : Color.clear)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                            .strokeBorder(on ? ink : Theme.hairline,
                                                          lineWidth: on ? 1.2 : 0.75)
                                    )
                                    // هدف لمس ٤٤ نقطة حول الرقاقة دون تكبيرها بصريًا.
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .animation(Motion.press, value: store.wirdTarget)
                }

                SettingsDivider()
                SettingsRow(icon: "bell.fill", tint: Theme.accent(for: "gold"), title: loc("تذكير الورد")) {
                    Toggle("", isOn: Binding(
                        get: { store.wirdEnabled },
                        set: { on in
                            store.wirdEnabled = on
                            Task {
                                if on, await !Reminders.requestAuthorization() {
                                    store.wirdEnabled = false
                                    permissionDenied = true
                                    return
                                }
                                await Reminders.rescheduleWird(store: store)
                            }
                        }
                    ))
                    .labelsHidden()
                    .accessibilityLabel(loc("تذكير الورد"))
                }

                if store.wirdEnabled {
                    SettingsDivider()
                    SettingsRow(icon: "clock.fill", tint: Theme.accent(for: "dusk"), title: loc("وقت التذكير")) {

                        DatePicker("", selection: reminderBinding, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                }
            }
        }
        .animation(Motion.smooth, value: store.wirdEnabled)
    }
}

// MARK: - علامات الورد

/// علامةٌ لكل آيةٍ من مقدار اليوم على محيط الحلقة — ما قُرئ بلون الورد، وما بقي باهت.
/// تبدأ من الثانية عشرة وتسير مع عقارب الساعة كالقوس، فلا تُعكس مع اتجاه الواجهة.
private struct WirdTicks: View {
    let count: Int
    let done: Int
    var ink: Color
    var faint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let r = min(geo.size.width, geo.size.height) / 2
            let n = max(1, count)
            // خمسون علامة على محيطٍ صغير تتزاحم: تُرقّ كلّما كثرت.
            let w: CGFloat = n > 30 ? 1.5 : 2.5
            let h: CGFloat = n > 30 ? 5 : 7
            ForEach(0..<n, id: \.self) { i in
                Capsule()
                    .fill(i < done ? ink : faint.opacity(0.45))
                    .frame(width: w, height: h)
                    .offset(y: -(r - h / 2))
                    // العلامة i حيث ينتهي القوس عند i+1 — فتُضاء حين يبلغها القوس لا بعده بخطوة.
                    .rotationEffect(.degrees(Double(i + 1) / Double(n) * 360))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .animation(reduceMotion ? nil : Motion.smooth, value: done)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
