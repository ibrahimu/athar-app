import SwiftUI
import WidgetKit

struct TasbihView: View {
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false
    @EnvironmentObject private var store: AtharStore
    @State private var pulse = false
    @State private var bloom = false        // وميض إتمام لمرّة عند بلوغ الهدف
    @State private var bloomToken = 0        // يُجدّد الوميض في كل بلوغ
    @State private var confirmReset = false  // تأكيد التصفير قبل محو العدّ

    /// عبارات المسبحة نصٌّ شرعيّ: تُستخرج من adhkar.json بمعرّفاتها ولا تُكتب في
    /// السويفت ولا تمرّ بـ loc — الذكر لا يُترجم ولا يُنسخ. وقد افترقت نظيرةُ هذه
    /// القائمة على الساعة عن الملف حين نُسخت هناك، والمعرّف يجمعهما على أصل واحد.
    static let phraseIds = ["t01", "t02", "t03", "t04", "p01", "t07", "sl02", "m17"]
    static let phrases: [String] = TasbihView.phraseIds.compactMap { id in
        AdhkarLibrary.allItems.first { $0.id == id }?.text
    }
    private let targets = [33, 100, 500, 1000]

    private var progress: Double {
        Double(store.tasbihCount % store.tasbihTarget) / Double(store.tasbihTarget)
    }
    private var rounds: Int { store.tasbihCount / store.tasbihTarget }

    var body: some View {
        MaybeStack(embedded: embedded) {
            ZStack {
                AtharBackground(tint: Theme.accent, secondary: Theme.gold)

                VStack(spacing: Theme.Space.xl) {
                    phrasePicker.appearStagger(0)
                    Spacer(minLength: 0)
                    counter.appearStagger(1)
                    Spacer(minLength: 0)
                    targetPicker.appearStagger(2)
                    controls.appearStagger(3)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 12)
                .readableWidth(560)
            }
            .contentShape(Rectangle())
            .onTapGesture { if store.countTapArea == .screen { increment() } }
            .navigationTitle(loc("المسبحة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        TasbihStatsView()
                    } label: {
                        Image(systemName: "chart.bar.xaxis")
                    }
                    .accessibilityLabel(loc("إحصاء التسبيح"))
                }
            }
        }
    }

    private var phrasePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Self.phrases, id: \.self) { phrase in
                    let selected = store.tasbihPhrase == phrase
                    Button {
                        store.tasbihPhrase = phrase
                        Haptics.tap(enabled: store.hapticsEnabled)
                    } label: {
                        Text(phrase)
                            .font(Theme.dhikrFont(size: 15))
                            .foregroundStyle(selected ? Theme.onAccent : Theme.inkSoft)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(
                                Capsule().fill(selected ? Theme.accentGradient : Theme.surfaceGradient)
                            )
                            .overlay(Capsule().strokeBorder(selected ? Color.clear : Theme.hairline, lineWidth: 0.5))
                            .shadow(color: selected ? Theme.accent.opacity(0.25) : .clear, radius: 6, y: 3)
                    }
                    .buttonStyle(.plain)
                    // الرقاقة نحو ٣٩ نقطة بحشوتها؛ تُرفع منطقة لمسها إلى ٤٤ والكبسولة على حالها.
                    .tapTarget()
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 4)
        }
        // ظلّ الرقاقة المختارة أطول من حشوة الصف؛ بلا القصّ لا يُبتر مستطيلًا خلفها.
        .scrollClipDisabled()
        .padding(.top, 6)
    }

    private var counter: some View {
        Button(action: increment) {
            ZStack {
                // هالة ناعمة تنبض مع كل ضغطة
                Circle()
                    .fill(Theme.accent.opacity(0.06))
                    .scaleEffect(pulse ? 1.06 : 1)

                // مكافأة هادئة عند بلوغ الهدف — تظهر وتتلاشى مرّة واحدة
                if bloom {
                    CompletionBloom(tint: Theme.accent)
                        .id(bloomToken)
                }

                // حلقة العدّ: قوس متدرّج يتوهّج كلما اقترب الإتمام
                ProgressRing(progress: progress, color: Theme.accent,
                             lineWidth: 14, gradient: true, glow: true)
                    .padding(16)

                // نجمة ثمانية باهتة جدًا خلف الرقم — نسيج زخرفي لا ينافس
                EightPointStar(innerRatio: 0.68)
                    .fill(Theme.accent.opacity(0.025))
                    .frame(width: 128, height: 128)

                VStack(spacing: Theme.Space.sm) {
                    // النص الشرعي — حبريّ مهيب بخطّ النسخ، لا صبغة عليه
                    Text(store.tasbihPhrase)
                        .font(Theme.dhikrFont(size: 19))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 34)
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)

                    // الرقم «جوهرة»: تعبئة متدرّجة بلون القسم
                    Text((store.tasbihCount % store.tasbihTarget).counterText)
                        .font(.system(size: 68, weight: .bold, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.7)],
                                                        startPoint: .top, endPoint: .bottom))
                        .contentTransition(.numericText())

                    Text(loc("الهدف %1$@", store.tasbihTarget.counterText))
                        .font(Theme.display(13))
                        .foregroundStyle(Theme.inkFaint)
                }
                // الدائرة مسقوفة بـ٣٠٠ نقطة، فلو كبر نصّها مع أحجام الإتاحة الكبرى لغطّى
                // الحلقة والرقائق حولها. شريط العبارات فوقها يبقى بحجمه الكامل للقراءة.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .frame(maxWidth: 300, maxHeight: 300)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        // من دون هذه، يُدمج ما في الدائرة فيُقرأ «العبارة، رقم، الهدف 33» بلا رابط
        // بينها. الذكر هو الاسم، والعدّ قيمةٌ تُحدَّث وحدها في كل ضغطة.
        .accessibilityLabel(store.tasbihPhrase)
        .accessibilityValue(loc("%1$@ من %2$@",
                                (store.tasbihCount % store.tasbihTarget).counterText,
                                store.tasbihTarget.counterText))
        .accessibilityHint(loc("اضغط مرّتين للعدّ"))
    }

    private var targetPicker: some View {
        HStack(spacing: 8) {
            ForEach(targets, id: \.self) { target in
                let selected = store.tasbihTarget == target
                Button {
                    // العدّاد تراكميّ، والأشواط والرقم المعروض مشتقّان منه بالقسمة
                    // والباقي. فلو غيّرنا الهدف وحده لأُعيدت كتابة ما مضى: شوط تامّ
                    // يختفي والرقم يقفز. لذا نُرحّل الأشواط وبقيّة الشوط إلى الهدف الجديد.
                    let done = store.tasbihCount / store.tasbihTarget
                    let rest = store.tasbihCount % store.tasbihTarget
                    store.tasbihTarget = target
                    store.tasbihCount = done * target + min(rest, target - 1)
                    Haptics.tap(enabled: store.hapticsEnabled)
                } label: {
                    Text(target.counterText)
                        .font(Theme.display(14, weight: .semibold))
                        .foregroundStyle(selected ? Theme.onAccent : Theme.inkSoft)
                        .frame(maxWidth: .infinity, minHeight: 44)   // هدف لمس لا يقلّ عن ٤٤ نقطة
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .fill(selected ? Theme.accentGradient : Theme.surfaceGradient))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(selected ? Color.clear : Theme.hairline, lineWidth: 0.5))
                        .shadow(color: selected ? Theme.accent.opacity(0.22) : .clear, radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc("الهدف %1$@", target.counterText))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    /// شريطٌ واحد: الأشواط قراءةً في أوّله والتصفير زرًّا صغيرًا في آخره. كانا نصفين
    /// متقابلين فبدت «الأشواط 0» معلّقةً وحدها قبالة زرٍّ عريض.
    private var controls: some View {
        HStack(spacing: Theme.Space.md) {
            // قراءة لا زرّ: نصّ هادئ بعنوان خافت، لا قرص مصبوغ يحاكي «تصفير» فيبدو زرًّا.
            HStack(spacing: 6) {
                Text(loc("الأشواط"))
                    .font(Theme.display(13))
                    .foregroundStyle(Theme.inkFaint)
                Text(rounds.counterText)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .contentTransition(.numericText())
            }

            Spacer(minLength: 0)

            Button {
                // التصفير يمحو العدّ التراكمي والأشواط بلا رجعة، فيُؤكَّد كسائر المسح في
                // التطبيق بدل ضغطة واحدة — ولا شيء يُؤكَّد على عدّاد فارغ.
                guard store.tasbihCount > 0 else { return }
                confirmReset = true
            } label: {
                Label(loc("تصفير"), systemImage: "arrow.counterclockwise")
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)   // هدف لمس لا يقلّ عن ٤٤ نقطة
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.18), lineWidth: 0.5))
            }
            .pressable()
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        // نصف قطر الشريط يحيط بكبسولة الزرّ (٢٢ + ٦ حشوة) فيتوازى الانحناءان.
        .background(CardSurface(radius: Theme.Radius.xl))
        .confirmationDialog(loc("تصفير العدّاد؟"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(loc("تصفير"), role: .destructive) {
                store.tasbihCount = 0
                Haptics.tap(enabled: store.hapticsEnabled)
                WidgetCenter.shared.reloadAllTimelines()
            }
            Button(loc("cancel"), role: .cancel) {}
        } message: {
            Text(loc("سيُصفَّر العدّ وتُمحى الأشواط كلّها، ولا يمكن استرجاعها."))
        }
    }

    private func increment() {
        store.tasbihCount += 1; store.noteDhikr(); store.noteTasbihHour()
        store.totalDhikrCount += 1
        store.touchStreak()

        withAnimation(Motion.press) { pulse = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.instant) {
            withAnimation(.smooth(duration: Motion.exit)) { pulse = false }
        }

        if store.tasbihCount % store.tasbihTarget == 0 {
            Haptics.done(enabled: store.hapticsEnabled)
            WidgetCenter.shared.reloadAllTimelines()
            // بلوغ الهدف يُعلَن كما يُعلمه الاهتزاز والوميض: القيمة وحدها تعود إلى
            // الصفر فلا يُدرك السامعُ أنه أتمّ شوطًا، بل يحسبه عدًّا ضاع.
            AccessibilityNotification.Announcement(
                loc("بلغتَ الهدف %1$@ — الأشواط %2$@",
                    store.tasbihTarget.counterText, rounds.counterText)
            ).post()
            // مكافأة الإتمام: وميض واحد يزهر ثم يتلاشى
            bloomToken += 1
            bloom = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                bloom = false
            }
        } else {
            Haptics.step(enabled: store.hapticsEnabled)
        }
    }
}
