import SwiftUI
import StoreKit
import WidgetKit

/// The reading screen: one dhikr at a time, tap anywhere to count down.
struct DhikrSessionView: View {
    let category: DhikrCategory
    /// ذكرٌ يُفتح عليه الباب — من نتيجة بحثٍ ضُغطت. لا شيء افتراضًا: يُستأنف الموضع.
    var startAt: String? = nil
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview

    @State private var index = 0
    @ObservedObject private var ayahAudio = AyahAudio.shared
    @ObservedObject private var recorded = DhikrAudio.shared
    /// ما بقي من تكرار التلاوة القرآنية — العدّ يقع عند تمام المقطع لا عند كل آية.
    @State private var recitingLeft = 0
    /// آخر آيةٍ في ما نتلوه: الإيقاف يُقارَن بها لا بالذكر الحاليّ الذي قد يكون تغيّر.
    @State private var recitingEnd: AyahRef?
    /// تعذّرت التلاوة (المقطع يُجلب من الشبكة ولا يُنزَّل) — تُقال ولا تُبتلع.
    @State private var recitationFailed = false
    @State private var confirmReset = false
    @State private var remaining: [String: Int] = [:]
    @State private var showCompletion = false
    /// الذكر المفتوح في مصمّم بطاقة الصورة، وبطاقة المحفظة المعروضة — كلاهما يُبنى
    /// من المعرّف لا من نصّ يُعاد كتابته هنا.
    @State private var designing: Phrase?
    @State private var walletPreview: WalletCard?
    /// ورقة الإتمام لم تكن «حاجزة» لقارئ الشاشة: التركيز يبقى على زرّ العدّ خلفها.
    @AccessibilityFocusState private var focusDone: Bool
    /// يزيد عند تمام عدّ الذكر الحاضر فيتشرّب الحبر مرّةً عند رأس الدائرة.
    @State private var soakToken = 0
    /// انتقالٌ مؤجَّل ينتظر تشرّب الحبر: تُهمل النقرات خلاله فلا تقطع التشرّب ولا تقفز ذكرًا.
    @State private var pendingAdvance = false
    /// الذكر الذي تمّ عدّه للتوّ — وحده يتحرّك حبره، وما تمّ قبلُ يُرسم أثرُه ساكنًا.
    @State private var soakedId: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var direction: LayoutDirection {
        AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection
    }
    // حارس ضدّ فهرس سالب لو كانت الفئة فارغة (غير ممكن ببيانات مُدرجة، لكن احتياطًا).
    private var current: Dhikr { category.items[max(0, min(index, category.items.count - 1))] }
    private var left: Int { remaining[current.id] ?? current.count }

    private var overallProgress: Double {
        let total = category.totalRepetitions
        guard total > 0 else { return 0 }
        let doneCount = category.items.reduce(0) { acc, item in
            acc + (item.count - (remaining[item.id] ?? item.count))
        }
        return Double(doneCount) / Double(total)
    }

    var body: some View {
        ZStack {
            AtharBackground()

            VStack(spacing: 0) {
                progressBar

                TabView(selection: $index) {
                    ForEach(Array(category.items.enumerated()), id: \.element.id) { i, dhikr in
                        dhikrPage(dhikr)
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                // الأذكار عربية دائمًا، فسحب الصفحات يبقى RTL (التالي يسارًا)
                // مهما كانت لغة الواجهة.
                .environment(\.layoutDirection, .rightToLeft)

                bottomBar
            }
            // خلف ورقة الإتمام تبقى الصفحة في شجرة الإتاحة، فتُحجب عن VoiceOver ما دامت الورقة ظاهرة.
            .accessibilityHidden(showCompletion)
        }
        // ملاحظة مستخدم: الدائرة وحدها تُلزم بمدّ الإبهام إلى أسفل الشاشة.
        .contentShape(Rectangle())
        .onTapGesture { if store.countTapArea == .screen { step() } }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onDisappear { stopSound() }
        .onChange(of: ayahAudio.isActive) { _, on in if !on { recitingLeft = 0 } }
        .confirmationDialog(loc("إعادة عدّ هذا القسم؟"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(loc("إعادة العدّ"), role: .destructive) { resetCounts() }
            Button(loc("cancel"), role: .cancel) {}
        } message: {
            Text(loc("يُصفَّر عدّ اليوم في هذا القسم فقط، ولا تتأثر إحصاءاتك ولا أيامك المتتالية."))
        }
        // تلاوة الآيات تُجلب من الشبكة ولا تُنزَّل، فالفشل واردٌ ويُقال بدل أن يُبتلع.
        .alert(loc("تعذّر تشغيل التلاوة"), isPresented: $recitationFailed) {
            Button(loc("حسنًا"), role: .cancel) {}
        } message: {
            Text(loc("تلاوة الآيات تحتاج اتصالًا بالإنترنت. يمكنك متابعة العدّ بالضغط."))
        }
        .toolbar {
            // قراءة الذكر بصوت الجهاز وعدّه تلقائيًّا — لمن يداه مشغولتان.
            // لا يُعرض إلا حيث خلفه صوتُ إنسان: تسجيلٌ أو تلاوة. وما لا صوت له فلا زرّ
            // له — وعرضُ زرٍّ ينطق بصوت آلةٍ خشن أسوأ من ألّا يكون.
            if hasHumanVoice {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        if sounding { stopSound() } else { startSound() }
                    } label: { Image(systemName: sounding ? "speaker.slash.fill" : "speaker.wave.2.fill") }
                    .accessibilityLabel(sounding ? loc("إيقاف الصوت") : loc("تلاوة الذكر مع العدّ"))
                }
            }
            // أزرار الشاشات المدفوعة تأتي في الطرف الأخير، بعيدًا عن سهم الرجوع.
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    // جهد اليوم كلّه يذهب بلمسة، وسائر التصفير في التطبيق يُستأذن قبله.
                Button(loc("إعادة العدّ"), systemImage: "arrow.counterclockwise") { confirmReset = true }
                    ShareLink(item: shareText) { Label(loc("مشاركة الذكر"), systemImage: "square.and.arrow.up") }
                    Button(loc("بطاقة صورة"), systemImage: "photo") { designing = dhikrPhrase }
                    // البطاقة الموقَّعة موجودة في قسم المحفظة؛ نقرّبها إلى الذكر الذي يُقرأ
                    // الآن بدل أن يبحث عنها بين خمسٍ وستين بطاقة.
                    if let card = walletCard {
                        Button(loc("أضف إلى المحفظة"), systemImage: "wallet.pass") { walletPreview = card }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(loc("المزيد"))
            }
        }
        .onAppear(perform: seed)
        // السحب يغيّر الصفحة دون عدّ، فنحفظ الموضع أيضًا ليعود المستخدم حيث ترك.
        .onChange(of: index) { _, _ in saveSession(); stopSound(); soakedId = nil; pendingAdvance = false }   // لا يُكمل قراءة الذكر السابق على عدّ اللاحق
        .overlay { if showCompletion { completionOverlay } }
        .animation(Motion.smooth, value: showCompletion)
        .sheet(item: $designing) { phrase in
            StoryDesignerView(phrase: phrase)
                .atharSheetChrome()
                .environment(\.layoutDirection, direction)
        }
        .sheet(item: $walletPreview) { card in
            WalletCardPreview(card: card)
                .atharSheetChrome()
                .presentationDetents([.large])
                .environment(\.layoutDirection, direction)
        }
    }

    // MARK: Pieces

    private var progressBar: some View {
        VStack(spacing: 8) {
            // ما قيل من الباب خطُّ حبرٍ رفيع بلون الطابع: ما مضى مُشبَع، وما بقي باهت.
            InkStroke(progress: overallProgress, weight: 1.5, ink: Theme.mark)

            // الرقمان يقيسان شيئين لا شيئًا واحدًا: الأيسرُ موضعُك من الأذكار، والأيمنُ
            // ما قلتَه من مجموع التكرار — وذكرٌ يُقال مئةً ليس كذكرٍ يُقال مرّة. فكانا
            // بلا اسمٍ يُقرآن جملةً واحدة متناقضة («٨ من ٢٥» و«٣٪»)، فسُمّي كلٌّ بما يقيس.
            HStack {
                Text(loc("الذكر %1$@ من %2$@", (index + 1).counterText, category.items.count.counterText))
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Text(loc("%1$@ من التكرار", Int(overallProgress * 100).percentText))
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 8)
        .readableWidth(720)
    }

    /// آيات الذكر إن كان آياتٍ تامّة و«خط الآيات» عثمانيٌّ حاضر — وإلا nil فيُعرض بنصّه كما هو.
    private func uthmaniPassage(_ dhikr: Dhikr) -> DhikrPassage? {
        guard store.ayahFont == .uthmani,
              let passage = DhikrPassage.resolve(category: category.id, dhikr: dhikr),
              AyahTypography.uthmani(passage.refs) != nil,
              passage.lead != .basmala || AyahTypography.uthmaniBasmala != nil else { return nil }
        return passage
    }

    /// الذكر القرآني بخط المصحف: الاستعاذة بالنسخ كما وردت، والبسملة والآيات بنصّ المجمع.
    private func ayatText(_ passage: DhikrPassage) -> some View {
        VStack(spacing: 14) {
            switch passage.lead {
            case .none:
                EmptyView()
            case .basmala:
                if let basmala = AyahTypography.uthmaniBasmala {
                    Text(basmala)
                        .font(.custom(AyahTypography.uthmaniFontName,
                                      size: 22 * AyahTypography.uthmaniScale * store.fontScale, relativeTo: .body))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityLabel(Quran.basmalah)
                }
            case .text(let lead):
                Text(lead)
                    .font(Theme.dhikrFont(size: 20, scale: store.fontScale))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
            }
            AyahText(refs: passage.refs, size: 22, scale: store.fontScale)
        }
        .frame(maxWidth: .infinity)
    }

    private func dhikrPage(_ dhikr: Dhikr) -> some View {
        // ارتفاع أدنى لا ثابت: الذكر القصير يبقى في الوسط، والطويل (آية الكرسي
        // وأذكار النوم) يمتدّ فيتحرّك التمرير بدل أن يُبتر نصفه بلا أيّ إشارة.
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    AtharCard(padding: 22) {
                        VStack(alignment: .leading, spacing: 18) {
                            if let passage = uthmaniPassage(dhikr) {
                                ayatText(passage)
                            } else {
                                Text(dhikr.text)
                                    .font(Theme.dhikrFont(size: 22, scale: store.fontScale))
                                    .foregroundStyle(Theme.ink)
                                    .lineSpacing(14)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity)
                            }

                            if dhikr.hasReference {
                                // العزو سطرٌ خافت تحت خطٍّ قصير، لا رقاقةٌ ملوّنة تنافس النصّ.
                                VStack(spacing: 10) {
                                    // الخطّ القصير بلون الطابع، كما فوق الاسم في «الأسماء» و«السنن».
                                    Rectangle().fill(Theme.mark)
                                        .frame(width: 24, height: 1.5)
                                        .accessibilityHidden(true)
                                    Text(Attribution.wrapped(dhikr.reference).localizedDigits)
                                        .font(Theme.display(12, weight: .medium))
                                        .foregroundStyle(Theme.inkFaint)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }

                    if dhikr.hasVirtue {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "sparkle")
                                .font(.system(size: Theme.scaled(12), weight: .semibold))
                                .foregroundStyle(Theme.mark)
                                .accessibilityHidden(true)
                                .padding(.top, 3)
                            Text(dhikr.virtue)
                                .font(Theme.display(13))
                                .foregroundStyle(Theme.inkSoft)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
                .readableWidth(720)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 14) {
            Button(action: step) {
                // كعدّاد المسبحة (InkCircle نفسها): دائرةٌ رفيعة يُحبَّر منها بلون الطابع من
                // أعلاها بقدر ما عُدّ، والرقم حبرٌ على الورق، وعند تمام الذكر يتشرّب الحبر عند
                // رأسها ويبقى أثره.
                ZStack {
                    InkCircle(progress: 1 - Double(left) / Double(max(1, current.count)), dotSize: 5)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if left == 0 {
                                InkSoak(tint: Theme.mark, origin: UnitPoint(x: 0.5, y: 0),
                                        mark: 5, ring: 13, spread: 44,
                                        animated: soakedId == current.id)
                                    .id("\(current.id)-\(soakToken)")
                            }
                        }
                        .padding(4)
                    VStack(spacing: 0) {
                        Text(left.counterText)
                            .font(Theme.display(34, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .monospacedDigit()
                            .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                        if current.count > 1 {
                            Text(loc("من %1$@", current.count.counterText))
                                .font(Theme.display(11))
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
                .frame(width: 108, height: 108)
                .background(Circle().fill(Theme.surface))
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(loc("العدّ"))
            .accessibilityValue(loc("بقي %1$@ من %2$@", left.counterText, current.count.counterText))
            .accessibilityHint(loc("اضغط مرّتين للعدّ"))

            // لو تخطّى المستخدم أذكارًا بالسحب ثم فرغ عدّ الأخير، لا «تالٍ» يسحب
            // إليه — فندلّه على ما بقي. أمّا تلميحات «اضغط للعدّ» الثابتة فحُذفت حشوًا.
            if left == 0, isLastPageWithUnfinished {
                Text(store.countTapArea == .screen
                     ? loc("بقيت أذكار لم تكتمل — اضغط أي مكان للرجوع إليها")
                     : loc("بقيت أذكار لم تكتمل — اضغط الدائرة للرجوع إليها"))
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .padding(.bottom, 18)
        .padding(.top, 6)
    }

    private var completionOverlay: some View {
        ZStack {
            // ورقٌ مصمت شبه معتم بدل الضباب: لا تمويه في لغة الحبر.
            Theme.canvasGradient.opacity(0.94).ignoresSafeArea()
            VStack(spacing: 18) {
                // الإتمام حبرٌ يتشرّب في الورق ويبقى أثره: حلقة جفافٍ رفيعة وعلامةٌ بلون الطابع.
                ZStack {
                    InkSoak(tint: Theme.mark, mark: 0, ring: 84, spread: 140)
                    Image(systemName: "checkmark")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(Theme.mark)
                        .accessibilityHidden(true)
                }
                .frame(width: 150, height: 150)
                Text(loc("تقبّل الله منك"))
                    .font(Theme.display(26, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityFocused($focusDone)
                Text(loc("أتممت %1$@", category.title))
                    .font(Theme.display(15))
                    .foregroundStyle(Theme.inkSoft)

                VStack(spacing: 10) {
                    Button {
                        showCompletion = false
                        dismiss()
                    } label: {
                        Text(loc("تم"))
                            .font(Theme.display(16, weight: .semibold))
                            .gradientButton()
                    }
                    .pressable()
                    Button {
                        resetCounts()
                        showCompletion = false
                    } label: {
                        Text(loc("إعادة"))
                            .font(Theme.display(15, weight: .medium))
                            .softButton()
                    }
                    .pressable()
                }
                .padding(.top, 6)
            }
            .padding(28)
            .background(CardSurface(radius: Theme.Radius.xl))
            .padding(36)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
        }
        // ورقة حاجزة: قارئ الشاشة يبقى داخلها ولا يصل إلى زرّ العدّ خلفها.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    // MARK: Logic

    private func seed() {
        guard remaining.isEmpty else { return }
        // نستعيد عدّ اليوم إن وُجد: مَن بلغ ٣٤٠ من ٣٦٧ ثم خرج لا يُطالَب بالبدء من الصفر.
        let restored = restoreSession()
        if !restored {
            remaining = Dictionary(uniqueKeysWithValues: category.items.map { ($0.id, $0.count) })
        }
        // ومن جاء من نتيجة بحثٍ ضغطها، يُفتح له الذكرُ الذي ضغطه لا موضعُ أمسِ:
        // كان يرى نصّ ذكرٍ في البطاقة ويُفتح له غيرُه.
        if let startAt, let i = category.items.firstIndex(where: { $0.id == startAt }) {
            index = i
        }
    }

    // MARK: الصوت — القرآن يُتلى، وسواه يُنطَق

    /// موضع الذكر من المصحف إن كان قرآنًا (مستخرَجٌ من عزو الدليل).
    private var quranRange: AyahRange? {
        DhikrRecitation.range(category: category.id, dhikr: current.id)
    }

    /// من حال المشغّل لا من العدّاد وحده: إيقافه من شاشة القفل أو الإذاعة يمحو نداء
    /// الختام فيبقى العدّاد معلّقًا وزرّ «الإيقاف» قائمًا.
    private var sounding: Bool { (recitingLeft > 0 && ayahAudio.isActive) || recorded.playing }

    /// أصوات الأذكار المسجَّلة لم تُنجَز بعد، والنطق المركَّب لا يليق بذكرٍ يُتعبَّد به —
    /// فيُخفى الزرّ إلا حيث يوجد تسجيلٌ في الحزمة أو تلاوةٌ لقرآن. ومتى أُضيفت
    /// التسجيلات عاد الزرّ من نفسه بلا تعديل، فالشرط هو وجود الملف.
    private var hasHumanVoice: Bool { hasRecording || quranRange != nil }

    /// أفضل ما يُسمع به هذا الذكر: تسجيلٌ إن وُجد، فتلاوةٌ إن كان قرآنًا، فنطقٌ أخيرًا.
    private var hasRecording: Bool { DhikrAudio.has(category: category.id, dhikr: current.id) }

    /// صوتُ آلةٍ يقرأ القرآن نشاز، فما كان قرآنًا يُتلى بصوت قارئٍ من محرّك التلاوة
    /// نفسه الذي في المصحف، وما سواه يبقى على النطق. والعدّ في الحالين عند التمام.
    private func startSound() {
        stopSound()
        // تسجيلُ قارئٍ أولى من كل تركيب، فإن وُجد فهو المقدَّم على ما سواه.
        if hasRecording {
            recorded.start(category: category.id, dhikr: current.id, times: max(1, left)) { step() }
            return
        }
        guard let range = quranRange else { return }
        recitingLeft = max(1, left)
        reciteOnce(range)
    }

    private func reciteOnce(_ range: AyahRange) {
        // تكرار الآية تفضيلٌ محفوظ للقارئ يضبطه في المصحف للحفظ — فلا تمسّه جلسةُ
        // الأذكار: تكرارها للجلسة وحدها لا يُكتب، فلا يضيع الضبط إن قُتل التطبيق.
        ayahAudio.sessionRepeat = 1
        ayahAudio.stopAt = range.last
        recitingEnd = range.last
        ayahAudio.play(from: range.first, onAdvance: nil) {
            // يُنادى عند تمام المقطع وعند تعذّره جميعًا. فإن تعذّر لم يُعدّ شيء،
            // ولم تبقَ الجلسة معلّقة على آيةٍ لا تُقرأ بلا خبر.
            if ayahAudio.failed {
                recitingLeft = 0
                recitationFailed = true
                return
            }
            step()
            recitingLeft = max(0, recitingLeft - 1)
            if recitingLeft > 0 { reciteOnce(range) }
        }
    }

    private func stopSound() {
        recorded.stop()
        if recitingLeft > 0 {
            recitingLeft = 0
            // لا نُسكت تلاوةً بدأت بعدنا من مكانٍ آخر.
            if let end = recitingEnd, ayahAudio.stopAt == end { ayahAudio.stop() }
        }
        ayahAudio.sessionRepeat = nil
    }

    private func step() {
        guard !pendingAdvance else { return }
        guard left > 0 else {
            advance()
            return
        }
        remaining[current.id] = left - 1
        store.totalDhikrCount += 1
        store.noteDhikr()
        store.touchStreak()
        saveSession()

        if remaining[current.id] == 0 {
            Haptics.done(enabled: store.hapticsEnabled)
            soakedId = current.id
            soakToken += 1
            if isCategoryComplete {
                store.markCompleted(categoryId: category.id)
                WidgetCenter.shared.reloadAllTimelines()
                showCompletion = true
                // أذكار الصباح والمساء كاملةً لحظةُ إنجاز: يُطلب التقييم بعد استقرار ورقة الإتمام.
                if category.id == "morning" || category.id == "evening" {
                    ReviewPrompt.request(.adhkarSession, using: requestReview)
                }
                // يُنقل تركيز VoiceOver بعد أن تُبنى الورقة، لا في اللحظة نفسها.
                DispatchQueue.main.async { focusDone = true }
            } else {
                // نلتقط الصفحة التي أُجّل الانتقال منها: لو سحب المستخدم خلال
                // التأجيل لقفز فوق ذكر كامل ولم يُعدّ أبدًا.
                // ويُنتظر تشرّب الحبر كلّه (انتشارٌ ثم جفاف) قبل الانتقال، فلا يُقطع في
                // منتصفه؛ ومع «تقليل الحركة» يظهر الأثر فورًا فيكفي ثلث الثانية.
                let from = index
                pendingAdvance = true
                DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.35 : Self.soakDuration)) {
                    guard index == from else { return }
                    pendingAdvance = false
                    advance()
                }
            }
        } else {
            Haptics.step(enabled: store.hapticsEnabled)
        }
    }

    /// مدّة تشرّب الحبر في InkSoak: انتشار ٠٫٤٥ ثم جفاف ٠٫٦، وهامشٌ يسير بعدهما.
    private static let soakDuration: Double = 0.45 + 0.6 + 0.05

    private var isCategoryComplete: Bool {
        category.items.allSatisfy { (remaining[$0.id] ?? $0.count) == 0 }
    }

    /// آخر صفحة وقد فرغ عدّها بينما خلفها أذكار لم تُعدّ — الحالة التي لا «تالٍ» فيها.
    private var isLastPageWithUnfinished: Bool {
        index >= category.items.count - 1 && !isCategoryComplete
    }

    private func advance() {
        if index < category.items.count - 1 {
            withAnimation(Motion.smooth) { index += 1 }
        } else if let next = category.items.firstIndex(where: { (remaining[$0.id] ?? $0.count) > 0 }) {
            // نهاية القائمة وقد بقي ما لم يُعدّ: نرجع إليه بدل ضغطٍ لا يفعل شيئًا.
            withAnimation(Motion.smooth) { index = next }
        }
    }

    private func resetCounts() {
        withAnimation {
            remaining = Dictionary(category.items.map { ($0.id, $0.count) }, uniquingKeysWith: { first, _ in first })
            index = 0
        }
        saveSession()
    }

    // MARK: حفظ عدّ اليوم

    /// العدّ المتبقّي كان في @State وحده، فكان الخروج من الشاشة يمحو جهد الجلسة كلّها.
    /// نحفظه بطابع اليوم كما تُحفظ الفئات المكتملة، فيسقط تلقائيًا مع يوم جديد.
    private var sessionDayKey: String { "athar.session.day.\(category.id)" }
    private var sessionKey: String { "athar.session.\(category.id)" }
    private var sessionIndexKey: String { "athar.session.index.\(category.id)" }

    private func saveSession() {
        let defaults = store.defaults
        defaults.set(AtharStore.dayStamp(), forKey: sessionDayKey)
        defaults.set(remaining, forKey: sessionKey)
        defaults.set(index, forKey: sessionIndexKey)
    }

    /// يُرجع true إن استُعيدت جلسة اليوم. نُعيد بناء القاموس من أذكار الفئة نفسها
    /// كي لا يفسد المحفوظ الحسابَ لو تغيّرت البيانات في تحديث.
    private func restoreSession() -> Bool {
        let defaults = store.defaults
        guard AtharStore.isDayStamp(defaults.string(forKey: sessionDayKey), for: Date()),
              let saved = defaults.dictionary(forKey: sessionKey) as? [String: Int]
        else { return false }

        let restored = Dictionary(uniqueKeysWithValues: category.items.map {
            ($0.id, min(max(0, saved[$0.id] ?? $0.count), $0.count))
        })
        // الجلسة المكتملة لا تُستعاد: «أذكار بعد الصلاة» تُعاد بعد كل صلاة،
        // فلو أعدنا أصفارها لفُتحت الشاشة على عدّ لا يستجيب لضغطة.
        guard restored.values.contains(where: { $0 > 0 }) else { return false }
        // موضع محفوظ بلا عدّ لا يُستعاد: مَن تصفّح الأذكار فقط — أو أعاد فتحها بعد
        // إتمامها — يبدأ من الأول لا من الصفحة التي وقف عندها والشريط على ٠٪.
        guard category.items.contains(where: { (restored[$0.id] ?? $0.count) < $0.count }) else { return false }

        remaining = restored
        index = max(0, min(defaults.integer(forKey: sessionIndexKey), category.items.count - 1))
        return true
    }

    private var shareText: String {
        current.text + (current.hasReference ? "\n\n\(Attribution.wrapped(current.reference))" : "") + "\n\nمن تطبيق أثر"
    }

    // MARK: بطاقة صورة وبطاقة محفظة

    /// المصمّم يبني بطاقته من المعرّف: اللفظ يبقى من adhkar.json حرفًا، ولا يُكتب هنا.
    private var dhikrPhrase: Phrase {
        Phrase(id: "d-\(current.id)", category: phraseCategory, source: .dhikr(id: current.id))
    }

    /// الصنف يصبغ المصمّم لا غير، فنتبع فيه تصنيف مكتبة العبارات نفسه.
    private var phraseCategory: PhraseCategory {
        switch category.id {
        case "morning": return .morning
        case "evening": return .evening
        default:        return .dua
        }
    }

    /// بطاقة المحفظة لهذا الذكر بعينه — تُطابَق بالفئة والمعرّف معًا، فأذكار
    /// الصباح والمساء تشترك في ألفاظ ولا تشترك في بطاقاتها.
    private var walletCard: WalletCard? {
        WalletCardLibrary.cards.first { $0.dhikrCategory == category.id && $0.dhikrId == current.id }
    }
}

// دائرة الحبر (InkCircle) في Shared/Ink.swift — مشتركةٌ مع المسبحة.
