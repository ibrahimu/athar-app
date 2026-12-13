import SwiftUI
import WidgetKit

struct TasbihView: View {
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false
    @EnvironmentObject private var store: AtharStore
    /// يُجدّد تشرّب الحبر في كل بلوغٍ للهدف؛ صفرٌ: لم يُبلغ في هذه الزيارة فيُرسم الأثر ساكنًا.
    @State private var soakToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
            // تغيّر الهدف يُرحّل العدّ، فقد يبقى «تامًّا» — يُرسم أثره ساكنًا ولا يُعاد تشرّبه.
            .onChange(of: store.tasbihTarget) { soakToken = 0 }
            .navigationTitle(loc("المسبحة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        TasbihStatsView()
                    } label: {
                        Image(systemName: "circle.dotted")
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
                            .foregroundStyle(selected ? Theme.ink : Theme.inkSoft)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Capsule().fill(Theme.surface))
                            .overlay(Capsule().strokeBorder(selected ? Theme.ink : Theme.hairline,
                                                            lineWidth: selected ? 1 : 0.5))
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
        .scrollClipDisabled()
        .padding(.top, 6)
    }

    private var counter: some View {
        let count = store.tasbihCount % store.tasbihTarget
        let completed = store.tasbihCount > 0 && count == 0
        return Button(action: increment) {
            ZStack {
                // التقدّم نحو الهدف: خطّ حبرٍ رفيع على دائرةٍ باهتة، يبدأ من أعلاها.
                InkCircle(progress: progress)
                    .padding(8)
                    // الإتمام: يتشرّب الحبر عند رأس الدائرة مرّةً ويبقى أثره حتى العدّة التالية.
                    .overlay {
                        if completed {
                            InkSoak(tint: Theme.ink, origin: UnitPoint(x: 0.5, y: 0),
                                    mark: 6, ring: 16, spread: 72,
                                    animated: soakToken > 0)
                                .id(soakToken)
                        }
                    }

                VStack(spacing: Theme.Space.md) {
                    // النص الشرعي بخطّ النسخ، حبرًا بلا صبغة.
                    Text(store.tasbihPhrase)
                        .font(Theme.dhikrFont(size: 19))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        // حشوةٌ أوسع وتصغيرٌ أعمق: الذكر الطويل لا يمسّ الحلقة ولو على iPhone SE.
                        .padding(.horizontal, 48)
                        .lineLimit(3)
                        .minimumScaleFactor(0.55)

                    Text(count.counterText)
                        .font(Theme.display(72, weight: .bold, cap: 1.2))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    Text(loc("من %1$@", store.tasbihTarget.counterText))
                        .font(Theme.display(13, weight: .regular))
                        .foregroundStyle(Theme.inkFaint)
                }
                // الدائرة مسقوفة بـ٣٠٠ نقطة، فلو كبر نصّها مع أحجام الإتاحة الكبرى لغطّى
                // الحلقة والرقائق حولها. شريط العبارات فوقها يبقى بحجمه الكامل للقراءة.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .frame(maxWidth: 300, maxHeight: 300)
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        // من دون هذه، يُدمج ما في الدائرة فيُقرأ «العبارة، رقم، الهدف 33» بلا رابط
        // بينها. الذكر هو الاسم، والعدّ قيمةٌ تُحدَّث وحدها في كل ضغطة.
        .accessibilityLabel(store.tasbihPhrase)
        .accessibilityValue(loc("%1$@ من %2$@",
                                count.counterText,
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
                        .font(Theme.display(14, weight: selected ? .bold : .medium))
                        .foregroundStyle(selected ? Theme.ink : Theme.inkSoft)
                        .frame(maxWidth: .infinity, minHeight: 44)   // هدف لمس لا يقلّ عن ٤٤ نقطة
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .fill(Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(selected ? Theme.ink : Theme.hairline,
                                          lineWidth: selected ? 1 : 0.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc("الهدف %1$@", target.counterText))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    /// سطرٌ واحد تحت شعرة: الأشواط قراءةً في أوّله، والتصفير نصًّا هادئًا في آخره.
    private var controls: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
            HStack(spacing: Theme.Space.md) {
                HStack(spacing: 6) {
                    Text(loc("الأشواط"))
                        .font(Theme.display(13))
                        .foregroundStyle(Theme.inkFaint)
                    Text(rounds.counterText)
                        .font(Theme.display(17, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)

                Button {
                    // التصفير يمحو العدّ التراكمي والأشواط بلا رجعة، فيُؤكَّد كسائر المسح في
                    // التطبيق بدل ضغطة واحدة — ولا شيء يُؤكَّد على عدّاد فارغ.
                    guard store.tasbihCount > 0 else { return }
                    confirmReset = true
                } label: {
                    Label(loc("تصفير"), systemImage: "arrow.counterclockwise")
                        .font(Theme.display(14, weight: .medium))
                        .foregroundStyle(store.tasbihCount > 0 ? Theme.inkSoft : Theme.inkFaint)
                        .frame(minHeight: 44)   // هدف لمس لا يقلّ عن ٤٤ نقطة
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)
        }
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

        if store.tasbihCount % store.tasbihTarget == 0 {
            Haptics.done(enabled: store.hapticsEnabled)
            WidgetCenter.shared.reloadAllTimelines()
            // بلوغ الهدف يُعلَن كما يُعلمه الاهتزاز والوميض: القيمة وحدها تعود إلى
            // الصفر فلا يُدرك السامعُ أنه أتمّ شوطًا، بل يحسبه عدًّا ضاع.
            AccessibilityNotification.Announcement(
                loc("بلغتَ الهدف %1$@ — الأشواط %2$@",
                    store.tasbihTarget.counterText, rounds.counterText)
            ).post()
            // الإتمام: يتشرّب الحبر عند رأس الدائرة، ويبقى أثره حتى العدّة التالية.
            soakToken += 1
        } else {
            Haptics.step(enabled: store.hapticsEnabled)
        }
    }
}

// MARK: - دائرة الحبر

/// التقدّم نحو الهدف: دائرةٌ باهتة رفيعة، ويُحبَّر منها من أعلاها بقدر ما عُدّ، وفي
/// رأس الحبر نقطةٌ صغيرة. مسطّحة: لا تدرّج ولا وهج.
private struct InkCircle: View {
    let progress: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = min(1, max(0, progress))
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            let r = side / 2
            let a = (p * 2 * .pi) - .pi / 2
            ZStack {
                Circle()
                    .stroke(Theme.inkFaint.opacity(0.3), lineWidth: 1)
                Circle()
                    .trim(from: 0, to: p)
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if p > 0 {
                    Circle().fill(Theme.ink)
                        .frame(width: 6, height: 6)
                        .position(x: side / 2 + r * CGFloat(cos(a)), y: side / 2 + r * CGFloat(sin(a)))
                }
            }
            .frame(width: side, height: side)
            // `position` تنقلب في العربية والقوس لا ينقلب، فتقع النقطة في غير رأس الحبر.
            // الحلقة كلّها تُرسم يسارًا فيلتقيان، والتقدّم مع عقارب الساعة على حاله.
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: progress)
        .accessibilityHidden(true)
    }
}
