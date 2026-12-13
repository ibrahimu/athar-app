import SwiftUI

/// حساب الموضع في المصحف: الجزء بقاعدة الحزب، ونصّ الموضع لـVoiceOver والمعاينة.
enum MushafPosition {
    static func accessibilityText(for p: Int) -> String {
        let ref = Quran.firstAyah(ofPage: p)
        let name = Quran.surah(ref.surah)?.name ?? ""
        if Quran.hasHizbData {
            return loc("سورة %1$@ · الجزء %2$@ · الحزب %3$@", name,
                       juz(ofPage: p).counterText, Quran.hizb(ofPage: p).hizb.counterText)
        }
        return loc("سورة %1$@ · الجزء %2$@", name, juz(ofPage: p).counterText)
    }

    /// جزء الصفحة بقاعدة الحزب نفسها: الربع الجاري فيها (كل ثمانية أرباعٍ جزء)، فلا
    /// يختلف الجزء والحزب في صفحةٍ يبدأ فيها جزءٌ وسطها (٦٢، ١٢١، ٢٠١، ٥٠٢). إن غابت
    /// بيانات الأرباع فمن أول آيةٍ في الصفحة.
    static func juz(ofPage page: Int) -> Int {
        guard Quran.hasHizbData else { return Quran.juz(of: Quran.firstAyah(ofPage: page)) }
        return (Quran.rub(ofPage: page) - 1) / 8 + 1
    }

    /// صفحات بدايات الأجزاء الثلاثين — بقاعدة الحزب إن وُجدت.
    static let juzPages: [Int] = {
        if Quran.hasHizbData {
            return stride(from: 1, through: Quran.hizbCount, by: 2).map { Quran.firstPage(ofHizb: $0) }
        }
        return (1...Quran.juzCount).map { Quran.page(of: Quran.firstAyah(ofJuz: $0)) }
    }()

    /// صفحات ما تُنقر عنده النقرة اللمسيّة مرتّبةً: كل حزب، أو كل جزء إن غابت الأحزاب.
    private static let tickPages: [Int] = {
        if Quran.hasHizbData { return (1...Quran.hizbCount).map { Quran.firstPage(ofHizb: $0) } }
        return (1...Quran.juzCount).map { Quran.page(of: Quran.firstAyah(ofJuz: $0)) }
    }()

    static func tickIndex(of page: Int) -> Int {
        tickPages.lastIndex(where: { $0 <= page }) ?? 0
    }
}

/// شريط الموضع أسفل القارئ: سطرُ «الجزء · صفحة من ٦٠٤» يُنقر لفتح «اذهب إلى موضع»،
/// وتحته خطٌّ شعريّ واحد بعرض الشريط هو المصحف كلّه — يبدأ من اليمين كما يُفتح
/// المصحف، ما قُرئ منه بلون السِّمة وما بقي باهت، ونقطةٌ صغيرة عند الصفحة.
///
/// يُسحب أفقيًّا في أيّ مكانٍ من الشريط: تكبر النقطة، ويصير السطر معاينةَ الوجهة
/// (السورة · الجزء · الحزب · الصفحة)، ونقرةٌ لمسيّة عند كل حزب، وعند الإفلات يُقفز.
/// الشريط خارج مساحة الصفحة فلا ينازع سحبَ تقليب الصفحات، ويظهر ويُطوى معه.
///
/// مسطّح: خطٌّ وحبرٌ مصمَت، بلا تدرّج ولا ظلّ.
struct ReaderPositionLine: View {
    let page: Int
    let palette: ReadingPalette
    let hapticsEnabled: Bool
    let onTap: () -> Void
    /// إفلاتٌ على صفحةٍ أخرى، أو خطوةٌ من VoiceOver.
    let onJump: (Int) -> Void
    /// رقم الصفحة في السطر — يغيب حيث تحمل الصفحةُ رقمها مطبوعًا فيها، فلا يتكرّر.
    var showsPage = true

    /// ارتفاع السطر والخطّ تحته. مجموعهما ارتفاع الشريط، وكلّه منطقة سحب.
    static let textHeight: CGFloat = 30
    static let trackHeight: CGFloat = 22
    static var height: CGFloat { textHeight + trackHeight }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// اتجاه الواجهة خارج الشريط: يعود إليه السطر، والخطّ وإيماءته من اليسار صراحةً.
    @Environment(\.layoutDirection) private var direction
    /// الصفحة تحت الإبهام أثناء السحب؛ حالةُ إيماءةٍ لتعود nil وحدها إن أُلغي السحب.
    @GestureState(resetTransaction: Transaction(animation: Motion.snappy))
    private var dragPage: Int? = nil
    /// آخر حزبٍ عبره السحب — لنقرةٍ لمسيّة عند كل حزب لا كل صفحة.
    @State private var lastTick: Int = 0
    /// الصفحة التي أُفلت عليها ولم يصل إليها القارئ بعد: تبقى النقطة والمعاينة
    /// عليها فلا ترتدّ إلى الموضع القديم لحظةً ثم تقفز.
    @State private var pending: Int? = nil

    private var shown: Int { dragPage ?? pending ?? page }
    private var preview: Int? { dragPage ?? pending }
    private var dragging: Bool { dragPage != nil }

    /// هامش الخطّ من طرفي الشريط، لتبقى النقطة ظاهرةً في أوّله وآخره.
    private static let inset: CGFloat = Theme.Space.xl
    private static let dotRest: CGFloat = 5
    private static let dotDrag: CGFloat = 10

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            VStack(spacing: 0) {
                textButton
                    .environment(\.layoutDirection, direction)
                track(width: w)
            }
            .contentShape(Rectangle())
            // موضع الإبهام يُحسب من اليسار مهما كان اتجاه الواجهة.
            .environment(\.layoutDirection, .leftToRight)
            // أولويةٌ للسحب حين يبدأ (بعد ٦ نقاط)، فيبقى النقر على السطر نقرًا.
            .highPriorityGesture(scrub(width: w))
        }
        .frame(height: Self.height)
        .onChange(of: page) { _, p in if p == pending { pending = nil } }
        .task(id: pending) {
            // احتياط: إن لم تصل الصفحة (قفزٌ رُفض أو تغيّر الوضع) لا تعلق النقطة.
            guard pending != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { pending = nil }
        }
    }

    // MARK: السطر

    private var textButton: some View {
        Button {
            guard preview == nil else { return }
            Haptics.tap(enabled: hapticsEnabled)
            onTap()
        } label: {
            Group {
                if let p = preview { previewText(p) } else { positionText }
            }
            .font(Theme.display(12, weight: .medium, cap: 1.2))
            .foregroundStyle(palette.secondary)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, Self.inset)
            .frame(maxWidth: .infinity)
            .frame(height: Self.textHeight, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(textAccessibility)
        .accessibilityHint(preview == nil ? loc("يفتح الانتقال إلى موضع") : "")
    }

    private var positionText: some View {
        HStack(spacing: 8) {
            Text(loc("الجزء %1$@", MushafPosition.juz(ofPage: page).counterText))
                .foregroundStyle(palette.accent)
            if showsPage {
                separator
                Text(loc("صفحة %1$@ من %2$@", page.counterText, Quran.pageCount.counterText))
            }
        }
    }

    /// المعاينة: اسم السورة بالحبر، والبقيّة بالحبر الثاني، والصفحة بلون السِّمة.
    private func previewText(_ p: Int) -> some View {
        let ref = Quran.firstAyah(ofPage: p)
        return HStack(spacing: 8) {
            Text(loc("سورة %1$@", Quran.surah(ref.surah)?.name ?? ""))
                .font(Theme.display(12, weight: .bold, cap: 1.2))
                .foregroundStyle(palette.ink)
            separator
            Text(loc("الجزء %1$@", MushafPosition.juz(ofPage: p).counterText))
            if Quran.hasHizbData {
                separator
                Text(loc("الحزب %1$@", Quran.hizb(ofPage: p).hizb.counterText))
            }
            separator
            Text(loc("صفحة %1$@", p.counterText))
                .foregroundStyle(palette.accent)
        }
    }

    private var separator: some View {
        Circle().fill(palette.faint.opacity(0.5)).frame(width: 3, height: 3)
    }

    private var textAccessibility: String {
        if let p = preview { return MushafPosition.accessibilityText(for: p) }
        return loc("الجزء %1$@ · صفحة %2$@ من %3$@",
                   MushafPosition.juz(ofPage: page).counterText, page.counterText, Quran.pageCount.counterText)
    }

    // MARK: الخطّ

    private func track(width: CGFloat) -> some View {
        let d = dragging ? Self.dotDrag : Self.dotRest
        let x = Self.x(of: shown, width: width)
        return ZStack(alignment: .leading) {
            Canvas { ctx, size in draw(in: &ctx, size: size, current: shown, ticks: dragging) }
            // الحركة لحجم النقطة وحده؛ موضعها بلا حركة ليبقى مع حدّ اللون خطوةً بخطوة.
            Circle()
                .fill(palette.accent)
                .frame(width: d, height: d)
                .animation(reduceMotion ? nil : Motion.snappy, value: dragging)
                .frame(width: Self.dotDrag, height: Self.dotDrag)
                .offset(x: x - Self.dotDrag / 2)
                .transaction { $0.animation = nil }
        }
        .frame(width: width, height: Self.trackHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("تقليب المصحف"))
        .accessibilityValue(MushafPosition.accessibilityText(for: page) + " · "
                            + loc("صفحة %1$@ من %2$@", page.counterText, Quran.pageCount.counterText))
        .accessibilityHint(loc("مرّر بإصبعٍ واحدة للأعلى أو الأسفل لتقليب الصفحات"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if page < Quran.pageCount { onJump(page + 1) }
            case .decrement: if page > 1 { onJump(page - 1) }
            @unknown default: break
            }
        }
    }

    /// ما قُرئ (من اليمين إلى الموضع) بلون السِّمة، وما بقي باهت. وأثناء السحب
    /// وحده بداياتُ الأجزاء علاماتٍ دقيقة.
    private func draw(in ctx: inout GraphicsContext, size: CGSize, current: Int, ticks: Bool) {
        let w = size.width
        let mid = size.height / 2
        let left = Self.inset, right = w - Self.inset
        let cut = Self.x(of: current, width: w)
        ctx.fill(Path(CGRect(x: left, y: mid - 0.5, width: max(0, cut - left), height: 1)),
                 with: .color(palette.faint.opacity(0.55)))
        ctx.fill(Path(CGRect(x: cut, y: mid - 0.75, width: max(0, right - cut), height: 1.5)),
                 with: .color(palette.accent))
        guard ticks else { return }
        let tick: CGFloat = 6
        for p in MushafPosition.juzPages {
            let xx = Self.x(of: p, width: w)
            ctx.fill(Path(CGRect(x: xx - 0.35, y: mid - tick / 2, width: 0.7, height: tick)),
                     with: .color(palette.faint))
        }
    }

    // MARK: السحب

    private func scrub(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($dragPage) { v, state, transaction in
                // السحب العموديّ ليس تقليبًا: يبدأ أفقيًّا ثم يتبع الإبهام حيث ذهب.
                if state == nil, abs(v.translation.width) < abs(v.translation.height) { return }
                let p = Self.page(atX: v.location.x, width: width)
                let t = MushafPosition.tickIndex(of: p)
                if state == nil {
                    transaction.animation = reduceMotion ? nil : Motion.snappy
                    lastTick = t
                } else if t != lastTick {
                    lastTick = t
                    Haptics.tap(enabled: hapticsEnabled)
                }
                if state != p { state = p }
            }
            .onEnded { v in
                guard abs(v.translation.width) >= abs(v.translation.height) else { return }
                let p = Self.page(atX: v.location.x, width: width)
                // تُحفظ الوجهة قبل القفز لتبقى النقطة والمعاينة عليها حتى تصل الصفحة.
                if p != page {
                    pending = p
                    Haptics.tap(enabled: hapticsEnabled)
                    onJump(p)
                }
            }
    }

    // MARK: الحساب

    /// موضع الصفحة على الخطّ من اليسار: ١ في أقصى اليمين، ٦٠٤ في أقصى اليسار.
    static func x(of page: Int, width: CGFloat) -> CGFloat {
        let span = max(1, width - 2 * inset)
        let f = CGFloat(page - 1) / CGFloat(Quran.pageCount - 1)
        return width - inset - f * span
    }

    static func page(atX x: CGFloat, width: CGFloat) -> Int {
        let span = width - 2 * inset
        guard span > 0 else { return 1 }
        let f = min(max((width - inset - x) / span, 0), 1)
        return Int((f * CGFloat(Quran.pageCount - 1)).rounded()) + 1
    }
}
