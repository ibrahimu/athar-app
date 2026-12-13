import SwiftUI

/// التسميع: اقرأ الآية بصوتك، ويظلّل التطبيق ما صحّ وما فاتك — بلا إنترنت حين يدعم الجهاز ذلك.
struct TasmiView: View {
    let refs: [AyahRef]
    @EnvironmentObject private var store: AtharStore
    @ObservedObject private var engine = TasmiEngine.shared
    @State private var hideText = true
    @State private var index = 0

    /// لون القسم (الحفظ): للخلفية الزخرفية ولرقاقة الرأس ونتيجة التسميع.
    private var tint: Color { Theme.accent(for: AppTab.hifz.accentKey) }
    private var current: AyahRef { refs[min(index, refs.count - 1)] }
    private var words: [String] { (Quran.text(current) ?? "").ayahWords }
    /// كلمات الآية بنصّ المجمع لترسم بخطّه كما في المصحف — كلمةً مقابل كلمة من نصّ
    /// التطبيق الذي يُطابَق عليه التسميع. فإن اختلف العدد أو حروف كلمةٍ عن مقابلها
    /// رُسمت الآية كلّها بنصّ التطبيق ونسخه، فلا تُلوَّن كلمةٌ بحال غيرها.
    private var uthmaniWords: [String]? {
        guard store.ayahFont == .uthmani,
              let whole = AyahTypography.uthmani([current], marker: false) else { return nil }
        let theirs = whole.split(separator: " ").map(String.init)
        let ours = words
        guard theirs.count == ours.count else { return nil }
        for (a, b) in zip(theirs, ours) where AyahTypography.consonants(a) != AyahTypography.consonants(b) {
            return nil
        }
        return theirs
    }
    private var states: [ArabicMatch.WordState] {
        ArabicMatch.align(target: words, spoken: engine.transcript.split(separator: " ").map(String.init))
    }
    private var score: Double { ArabicMatch.score(states) }
    private var done: Bool { !engine.listening && !engine.transcript.isEmpty }

    var body: some View {
        ZStack {
            AtharBackground(tint: tint)
            ScrollView {
                VStack(spacing: 16) {
                    header
                    ayahCard
                    controls
                    if done { result }
                    footer
                }
                .padding(.horizontal, Theme.gutter).padding(.top, 8).padding(.bottom, 32).readableWidth(560)
            }
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("التسميع"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { engine.reset(); _ = await engine.requestAuthorization() }
        .onDisappear { engine.stop() }
    }

    private var header: some View {
        AtharCard(padding: 14) {
            HStack(spacing: 12) {
                IconChip(icon: "mic.fill", tint: tint, size: .lg)
                VStack(alignment: .leading, spacing: 3) {
                    Text(loc("%1$@ · الآية %2$@", Quran.surah(current.surah)?.name ?? "", current.ayah.counterText))
                        .font(Theme.display(16, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(refs.count > 1 ? loc("%1$@ من %2$@ آيات", (index + 1).counterText, refs.count.counterText)
                                        : (engine.onDevice ? loc("التعرّف على الجهاز — بدون إنترنت") : loc("التعرّف عبر خدمة Apple")))
                        .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                // المفتاح بلا اسم مرئي كان لغزًا: تسمية صغيرة فوقه تقول ما يفعله.
                VStack(spacing: 2) {
                    Text(loc("إخفاء النص")).font(Theme.display(10)).foregroundStyle(Theme.inkFaint)
                    Toggle("", isOn: $hideText).labelsHidden()
                        .accessibilityLabel(loc("إخفاء نصّ الآية"))
                }
            }
        }
    }

    /// كلمات الآية: مخفيّة كلوحٍ صغيرة بحدٍّ متقطّع حتى تُقرأ، ثم يلوَّن حرفُها وحده
    /// (أخضر إن صحّت وأحمر إن فاتت) — بلا تعبئةٍ ملوّنة خلفها.
    private var ayahCard: some View {
        AtharCard(padding: 18) {
            let shown = uthmaniWords
            let font: Font = shown != nil
                ? .custom(AyahTypography.uthmaniFontName,
                          size: 24 * AyahTypography.uthmaniScale * CGFloat(store.mushafFontScale), relativeTo: .body)
                : Theme.dhikrFont(size: 24, scale: store.mushafFontScale)
            FlowLayout(lineSpacing: 12, wordSpacing: 6) {
                ForEach(Array((shown ?? words).enumerated()), id: \.offset) { i, w in
                    let st = i < states.count ? states[i] : .pending
                    if st == .mark {
                        // رمزٌ بلا حرف («۩») ليس كلمةً تُسمَّع: يُرسم كما في المصحف، ولا لوحَ له حين يُخفى النص.
                        if !hideText {
                            Text(w)
                                .font(font)
                                .foregroundStyle(Theme.ink)
                                .padding(.vertical, 2)
                        }
                    } else {
                        Text(w)
                            .font(font)
                            .foregroundStyle(color(for: st))
                            .opacity(hideText && st == .pending ? 0 : 1)
                            .padding(.horizontal, 3).padding(.vertical, 2)
                            .overlay {
                                if hideText && st == .pending {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(Theme.inkFaint.opacity(0.6), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                                }
                            }
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)   // FlowLayout يرصّ يدويًّا من اليمين
            .frame(maxWidth: .infinity)
        }
    }

    private func color(for s: ArabicMatch.WordState) -> Color {
        switch s { case .correct: return Theme.success; case .wrong, .missed: return Theme.danger; case .pending, .mark: return Theme.ink }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            Button {
                if engine.listening { engine.stop() } else { engine.start() }
                Haptics.tap(enabled: store.hapticsEnabled)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: engine.listening ? "stop.fill" : "mic.fill")
                    Text(engine.listening ? loc("إيقاف") : (done ? loc("أعد المحاولة") : loc("ابدأ التسميع")))
                }
                .font(Theme.display(16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .modifier(TasmiButtonLook(listening: engine.listening))
            }
            .pressable()
            // التوفّر على الجهاز شيء والإذن شيء: كان الزرّ يعمل بلا إذنٍ فيفشل صامتًا.
            .disabled(!engine.available || !engine.authorized)
            if engine.listening {
                HStack(spacing: 6) {
                    Circle().fill(Theme.danger).frame(width: 8, height: 8)
                    Text(loc("يستمع… اقرأ الآية بصوت واضح")).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                }
            }
            if let e = engine.error {
                VStack(spacing: 8) {
                    Text(e).font(Theme.display(12)).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
                    // الإذن يُعالَج من إعدادات الجهاز، فيُفتح بابُه هنا لا يُترك للبحث.
                    if !engine.authorized {
                        Button(loc("فتح الإعدادات")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(Theme.display(13, weight: .semibold))
                        .foregroundStyle(Theme.mark)
                    }
                }
            }
        }
    }

    private var result: some View {
        let pct = Int((score * 100).rounded())
        return AtharCard(padding: 16) {
            VStack(spacing: 8) {
                Text(verbatim: "\(pct.percentText)").font(.system(size: Theme.scaled(34, cap: 1.35), weight: .bold, design: Digits.design)).foregroundStyle(Theme.iconTint(tint))
                InkStroke(progress: score, weight: 2, ink: Theme.iconTint(tint))
                    .frame(maxWidth: 180)
                    .accessibilityHidden(true)
                Text(pct >= 90 ? loc("ما شاء الله — حفظ متقن") : (pct >= 60 ? loc("قريب — راجع الكلمات الحمراء") : loc("أعد الحفظ ثم سمّع مرة أخرى")))
                    .font(Theme.display(14, weight: .semibold)).foregroundStyle(Theme.ink)
                Text(engine.transcript).font(Theme.display(12)).foregroundStyle(Theme.inkFaint).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if refs.count > 1 && index < refs.count - 1 {
                    Button {
                        index += 1; engine.reset(); Haptics.done(enabled: store.hapticsEnabled)
                    } label: {
                        Text(loc("الآية التالية")).font(Theme.display(14, weight: .semibold)).frame(maxWidth: .infinity).softButton()
                    }
                    .pressable()
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var footer: some View {
        Text(loc("التعرّف تقريبي، والحكم لك ولشيخك"))
            .font(Theme.display(11)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
    }
}

/// زرّ التسميع: حبرٌ مصمت للبدء، وورقٌ بحدٍّ شعري ونصٍّ أحمر للإيقاف أثناء الاستماع —
/// بلا تدرّج ولا توهّج.
private struct TasmiButtonLook: ViewModifier {
    let listening: Bool
    func body(content: Content) -> some View {
        if listening {
            content.softButton(Theme.danger)
        } else {
            content.gradientButton()
        }
    }
}
