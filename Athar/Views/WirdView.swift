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

    /// لون الخلفية الزخرفية وحدها (تبقى كما هي)؛ الواجهة فوقها بالحبر.
    private var dawn: Color { Theme.accent(for: "dawn") }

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
                    note.appearStagger(3)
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
        // حلقةُ حبرٍ رفيعة كحلقة الختمة: مسارٌ شعري وقوسٌ بالحبر لما قُرئ.
        ZStack {
            // تمام الورد: يتشرّب حبرُه في الورق ويبقى خطُّ جفافه حول الحلقة.
            if done {
                InkSoak(tint: Theme.ink, mark: 0, ring: 244)
                    .frame(width: 250, height: 250)
            }
            ProgressRing(progress: progress, color: Theme.ink, lineWidth: 2.5)
            VStack(spacing: 4) {
                Text(store.wirdDoneToday.counterText)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                // «من ٥ آيات» لا «من ٥ آية»: تمييز العدد في Int.ayahCountText.
                Text(verbatim: "من \(store.wirdTarget.ayahCountText)")
                    .font(Theme.display(13)).foregroundStyle(Theme.inkFaint)
                if done {
                    Text(loc("تمّ وردك اليوم"))
                        .font(Theme.display(12, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.top, 2)
                }
            }
        }
        .frame(width: 210, height: 210)
        .padding(.top, 8)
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
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 52).padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).stroke(Theme.hairline))
                    .opacity(store.wirdDoneToday == 0 ? 0.5 : 1)
            }
            .pressable()
            .disabled(store.wirdDoneToday == 0)
            .accessibilityLabel(loc("تصفير ورد اليوم"))
        }
        .confirmationDialog(loc("تصفير ورد اليوم؟"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(loc("تصفير"), role: .destructive) {
                store.wirdDoneToday = 0
                Haptics.tap(enabled: store.hapticsEnabled)
            }
            Button(loc("cancel"), role: .cancel) {}
        }
    }

    private var settings: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("الإعداد"))
            SettingsCard {
                SettingsRow(icon: "target", title: loc("ورد اليوم")) {
                    HStack(spacing: 2) {
                        ForEach([5, 10, 20, 50], id: \.self) { n in
                            let on = store.wirdTarget == n
                            Button {
                                store.wirdTarget = n
                                Haptics.tap(enabled: store.hapticsEnabled)
                            } label: {
                                Text(n.counterText)
                                    .font(.system(size: 14, weight: on ? .bold : .medium, design: .rounded))
                                    .foregroundStyle(on ? Theme.ink : Theme.inkSoft)
                                    .frame(width: 36, height: 32)
                                    // المختار حدُّه بالحبر وغيره بحدٍّ شعري — كرقائق هدف المسبحة.
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                            .strokeBorder(on ? Theme.ink : Theme.hairline,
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
                SettingsRow(icon: "bell", title: loc("تذكير الورد")) {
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
                    SettingsRow(icon: "clock", title: loc("وقت التذكير")) {

                        DatePicker("", selection: reminderBinding, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                }
            }
        }
        .animation(Motion.smooth, value: store.wirdEnabled)
    }

    private var note: some View {
        // النص الشرعي بخطّ النسخ ولون الحبر (لا صبغة)، والشرح تحته بخطّ الواجهة الخافت.
        VStack(spacing: 6) {
            Text("«أحبُّ الأعمال إلى الله أدومها وإن قلّ» (متفق عليه)")
                .font(Theme.naskhFont(size: 14, scale: store.fontScale))
                .foregroundStyle(Theme.inkSoft)
            Text(loc("القليل الدائم خير من الكثير المنقطع."))
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkFaint)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}
