import SwiftUI
import UIKit

/// ألوان صفحة القراءة حسب السِّمة المختارة.
struct ReadingPalette {
    let paper: Color
    let ink: Color
    let faint: Color
    /// حبر ثانٍ للإرشاد الوظيفي (رقم الصفحة والجزء والنسبة): «الخافت» يبلغ ٢٫٨:١
    /// على الورق الفاتح فلا يقرأه ضعيف البصر، وهذا فوق ٥:١ وما زال أهدأ من الحبر.
    let secondary: Color
    let accent: Color
    let hairline: Color

    static func of(_ theme: ReadingTheme) -> ReadingPalette {
        switch theme {
        case .paper:
            // لون التمييز من سِمة التطبيق لا أخضرُ ثابت: كان منسوخًا من السِّمة الافتراضية
            // فيبقى أخضر حين يختار المستخدم سِمةً أخرى، فتظهر على الصفحة الواحدة
            // علاماتُ آيٍ خضراء وأزرارُ شريطٍ ومشغّلٌ بلونٍ آخر. البُنّي الداكن (سيبيا) مقصود.
            return .init(paper: Color(hex: 0xFBF9F3), ink: Color(hex: 0x14201B),
                         faint: Color(hex: 0x8A9992), secondary: Color(hex: 0x5A6560),
                         accent: Color(hex: Theme.current.accent.light), hairline: Color(hex: 0xE6E1D4))
        case .sepia:
            return .init(paper: Color(hex: 0xF4E9D6), ink: Color(hex: 0x3E3327),
                         faint: Color(hex: 0x9A8B72), secondary: Color(hex: 0x6E5E43),
                         accent: Color(hex: 0x8A6A2F), hairline: Color(hex: 0xE0D2B8))
        case .night:
            // بطلب المستخدم: عكس النهاري — حبر أبيض على ورق أزرق داكن.
            return .init(paper: Color(hex: 0x0E1726), ink: Color(hex: 0xF2F5F8),
                         faint: Color(hex: 0x7C8AA0), secondary: Color(hex: 0xA6B2C4),
                         accent: Color(hex: Theme.current.accent.dark), hairline: Color(hex: 0x1F2C42))
        }
    }
}

/// إبقاء الشاشة يقظة بعدّاد لا ببوليان: القارئ يفتح سورةً فوق سورة، و«الظهور»
/// للجديدة يسبق «الاختفاء» للقديمة — فلو كتب كلٌّ منهما القيمة مباشرةً لأطفأ
/// القارئُ المغادر الشاشةَ على قارئٍ ما زال مفتوحًا. العدّاد يمنع هذا التداخل.
private enum ReaderWake {
    private static var depth = 0

    /// اليقظة تلزم التطبيقَ الظاهرَ فقط: قفل الشاشة أو الانتقال إلى تطبيق آخر لا يُطلق
    /// onDisappear، فيُعاد المؤقّت عند مغادرة الواجهة ويُردّ بحسب العدّاد عند العودة —
    /// لا ينتظر خروج القارئ. يُسجَّل مرّة واحدة عند أول دخول.
    private static let lifecycle: [NSObjectProtocol] = {
        let center = NotificationCenter.default
        return [
            center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
                UIApplication.shared.isIdleTimerDisabled = false
            },
            center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
                UIApplication.shared.isIdleTimerDisabled = depth > 0
            },
        ]
    }()

    static func enter() {
        _ = lifecycle
        depth += 1
        UIApplication.shared.isIdleTimerDisabled = true
    }

    static func exit() {
        depth = max(0, depth - 1)
        UIApplication.shared.isIdleTimerDisabled = depth > 0
    }

    /// قارئٌ ما زال معروضًا — فلا يمسح المغادرُ سِمةً كتبها الظاهرُ قبله.
    static var active: Bool { depth > 0 }
}

struct SurahReaderView: View {
    let surahId: Int
    var scrollTo: AyahRef? = nil
    var readingPathID: UUID? = nil
    @State private var savingPath = false
    @State private var pathTitle = ""

    @EnvironmentObject private var store: AtharStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    /// مدفوعٌ أو معروضٌ في غطاء: له زرّ رجوع. جذر تبويبٍ لا رجوع منه.
    @Environment(\.isPresented) private var isPresented
    /// لا يُراقَب المشغّل كلّه: تقدّمه يُنشر كلّ ٠٫٤ ث فكان يعيد بناء القارئ كلّه مرّتين
    /// ونصفًا في الثانية. يُنسخ منه ما يلزم القارئَ فقط: السورة الجارية وهل تُتلى.
    private var audio: Recitation { Recitation.shared }
    @State private var audioSurah: Int? = Recitation.shared.surah
    @State private var audioPlaying = Recitation.shared.isPlaying
    @StateObject private var ayahAudio = AyahAudio.shared
    /// محرّك «القراءة المريحة» — يعيش مع القارئ ويقف بخروجه.
    @StateObject private var comfort = ComfortScroller()
    private var isComfort: Bool { store.readingMode == .comfort }
    @State private var showControls = false
    /// «القراءة الصافية»: الصفحة وإطارها على ورقها وحدهما — بلا شريطٍ علويّ ولا سفليّ ولا
    /// شريط حالة. تُحفظ فيُفتح المصحف عليها كما تُرك، وتُبدَّل بنقرةٍ في غير آية أو بزرّها.
    @AppStorage("athar.mushaf.pure", store: UserDefaults(suiteName: AtharStore.appGroup))
    private var pure = false
    /// هل القارئ معروضٌ فعلًا؟ (لا يكفي بقاؤه حيًّا في تبويب غير مختار)
    @State private var isShown = false
    @State private var selected: AyahRef? = nil
    @State private var currentRef: AyahRef?
    @State private var comfortSwitching = false
    /// صفحات هذه الجلسة المحتسبة في دفتر اليوم: الرجوع لمراجعة صفحةٍ لا يعدّها مرّتين.
    @State private var countedPages: Set<Int> = []
    /// عرضا الآيات يرصّان أول السورة قبل القفز إلى الموضع المقصود: ما يلوح قبل القفز ليس قراءة.
    @State private var awaitingJump = false
    /// «اذهب إلى صفحة»: القارئ يذكر رقم صفحته، فلا يُكلَّف تقريبَ الصورة وسحبَ
    /// الصفحات حتى يبلغها.
    @State private var showGoToPage = false
    /// الصفحة المطلوبة — يستهلكها القلّاب (أو عرضُ الآيات) ثم تُفرَّغ، فيصحّ
    /// طلبُ الصفحة نفسها مرّتين بعد أن يُقلّب عنها.
    @State private var jumpPage: Int?

    /// السورة الفاعلة الآن — تتبع موضع القراءة الحيّ لا السورة التي فُتح بها
    /// القارئ، وإلا ارتدّ التبديل بين «صفحة» و«آية آية» إلى أول سورةٍ فُتحت
    /// وضاع موضع القارئ بعد تقليب عشرات الصفحات.
    private var activeSurahId: Int { (currentRef ?? scrollTo)?.surah ?? surahId }

    private var surah: Surah? { Quran.surah(activeSurahId) }
    /// الآيات التي كتب عليها القارئ تدبّرًا — لعلامةٍ خفيفة في هامش الصفحة.
    private var noted: Set<AyahRef> { Set(store.notedRefs) }
    /// بين العشاء والفجر يُقرأ على ورق الليل إن فعّل المستخدم الوضع الليلي التلقائي.
    private var effectiveTheme: ReadingTheme { store.readingThemeAuto && store.isNightNow() ? .night : store.readingTheme }
    private var palette: ReadingPalette { .of(effectiveTheme) }

    /// ارتفاعات الشريط السفلي: شريط الموضع (سطرٌ وتحته خطّ التقليب، وكلّه منطقة سحب —
    /// ثابتُ الارتفاع لتصحّ ملاءمة الصفحة)، وبطاقة المشغّل المصغّر، وشريط التلاوة آيةً آية فوقها
    /// (مع فجوة ٦). تُحجز أسفل كل أوضاع القراءة، لأن البطاقة معتمة تغطّي آخر سطرٍ
    /// من الصفحة ورقمَها وزرَّ «سورة التالية». المشغّل وشريط الآية يتبعان حجم خطّ
    /// النظام، فثابتاهما احتياطٌ أوّلي فقط حتى يُقاس الشريط فعلًا.
    /// ومعه فجوة الكومة (٦) فوقه: حاوية المشغّل المصغّر باقيةٌ فيها دائمًا (عليها ورقته)
    /// وإن لم تُرسم شيئًا، فيعلو خطُّ الشريط الشعري ستَّ نقاطٍ فوق شريط الموضع نفسه —
    /// كانت تلك النقاط تُقتطع من فسحة ما تحت الصفحة.
    static let positionBarHeight: CGFloat = ReaderPositionLine.height + 6
    static let miniPlayerHeight: CGFloat = 86
    static let ayahBarHeight: CGFloat = 62
    /// ارتفاع الشريط السفلي كما قِيس أثناء التلاوة (المشغّل مع شريط الآية إن كان)؛
    /// صفرٌ قبل أوّل قياس فتُستعمل الثوابت أعلاه.
    @State private var measuredReserve: CGFloat = 0
    /// حجز المشغّل: صفرٌ حين لا تلاوة، فلا تتغيّر الصفحة.
    private var bottomReserve: CGFloat {
        guard audioSurah != nil || ayahAudio.isActive else { return 0 }
        if measuredReserve > 0 { return measuredReserve }
        return (audioSurah == nil ? 0 : Self.miniPlayerHeight) + (ayahAudio.isActive ? Self.ayahBarHeight : 0)
    }
    /// ما تُحسب عليه ملاءمة الصفحة: شريط الموضع وحده، لا المشغّل.
    /// كان المشغّل يدخل في الحساب، فإذا شُغّلت التلاوة ضاق المتاح فأُعيدت الملاءمة، فصغُر
    /// الخطّ وأُعيد توزيع السطور تحت عين القارئ — فيضيع موضعه بلا ذنب. الصفحة الآن ثابتة
    /// كما هي، والمشغّل يعلوها؛ وما غطّاه يُبلغ بتمريرةٍ يسيرة (انظر scrollDisabled أدناه).
    private var bottomOverlay: CGFloat { pure ? 0 : Self.positionBarHeight }

    /// تبديل القراءة الصافية بتلاشٍ هادئ — الشريطان وشريط الحالة يغيبون معًا.
    private func togglePure() {
        withAnimation(.easeInOut(duration: 0.35)) { pure.toggle() }
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    /// رقم السورة الظاهرة الآن — يتغيّر أثناء تقليب الصفحات عبر حدود السور.
    private var visibleSurahId: Int {
        (currentRef ?? AyahRef(surah: surahId, ayah: 1)).surah
    }

    /// اسم السورة الظاهرة الآن.
    private var visibleSurahName: String {
        Quran.surah(visibleSurahId)?.name ?? ""
    }

    @Environment(\.horizontalSizeClass) private var sizeClass
    /// لوحة التفسير الجانبية على الشاشات العريضة (iPad): تتبع الآية المختارة أو موضع القراءة.
    /// حالها من المخزن لا من حالٍ خاصّ بالشاشة: هي وجهٌ من وجوه الشاشة العريضة
    /// يختاره القارئ من الضوابط، فلو كان لزرّ الشريط حالٌ وللضوابط حالٌ لاختلفا عليه.
    private var sidePanel: Bool { store.mushafSpread == .tafsir }
    private var panelRef: AyahRef { selected ?? currentRef ?? scrollTo ?? AyahRef(surah: surahId, ayah: 1) }

    /// عرض القارئ كما وقع فعلًا — لا صنفُ حجمٍ وحده ولا اتّجاهُ شاشة.
    ///
    /// صنف الحجم يقول «عريض» لأعراضٍ متباعدة: الآيباد في نصف الشاشة المنقسمة عريضٌ
    /// وهو دون سبعمئة نقطة، والهاتف المطويّ عريضٌ في الصنفين معًا حين يُفتح ومضغوطٌ
    /// حين يُطبق. فالقياس وحده يقول ما يسع، والصنف يقول ما يليق.
    @State private var readerWidth: CGFloat = 0
    /// عرض قائمة الآيات («آية آية» والقراءة المريحة) آخرَ ما قيس — ليُعرف أنه تغيّر.
    @State private var listWidth: CGFloat = 0
    /// الآية المقروءة بعد أن ثبتت لحظةً — مرجعُ العودة إذا تغيّر العرض. لا يصلح لها
    /// `currentRef` نفسه: القائمة وهي تُعاد رصًّا تُظهر آياتٍ من أول السورة فتكتبها فيه
    /// قبل أن يُعلَم بتغيّر العرض.
    @State private var settledRef: AyahRef?
    /// العرض تغيّر للتوّ: القائمة قد تُبنى من أولها، فما يلوح من آياتها لا يُكتب موضعًا
    /// حتى تعود إلى الآية المقروءة.
    @State private var holdingPosition = false

    /// عرض اللوحة الآن، أو nil إن لم يتّسع لها المكان.
    private var tafsirWidth: CGFloat? {
        guard sizeClass == .regular || wideReader else { return nil }
        return TafsirPanel.width(available: readerWidth)
    }

    /// عَرضتان متقابلتان: الشاشة العريضة وحدها تحملهما، والهاتف لا يسع إلا واحدة.
    /// الشاشة تسع صفحتين إذا بلغ عرضها عرضَ هاتفين: الآيباد بوضعيه، والهاتف المطويّ
    /// إذا فُتح. والهاتف وحده لا يبلغه.
    private var wideReader: Bool { readerWidth >= Self.spreadMinWidth }
    static let spreadMinWidth: CGFloat = 600
    private var twoPages: Bool { wideReader && store.mushafSpread == .two }

    /// ما يُحتسب ببلوغ صفحة: تقدّم الختمة، وعدّ الصفحات، وكهف الجمعة. صفحتا
    /// العَرضة تُحتسبان كلتاهما بالترتيب — وإلا وقفت الختمة عند العرض المزدوج
    /// لأنها لا تتقدّم إلا صفحةً صفحة.
    private func countPage(_ page: Int) {
        store.noteReaderPage(page)          // الختمة تتقدّم بالقراءة
        if countedPages.insert(page).inserted { store.notePageRead() }
        // تُحتسب الكهف عند بلوغ آخر صفحتها لا عند فتح أولها.
        if page == 304 { store.noteKahfReadIfDue() }
    }

    /// المصحف نفسه بأوضاعه الثلاثة.
    private var readerCore: some View {
        ZStack {
            palette.paper.ignoresSafeArea()
                .animation(Motion.smooth, value: store.readingTheme)

            if isComfort {
                comfortBody
            } else if store.readingMode != .ayah {
                MushafPager(
                    startPage: Quran.page(of: currentRef ?? scrollTo ?? AyahRef(surah: surahId, ayah: 1)),
                    palette: palette,
                    scale: store.mushafFontScale,
                    bookmarks: Set(store.bookmarks),
                    highlights: store.highlights,
                    noted: noted,
                    playing: ayahAudio.current,
                    selected: selected,
                    isDark: effectiveTheme == .night,
                    framed: store.readingMode == .framed,
                    madinah: store.readingMode == .madinah,
                    spread: twoPages,
                    pure: pure,
                    bottomInset: bottomOverlay,
                    playerOverlay: max(0, bottomReserve - Self.positionBarHeight),
                    jumpTo: $jumpPage,
                    onTapAyah: { selected = $0 },
                    onTapEmpty: togglePure,
                    onPageVisible: { page in
                        let ref = Quran.firstAyah(ofPage: page)
                        store.lastRead = ref
                        if let readingPathID { store.updateReadingPath(readingPathID, at: ref) }
                        countPage(page)
                        currentRef = ref
                    },
                    onFacingPage: { countPage($0) })
                    // تبديل العَرضة يبني القلّاب من جديد: هويّة كل بطاقةٍ تصير
                    // هويّة عَرضةٍ لا صفحة، فلولا ذلك بقي على موضعٍ لا وجود له.
                    .id(twoPages)
            } else {
                ayahModeBody
            }
        }
    }

    /// لوحة التفسير الجانبية (الشاشات العريضة) — عرضها محسوبٌ لا مكتوب.
    private func tafsirPanel(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            Divider()
            TafsirSheet(ref: panelRef, inline: true)
                .id(panelRef)
                .frame(width: width)
        }
    }

    // MARK: الشريط العلوي

    /// عرض كلٍّ من جانبَي الشريط: الأعرض منهما (الرجوع وكبسولة الضبط) — فيُحدّ الاسم
    /// بمثله من الجهتين ويقع في الوسط تمامًا مهما اختلف ما على جانبيه.
    private static let barSide: CGFloat = ReaderBarMetrics.circle + 8 + ReaderBarMetrics.capsuleWidth(2)

    private var topBar: some View {
        let ink = palette.ink
        let playing = audioSurah == visibleSurahId && audioPlaying
        return HStack(spacing: 0) {
            HStack(spacing: 8) {
                if isPresented {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 16, weight: .medium))
                            .frame(width: ReaderBarMetrics.circle, height: ReaderBarMetrics.circle)
                            .background(Circle().fill(palette.paper))
                            .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 0.75))
                            .contentShape(Circle())
                    }
                    .accessibilityLabel(loc("رجوع"))
                }
                HStack(spacing: 2) {
                    Button { showControls = true } label: {
                        Image(systemName: "textformat.size").barGlyph()
                    }
                    .accessibilityLabel(loc("إعدادات القراءة"))
                    Button(action: togglePure) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right").barGlyph()
                    }
                    .accessibilityLabel(loc("قراءة صافية"))
                }
                .flatBarCapsule(palette)
            }
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                if tafsirWidth != nil {
                    // الزرّ يكتب في المخزن كما تكتب الضوابط: طريقان إلى خيارٍ واحد.
                    Button { withAnimation(Motion.snappy) { store.mushafSpread = sidePanel ? .two : .tafsir } } label: {
                        Image(systemName: "sidebar.trailing")
                            .symbolVariant(sidePanel ? .fill : .none)
                            .barGlyph()
                    }
                    .accessibilityLabel(sidePanel ? loc("إخفاء لوحة التفسير") : loc("عرض التفسير بجانب الصفحة"))
                }
                // تلاوة آية بآية مع تظليل الموضع — للتدبّر والحفظ (everyayah.com).
                Menu {
                    Button {
                        let start = currentRef ?? AyahRef(surah: surahId, ayah: 1)
                        ayahAudio.play(from: start)
                    } label: { Label(loc("استماع آية بآية من هنا"), systemImage: "text.line.first.and.arrowtriangle.forward") }
                    Menu {
                        ForEach(AyahReciters.all) { r in
                            Button { ayahAudio.reciterId = r.id } label: {
                                if ayahAudio.reciterId == r.id { Label(r.name, systemImage: "checkmark") } else { Text(r.name) }
                            }
                        }
                    } label: { Label(loc("القارئ: %1$@", ayahAudio.reciter.name), systemImage: "person.wave.2") }
                    Menu {
                        ForEach([1, 3, 5, 10], id: \.self) { n in
                            Button { ayahAudio.repeatCount = n } label: {
                                let t = n == 1 ? loc("مرة واحدة") : loc("%1$@ مرات", n.counterText)
                                if ayahAudio.repeatCount == n { Label(t, systemImage: "checkmark") } else { Text(t) }
                            }
                        }
                    } label: { Label(loc("تكرار كل آية"), systemImage: "repeat") }
                } label: {
                    Image(systemName: "waveform").barGlyph()
                }
                .accessibilityLabel(loc("تلاوة آية بآية"))
                // استماعٌ للسورة المفتوحة — بثًّا أو من التنزيل إن كانت محمَّلة.
                Button { audio.toggle(surah: visibleSurahId) } label: {
                    Image(systemName: playing ? "pause" : "play").barGlyph()
                }
                .accessibilityLabel(playing ? loc("إيقاف التلاوة مؤقتًا") : loc("تشغيل تلاوة السورة"))
            }
            .flatBarCapsule(palette)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink)
        .tint(ink)
        .overlay {
            // الاسم وحده (و«سورة» في رأس الصفحة): بخطّ التطبيق، محدودًا بعرض أعرض الجانبين
            // من الجهتين فيقع في وسط الشريط — والشريط يملأ عرض الشاشة بهامشين متساويين.
            Text(visibleSurahName)
                .font(Theme.display(17, weight: .bold, cap: 20))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, Self.barSide + 6)
                .accessibilityLabel(loc("سورة %1$@", visibleSurahName))
                .accessibilityAddTraits(.isHeader)
                .allowsHitTesting(false)
        }
        .frame(width: barWidth)
    }

    /// عرض الشريط: الشاشة إلا هامشَي النظام المتساويين.
    private var barWidth: CGFloat? {
        guard readerWidth > 0 else { return nil }
        return readerWidth - 2 * ReaderBarMetrics.margin
    }

    var body: some View {
        // مقسوم إلى أجزاء صغيرة: تعبير واحد كبير كان يُعجز المُحلِّل عن تحديد نوعه.
        HStack(spacing: 0) {
            readerCore
            if sidePanel, let w = tafsirWidth { tafsirPanel(width: w) }
        }
        // يُقاس العرض المتاح كما يُقاس الشريط السفلي وارتفاعُ الصفحة: القارئ يملأ
        // ما بقي، فقياسُ الكومة قياسٌ للمتاح، ولا يدور القياس على نفسه.
        .background(
            GeometryReader { g in
                Color.clear.preference(key: ReaderWidthKey.self, value: g.size.width)
            }
        )
        .onPreferenceChange(ReaderWidthKey.self) { w in readerWidth = w }
        .onReceive(Recitation.shared.$surah.removeDuplicates()) { audioSurah = $0 }
        .onReceive(Recitation.shared.$isPlaying.removeDuplicates()) { audioPlaying = $0 }
        .task(id: currentRef) {
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { settledRef = currentRef }
        }
        .alert("احفظ موضعك", isPresented: $savingPath) {
            TextField("اسم القراءة", text: $pathTitle)
            Button("حفظ") { store.addReadingPath(title: pathTitle, at: currentRef ?? scrollTo ?? AyahRef(surah: surahId, ayah: 1)) }
            Button("إلغاء", role: .cancel) {}
        }
        .overlay(alignment: .bottom) {
            if !pure { bottomBars.transition(.opacity) }
        }
        .onPreferenceChange(BottomBarHeightKey.self) { h in
            // يُسجَّل أثناء التلاوة فقط: بلا تلاوة يُقاس شريط الموضع وهو ثابتٌ أصلًا.
            if audioSurah != nil || ayahAudio.isActive { measuredReserve = h }
        }
        .toolbar(pure ? .hidden : .visible, for: .navigationBar)
        .statusBarHidden(pure)
        .persistentSystemOverlays(pure ? .hidden : .automatic)
        // عالمٌ لونيّ واحد: التطبيق قد يكون داكنًا والورق فاتحًا، فألوان المشغّل
        // المصغّر «المتكيّفة» كانت تُحَلّ على سِمة التطبيق لا على الورق (بطاقة سوداء
        // فوق ورقٍ كريمي). المحتوى والشريط السفلي يتبعان سِمة القراءة؛ الأوراق
        // المنبثقة خارج هذا النطاق فتبقى على سِمة التطبيق.
        .environment(\.colorScheme, effectiveTheme == .night ? .dark : .light)
        .navigationTitle(loc("سورة %1$@", visibleSurahName))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        // الشريط كلّه مرسومٌ هنا في خانةٍ واحدة تملأ عرضه: زرّ الرجوع وأزرار القراءة بلون
        // حبر الورق وبكسوةٍ واحدة، والاسم في وسط الشاشة تمامًا وكاملًا. زرّ النظام الزجاجي
        // (وزرّ «رجوع» الغطاء) يختفيان، والسحب من الحافّة يرجع كما كان.
        .navigationBarBackButtonHidden(true)
        .preference(key: OwnsBackButtonKey.self, value: true)
        .background(SwipeBackEnabler())
        .toolbar {
            ToolbarItem(placement: .principal) { topBar }
                .hidingSharedBackground()
        }
        .sheet(isPresented: $showControls) {
            // ارتفاعٌ ثانٍ كبير: معاينة البسملة تكبر مع المكبِّر وحجم النظام،
            // فلولاه انقطعت سِمة الصفحة أسفل الورقة ولم يبلغها القارئ.
            // سعة الشاشة تُمرَّر من القارئ: الورقة على الآيباد تُعرض ضيّقة فيقول
            // صنف حجمها «مضغوط»، فلو سألتْه لسقط خيار الشاشة العريضة عن الآيباد.
            // ارتفاعٌ ثابت كان يقصّ الورقة في منتصف قسمٍ فتبدو مبتورة، والسحب داخلها
            // كان يمطّها بدل أن يمرّر محتواها. فالمقاسان قياسيّان، والسحب تمريرٌ لا مطّ.
            ReaderControls(wide: wideReader)
                .sheetCloseButton()
                .presentationDetents([.medium, .large])
                .presentationContentInteraction(.scrolls)
                .presentationDragIndicator(.visible)
                .atharSheetChrome()
        }
        .sheet(item: $selected) { ref in
            AyahActions(ref: ref).sheetCloseButton().presentationDetents([.medium, .large])
                .atharSheetChrome()
        }
        .sheet(isPresented: $showGoToPage) {
            GoToPageSheet(start: Quran.page(of: currentRef ?? scrollTo ?? AyahRef(surah: surahId, ayah: 1))) { page in
                jumpPage = page
            } onSavePosition: {
                // التنبيه بعد أن تُطوى الورقة: لا يُعرض فوق ورقةٍ تُغلق.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    pathTitle = ""
                    savingPath = true
                }
            }
            .sheetCloseButton()
            .presentationDetents([.height(530), .large])
            .atharSheetChrome()
        }
        // خلفية الشريط بلون الورق وظاهرة: بلا خلفيةٍ ظاهرة لا يقود toolbarColorScheme
        // شريطَ الحالة، فتُرسم الساعة والبطارية بيضاء على ورقٍ كريمي حين يكون
        // التطبيق داكنًا. الشكل لا يتغيّر، وشريط الحالة يتبع سِمة القراءة.
        .toolbarBackground(palette.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(effectiveTheme == .night ? .dark : .light, for: .navigationBar)
        // أزرار الشريط بلون طابع الورق نفسه: على ورق السيبيا كانت خضراء والصفحة ذهبية.
        .tint(palette.accent)
        // القارئ يُمسك المصحف دقائق دون لمس — لا تنطفئ الشاشة عليه.
        .onAppear {
            ReaderWake.enter()
            isShown = true
            syncScheme()
        }
        .onDisappear {
            ReaderWake.exit()
            isShown = false
            // سورةٌ فُتحت فوق سورة (أو رجوعٌ إلى السابقة): ظهور الجديد سبق هذا الاختفاء
            // وكتب سِمة ورقه، فلا تُمسح إلا إن لم يبقَ قارئٌ معروض.
            if !ReaderWake.active { store.readerScheme = .none }
            // تلاوة الآية بالآية تخصّ المصحف المفتوح: بلا هذا استمرّ الصوت بعد الخروج بلا زرّ يوقفه.
            ayahAudio.stop()
            TafsirSpeaker.shared.stop()
        }
        // السِمة المفروضة على النافذة تتبع الورق الفعليّ (بما فيه الليليّ التلقائي) لا الاختيار
        // المحفوظ وحده: اختيار «ورق» بعد العشاء مع الليليّ التلقائي كان يترك الورق ليليًّا وشريط
        // الحالة والمبدّل نهاريَّين. والعودة من الخلفية تعيد المطابقة — فقد يكون العشاء دخل أو
        // الفجر طلع في الغياب.
        .onChange(of: store.readingTheme) { _, _ in syncScheme() }
        .onChange(of: store.readingThemeAuto) { _, _ in syncScheme() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { syncScheme() } }
    }

    /// الشريط السفلي: شريط التلاوة والمشغّل المصغّر وشريط الموضع.
    private var bottomBars: some View {
            VStack(spacing: 6) {
                if ayahAudio.isActive { AyahPlayerBar(audio: ayahAudio, palette: palette) }
                MiniPlayer()
                // سطحٌ واحد يطفو أثناء التلاوة: كانت الكبسولة تحت المشغّل بفجوة ٦ نقاط
                // يظهر فيها نصّ الآية مقطوعًا ويلتفّ حولها. الجزء والصفحة يبقيان في
                // وضع «صفحة» برقم الصفحة، وفي المشغّل الكامل.
                // «القراءة المريحة»: شريطُها يبقى مع تلاوة السورة (يسمع ويقرأ)، ويغيب
                // مع تلاوة الآية بالآية لأنّ الصوتَ هناك هو الذي يقود الموضع.
                if isComfort, !ayahAudio.isActive { ComfortBar(scroller: comfort, palette: palette) }
                // وشريطُ الموضع (وخطّ التقليب فيه) يُطوى والآياتُ تتحرّك: الشاشةُ للنصّ.
                if showsPosition { positionBar }
            }
            // البطاقتان (شريط الآية والمشغّل) تحتهما ٨ ولا شيء فوقهما، فكان حدُّهما الأعلى
            // يلاصق الخطّ الشعري الذي يفصل الشريط عن الصفحة. ٨ فوقهما كما تحتهما.
            .padding(.top, audioSurah != nil || ayahAudio.isActive ? 8 : 0)
            // يُقاس الشريط كما رُسم فعلًا ويصعد ارتفاعه ليُحجز أسفل الصفحة — بالنمط
            // نفسه الذي تقيس به الصفحةُ ارتفاعَها للملاءمة (PageHeightKey).
            .background(
                GeometryReader { g in
                    Color.clear.preference(key: BottomBarHeightKey.self, value: g.size.height)
                }
            )
            .background(alignment: .bottom) {
                // شريط التبويب مخفيّ هنا، فلا شيء يغطّي شريط مؤشّر الرئيسية: كانت
                // الآيات تمرّ تحت المشغّل ثم تعود ظاهرةً أسفله. ورقٌ مصمَت بخطٍّ شعريّ
                // في أعلاه يمتدّ إلى حافة الشاشة — بلا تدرّج.
                palette.paper
                    .overlay(alignment: .top) {
                        Rectangle().fill(palette.hairline).frame(height: 1)
                    }
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
    }

    /// القارئ في تبويب غير مختار يبقى حيًّا في شجرة TabView، فيصله تبدّل المشهد أيضًا —
    /// لولا حارس الظهور لفرض ورقه على التطبيق كلّه عند كل عودة من الخلفية وهو غير معروض.
    private func syncScheme() {
        guard isShown else { return }
        store.readerScheme = effectiveTheme == .night ? .dark : .light
    }

    // MARK: عرض آية آية (تمرير عمودي)

    private var ayahModeBody: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    header
                    if let surah, surah.hasBasmalah, surah.id != 1 {
                        let b = AyahTypography.readerBasmala(size: 22, scale: store.mushafFontScale)
                        Text(b.text)
                            .font(b.font)
                            .foregroundStyle(palette.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                    }

                    AyahListPage(surahId: activeSurahId, palette: palette,
                                 scale: store.mushafFontScale,
                                 bookmarks: Set(store.bookmarks),
                                 highlights: store.highlights,
                                 noted: noted,
                                 playing: ayahAudio.current,
                                 selected: selected,
                                 isDark: effectiveTheme == .night,
                                 onTapAyah: { selected = $0 },
                                 onVisible: {
                                     guard !holdingPosition else { return }
                                     store.lastRead = $0
                                     if let readingPathID { store.updateReadingPath(readingPathID, at: $0) }
                                     if $0 == AyahRef(surah: 18, ayah: 110) { store.noteKahfReadIfDue() }
                                     // الاحتساب نفسه في الوضعين: كان وضعُ الآيات يقدّم
                                     // الختمة ولا يمسّ دفتر اليوم، فمن قرأ شهرًا فيه
                                     // وجد إحصاءه «٠ صفحة من المصحف».
                                     if !awaitingJump { countPage(Quran.page(of: $0)) }
                                     currentRef = $0
                                 })

                    endOfSurah
                }
                // هامش الحافّة الموحّد، ليقع عمود الآيات على حافّة المشغّل المصغّر نفسها.
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 60 + bottomReserve)
                .readableWidth(700)
                .contentShape(Rectangle())
                .onTapGesture(perform: togglePure)
            }
            .scrollIndicators(.hidden)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                widthChanged(to: w, proxy, anchor: .center)
            }
            .onAppear {
                // الموضع الحيّ أولًا ليصل التبديل من «صفحة» إلى الآية نفسها.
                if let t = currentRef ?? scrollTo {
                    awaitingJump = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        // القائمة تسجّل أرقام الآيات (Int) لا AyahRef،
                        // فالقفز بالمرجع نفسه لا يطابق شيئًا ولا يحدث شيء.
                        withAnimation(Motion.smooth) { proxy.scrollTo(t.ayah, anchor: .center) }
                        endJump(at: t)
                    }
                }
            }
            // «اذهب إلى صفحة» في عرض الآيات: أول آية الصفحة تُصيّر السورةَ الفاعلة،
            // ثم تُبنى القائمة عليها — فيُمهَل رصّها قبل القفز، كما في الظهور أعلاه.
            .onChange(of: jumpPage) { _, page in
                guard let page else { return }
                let ref = Quran.firstAyah(ofPage: page)
                awaitingJump = true
                currentRef = ref
                jumpPage = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    withAnimation(Motion.smooth) { proxy.scrollTo(ref.ayah, anchor: .center) }
                    endJump(at: ref)
                }
            }
        }
    }

    /// التمرير المتحرّك يمرّ بما بين أول السورة والموضع: لا يُحتسب ما مرّ، وتُحتسب صفحة
    /// الموضع نفسه بعد أن يستقرّ — فصفوفه ظهرت والاحتساب موقوف.
    private func endJump(at ref: AyahRef) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.standard) {
            awaitingJump = false
            countPage(Quran.page(of: ref))
        }
    }

    /// تغيّرُ عرض القائمة — لوحة التفسير تُفتح أو تُطوى، أو يُدار الآيباد، أو يُفتح الهاتف
    /// المطويّ — يعيد رصّ الأسطر، والقائمةُ الكسولة تُبقي الإزاحةَ فتقع على آياتٍ أخرى
    /// (كانت القراءة المريحة ترجع عشر صفحات). فيُعاد إلى الآية المقروءة، ولا يُحتسب
    /// ما لاح في الطريق.
    private func widthChanged(to width: CGFloat, _ proxy: ScrollViewProxy, anchor: UnitPoint) {
        let old = listWidth
        listWidth = width
        guard old > 0, abs(old - width) > 1, !comfortSwitching, !holdingPosition,
              let ref = settledRef ?? currentRef, ref.surah == activeSurahId else { return }
        // الموضع يُستردّ فورًا: إن بُنيت القائمة من جديد فظهورُها يقفز إلى `currentRef`.
        holdingPosition = true
        currentRef = ref
        store.lastRead = ref
        if let readingPathID { store.updateReadingPath(readingPathID, at: ref) }
        // اللوحة تُفتح وتُطوى بحركة، والأسطر تُعاد رصًّا بعدها: تُكرَّر العودة حتى تستقرّ.
        for delay in [0.0, 0.1, 0.3, 0.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { proxy.scrollTo(ref.ayah, anchor: anchor) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            currentRef = ref
            holdingPosition = false
        }
    }

    // MARK: القراءة المريحة

    /// الآياتُ بخطٍّ كبير في قائمةٍ واحدة تتحرّك وحدها. كلُّ ما في «آية آية» هنا:
    /// الموضعُ يُحفظ والختمةُ تتقدّم والنقرُ يفتح خيارات الآية — إلا أنّ النقرةَ
    /// والحركةُ جارية تُوقفها أوّلًا، فمن وضع إصبعه أراد أن يقف لا أن تُفتح عليه ورقة.
    private var comfortBody: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    Color.clear.frame(height: 1).id("comfort-top")
                    header
                    if let surah, surah.hasBasmalah, surah.id != 1 {
                        Text(MadinahMushaf.book?.basmala ?? Quran.basmalah)
                            .font(MadinahMushaf.isAvailable
                                  ? .custom(MadinahTypesetter.fontName, fixedSize: 24 * store.comfortScale)
                                  : Theme.dhikrFont(fixed: 21 * store.comfortScale))
                            .foregroundStyle(palette.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                    }

                    ComfortAyahList(surahId: activeSurahId, palette: palette,
                                    scale: store.comfortScale,
                                    bookmarks: Set(store.bookmarks),
                                    highlights: store.highlights,
                                    noted: noted,
                                    playing: ayahAudio.current,
                                    selected: selected,
                                    isDark: effectiveTheme == .night,
                                    onTapAyah: { ref in
                                        if comfort.isRunning { comfort.pause() } else { selected = ref }
                                    },
                                    onVisible: {
                                        // السورة تُبدَّل والقائمة ما زالت عند آخرها: ما يلوح من
                                        // السورة الجديدة قبل الرجوع إلى أولها ليس قراءة.
                                        guard !comfortSwitching, !holdingPosition else { return }
                                        store.lastRead = $0
                                        if let readingPathID { store.updateReadingPath(readingPathID, at: $0) }
                                        if $0 == AyahRef(surah: 18, ayah: 110) { store.noteKahfReadIfDue() }
                                        if !awaitingJump { countPage(Quran.page(of: $0)) }
                                        currentRef = $0
                                    })

                    endOfSurah
                }
                .padding(.horizontal, 14)
                // فسحةٌ بقدر الشريطين وزيادة: آخرُ آيةٍ تصعد فوق الأزرار ولا تقف تحتها.
                .padding(.bottom, 230 + bottomReserve)
                .readableWidth(860)
                .contentShape(Rectangle())
                .onTapGesture { if comfort.isRunning { comfort.pause() } else { togglePure() } }
                .background(ScrollViewGrabber { comfort.scrollView = $0 })
            }
            .scrollIndicators(.hidden)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                widthChanged(to: w, proxy, anchor: .top)
            }
            .onAppear {
                comfort.pointsPerSecond = comfortPace
                comfort.onReachedEnd = { nextSurahInComfort(proxy) }
                if let t = currentRef ?? scrollTo, t.ayah > 1 {
                    awaitingJump = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        proxy.scrollTo(t.ayah, anchor: .top)
                        awaitingJump = false
                    }
                }
            }
            .onDisappear { comfort.pause() }
            .onChange(of: store.comfortSpeed) { _, _ in comfort.pointsPerSecond = comfortPace }
            .onChange(of: store.comfortScale) { _, _ in comfort.pointsPerSecond = comfortPace }
            // ورقةٌ فُتحت أو التطبيقُ غادر الواجهة: لا تمضي الآياتُ وحدها خلف ستار.
            .onChange(of: selected) { _, ref in if ref != nil { comfort.pause() } }
            .onChange(of: showControls) { _, open in if open { comfort.pause() } }
            .onChange(of: showGoToPage) { _, open in if open { comfort.pause() } }
            .onChange(of: scenePhase) { _, phase in if phase != .active { comfort.pause() } }
            // تلاوةُ الآية بالآية تقود الموضعَ بنفسها: الحركةُ الآليّة تقف، والقائمةُ
            // تتبع الآيةَ المتلوّة فتبقى أمام العين.
            .onChange(of: ayahAudio.isActive) { _, active in if active { comfort.pause() } }
            .onChange(of: ayahAudio.current) { _, ref in
                guard let ref, ref.surah == activeSurahId else { return }
                withAnimation(Motion.smooth) { proxy.scrollTo(ref.ayah, anchor: .center) }
            }
            .onChange(of: jumpPage) { _, page in
                guard let page else { return }
                let ref = Quran.firstAyah(ofPage: page)
                awaitingJump = true
                currentRef = ref
                jumpPage = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    proxy.scrollTo(ref.ayah, anchor: .top)
                    awaitingJump = false
                }
            }
        }
    }

    private var comfortPace: CGFloat {
        CGFloat(ComfortPace.pointsPerSecond(level: store.comfortSpeed, scale: store.comfortScale))
    }

    /// بلغت الحركةُ آخرَ السورة: التاليةُ تُفتح تحت القائمة نفسها وتمضي القراءة،
    /// كما يمضي القارئ في المصحف بلا أن يقوم إلى زرّ. وعند «الناس» تقف.
    private func nextSurahInComfort(_ proxy: ScrollViewProxy) {
        guard activeSurahId < 114 else { comfort.pause(); return }
        let next = AyahRef(surah: activeSurahId + 1, ayah: 1)
        // الصفوف تُعاد بأرقامها والتمرير عند الآخر: لو تُركت لظهرت أواخرُ السورة الجديدة
        // لحظةً فحُسبت مقروءة (والكهفُ تُحتسب بآخر آيةٍ منها). فيُسكَت الإبلاغ حتى يستقرّ
        // التمرير على أولها، ويُكتب أولُها بيدنا.
        comfortSwitching = true
        proxy.scrollTo("comfort-top", anchor: .top)
        currentRef = next
        store.lastRead = next
        if let readingPathID { store.updateReadingPath(readingPathID, at: next) }
        countPage(Quran.page(of: next))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            proxy.scrollTo("comfort-top", anchor: .top)
            comfort.resetEnd()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { comfortSwitching = false }
        }
    }

    /// شريط الموضع وخطّ التقليب فيه يُطويان: مع التلاوة (المشغّل
    /// يقود الموضع) ومع حركة القراءة المريحة (الشاشة للنصّ).
    private var showsPosition: Bool {
        audioSurah == nil && !ayahAudio.isActive && !(isComfort && comfort.isRunning)
    }

    private var readerPage: Int { Quran.page(of: currentRef ?? AyahRef(surah: surahId, ayah: 1)) }

    /// شريط الموضع: سطرٌ هادئ بالجزء والصفحة يُنقر لفتح «اذهب إلى موضع»، وتحته خطّ
    /// التقليب يُسحب أفقيًّا. القفز بالآلية نفسها (jumpPage) التي يقفز بها «اذهب إلى
    /// موضع»، فيعمل في كل أوضاع القراءة.
    private var positionBar: some View {
        ReaderPositionLine(
            page: readerPage,
            palette: palette,
            hapticsEnabled: store.hapticsEnabled,
            onTap: { showGoToPage = true },
            onJump: { jumpPage = $0 },
            // الصفحة المرسومة (المدينة، والمتّصلة، والمؤطَّرة) تحمل رقمها في ذيلها.
            showsPage: store.readingMode == .ayah || store.readingMode == .comfort
        )
    }

    private var header: some View {
        VStack(spacing: 8) {
            if let surah {
                Text(surah.name)
                    .font(Theme.display(26, weight: .bold))
                    .foregroundStyle(palette.ink)

                // خيط زخرفيّ بنجمة — بلون القراءة، لا ينافس الاسم
                HStack(spacing: 7) {
                    Rectangle()
                        .fill(palette.accent.opacity(0.45))
                        .frame(width: 44, height: 1)
                    EightPointStar(innerRatio: 0.6)
                        .fill(palette.accent.opacity(0.55))
                        .frame(width: 7, height: 7)
                    Rectangle()
                        .fill(palette.accent.opacity(0.45))
                        .frame(width: 44, height: 1)
                }

                Text(verbatim: "\(surah.revelation) · \(surah.ayahCount.ayahCountText)")
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(palette.secondary)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(Capsule().fill(palette.accent.opacity(0.10)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var endOfSurah: some View {
        VStack(spacing: 12) {
            // فاصل ختام بنجمة زخرفيّة بين خطّين مسطّحين
            HStack(spacing: 8) {
                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)
                EightPointStar(innerRatio: 0.6)
                    .fill(palette.accent.opacity(0.4))
                    .frame(width: 8, height: 8)
                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)
            }
            .padding(.vertical, 20)

            if activeSurahId < 114, let next = Quran.surah(activeSurahId + 1) {
                NavigationLink { SurahReaderView(surahId: next.id) } label: {
                    HStack(spacing: 8) {
                        Text(loc("سورة %1$@", next.name))
                            .font(Theme.display(15, weight: .semibold))
                        Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold))
                    }
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, Theme.Space.xl).padding(.vertical, 12)
                    .background(
                        Capsule().fill(palette.accent.opacity(0.1))
                    )
                    .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 0.75))
                }
                .pressable()
            } else {
                // خاتمة الناس: لا سورةَ بعدها، فموضعُ «السورة التالية» يصير باب
                // دعاء الختمة — حيث يجده الخاتم في المصحف المطبوع تمامًا.
                NavigationLink { KhatmahDuaView() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "hands.sparkles.fill").font(.system(size: Theme.scaled(13), weight: .semibold))
                        Text(loc("دعاء الختمة"))
                            .font(Theme.display(15, weight: .semibold))
                        Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold))
                    }
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, Theme.Space.xl).padding(.vertical, 12)
                    .background(
                        Capsule().fill(palette.accent.opacity(0.1))
                    )
                    .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 0.75))
                }
                .pressable()
            }
        }
    }
}

// MARK: - قلّاب المصحف

/// مصحف يُقلَّب صفحة صفحة بالسحب — كالمصحف المطبوع تمامًا.
/// الصفحات الـ٦٠٤ بترقيم مصحف المدينة، والنص يجري متصلًا عبر حدود السور،
/// وتظهر فاتحة كل سورة جديدة بعنوانها وبسملتها في موضعها من الصفحة.
struct MushafPager: View {
    let startPage: Int
    let palette: ReadingPalette
    let scale: Double
    let bookmarks: Set<AyahRef>
    let highlights: [String: String]
    /// الآيات التي لصاحب المصحف عليها تدبّر — تُعلَّم بعلامةٍ لا تحجب حرفًا.
    var noted: Set<AyahRef> = []
    /// الآية الجارية في التلاوة آيةً آية — تُظلَّل بلون الطابع.
    var playing: AyahRef? = nil
    /// الآية التي نقرها القارئ (ورقة الخيارات مفتوحة عليها) — تُبرَز فوق كل تظليل.
    var selected: AyahRef? = nil
    let isDark: Bool
    var framed: Bool = false
    /// صفحة مصحف المدينة بأسطرها الخمسة عشر وخطّ المجمع.
    var madinah: Bool = false
    /// صفحتان متقابلتان تُقلَّبان معًا كالمصحف حين يُفتح — للشاشة العريضة وحدها.
    var spread: Bool = false
    /// «القراءة الصافية»: الصفحة بلا رأسها وذيلها.
    var pure: Bool = false
    /// ارتفاع ما يعلو حافّة الصفحة السفلية — شريط الموضع وحده، فهو الثابت.
    var bottomInset: CGFloat = 0
    /// وما زاده المشغّل عليه حين تجري التلاوة: فسحةٌ وتمرير لا إعادةَ ملاءمة.
    var playerOverlay: CGFloat = 0
    /// صفحةٌ طُلب الانتقال إليها من «اذهب إلى صفحة» — تُفرَّغ فور بلوغها.
    @Binding var jumpTo: Int?
    let onTapAyah: (AyahRef) -> Void
    /// نقرةٌ في غير آية — تبدّل القراءة الصافية.
    var onTapEmpty: () -> Void = {}
    let onPageVisible: (Int) -> Void
    /// الصفحة المقابلة في العَرضة: تُحتسب قراءةً ولا تُزحزح موضع القارئ عن
    /// أولى الصفحتين — فالعين تبدأ باليمنى وإن كانت الأخرى مفتوحة معها.
    var onFacingPage: (Int) -> Void = { _ in }

    @State private var current: Int?
    /// هل بلغ العرضُ صفحةَ البداية فعلًا؟ قبلها لا يُصدَّق موضعُه ولا يُبلَّغ به.
    @State private var landed = false
    /// آخر صفحةٍ (أو عَرضة) بُلِّغ بها — مرجعُ العودة إذا تغيّر العرض.
    @State private var shownPage: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// مبادئ العَرضات: كلٌّ تبدأ بصفحة وترية (١ مع ٢، ٣ مع ٤) كالمصحف المطبوع.
    /// والوقوف عند ٦٠٣ يضمن لكل مبدأٍ مقابلةً، فلا تبقى صفحةٌ وحدها. ثابتة
    /// تُحسب مرّة: الجسم يُعاد تقويمه مع كل صفحةٍ تُقلَّب.
    private static let spreadStarts = Array(stride(from: 1, through: Quran.pageCount - 1, by: 2))

    var body: some View {
        // التقليب كالورق في كل الأجهزة. ومن خفّف الحركة، أو يقرأ بـVoiceOver (وتمريره
        // بثلاثة أصابع يعرفه عرضُ التمرير لا قلّابُ الورق)، بقي له الانزلاق الهادئ.
        if reduceMotion || voiceOver {
            slidingPager
        } else {
            GeometryReader { geo in
                MushafCurlPager(startPage: shownPage ?? startPage, spread: spread, jumpTo: jumpTo,
                                page: { p in AnyView(pageView(p).environment(\.mushafPure, pure).background(palette.paper)
                                    .overlay(alignment: creaseEdge(of: p)) { if spread && !madinahPages { crease } }) },
                                paper: palette.paper,
                                onSettle: { report($0) },
                                onJumpHandled: { jumpTo = nil })
                    // إدارة الجهاز أو فتح المطويّ والورقة في منتصف انثنائها تُعلّقها في UIKit
                    // نصفَ مقلوبة وتخلط العَرضة. فكل قياسٍ جديد يبني القلّاب من أوّله على
                    // آخر ما استقرّ — بلا ورقةٍ عالقة ولا صفحةٍ في غير موضعها.
                    // العرض وحده: الارتفاع يتبدّل بالقراءة الصافية (يغيب الشريطان) فتتمدّد
                    // الورقة في مكانها، ولا يُهدم القلّاب على قارئٍ لم يقلّب شيئًا.
                    .id(Int(geo.size.width))
            }
            // لا يتجاوز الهامش الآمن السفلي كما لا يتجاوزه القلّاب المنزلق: أوراقه لا تحسب
            // الهامش بنفسها (انظر `PageHost`)، فقياس القلّاب هو قياس كل ورقة، وما فوق
            // شريط المؤشّر يحجزه `bottomInset` وحده.
        }
    }

    @Environment(\.layoutDirection) private var direction

    /// صفحات مصحف المدينة ترسم كعبها بطولها وتلاصقه بنفسها.
    private var madinahPages: Bool { madinah && MadinahMushaf.isAvailable }

    /// الحافّة الداخلية لصفحةٍ من العَرضة — حيث تلتقي بأختها عند الكعب. الوترية يمنى
    /// فكعبُها يسارها، والشفعية يسرى فكعبُها يمينها.
    private func creaseEdge(of page: Int) -> Alignment {
        let left = !page.isMultiple(of: 2)
        let rtl = direction == .rightToLeft
        return left == rtl ? .trailing : .leading
    }

    /// كعب المصحف المفتوح: خطٌّ يجمع الصفحتين كما يجمعهما التجليد. يُرسم في حافّة
    /// كلّ صفحة فينثني معها حين تُقلَّب، ولا يبقى خطٌّ معلّق فوق ورقةٍ تتحرّك.
    private var crease: some View {
        Rectangle()
            .fill(palette.hairline)
            .frame(width: 1)
            .padding(.top, 22)
            .padding(.bottom, bottomInset + 22)
    }

    private var slidingPager: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    if spread {
                        ForEach(Self.spreadStarts, id: \.self) { first in
                            spreadLeaf(first)
                                .environment(\.mushafPure, pure)
                                .containerRelativeFrame(.horizontal)
                                .id(first)
                        }
                    } else {
                        ForEach(1...Quran.pageCount, id: \.self) { page in
                            pageView(page)
                                .environment(\.mushafPure, pure)
                                .containerRelativeFrame(.horizontal)
                                .id(page)
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $current)
            .scrollIndicators(.hidden)
            .task { await land(proxy) }
            // تغيّرُ عرض القلّاب — لوحةُ التفسير تُفتح بجانبه، أو يُدار الآيباد، أو
            // يُفتح الهاتف المطويّ — يُبقي إزاحةَ التمرير بالنقاط لا بالصفحات، فتظهر
            // صفحةٌ أخرى والشريطُ واللوحة على الأولى. فيُعاد إلى الصفحة المقروءة.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in
                guard landed, let page = shownPage else { return }
                Task { await realign(proxy, to: page) }
            }
            .onChange(of: current) { _, page in
                // قبل البلوغ يكتب العرضُ موضعَه الحقيقي (أول صفحة) فوق ما طُلب،
                // فلو صُدِّق لَحُسبت صفحةٌ لم تُقرأ ولَضاع موضع القراءة المحفوظ.
                guard landed, let page else { return }
                report(page)
            }
            // القفزة كالفتح تمامًا: بلا حركةٍ تمرّ على مئات الصفحات — الوصول
            // مقصود لا رحلة. وتغيّر `current` يبلّغ القارئ بالموضع الجديد.
            .onChange(of: jumpTo) { _, page in
                guard let page else { return }
                // المطلوبة قد تكون شفعيّة، والعَرضة تُعرف بأولى صفحتيها — فيُقفز
                // إلى عَرضتها لا إلى هويّةٍ لا وجود لها في العرض المزدوج.
                let target = leaf(of: page)
                proxy.scrollTo(target, anchor: .center)
                current = target
                jumpTo = nil
            }
        }
    }

    /// بلوغ صفحة البداية: القفزة الأولى تقع قبل أن يبني LazyHStack صفحاتِه فتسقط
    /// صامتة، ويستقرّ العرض على أوّل صفحة بينما يقول الشريط رقمَ المطلوبة — فتُعاد
    /// المحاولة إطارًا بعد إطار حتى يستجيب. بلا حركة: الوصول مقصود لا رحلة.
    @MainActor
    private func land(_ proxy: ScrollViewProxy) async {
        let target = leaf(of: startPage)
        landed = false
        // العرض لا يخبر أنّ القفزة سقطت — يبقى `current` على المطلوب والصفحةُ أوّلُ صفحة —
        // فلا سبيل إلى التحقّق، والعلاج إعادةُ الطلب على مدى إطارات حتى يعرف العرضُ قياسَه.
        // ثلاث محاولات في جزءٍ من العُشر، تقع كلّها تحت حركة الدفع فلا تُرى، وبلا تحريك.
        for delay in [0, 16, 100] {
            if delay > 0 {
                try? await Task.sleep(for: .milliseconds(delay))
                if Task.isCancelled { return }
            }
            proxy.scrollTo(target, anchor: .center)
            current = target
        }
        landed = true
        report(target)
    }

    /// العودة إلى الصفحة المقروءة بعد تغيّر العرض، بالمحاولات نفسها التي يبلغ بها
    /// العرضُ صفحةَ البداية: القياس الجديد لا يستقرّ في الإطار الأول.
    @MainActor
    private func realign(_ proxy: ScrollViewProxy, to page: Int) async {
        for delay in [0, 16, 100] {
            if delay > 0 {
                try? await Task.sleep(for: .milliseconds(delay))
                if Task.isCancelled { return }
            }
            proxy.scrollTo(page, anchor: .center)
            current = page
        }
    }

    /// أولى صفحتَي العَرضة التي تقع فيها الصفحة — وهي نفسها في الصفحة المفردة.
    private func leaf(of page: Int) -> Int {
        guard spread else { return page }
        return page.isMultiple(of: 2) ? max(1, page - 1) : page
    }

    /// الوقوف على عَرضةٍ بلوغٌ لصفحتيها معًا، والترتيب لازم: الختمة لا تتقدّم
    /// إلا صفحةً بعد صفحة، فلو أُهملت المقابلة وقفت عند أول عَرضة.
    private func report(_ page: Int) {
        shownPage = page
        onPageVisible(page)
        if spread { onFacingPage(min(Quran.pageCount, page + 1)) }
    }

    /// صفحةٌ واحدة كما تُرسم دائمًا — تبنيها العَرضة والصفحة المفردة جميعًا،
    /// فلا يُنسخ رسمُ الصفحة مرّتين.
    @ViewBuilder
    private func pageView(_ page: Int) -> some View {
        // مصحف المدينة يحتاج خطّه وجدوله؛ إن غاب أحدهما (ولا يغيب) عُرضت الصفحة
        // بالرصّ المتّصل بدل أن تُرسم بخطٍّ ليس خطَّ المصحف.
        if madinah, MadinahMushaf.isAvailable {
            MadinahPageView(page: page, palette: palette,
                            bookmarks: bookmarks, highlights: highlights,
                            noted: noted,
                            playing: playing, selected: selected,
                            isDark: isDark,
                            bottomInset: bottomInset, playerOverlay: playerOverlay,
                            onTapAyah: onTapAyah,
                            spineOnLeft: spread ? !page.isMultiple(of: 2) : nil,
                            onTapEmpty: onTapEmpty)
        } else {
            MushafPageContent(page: page, palette: palette, scale: scale,
                              bookmarks: bookmarks, highlights: highlights,
                              noted: noted,
                              playing: playing, selected: selected,
                              isDark: isDark, framed: framed,
                              bottomInset: bottomInset, playerOverlay: playerOverlay,
                              onTapAyah: onTapAyah, onTapEmpty: onTapEmpty)
        }
    }

    /// عَرضة: الأولى يمينًا وتاليتها يسارًا — الترتيب من اتجاه البيئة، والتطبيق عربي.
    /// وكل صفحة تقيس ملاءمتها داخل نصفها وحده لأن لكلٍّ قارئَ هندسةٍ خاصًّا بها،
    /// فيُصغَّر خطّها على نصف العرض لا على العرض كلّه ولا يفيض النصّ.
    private func spreadLeaf(_ first: Int) -> some View {
        HStack(spacing: 0) {
            pageView(first)
            // صفحات المدينة ترسم كعبها بنفسها؛ فلا يُضاف خيطٌ ثالث بينهما.
            if !madinahPages { gutter }
            pageView(first + 1)
        }
    }

    /// ثنية المصحف بين الصفحتين — خيطٌ خافت يفصل ولا يقطع، ينتهي حيث ينتهي
    /// النصّ فلا يمضي تحت الشريط السفلي.
    private var gutter: some View {
        Rectangle()
            .fill(palette.hairline)
            .frame(width: 1)
            .padding(.top, 22)
            .padding(.bottom, bottomInset + 22)
    }
}

/// محتوى صفحة واحدة من المصحف.
private struct MushafPageContent: View {
    let page: Int
    let palette: ReadingPalette
    let scale: Double
    let bookmarks: Set<AyahRef>
    let highlights: [String: String]
    /// آيات لها تدبّر مكتوب — علامةٌ صغيرة عند ميداليتها لا غير.
    var noted: Set<AyahRef> = []
    var playing: AyahRef? = nil
    /// الآية المنقورة — تُبرَز فوق تظليل التلاوة وألوان القارئ.
    var selected: AyahRef? = nil
    let isDark: Bool
    var framed: Bool = false
    var bottomInset: CGFloat = 0
    /// ما يعلو الصفحة من شريط التلاوة زائدًا على شريط الموضع. لا يدخل في حساب الملاءمة
    /// (فلا يُعاد ضبط الخطّ عند تشغيل القارئ)، وإنما يُفسح له أسفل المحتوى ويُطلَق التمرير
    /// بقدره — فيبلغ القارئ ما غطّاه الشريط بتمريرةٍ يسيرة بدل أن تتبدّل صفحته كلّها.
    var playerOverlay: CGFloat = 0
    let onTapAyah: (AyahRef) -> Void
    var onTapEmpty: () -> Void = {}
    @Environment(\.mushafPure) private var pure
    /// المتاح خارج القراءة الصافية: عليه تُرصّ الصفحة في الحالين، فلا يُعاد رصّها تحت
    /// عين القارئ حين يغيب الشريطان أو يعودان — تُوسَّط في الصافية لا غير.
    @State private var chromeAvailable: CGFloat?
    /// بُعيد الخروج من الصافية: الشريطان يعودان بالتدريج، فلا يُعاد الرصّ على مقاسٍ عابر.
    @State private var settling = false
    @State private var latestLive: CGFloat = 0
    /// الملاءمة المستقرّة لكل صفحةٍ بمقاسها: القلّاب قد يبني الورقة من جديد حين تتبدّل
    /// الصافية فتضيع حالتها، فتُستعاد منه بدل أن يُعاد حسابها من ١ (وقد يستقرّ الحساب
    /// على غير ما استقرّ عليه أوّلًا فينكسر السطر بخلافه).
    @MainActor private static var settled: [String: (available: CGFloat, fit: Double)] = [:]
    /// المتاح خارج الصافية بعرض الشاشة — واحدٌ للصفحات كلّها، فالورقة التي تُبنى في الصافية
    /// تُرصّ عليه لا على مقاسٍ عابر.
    @MainActor private static var chromeByWidth: [String: CGFloat] = [:]

    // MARK: ملاءمة الصفحة للشاشة

    /// معامل التصغير التلقائي لهذه الصفحة وحدها (١ = بلا تصغير). الصفحة الممتلئة
    /// تطول عن الشاشة بمكبِّر الخطّ أو بحجم نصّ النظام، فتُقاس وتُصغَّر حتى تظهر
    /// كاملةً بلا تمرير كالمصحف المطبوع — إن فعّل القارئ «الصفحة كاملة على الشاشة».
    @State private var fit: Double = 1
    /// عدد جولات الملاءمة منذ آخر إعادة ضبط — سقفٌ يمنع حلقة قياس/رسم لا تنتهي.
    @State private var fitPasses = 0
    /// آخر ارتفاع مقيس لكومة الصفحة — يُعاد استعماله حين يتبدّل المتاح لا المحتوى.
    @State private var measured: CGFloat = 0
    /// الصفحة أطول من المتاح رغم أقصى تصغير (أو قبل اكتمال الملاءمة) — فيبقى التمرير.
    @State private var overflows = false
    /// أحجام «إمكانية الوصول» في الخط الديناميكي: المستخدم كبّر عمدًا، فلا تُصغَّر الصفحة عليه.
    @Environment(\.dynamicTypeSize) private var typeSize

    /// أصغر معامل مسموح: أدنى منه يضيق النصّ الشرعي عن القراءة، فيُترك التمرير للباقي.
    /// ٠٫٦٢ (نحو ١٤ نقطة) كي تدخل الصفحات الكثيفة كاملةً كما طلب صاحب التطبيق —
    /// ٠٫٧٥ كان يقف قبل أن تدخل صفحةٌ كصفحة ٣ فيبقى آخر سطرها تحت شريط الموضع.
    private static let minFit = 0.62
    /// هامش التنفّس بين ذيل الصفحة (رقمها) والشريط السفلي.
    private static let breathing: CGFloat = 12
    /// هوامش الفرعين الرأسية: سادة ١٢ فوق؛ مؤطَّرة ١٠ خارج الإطار و٢٠ داخله فوق
    /// و١٦ داخله تحت — والحافّة السفلية للفرعين تأتي من الشريط السفلي وهامش التنفّس.
    private static let plainTop: CGFloat = 12
    private static let framedOuterTop: CGFloat = 10
    private static let framedInnerTop: CGFloat = 20
    private static let framedInnerBottom: CGFloat = 16
    /// ما تأكله هوامش الفرع من الارتفاع فوق المحتوى (الإطار خلفيةٌ لا يزيد الارتفاع شيئًا).
    private var verticalInsets: CGFloat {
        framed ? Self.framedOuterTop + Self.framedInnerTop + Self.framedInnerBottom
               : Self.plainTop
    }
    /// المقياس الفعلي للرسم: مكبِّر القارئ مضروبًا في معامل الملاءمة. والورقة التي يبنيها
    /// القلّاب من جديد تُرسم أوّل مرّة بآخر ملاءمةٍ استقرّت لصفحتها، لا بـ١ ثم تصغر أمام العين.
    private var drawScale: Double { scale * (fitLive ? fit : (Self.lastFit[lastFitKey] ?? fit)) }
    private var lastFitKey: String { "\(page)|\(framed)|\(scale)|\(store.fitPage)" }
    @MainActor private static var lastFit: [String: Double] = [:]
    @State private var fitLive = false

    /// جولة ملاءمة: الارتفاع ينمو مع المقياس شبه تربيعيًّا (سطورٌ أكثر وأطول)،
    /// فالجذر التربيعي للنسبة يقرّب في جولةٍ أو جولتين، مع هامش ١٫٥٪ احتياطًا.
    private func refit(measured h: CGFloat, available: CGFloat) {
        if !fitLive, let last = Self.lastFit[lastFitKey] { fit = last }
        fitLive = true
        guard store.fitPage, available > 0, h > 0 else { overflows = false; return }
        let over = h > available + 1
        overflows = over
        // حجم إمكانية الوصول يُلغي التصغير لا التمرير: overflows بقيت صادقة فيبقى التمرير.
        guard !typeSize.isAccessibilitySize else { return }
        guard over, fitPasses < 4, fit > Self.minFit else { return }
        let next = max(Self.minFit, fit * sqrt(Double(available / h)) * 0.985)
        guard abs(next - fit) > 0.002 else { return }
        fitPasses += 1
        fit = next
    }

    /// إعادة الضبط حين يتبدّل المكبِّر أو المتاح: الرجوع إلى ١ يغيّر الارتفاع فيعيد
    /// القياسُ الملاءمةَ من جديد؛ وإن كان ١ أصلًا لم يتغيّر شيء، فتُحسب بالقياس المحفوظ.
    private func resetFit(available: CGFloat) {
        fitLive = true
        fitPasses = 0
        if fit != 1 { fit = 1 } else { refit(measured: measured, available: available) }
    }

    /// آيات الصفحة مقسومة أشواطًا: كل شوط سورة واحدة، لتظهر فاتحة
    /// السورة الجديدة في موضعها إن بدأت وسط الصفحة.
    private var runs: [[AyahRef]] {
        var out: [[AyahRef]] = []
        for ref in Quran.ayahs(inPage: page) {
            if var last = out.last, last.first?.surah == ref.surah {
                last.append(ref); out[out.count - 1] = last
            } else {
                out.append([ref])
            }
        }
        return out
    }

    var body: some View {
        // الصفحة لا تقصر عن الشاشة: في الصفحتين القصيرتين (١ و٢) كان رقم الصفحة
        // يقف تحت آخر آية وسط الشاشة كرقاقةٍ ضائعة. حدٌّ أدنى للارتفاع يساوي المتاح
        // فيثبت الرقم في ذيل الصفحة ولا يتغيّر شيء في الصفحات الممتلئة.
        // المتاح = ما يُرى فعلًا: ارتفاع الفرع ناقص ما يعلو الحافّة السفلية (شريط
        // الموضع أو المشغّل) وهامش التنفّس، وناقص هوامش الفرع — فيقف رقم الصفحة
        // ظاهرًا فوق الشريط لا تحته.
        // الملاءمة تقيس الارتفاع الطبيعي للكومة نفسها (قبل الحدّ الأدنى) بالمتاح
        // ذاته، وتصغّر الخطّ حتى تدخل الصفحة في الشاشة؛ والتمرير يُعطَّل ما دامت
        // داخلةً، ويبقى لصفحةٍ لا تنزل عن أقصى تصغير.
        GeometryReader { geo in
            let bottomPad = bottomInset + Self.breathing
            // المتاح يُحسب على شريط الموضع وحده؛ والمشغّل يُفسح له بالحشو لا بالحساب.
            let live = max(0, geo.size.height - verticalInsets - bottomPad)
            let memoKey = "\(page)|\(Int(geo.size.width))|\(framed)|\(scale)|\(store.fitPage)"
            let available = chromeAvailable ?? live
            let widthKey = "\(Int(geo.size.width))|\(framed)"
            let contentPad = bottomPad + playerOverlay
            ScrollView {
              Group {
                if framed {
                    measuredStack
                        .frame(minHeight: available, alignment: .top)
                        .padding(.horizontal, MushafFrame.band + 10)
                        .padding(.top, Self.framedInnerTop)
                        .padding(.bottom, Self.framedInnerBottom)
                        .background(MushafFrame(palette: palette))
                        .padding(.horizontal, 12)
                        .padding(.top, Self.framedOuterTop)
                        .padding(.bottom, contentPad)
                        .readableWidth(700)
                } else {
                    measuredStack
                        .frame(minHeight: available, alignment: .top)
                        .padding(.horizontal, 20)
                        .padding(.top, Self.plainTop)
                        .padding(.bottom, contentPad)
                        .readableWidth(700)
                }
              }
              // في الصافية تُوسَّط الصفحة (برصّها نفسه) في الشاشة كلّها. الكومة بارتفاعها
              // الطبيعي أوّلًا: لولا التثبيت لاقترح الإطار الخارجي ارتفاعه عليها فتمدّدت.
              .fixedSize(horizontal: false, vertical: true)
              .frame(minHeight: pure ? geo.size.height : 0, alignment: .center)
            }
            // ما بين الآيات وحولها يُنقر للقراءة الصافية؛ والكلمات أولى بنقرتها.
            .contentShape(Rectangle())
            .onTapGesture { onTapEmpty() }
            .scrollIndicators(.hidden)
            // التمرير يُطلَق ما دام المشغّل يعلو الصفحة، وإلا حُجب آخر سطرٍ خلفه بلا سبيل إليه.
            .scrollDisabled(store.fitPage && !overflows && playerOverlay == 0)
            .onPreferenceChange(PageHeightKey.self) { h in
                measured = h
                refit(measured: h, available: available)
            }
            .onChange(of: store.fitPage) { _, on in
                fitPasses = 0
                if on { refit(measured: measured, available: available) } else { fit = 1; overflows = false }
            }
            .onChange(of: scale) { _, _ in resetFit(available: available) }
            .onChange(of: typeSize) { _, _ in resetFit(available: available) }   // الخروج من حجم إمكانية الوصول يعيد الملاءمة، والدخول إليه يعيد الخطّ إلى ١
            .onChange(of: live) { _, a in
                latestLive = a
                guard !pure, !settling else { return }
                if let c = chromeAvailable, abs(c - a) < 1 { return }
                // يُنتظر استقرار المقاس: الشريطان يعودان من الصافية على دفعات، ومقاسٌ عابر
                // كان يعيد الملاءمة إلى ١ فيكبر الخطّ لحظةً ثم يصغر.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    guard !pure, !settling, abs(latestLive - a) < 1 else { return }
                    if let c = chromeAvailable, abs(c - a) < 1 { return }
                    chromeAvailable = a
                    Self.chromeByWidth[widthKey] = a
                    resetFit(available: a)
                }
            }
            .onAppear {
                latestLive = live
                if let m = Self.settled[memoKey] {
                    chromeAvailable = m.available
                    fit = m.fit
                    fitLive = true
                } else if let c = Self.chromeByWidth[widthKey] {
                    chromeAvailable = c
                } else if !pure {
                    chromeAvailable = live
                    Self.chromeByWidth[widthKey] = live
                }
            }
            .onChange(of: fit) { _, f in
                guard !pure, !settling, let c = chromeAvailable else { return }
                Self.settled[memoKey] = (c, f)
                Self.lastFit[lastFitKey] = f
            }
            .onChange(of: pure) { _, on in
                guard !on else { return }
                settling = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    settling = false
                    let now = latestLive
                    if let c = chromeAvailable, abs(c - now) > 1 {
                        chromeAvailable = now
                        Self.chromeByWidth[widthKey] = now
                        resetFit(available: now)
                    }
                }
            }
        }
        .animation(Motion.snappy, value: selected)
    }

    /// الكومة مع قياس ارتفاعها الطبيعي — القياس على الكومة ذاتها لا على إطار الحدّ الأدنى.
    private var measuredStack: some View {
        pageStack.background(
            GeometryReader { g in
                Color.clear.preference(key: PageHeightKey.self, value: g.size.height)
            }
        )
    }

    private var pageStack: some View {
            VStack(spacing: 14 * drawScale) {
                ForEach(runs, id: \.first) { run in
                    if let first = run.first, first.ayah == 1 {
                        surahHeader(first.surah)
                    }
                    FlowLayout(lineSpacing: 14 * drawScale, wordSpacing: 5 * drawScale) {
                        ForEach(tokens(of: run)) { tokenView($0).flowGlued($0.isMarker) }
                    }
                    // شريط التظليل يُرسم هنا خلف السطور آيةً كاملة من مواضع كلماتها،
                    // لا كلمةً كلمة — داخل تثبيت LTR أدناه كي تطابق إحداثياته الرصّ.
                    .backgroundPreferenceValue(AyahBandKey.self) { ayahBands($0) }
                    // جوهري: FlowLayout يرصّ من اليمين يدويًا، وبيئة RTL
                    // تعكسه تلقائيًا — فيثبَّت LTR هنا وإلا انقلب النص.
                    .environment(\.layoutDirection, .leftToRight)
                    // قارئ الشاشة كان يمشي على كلّ كلمة عنصرًا مستقلًّا بترتيب هندسي
                    // معكوس (بسبب التثبيت LTR) وبلا سمة زرّ؛ فيُقدَّم له بدلها
                    // زرٌّ واحد لكلّ آية بترتيب الآي، مستقلًّا عن هندسة الرصّ.
                    .accessibilityRepresentation {
                        VStack {
                            ForEach(run, id: \.id) { ref in
                                Button(Quran.text(ref) ?? "") { onTapAyah(ref) }
                                    .accessibilityLabel(ayahLabel(ref))
                                    .accessibilityHint(loc("يفتح خيارات الآية"))
                            }
                        }
                    }
                }

                // يدفع رقم الصفحة إلى ذيلها حين تقصر (مع الحدّ الأدنى للارتفاع أعلاه).
                Spacer(minLength: 6)

                Text(page.counterText)
                    .font(.system(size: Theme.scaled(13), weight: .medium, design: Digits.design))
                    .foregroundStyle(palette.secondary)
                    .monospacedDigit()
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .background(Capsule().fill(palette.ink.opacity(0.04)))
                    .overlay(Capsule().strokeBorder(palette.hairline.opacity(0.6), lineWidth: 0.5))
                    // يغيب في القراءة الصافية ويبقى مكانه، فلا يتحرّك من الصفحة سطر.
                    .opacity(pure ? 0 : 1)
                    .accessibilityLabel(loc("صفحة %1$@", page.counterText))
            }
    }

    /// وصف الآية لقارئ الشاشة: نصّها ورقمها، وتُذكر ورقة التدبّر كلامًا لأنها
    /// في الصفحة رسمٌ لا يُقرأ.
    private func ayahLabel(_ ref: AyahRef) -> String {
        let base = loc("%1$@ — الآية %2$@", Quran.text(ref) ?? "", ref.ayah.counterText)
        return noted.contains(ref) ? loc("%1$@ · لديك تدبّر هنا", base) : base
    }

    /// فاتحة سورة تبدأ في هذه الصفحة: إطار مزخرف بالاسم ثم البسملة.
    @ViewBuilder
    private func surahHeader(_ id: Int) -> some View {
        if let su = Quran.surah(id) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ornamentLine
                    EightPointStar(innerRatio: 0.6)
                        .fill(palette.accent.opacity(0.55))
                        .frame(width: 7, height: 7)
                    Text(loc("سُورَةُ %1$@", su.name))
                        .font(Theme.naskhFont(size: 18, scale: min(fit, 1), bold: true))
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .fixedSize()
                    EightPointStar(innerRatio: 0.6)
                        .fill(palette.accent.opacity(0.55))
                        .frame(width: 7, height: 7)
                    ornamentLine
                }
                if su.hasBasmalah, su.id != 1 {
                    let b = AyahTypography.readerBasmala(size: 20, scale: min(scale, 1.4) * fit)
                    Text(b.text)
                        .font(b.font)
                        .foregroundStyle(palette.ink.opacity(0.85))
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var ornamentLine: some View {
        Rectangle()
            .fill(palette.accent.opacity(0.35))
            .frame(height: 1)
    }

    // — الوحدات: كما في العرض السابق —

    private struct Token: Identifiable {
        let id: String
        let text: String
        let ref: AyahRef
        let isMarker: Bool
        let isSajdah: Bool
        var number: Int = 0
        /// ترتيب الكلمة في آيتها وعددها — لوضع الحفظ.
        var wordIndex: Int = 0
        var wordCount: Int = 0
    }

    @EnvironmentObject private var store: AtharStore
    /// الآيات التي كشفها القارئ بالنقر في وضع الحفظ (تُنسى مع الصفحة).
    @State private var revealed: Set<String> = []

    /// هل تُخفى هذه الكلمة؟ ثابتٌ للآية نفسها كي لا يتغيّر بين الرسمات.
    private func isHidden(_ t: Token) -> Bool {
        guard !t.isMarker, !t.isSajdah, !revealed.contains(t.ref.id) else { return false }
        switch store.hifzHide {
        case .off:   return false
        case .words: return t.wordCount >= 3 && (t.wordIndex + t.ref.ayah) % 3 == 2
        case .ends:  return t.wordCount >= 3 && t.wordIndex >= Int(Double(t.wordCount) * 0.6)
        }
    }

    private func tokens(of run: [AyahRef]) -> [Token] {
        var out: [Token] = []
        for ref in run {
            // كلمات المجمع بخطّه إن توفّر (وعلامة السجدة فيها ملتحمة بكلمتها)،
            // وإلا كلمات التطبيق بالنسخ — لا يُخلط في الصفحة خطّان.
            let uthmani = AyahTypography.uthmaniWords(ref)
            let words = uthmani ?? (Quran.text(ref) ?? "").ayahWords
            for (i, w) in words.enumerated() {
                out.append(Token(id: "\(ref.id)-w\(i)", text: w, ref: ref,
                                 isMarker: false, isSajdah: false, wordIndex: i, wordCount: words.count))
            }
            if uthmani == nil, Quran.isSajdah(ref) {
                out.append(Token(id: "\(ref.id)-sj", text: "۩", ref: ref,
                                 isMarker: false, isSajdah: true))
            }
            out.append(Token(id: "\(ref.id)-m", text: "", ref: ref,
                             isMarker: true, isSajdah: false, number: ref.ayah))
        }
        return out
    }

    /// لون شريط الآية: المنقورة أولًا، ثم الجارية في التلاوة، ثم تظليل القارئ.
    private func bandColor(_ ref: AyahRef) -> Color? {
        if ref == selected { return palette.accent.opacity(0.22) }
        if ref == playing { return palette.accent.opacity(0.18) }
        return highlights[ref.id].flatMap(HighlightColor.init(rawValue:))?.color(dark: isDark)
    }

    /// أشرطة التظليل: شريط واحد متّصل لكل آية كقلم التحديد على الورق. كل سطرٍ من
    /// الآية مستطيل يمتدّ نصف مسافة الكلمات (+١) أفقيًّا ونصف مسافة الأسطر رأسيًّا،
    /// فتلتحم الكلمات المتجاورة والأسطر المتتالية كتلةً واحدة؛ والمسار واحد لكل آية
    /// كي لا تتضاعف الشفافية عند التقاء المستطيلات. تُدوَّر الزوايا الخارجية فقط:
    /// الطرف الأيمن من أول سطر (أول كلمة) والطرف الأيسر من آخر سطر (علامة الآية).
    private func ayahBands(_ tokens: [AyahBandToken]) -> some View {
        GeometryReader { g in
            let hx = 5 * drawScale / 2 + 1
            let vy = 14 * drawScale / 2
            ForEach(Self.bands(tokens), id: \.ayah) { band in
                Self.bandPath(band.anchors.map { g[$0] }, hx: hx, vy: vy, radius: 6 * drawScale)
                    .fill(band.color)
            }
        }
    }

    private struct Band { let ayah: String; let color: Color; var anchors: [Anchor<CGRect>] }

    /// كلمات كل آية مجموعةً بترتيب ورودها (ترتيب القراءة).
    private static func bands(_ tokens: [AyahBandToken]) -> [Band] {
        var out: [Band] = []
        for t in tokens {
            if let i = out.firstIndex(where: { $0.ayah == t.ayah }) { out[i].anchors.append(t.anchor) }
            else { out.append(Band(ayah: t.ayah, color: t.color, anchors: [t.anchor])) }
        }
        return out
    }

    /// مسار الشريط من مستطيلات الكلمات: الكلمات المتساوية منتصفًا رأسيًّا على سطرٍ
    /// واحد (FlowLayout يوسّطها في السطر)، فيتّحد كل سطر مستطيلًا واحدًا من أول كلمة
    /// إلى آخرها — فيغطّي حتى فراغ الضبط بين الكلمات لا مسافتها الأصلية فقط.
    private static func bandPath(_ rects: [CGRect], hx: CGFloat, vy: CGFloat, radius: CGFloat) -> Path {
        var lines: [CGRect] = []
        for r in rects.sorted(by: { $0.midY < $1.midY }) {
            if let last = lines.last, abs(r.midY - last.midY) < max(r.height, last.height) / 2 {
                lines[lines.count - 1] = last.union(r)
            } else {
                lines.append(r)
            }
        }
        var path = Path()
        for (i, line) in lines.enumerated() {
            // نصف نقطة زيادة رأسيًّا تُغلق أي شعرة بين سطرين متلاصقين من تقريب الأرقام.
            let rect = line.insetBy(dx: -hx, dy: -(vy + 0.5))
            let r = min(radius, rect.height / 2)
            let first = i == 0, last = i == lines.count - 1
            // الرصّ مثبَّت LTR، فالبادئة (leading) هي اليسار: الآية تبدأ يمينًا وتنتهي يسارًا.
            let shape = UnevenRoundedRectangle(topLeadingRadius: last ? r : 0, bottomLeadingRadius: last ? r : 0,
                                               bottomTrailingRadius: first ? r : 0, topTrailingRadius: first ? r : 0,
                                               style: .continuous)
            path.addPath(shape.path(in: rect))
        }
        return path
    }

    /// خط كلمات الصفحة: خط المجمع حين تُبنى الكلمات من نصّه، وإلا النسخ.
    private var wordFont: Font {
        MadinahMushaf.isAvailable
            ? .custom(AyahTypography.uthmaniFontName, size: 23 * 1.1 * drawScale, relativeTo: .body)
            : Theme.dhikrFont(size: 23, scale: drawScale)
    }

    @ViewBuilder
    private func tokenView(_ t: Token) -> some View {
        let band = bandColor(t.ref)
        let hidden = isHidden(t)
        Group {
            if t.isMarker {
                // الميدالية بارتفاع سطر الكلمات نفسه (نصّ خفيّ بخطّها يحدّد الارتفاع)
                // كي يمتدّ شريط الآية عليها بلا ثلمة وتكبر لمستها — ولا يطول السطر
                // لأنها لا تعلو الكلمات. العلامة المرجعية تبقى على الميدالية ذاتها.
                Text(verbatim: " ")
                    .font(wordFont)
                    .frame(width: 26 * drawScale)
                    .overlay {
                        AyahMedallion(number: t.number, size: 26 * drawScale, tint: palette.accent)
                            .overlay(alignment: .topLeading) {
                                if bookmarks.contains(t.ref) {
                                    Image(systemName: "bookmark.fill")
                                        .font(.system(size: 8))
                                        .foregroundStyle(palette.accent)
                                        .offset(x: -2, y: -3)
                                }
                            }
                            // ورقةٌ صغيرة عند ذيل الميدالية تقول «هنا لك كلام» —
                            // خافتة لا تزاحم حرفًا، وقارئ الشاشة يسمعها في وصف الآية.
                            .overlay(alignment: .bottomTrailing) {
                                if noted.contains(t.ref) {
                                    Image(systemName: "leaf.fill")
                                        .font(.system(size: 7))
                                        .foregroundStyle(palette.accent.opacity(0.75))
                                        .offset(x: 2, y: 3)
                                        .accessibilityHidden(true)
                                }
                            }
                    }
            } else {
                Text(t.text)
                    .font(t.isSajdah ? Theme.dhikrFont(size: 23, scale: drawScale) : wordFont)
                    .foregroundStyle(t.isSajdah ? palette.accent : palette.ink)
                    // الكلمة المخفيّة تبقى بحجمها (فلا يتغيّر رصّ السطر) وتُغطّى بلوحٍ ناعم.
                    .opacity(hidden ? 0 : 1)
                    .overlay {
                        if hidden {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(palette.accent.opacity(0.14))
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(palette.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                        }
                    }
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 3)
        // موضع الكلمة يصعد إلى FlowLayout ليُرسم شريط الآية كاملًا خلف السطر —
        // لا شيء يصعد من كلمةٍ في آيةٍ غير مظلَّلة.
        .anchorPreference(key: AyahBandKey.self, value: .bounds) { anchor in
            guard let band else { return [] }
            return [AyahBandToken(ayah: t.ref.id, color: band, anchor: anchor)]
        }
        .contentShape(Rectangle())
        .onTapGesture {
            // في وضع الحفظ: النقرة الأولى تكشف الآية، والثانية تفتح خياراتها.
            if store.hifzHide != .off, !revealed.contains(t.ref.id) {
                withAnimation(Motion.snappy) { _ = revealed.insert(t.ref.id) }
            } else {
                onTapAyah(t.ref)
            }
        }
    }
}

/// موضع كلمةٍ مظلَّلة مع آيتها ولونها — تُجمع في FlowLayout لرسم شريط الآية كاملًا.
private struct AyahBandToken {
    let ayah: String
    let color: Color
    let anchor: Anchor<CGRect>
}

private struct AyahBandKey: PreferenceKey {
    static let defaultValue: [AyahBandToken] = []
    static func reduce(value: inout [AyahBandToken], nextValue: () -> [AyahBandToken]) { value += nextValue() }
}

/// ارتفاع كومة الصفحة الطبيعي — يصعد من خلفية الكومة إلى الصفحة لتقرّر الملاءمة.
private struct PageHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// ارتفاع الشريط السفلي (المشغّل وشريط الآية) كما رُسم — يصعد من الطبقة العلوية إلى القارئ.
private struct BottomBarHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// عرض القارئ المتاح — تُقاس به لوحة التفسير نسبةً لا مقدارًا ثابتًا.
private struct ReaderWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// حساب لوحة التفسير الجانبية — نسبةً من المتاح، وللمصحف أرضٌ لا ينزل عنها.
///
/// كانت أربعمئة نقطةٍ مكتوبة، ولا تصلح مكتوبةً لشيء: على الآيباد في نصف الشاشة
/// المنقسمة تأكل ثلثي العرض فيبقى للمصحف ما لا يُقرأ، وعلى الشاشة الواسعة تبدو
/// شريطًا ضامرًا إلى جانب فراغ. والهاتف المطويّ زاد الأمر بيانًا: داخلُه عريضٌ في
/// صنفَي الحجم معًا، وغلافُه مضغوط — فالمقاس متّصلٌ لا حالتان، وصنفُ الحجم وحده
/// لا يقول كم يسع. فالنسبة تُقاس، ولا لوحة أصلًا إن لم يبقَ للمصحف عرضُ صفحةِ هاتف.
///
/// خارج الشاشة كي يُحسب بأعراض الأجهزة الحقيقية في الاختبار.
enum TafsirPanel {
    static let fraction: CGFloat = 0.36
    static let minWidth: CGFloat = 280
    static let maxWidth: CGFloat = 460
    /// أرض المصحف: عرضُ هاتفٍ قياسيّ — دونه تُصغَّر الصفحة حتى لا تُقرأ.
    static let readerFloor: CGFloat = 380

    /// عرض اللوحة في هذا المتاح، أو nil إن لم يتّسع لها ولأرض المصحف معًا.
    static func width(available: CGFloat) -> CGFloat? {
        guard available > 0 else { return nil }
        let w = min(maxWidth, max(minWidth, available * fraction))
        return available - w >= readerFloor ? w : nil
    }
}

// MARK: - ضوابط القراءة

struct ReaderControls: View {
    /// أعريضةٌ شاشةُ القارئ؟ يُمرَّر من القارئ نفسه لا يُسأل عنه هنا — الورقة
    /// تُعرض ضيّقة على الآيباد فيقول صنف حجمها «مضغوط» وهي فوق شاشةٍ عريضة.
    let wide: Bool
    /// من «مصحف القيام»: حجم خطّه ولون الصفحة وحدهما — لا أوضاع عرضٍ ولا حفظ فيه.
    var qiyam = false

    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss

    /// الوضع الذي نُقر في الشبكة ولم يُطبَّق على المصحف بعد (انظر `ReadingModePicker`) —
    /// خانات الوضع تتبعه فورًا، والمصحف يتبعه بعد لحظة.
    @State private var pendingMode: ReadingMode?
    private var mode: ReadingMode { pendingMode ?? store.readingMode }

    var body: some View {
        ZStack {
            AtharBackground()
            // المحتوى يطول مع مكبِّر الخطّ ومع حجم نصّ النظام، فبلا تمرير
            // تُقتطع «سِمة الصفحة» أسفل الورقة ولا سبيل للوصول إليها.
            ScrollView {
                // هيكلٌ ثابت: الأوضاع الخمسة ثم لون الصفحة في مواضعهما دائمًا، وما يخصّ الوضع
                // المختار في خانةٍ تحتهما تتبدّل وحدها — فلا يقفز شيءٌ فوق إصبع القارئ.
                VStack(alignment: .leading, spacing: 24) {
                    if qiyam {
                        qiyamFont
                    } else {
                        group(loc("displayMode")) {
                            ReadingModePicker(pending: $pendingMode)
                        }
                    }

                    group(loc("pageTheme")) {
                        HStack(spacing: 10) {
                            ForEach(ReadingTheme.allCases) { theme in
                                themeChip(theme)
                            }
                        }
                        // الوضع الليلي التلقائي: بين العشاء والفجر يُقرأ على ورق الليل مهما كانت السِمة.
                        toggleRow(loc("ليلي تلقائيًّا"),
                                  isOn: Binding(get: { store.readingThemeAuto }, set: { store.readingThemeAuto = $0 }))
                    }

                    if !qiyam {
                        modeSettings
                    }
                }
                // مقبض السحب من النظام (كسوة الأوراق)، فيبدأ المحتوى تحته بهامشٍ لا بمقبضٍ مرسوم.
                .padding(.top, Theme.Space.xl)
                .padding(.horizontal, 22)
                // فسحةٌ أسفل آخر قسم: بلا هذا يلتصق آخر قسمٍ بحافّة الورقة فيُظنّ مقصوصًا.
                .padding(.bottom, 40)
            }
        }
    }

    /// قسمٌ بعنوانه — عنوان مجموعات الإعدادات نفسه.
    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsGroupTitle(text: title)
            content()
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title).font(Theme.display(14, weight: .medium)).foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surfaceAlt))
    }

    /// خانة الوضع: ما يخصّه وحده، تحت الهيكل الثابت. خانات الأوضاع الخمسة مرسومةٌ كلّها
    /// بعضُها فوق بعض، والظاهر خانة المختار وحده — فارتفاع الخانة ارتفاع أطولها دائمًا،
    /// ولا يتحرّك شيءٌ ولا يطول عند التبديل: تتلاشى خانةٌ في أخرى في مكانها.
    private var modeSettings: some View {
        ZStack(alignment: .top) {
            ForEach(ReadingMode.allCases) { m in
                let on = m == mode
                slot(for: m)
                    .opacity(on ? 1 : 0)
                    .allowsHitTesting(on)
                    .accessibilityHidden(!on)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .animation(.easeInOut(duration: 0.18), value: mode)
    }

    @ViewBuilder
    private func slot(for mode: ReadingMode) -> some View {
        // الشاشة العريضة تحمل أكثر من صفحة؛ وفي التمرير المتّصل لا صفحات.
        // والتصغير التلقائي للصفحة في وضعَي الرصّ المتّصل وحدهما.
        let paged = mode != .ayah && mode != .comfort
        VStack(alignment: .leading, spacing: 24) {
            // الإخفاء لا يُطبَّق إلا في أوضاع الصفحة (AyahListPage لا تعرفه). أوّلَ الخانة: فيبقى
            // في موضعه نفسه بين أوضاع الصفحة الثلاثة ولا يتلاشى في مكانٍ ليظهر في آخر.
            if paged {
                group(loc("وضع الحفظ")) {
                    HStack(spacing: 10) {
                        ForEach(HifzHide.allCases) { h in
                            let on = store.hifzHide == h
                            Button {
                                store.hifzHide = h
                                Haptics.tap(enabled: store.hapticsEnabled)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: h.icon).font(.system(size: Theme.scaled(13)))
                                    Text(h.title).font(Theme.display(13, weight: on ? .semibold : .regular))
                                }
                                .foregroundStyle(on ? Theme.onAccent : Theme.inkSoft)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(on ? Theme.accent : Theme.surfaceAlt))
                            }
                            .pressable()
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
            }

            // مصحف المدينة بمقاس صفحته كما طُبع: لا مكبِّر له، فالسطر لا يُعاد كسره.
            if mode == .comfort {
                comfortFont
            } else if mode != .madinah {
                mushafFont
            }

            if (wide && paged) || mode == .page || mode == .framed {
                VStack(alignment: .leading, spacing: 10) {
                    if wide && paged {
                        Picker("", selection: spreadChoice) {
                            ForEach(MushafSpread.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .accessibilityLabel(loc("عرض الشاشة العريضة"))
                    }
                    if mode == .page || mode == .framed {
                        toggleRow(loc("الصفحة كاملة على الشاشة"),
                                  isOn: Binding(get: { store.fitPage }, set: { store.fitPage = $0 }))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// مكبِّر أوضاع الرصّ المتّصل و«آية آية»، ومعاينته بالبسملة.
    private var mushafFont: some View {
        VStack(spacing: 12) {
            HStack {
                // اسمٌ يميّزه عن «حجم الخط» في الإعدادات (الأذكار) وعن مكبِّر القراءة المريحة.
                Text(loc("حجم خط المصحف")).font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Text(verbatim: Int((store.mushafFontScale * 100).rounded()).percentText)
                    .font(Theme.display(14)).foregroundStyle(Theme.inkSoft).monospacedDigit()
            }
            HStack(spacing: 12) {
                Button { bump(-0.1) } label: { stepper(large: false) }
                    .accessibilityLabel(loc("تصغير الخط"))
                Slider(value: Binding(get: { store.mushafFontScale },
                                      set: { store.mushafFontScale = $0 }),
                       in: 0.7...2.2, step: 0.05)
                    .tint(Theme.accent)
                    .accessibilityLabel(loc("حجم خط المصحف"))
                Button { bump(0.1) } label: { stepper(large: true) }
                    .accessibilityLabel(loc("تكبير الخط"))
            }
            // البسملة من البيانات لا مكتوبةً هنا، ولا تمرّ بجدول الترجمة.
            let b = AyahTypography.readerBasmala(size: 21, scale: store.mushafFontScale)
            Text(b.text)
                .font(b.font)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surfaceAlt))
                .animation(Motion.snappy, value: store.mushafFontScale)
        }
    }

    /// اختيار الشاشة العريضة — تُحسّ نقرتُه كما تُحسّ رقائق وضع العرض المجاورة.
    private var spreadChoice: Binding<MushafSpread> {
        Binding(get: { store.mushafSpread },
                set: { store.mushafSpread = $0; Haptics.tap(enabled: store.hapticsEnabled) })
    }

    private func bump(_ d: Double) {
        store.mushafFontScale = max(0.7, min(2.2, store.mushafFontScale + d))
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    /// مكبِّر «القراءة المريحة»: مقياسُها وحدها، ومعاينتُه بخطّها.
    private var comfortFont: some View {
        VStack(spacing: 12) {
            HStack {
                Text(loc("حجم خط القراءة المريحة")).font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Text(verbatim: Int((store.comfortScale * 100).rounded()).percentText)
                    .font(Theme.display(14)).foregroundStyle(Theme.inkSoft).monospacedDigit()
            }
            HStack(spacing: 12) {
                Button { bumpComfort(-0.1) } label: { stepper(large: false) }
                    .accessibilityLabel(loc("تصغير الخط"))
                Slider(value: Binding(get: { store.comfortScale }, set: { store.comfortScale = $0 }),
                       in: ComfortPace.minScale...ComfortPace.maxScale, step: 0.05)
                    .tint(Theme.accent)
                    .accessibilityLabel(loc("حجم خط القراءة المريحة"))
                Button { bumpComfort(0.1) } label: { stepper(large: true) }
                    .accessibilityLabel(loc("تكبير الخط"))
            }
            Text(MadinahMushaf.book?.basmala ?? Quran.basmalah)
                .font(MadinahMushaf.isAvailable
                      ? .custom(MadinahTypesetter.fontName, fixedSize: 20 * store.comfortScale)
                      : Theme.dhikrFont(fixed: 18 * store.comfortScale))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surfaceAlt))
                .animation(Motion.snappy, value: store.comfortScale)
        }
    }

    /// مكبِّر «مصحف القيام»: حجمه وحده، ومعاينته ببسملة المجمع.
    private var qiyamFont: some View {
        VStack(spacing: 12) {
            HStack {
                Text(loc("حجم خط مصحف القيام")).font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
            }
            HStack(spacing: 12) {
                Button { store.qiyamFontSize -= 1; Haptics.tap(enabled: store.hapticsEnabled) } label: { stepper(large: false) }
                    .accessibilityLabel(loc("تصغير الخط"))
                Slider(value: Binding(get: { store.qiyamFontSize }, set: { store.qiyamFontSize = $0 }),
                       in: AtharStore.qiyamFontRange, step: 1)
                    .tint(Theme.accent)
                    .accessibilityLabel(loc("حجم خط مصحف القيام"))
                Button { store.qiyamFontSize += 1; Haptics.tap(enabled: store.hapticsEnabled) } label: { stepper(large: true) }
                    .accessibilityLabel(loc("تكبير الخط"))
            }
            Group {
                if let basmala = AyahTypography.uthmaniBasmala {
                    Text(basmala).font(.custom(MadinahTypesetter.fontName,
                                               fixedSize: store.qiyamFontSize * AyahTypography.uthmaniScale))
                } else {
                    Text(Quran.basmalah).font(Theme.dhikrFont(fixed: store.qiyamFontSize))
                }
            }
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surfaceAlt))
            .animation(Motion.snappy, value: store.qiyamFontSize)
        }
    }

    private func bumpComfort(_ d: Double) {
        store.comfortScale = store.comfortScale + d
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    /// «أ» صغيرة وكبيرة كمكبِّر الإعدادات: رمزا النظام يرسمان «A» لاتينية في تطبيقٍ عربيّ.
    private func stepper(large: Bool) -> some View {
        Text("أ")
            .font(.system(size: Theme.scaled(large ? 21 : 13, cap: 1.35), weight: .medium))
            .foregroundStyle(Theme.inkSoft)
            .frame(width: 38, height: 34)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surfaceAlt))
            // هدف اللمس ٤٤ نقطة حول زرٍّ رسمُه ٣٨×٣٤.
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }

    private func themeChip(_ theme: ReadingTheme) -> some View {
        ReadingThemeChip(theme: theme, on: store.readingTheme == theme) {
            store.readingTheme = theme
            Haptics.tap(enabled: store.hapticsEnabled)
        }
    }
}

// MARK: - رقاقة لون الصفحة

/// رقاقة لون ورق المصحف الواحدة — في ورقة القارئ وفي خطوة المصحف من البداية:
/// الورق بلونه وعليه حرفٌ بحبره، واسمه تحته.
struct ReadingThemeChip: View {
    let theme: ReadingTheme
    let on: Bool
    let action: () -> Void

    var body: some View {
        let p = ReadingPalette.of(theme)
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.paper)
                    Text(verbatim: "ٱ").font(.system(size: Theme.scaled(21, cap: 1.35))).foregroundStyle(p.ink)
                }
                .frame(height: 54)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(on ? Theme.mark : Theme.hairline, lineWidth: on ? 1.5 : 0.75)
                )
                Text(theme.title)
                    .font(Theme.display(12, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.choiceInk(on))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        // كرقائق وضع العرض المجاورة: انضغاطة واحدة لكلّ رقاقة.
        .pressable()
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - اذهب إلى صفحة

/// «أذكر رقم الصفحة، وما في إلّا أن أقرّب لأرى أقرب صورة ثم أسحب» — فصار الرقم
/// نفسه بابًا: يُكتب أو يُجَرّ، ويُقال له إلى أين يمضي قبل أن يمضي.
struct GoToPageSheet: View {
    let start: Int
    let onGo: (Int) -> Void
    /// «احفظ موضعك كقراءة مستقلة» — بجوار «اذهب»: الورقة ورقةُ المواضع، ذهابًا وحفظًا.
    var onSavePosition: (() -> Void)? = nil

    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var typing: Bool
    @State private var mode: JumpMode = .page

    /// بأيّها يذكر القارئ موضعه: بالصفحة أو بالجزء أو بالحزب. وكلّها تنتهي إلى
    /// صفحة، فالقارئ لا يعرف إلا الصفحات.
    enum JumpMode: String, CaseIterable, Identifiable {
        case page, juz, hizb
        var id: String { rawValue }
        /// الحزب لا يُعرض إن غابت بياناته، بدل أن يقفز إلى غير موضعه.
        static var available: [JumpMode] { Quran.hasHizbData ? allCases : [.page, .juz] }
        var title: String {
            switch self {
            case .page: return loc("صفحة")
            case .juz: return loc("جزء")
            case .hizb: return loc("حزب")
            }
        }
        var fieldLabel: String {
            switch self {
            case .page: return loc("رقم الصفحة")
            case .juz: return loc("رقم الجزء")
            case .hizb: return loc("رقم الحزب")
            }
        }
        var bound: Int {
            switch self {
            case .page: return Quran.pageCount
            case .juz: return Quran.juzCount
            case .hizb: return Quran.hizbCount
            }
        }
        /// الصفحة المقصودة من الرقم المكتوب — وأوّل الجزء أو الحزب صفحةٌ كسائرها.
        func page(_ n: Int) -> Int {
            switch self {
            case .page: return n
            case .juz: return Quran.page(of: Quran.firstAyah(ofJuz: n))
            case .hizb: return Quran.firstPage(ofHizb: n)
            }
        }
        /// رقم الصفحة بلغة هذا الوضع — ليبدأ الحقل من موضع القارئ.
        func number(ofPage p: Int) -> Int {
            switch self {
            case .page: return p
            // بقاعدة المسطرة نفسها ليتّفق الجزء والحزب في كل صفحة.
            case .juz: return MushafPosition.juz(ofPage: p)
            case .hizb: return Quran.hizb(ofPage: p).hizb
            }
        }
    }

    /// ما في الحقل رقمًا قائمًا في مداه — وما خرج عنه فلا وجهة له.
    private var number: Int? {
        guard let n = text.bareNumberValue, (1...mode.bound).contains(n) else { return nil }
        return n
    }

    /// الصفحة التي سيقف عندها القارئ فعلًا.
    private var page: Int? { number.map(mode.page) }

    /// المنزلق لا يقبل الفراغ: يقف على المكتوب إن صحّ، وإلا على موضع القارئ.
    private var slider: Binding<Double> {
        Binding(get: { Double(number ?? mode.number(ofPage: start)) },
                set: { text = Int($0.rounded()).digits })
    }

    var body: some View {
        ZStack {
            AtharBackground(tint: Theme.gold)
            ScrollView {
                VStack(spacing: Theme.Space.lg) {
                    Text(loc("اذهب إلى موضع"))
                        .font(Theme.display(19, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)

                    // بالصفحة أو بالجزء أو بالحزب: كلّها موضعٌ يُحفظ، ومن حفظ جزءه أو حزبه لا يلزمه أن يحسب صفحته.
                    Picker("", selection: $mode) {
                        ForEach(JumpMode.available) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .accessibilityLabel(loc("اذهب إلى موضع"))

                    // الحقل يُكتب بصيغة الأرقام المختارة، ويُقرأ منه الغربي والهندي جميعًا.
                    TextField("", text: $text)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(.system(size: Theme.scaled(34, cap: 1.35), weight: .semibold, design: Digits.design))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                        .focused($typing)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .fill(Theme.surfaceAlt))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .strokeBorder(Theme.hairline.opacity(0.6), lineWidth: 0.5))
                        .accessibilityLabel(mode.fieldLabel)

                    Slider(value: slider, in: 1...Double(mode.bound), step: 1)
                        .tint(Theme.accent)
                        .accessibilityLabel(mode.fieldLabel)
                        .accessibilityValue(loc("%1$@ %2$@ من %3$@", mode.title,
                                                (number ?? mode.number(ofPage: start)).counterText, mode.bound.counterText))

                    destination

                    Button {
                        guard let p = page else { return }
                        Haptics.done(enabled: store.hapticsEnabled)
                        onGo(p)
                        dismiss()
                    } label: {
                        // زرٌّ مسطّح: لونٌ مصمَت بلا تدرّج ولا توهّج.
                        Text(loc("اذهب"))
                            .font(Theme.display(16, weight: .semibold))
                            .foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                                .fill(Theme.accent))
                    }
                    .pressable()
                    .disabled(page == nil)
                    .opacity(page == nil ? 0.45 : 1)

                    if let onSavePosition {
                        Button {
                            dismiss()
                            onSavePosition()
                        } label: {
                            // الشاخصة رمزُ «قراءاتي» في المصحف، فلا تُشبه «العلامات».
                            Label(loc("احفظ الموضع كقراءة مستقلة"), systemImage: "signpost.right")
                                .font(Theme.display(15, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                                    .fill(Theme.accent.opacity(0.10)))
                        }
                        .pressable()
                    }

                    Spacer(minLength: 0)
                }
                .padding(.top, Theme.Space.xl)
                .padding(.horizontal, 22)
                // فسحةٌ أسفل آخر قسم: بلا هذا يلتصق «سِمة الصفحة» بحافّة الورقة فيُظنّ مقصوصًا.
                .padding(.bottom, 40)
                .readableWidth(520)
            }
            .scrollIndicators(.hidden)
        }
        .animation(Motion.snappy, value: page)
        // الحقل هو مقصود الورقة، فيُفتح على لوحة المفاتيح — بعد استقرارها كي ترتفع.
        .task {
            text = start.digits
            try? await Task.sleep(for: .milliseconds(350))
            typing = true
        }
        // تبديل الوضع ينقل الرقم إلى مقابله: كان رقمُ الصفحة يبقى في حقل الجزء
        // فيقع خارج ١–٣٠، فيتعطّل «اذهب» ويقول المنزلق شيئًا والحقل شيئًا آخر.
        .onChange(of: mode) { _, m in
            text = m.number(ofPage: start).digits
        }
        .environment(\.layoutDirection, AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection)
    }

    /// إلى أين تمضي هذه الصفحة — سورتها وجزؤها قبل القفز لا بعده.
    @ViewBuilder
    private var destination: some View {
        if let p = page {
            let ref = Quran.firstAyah(ofPage: p)
            HStack(spacing: Theme.Space.sm) {
                IconChip(icon: "doc.plaintext.fill", tint: Theme.gold, size: .sm)
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc("سورة %1$@", Quran.surah(ref.surah)?.name ?? ""))
                        .font(Theme.display(15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    // في وضع الجزء تُذكر صفحته أيضًا: المقصد واحد وإن اختلف مدخله.
                    Text(loc("الجزء %1$@ · صفحة %2$@ · تبدأ بالآية %3$@",
                             Quran.juz(of: ref).counterText, p.counterText, ref.ayah.counterText))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                }
                Spacer(minLength: 4)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(Theme.surfaceAlt))
            .accessibilityElement(children: .combine)
        } else {
            Text(loc("اكتب رقمًا بين %1$@ و%2$@", 1.counterText, mode.bound.counterText))
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkFaint)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - إجراءات الآية

struct AyahActions: View {
    /// جارٍ تصيير بطاقة الآية — ImageRenderer بعرض ١٠٨٠ على الخيط الرئيسي.
    @State private var rendering = false
    @State private var renderFailed = false
    /// إزالة الآية من الحفظ تمحو سجلّ مراجعتها كلّه — فيُستأذن قبلها.
    @State private var confirmForget = false
    @Environment(\.colorScheme) private var actionScheme

    /// يصف ما ستُرسم به البطاقة فعلًا: خط المصحف إن اختير وتيسّر، وإلا النسخ.
    @ViewBuilder
    fileprivate func infoChip(_ text: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: Theme.scaled(10)))
            Text(text).font(Theme.display(12, weight: .medium))
        }
        .foregroundStyle(Theme.gold)
        .padding(.horizontal, 11).padding(.vertical, 6)
        .background(
            Capsule().fill(Theme.gold.opacity(0.12))
                .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.22), lineWidth: 0.5))
        )
    }

    let ref: AyahRef
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    @State private var showTafsir = false
    @State private var showTasmi = false
    @State private var showStudio = false
    @State private var showNote = false
    @State private var shareImage: UIImage?

    private var text: String { Quran.text(ref) ?? "" }
    private var surahName: String { Quran.surah(ref.surah)?.name ?? "" }

    /// طرفٌ من التدبّر في الصفّ: يخبر بوجوده ولا يعرضه كلّه — موضعه المحرّر.
    private var noteGlimpse: String? {
        guard let n = store.note(for: ref) else { return nil }
        let line = NotesView.firstLine(n)
        return line.count > 60 ? String(line.prefix(60)) + "…" : line
    }

    /// «وقفتُ هنا» — زرّ ذهبيّ بارز (متدرّج حين يُوضَع، ناعم حين يُرفَع).
    @ViewBuilder
    private var stopMarkButton: some View {
        let stopped = store.stopMark == ref
        VStack(spacing: 6) {
            Button {
                store.stopMark = stopped ? nil : ref
                Haptics.done(enabled: store.hapticsEnabled)
                dismiss()
            } label: {
                if stopped {
                    HStack(spacing: 8) {
                        Image(systemName: "pin.slash.fill")
                        Text(loc("إزالة علامة التوقف"))
                    }
                    .font(Theme.display(16, weight: .semibold))
                    .softButton(Theme.gold)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "pin.fill")
                        Text(loc("توقفت هنا"))
                    }
                    .font(Theme.display(16, weight: .semibold))
                    .gradientButton(Theme.goldButtonGradient, glow: Theme.gold)
                }
            }
            .pressable()
        }
    }

    var body: some View {
        ZStack {
            AtharBackground()
            // القائمة تطول مع حجم نصّ النظام وطول الآية، والورقة تُفتح على الارتفاع
            // المتوسط؛ فبلا تمرير تُدفن «العلامة» و«الحفظ» و«المشاركة» تحت الحافة.
            ScrollView {
                VStack(spacing: Theme.Space.lg) {
                    // بطاقة الآية أولًا مباشرة — مقبض السحب من النظام (كسوة الأوراق)،
                    // لا مقبضٌ ثانٍ مرسوم تحته.
                    AtharCard(padding: Theme.Space.lg, elevation: .e2) {
                        VStack(spacing: Theme.Space.md) {
                            // خيط ذهبي علوي — كحاشية المصحف المذهّبة
                            Capsule().fill(Theme.goldGradient)
                                .frame(width: 46, height: 3)
                                .opacity(0.8)

                            Text(loc("%1$@ · الآية %2$@", surahName, ref.ayah.counterText))
                                .font(Theme.display(13, weight: .semibold))
                                .foregroundStyle(Theme.accent)

                            MushafAyahText(ref: ref, size: 19)
                                .padding(.horizontal, 4)

                            // معلومات الموضع — ذهبية أنيقة، مكية/مدنية والجزء والصفحة
                            if let su = Quran.surah(ref.surah) {
                                HStack(spacing: Theme.Space.sm) {
                                    infoChip(su.revelation, icon: su.isMakki ? "cube.fill" : "building.2.fill")
                                    infoChip(loc("الجزء %1$@", Quran.juz(of: ref).counterText), icon: "book.closed.fill")
                                    infoChip(loc("صفحة %1$@", Quran.page(of: ref).counterText), icon: "doc.plaintext.fill")
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }

                    // التفسير — أوّل ما يُطلب بعد قراءة الآية، فيتقدّم التظليل والعلامات.
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        showTafsir = true
                    } label: {
                        AtharLinkRow(icon: "text.book.closed.fill", tint: Theme.accent(for: "sea"),
                                     title: loc("التفسير"))
                    }
                    .pressable()

                    // استماع من هذه الآية آيةً آية — للحفظ بالتكرار.
                    Button {
                        AyahAudio.shared.play(from: ref)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            IconChip(icon: "waveform.and.mic", tint: Theme.accent(for: "dusk"), size: .md)
                            Text(loc("استمع من هذه الآية")).font(Theme.display(16, weight: .semibold)).foregroundStyle(Theme.ink)
                            Spacer(minLength: 6)
                            Image(systemName: "play.fill").font(.system(size: Theme.scaled(13), weight: .semibold)).foregroundStyle(Theme.accent(for: "dusk"))
                        }
                        .padding(14)
                        .background(CardSurface(radius: Theme.Radius.lg))
                        .contentShape(Rectangle())
                    }
                    .pressable()

                    // التسميع: اقرأ الآية بصوتك ويُظلَّل الصواب والخطأ.
                    // ورقة لا رابط تنقّل: الورقة هذه بلا NavigationStack فكان الرابط يظهر باهتًا ولا يستجيب.
                    Button { showTasmi = true } label: {
                        HStack(spacing: 12) {
                            IconChip(icon: "mic.fill", tint: Theme.accent(for: "hifz"), size: .md)
                            Text(loc("سمّع هذه الآية")).font(Theme.display(16, weight: .semibold)).foregroundStyle(Theme.ink)
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold)).foregroundStyle(Theme.accent(for: "hifz"))
                        }
                        .padding(14)
                        .background(CardSurface(radius: Theme.Radius.lg))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    // ألوان التظليل — كما يُظلّل القارئ في مصحفه الورقي
                    VStack(alignment: .leading, spacing: 8) {
                        Text(loc("تظليل الآية"))
                            .font(Theme.display(12, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        // الدوائر ٣٤ نقطة وهدف اللمس ٤٤؛ فتضيق المسافة كي لا يتباعد الصف.
                        HStack(spacing: 4) {
                            ForEach(HighlightColor.allCases) { c in
                                let on = store.highlight(ref) == c
                                Button {
                                    store.setHighlight(on ? nil : c, for: ref)
                                    Haptics.tap(enabled: store.hapticsEnabled)
                                } label: {
                                    Circle()
                                        .fill(c.color(dark: actionScheme == .dark))
                                        .frame(width: 34, height: 34)
                                        .overlay(
                                            Circle().stroke(on ? Theme.ink : Theme.hairline,
                                                            lineWidth: on ? 2.5 : 1)
                                        )
                                        .overlay {
                                            if on {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: Theme.scaled(13), weight: .bold))
                                                    .foregroundStyle(Theme.ink)
                                            }
                                        }
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .pressable(scale: 0.9)
                                .accessibilityLabel(c.title)
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }

                            if store.highlight(ref) != nil {
                                Button {
                                    store.setHighlight(nil, for: ref)
                                    Haptics.tap(enabled: store.hapticsEnabled)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: Theme.scaled(12), weight: .semibold))
                                        .foregroundStyle(Theme.inkSoft)
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(Theme.surfaceAlt))
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .pressable(scale: 0.9)
                                .accessibilityLabel(loc("إزالة التظليل"))
                                .transition(.scale.combined(with: .opacity))
                            }
                            Spacer()
                        }
                    }
                    .animation(Motion.snappy, value: store.highlight(ref))

                    // علامة الوقوف — الإجراء الأبرز، ذهبيّ أنيق
                    stopMarkButton

                    SettingsCard {
                        Button {
                            store.toggleBookmark(ref)
                            Haptics.tap(enabled: store.hapticsEnabled)
                            dismiss()
                        } label: {
                            SettingsRow(icon: store.isBookmarked(ref) ? "bookmark.slash.fill" : "bookmark.fill",
                                        tint: Theme.gold,
                                        title: store.isBookmarked(ref) ? loc("إزالة العلامة") : loc("وضع علامة"))
                        }
                        .buttonStyle(.plain)

                        SettingsDivider()
                        // التدبّر بجوار العلامة والتظليل: كلّها أثرٌ يتركه القارئ على آيته.
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            showNote = true
                        } label: {
                            SettingsRow(icon: "square.and.pencil",
                                        tint: Theme.accent(for: "dusk"),
                                        title: noteGlimpse == nil ? loc("اكتب تدبّرك") : loc("تدبّرك في هذه الآية"),
                                        subtitle: noteGlimpse)
                        }
                        .buttonStyle(.plain)

                        SettingsDivider()
                        if store.card(for: ref) != nil {
                            // المضافة سلفًا تُزال من هنا: كان الصف يُعطَّل فلا مخرج من الحفظ
                            // في التطبيق كلّه، ولا حتى «تصفير الإحصائيات» يمسّ البطاقات.
                            Button(role: .destructive) {
                                confirmForget = true
                            } label: {
                                SettingsRow(icon: "brain.head.profile", tint: Theme.danger,
                                            title: loc("إزالة من الحفظ"),
                                            subtitle: loc("مضافة — للمراجعة"))
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button {
                                // بطاقةٌ جديدة موعدها اليوم — كما تُضيف شاشة الحفظ تمامًا.
                                // لا مراجعةً راسبة: تلك تُولَد بـ «تعثّرت فيها ١ مرة» في
                                // آيةٍ لم تُعرض بعد، ولا ناجحة: تلك تزعم حفظًا لم يقع.
                                store.enroll([ref])
                                Haptics.done(enabled: store.hapticsEnabled)
                                dismiss()
                            } label: {
                                SettingsRow(icon: "brain.head.profile", tint: Theme.accent(for: "sea"),
                                            title: loc("أضِف إلى الحفظ"))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // المشاركة كتلةٌ واحدة في آخر الورقة: نصًّا، ثم صورةً جاهزة، ثم تصميمًا في الاستوديو —
                    // كان الاستوديو يفصل التفسير عن التظليل، و«مشاركة كصورة» بعيدةً عنه ثمانية صفوف.
                    SettingsCard {
                        ShareLink(item: "\(text)\n\n[\(surahName): \(ref.ayah.digits)]\n\nمن تطبيق أثر") {
                            SettingsRow(icon: "square.and.arrow.up.fill", tint: Theme.accent, title: loc("مشاركة الآية"))
                        }
                        .buttonStyle(.plain)
                        SettingsDivider()
                        // مشاركة صورة: بطاقة بخطّ المصحف وسطر من تفسير السعدي — تُصيَّر عند الطلب لا في كل رسمة.
                        if let img = shareImage {
                            ShareLink(item: Image(uiImage: img), preview: SharePreview(loc("آية %1$@ من %2$@", ref.ayah.counterText, surahName), image: Image(uiImage: img))) {
                                SettingsRow(icon: "photo.on.rectangle.angled", tint: Theme.accent(for: "sea"), title: loc("مشاركة كصورة"))
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button {
                                rendering = true
                                let snippet = Tafsir.entry(.saadi, for: ref).map { e -> String in
                                    // «» لا ﴿﴾: القوسان المزخرفان غير موجودين في خطّ Noto فيُرسمان مربّعين.
                                    let clean = e.text.replacingOccurrences(of: "{", with: "«").replacingOccurrences(of: "}", with: "»")
                                    return clean.count > 220 ? String(clean.prefix(220)).trimmingCharacters(in: .whitespaces) + "…" : clean
                                }
                                // الضغطة الأولى كانت تُصيّر فقط ثم ينقلب الصفّ إلى مشاركة،
                                // فزرٌّ اسمه «مشاركة» لا يشارك حين يُضغط، ولا مؤشّر انتظار،
                                // ولو عادت الصورة nil لم يقع شيء أبدًا بلا خبر.
                                let img = AyahShareCard.render(ref: ref, tafsir: snippet, scheme: actionScheme, font: store.ayahFont)
                                rendering = false
                                if let img { shareImage = img } else { renderFailed = true }
                            } label: {
                                SettingsRow(icon: "photo.on.rectangle.angled", tint: Theme.accent(for: "sea"),
                                            title: loc("مشاركة كصورة"),
                                            subtitle: rendering ? loc("جارٍ التحضير…") : nil) {
                                    if rendering { ProgressView().controlSize(.small) }
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(rendering)
                        }
                    }

                    // استوديو الآيات: الآية على صورة، ثابتةً أو متحركة.
                    Button { showStudio = true } label: {
                        HStack(spacing: 12) {
                            IconChip(icon: "photo.on.rectangle.angled", tint: Theme.accent(for: "gold"), size: .md)
                            Text(loc("صمّمها صورة أو مقطعًا")).font(Theme.display(16, weight: .semibold)).foregroundStyle(Theme.ink)
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold)).foregroundStyle(Theme.accent(for: "gold"))
                        }
                        .padding(14)
                        .background(CardSurface(radius: Theme.Radius.lg))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 0)
                }
                .padding(.top, Theme.Space.xl)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
        .alert(loc("تعذّر إنشاء الصورة"), isPresented: $renderFailed) {
            Button(loc("حسنًا"), role: .cancel) {}
        } message: {
            Text(loc("حاول مرة أخرى، أو شارك الآية كنص."))
        }
        .confirmationDialog(loc("إزالة الآية من الحفظ؟"), isPresented: $confirmForget, titleVisibility: .visible) {
            Button(loc("إزالة"), role: .destructive) {
                store.forget(ref)
                Haptics.tap(enabled: store.hapticsEnabled)
                dismiss()
            }
            Button(loc("cancel"), role: .cancel) {}
        } message: {
            Text(loc("سيُحذف سجل مراجعتها كاملًا، وإذا أضفتها لاحقًا ستبدأ مراجعتها من جديد."))
        }
        .sheet(isPresented: $showTafsir) {
            TafsirSheet(ref: ref)
                .presentationDetents([.large])
                .atharSheetChrome()
        }
        .sheet(isPresented: $showNote) {
            AyahNoteEditor(ref: ref)
                .sheetCloseButton()
                .presentationDetents([.medium, .large])
                .atharSheetChrome()
        }
        .sheet(isPresented: $showTasmi) {
            NavigationStack {
                TasmiView(refs: [ref])
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(loc("إغلاق")) { showTasmi = false }
                        }
                    }
            }
            .atharSheetChrome()
        }
        .sheet(isPresented: $showStudio) {
            NavigationStack {
                AyahStudioView(initial: StudioPassage(surah: ref.surah, from: ref.ayah, to: ref.ayah),
                               presentedAsSheet: true)
            }
            .atharSheetChrome()
        }
    }
}

// MARK: - عرض آية آية

/// كل آية في بطاقتها — أوضح للقراءة المتأنّية والتدبّر والتظليل.
struct AyahListPage: View {
    let surahId: Int
    let palette: ReadingPalette
    let scale: Double
    let bookmarks: Set<AyahRef>
    let highlights: [String: String]
    /// آيات لها تدبّر مكتوب — ورقة صغيرة في حاشية البطاقة.
    var noted: Set<AyahRef> = []
    var playing: AyahRef? = nil
    /// الآية المنقورة — بطاقتها تُبرَز فوق تظليل التلاوة والألوان.
    var selected: AyahRef? = nil
    let isDark: Bool
    let onTapAyah: (AyahRef) -> Void
    let onVisible: (AyahRef) -> Void

    private var surah: Surah? { Quran.surah(surahId) }

    /// الآيات التي يُرى رأس بطاقتها في الشاشة. الموضعُ (الذيل وآخر قراءة) أعلاها،
    /// لا آخرُ ما رصّته القائمة الكسولة — فقد كانت ترصّ ما تحت الشاشة مسبقًا فيتقدّم الذيل صفحة.
    @State private var onScreen: Set<Int> = []

    var body: some View {
        LazyVStack(spacing: 12) {
            ForEach(1...(surah?.ayahCount ?? 1), id: \.self) { n in
                card(AyahRef(surah: surahId, ayah: n))
                    .onGeometryChange(for: Bool.self) { proxy in
                        let f = proxy.frame(in: .scrollView)
                        let h = proxy.bounds(of: .scrollView)?.height ?? .infinity
                        // يُعدّ ظاهرًا ما بقي منه في الشاشة ما يُقرأ (البطاقة الطويلة يُطوى رأسها).
                        return f.maxY > min(80, h * 0.15) && f.minY < h
                    } action: { shown in
                        if shown { onScreen.insert(n) } else { onScreen.remove(n) }
                        if let top = onScreen.min() { onVisible(AyahRef(surah: surahId, ayah: top)) }
                    }
                    .onDisappear { onScreen.remove(n) }
            }
        }
        .onChange(of: surahId) { _, _ in onScreen = [] }
        .padding(.top, 8)
        .animation(Motion.snappy, value: selected)
    }

    /// بطاقة الآية مفردةً في دالّة: الجسم الواحد الطويل أعجز المُحلِّل عن تحديد نوعه
    /// حين زادته ورقةُ التدبّر شرطًا.
    private func card(_ ref: AyahRef) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AyahMedallion(number: ref.ayah, size: 30 * min(scale, 1.3), tint: palette.accent)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 6) {
                // خط المجمع بنصّه، أو النسخ بنصّ التطبيق إن غاب — لا يُخلط خطّ بغير نصّه.
                if let uthmani = AyahTypography.uthmani([ref], marker: false) {
                    Text(uthmani)
                        .font(AyahTypography.readerFont(size: 23, scale: scale))
                        .foregroundStyle(palette.ink)
                        .lineSpacing(8 * scale)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel(Quran.text(ref) ?? "")
                } else {
                Text(Quran.text(ref) ?? "")
                    .font(Theme.dhikrFont(size: 23, scale: scale))
                    .foregroundStyle(palette.ink)
                    .lineSpacing(14 * scale)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if Quran.isSajdah(ref) {
                    Label(loc("موضع سجدة"), systemImage: "figure.and.child.holdinghands")
                        .font(Theme.display(11, weight: .medium))
                        .foregroundStyle(palette.accent)
                }
            }

            marks(ref)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .fill(fill(ref))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .strokeBorder(palette.hairline.opacity(0.6), lineWidth: 0.5)
        )
        .contentShape(Rectangle())
        .onTapGesture { onTapAyah(ref) }
        // البطاقة عنصر واحد لقارئ الشاشة بسمة زرّ، لا ميدالية ونصّ وعلامة متفرّقة.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(noted.contains(ref) ? loc("لديك تدبّر هنا") : "")
        .accessibilityHint(loc("يفتح خيارات الآية"))
    }

    /// علامات الحاشية: علامة القارئ، وورقة تدبّره — رسمٌ للعين وحدها، وقارئ الشاشة
    /// يسمع «لك تدبّر هنا» قيمةً للبطاقة.
    @ViewBuilder
    private func marks(_ ref: AyahRef) -> some View {
        if bookmarks.contains(ref) {
            Image(systemName: "bookmark.fill")
                .font(.system(size: Theme.scaled(11)))
                .foregroundStyle(palette.accent)
                .padding(.top, 6)
        }
        if noted.contains(ref) {
            Image(systemName: "leaf.fill")
                .font(.system(size: Theme.scaled(10)))
                .foregroundStyle(palette.accent.opacity(0.75))
                .padding(.top, 7)
                .accessibilityHidden(true)
        }
    }

    /// لون بطاقة الآية: المنقورة أولًا، ثم الجارية في التلاوة، ثم تظليل القارئ.
    private func fill(_ ref: AyahRef) -> Color {
        if ref == selected { return palette.accent.opacity(0.22) }
        if ref == playing { return palette.accent.opacity(0.16) }
        return highlights[ref.id].flatMap(HighlightColor.init(rawValue:))?.color(dark: isDark)
            ?? palette.ink.opacity(0.03)
    }
}

// MARK: - الشريط العلوي

/// مقاسات شريط القارئ: دائرة الرجوع ومربّعات الأزرار وكبسولاتها، وهامشا الشريط.
enum ReaderBarMetrics {
    static let circle: CGFloat = 38
    static let glyph: CGFloat = 36
    /// هامش النظام على جانبَي خانة الشريط.
    static let margin: CGFloat = 16

    /// عرض كبسولةٍ فيها `n` من الأزرار: مربّعاتها وما بينها وحشوها.
    static func capsuleWidth(_ n: Int) -> CGFloat {
        CGFloat(n) * glyph + CGFloat(max(0, n - 1)) * 2 + 8
    }
}

/// شاشةٌ ترسم زرّ رجوعها بنفسها: لا يضع الغطاء زرّه فوقها.
struct OwnsBackButtonKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// زرّ النظام مخفيٌّ فيتعطّل معه السحب من الحافّة للرجوع: يُعاد هنا ما دامت الشاشة
/// معروضة، ولا يبدأ السحب إلا إن كان خلفها ما يُرجع إليه. ويُردّ مندوب النظام عند الخروج.
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Host { Host() }
    func updateUIViewController(_ vc: Host, context: Context) {}

    final class Host: UIViewController, UIGestureRecognizerDelegate {
        private weak var original: UIGestureRecognizerDelegate?
        private weak var nav: UINavigationController?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let nav = navigationController, let pop = nav.interactivePopGestureRecognizer else { return }
            if pop.delegate !== self { original = pop.delegate }
            self.nav = nav
            pop.delegate = self
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let pop = nav?.interactivePopGestureRecognizer, pop.delegate === self { pop.delegate = original }
        }

        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            (nav?.viewControllers.count ?? 0) > 1 && nav?.transitionCoordinator == nil
        }
    }
}

// MARK: - إطار صفحة المصحف

/// إطار الصفحة المزخرف كالمصحف المطبوع — خطّان ووُريدات في الأركان،
/// مرسومة كلّها هنا (لا صور مصحف منسوخة)، فتتبع سِمة القراءة وتعمل بلا إنترنت.
struct MushafFrame: View {
    let palette: ReadingPalette

    /// شريطٌ بين خطّين كإطار صفحة المدينة، والنجمة في مربّع الركن بين الخطّين — في وسطه
    /// تمامًا وبينها وبين كلٍّ منهما فسحةٌ واحدة. واستدارة الحدّ الخارجي صغيرةٌ لا يدنو
    /// قوسها من رأس النجمة، فتجلس الأركان الأربعة متماثلةً بأي مقاس.
    static let band: CGFloat = 11
    private static let outerLine: CGFloat = 1.4
    private static let star: CGFloat = 6.5

    var body: some View {
        let outer = RoundedRectangle(cornerRadius: 5, style: .continuous)
        let inner = RoundedRectangle(cornerRadius: 2, style: .continuous)
        ZStack {
            outer.fill(palette.ink.opacity(0.02))
            outer.strokeBorder(palette.accent.opacity(0.50), lineWidth: Self.outerLine)
            inner.strokeBorder(palette.accent.opacity(0.32), lineWidth: 0.8).padding(Self.band)
        }
        .overlay(alignment: .topLeading)     { rosette }
        .overlay(alignment: .topTrailing)    { rosette }
        .overlay(alignment: .bottomLeading)  { rosette }
        .overlay(alignment: .bottomTrailing) { rosette }
    }

    private var rosette: some View {
        // وسط الشريط بين الحدّ الداخلي للخطّ الخارجي والخطّ الداخلي.
        let center = (Self.outerLine + Self.band) / 2
        return EightPointStar(innerRatio: 0.5)
            .fill(palette.accent.opacity(0.55))
            .frame(width: Self.star, height: Self.star)
            .padding(center - Self.star / 2)
    }
}


// MARK: - كبسولة الشريط المسطّحة

private extension View {
    /// رمز زرٍّ في كبسولة الشريط: مربّع لمسٍ بحجم أزرار النظام.
    func barGlyph() -> some View {
        font(.system(size: 17, weight: .regular))
            .frame(width: ReaderBarMetrics.glyph, height: ReaderBarMetrics.glyph)
            .contentShape(Rectangle())
    }

    /// كبسولةٌ مسطّحة بلون سطح الورق وحافّةٍ شعرية — بلا ظلّ.
    func flatBarCapsule(_ palette: ReadingPalette) -> some View {
        padding(.horizontal, 4)
            .background(Capsule().fill(palette.paper))
            .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 0.75))
    }
}

private extension ToolbarContent {
    /// يُسقط زجاج النظام المشترك (iOS 26) عن العنصر: الكبسولة مرسومةٌ بيدنا.
    @ToolbarContentBuilder
    func hidingSharedBackground() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}
