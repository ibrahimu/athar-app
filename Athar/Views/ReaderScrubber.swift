import SwiftUI

/// مسطرة المصحف أسفل القارئ: المصحف كلّه خطٌّ واحد، الجزء فيه علامةٌ طويلة والحزب
/// قصيرة، والموضع إبرةٌ بلون التمييز. يُسحب عليها فتُقلَّب الصفحات معاينةً، وعند
/// الإفلات يُقفز إلى الصفحة؛ والنقر يفتح «اذهب إلى موضع» كما كان شريط الموضع.
///
/// الصفحة ١ في الطرف الأيمن كما يُفتح المصحف. مسطّح: ورقٌ وخطٌّ شعريّ، بلا تدرّج.
struct ReaderScrubber: View {
    /// الصفحة الحاليّة في القارئ.
    let page: Int
    let palette: ReadingPalette
    let hapticsEnabled: Bool
    /// الارتفاع الكامل المحجوز للشريط (بما فيه الفسحة السفلى) — ثابتٌ لتصحّ ملاءمة الصفحة.
    let height: CGFloat
    /// نقرٌ: يفتح «اذهب إلى موضع».
    let onTap: () -> Void
    /// إفلاتٌ على صفحةٍ أخرى، أو خطوةٌ من VoiceOver.
    let onJump: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// الصفحة تحت الإصبع أثناء السحب؛ nil إن لم يكن سحب. حالةُ إيماءةٍ لا @State
    /// لتعود nil وحدها إن أُلغي السحب (مكالمة، مركز التحكّم…) فلا تعلق الفقاعة والإبرة.
    @GestureState(resetTransaction: Transaction(animation: Motion.snappy))
    private var dragPage: Int? = nil
    /// آخر علامةٍ (حزب أو جزء) عبرها السحب — لنقرةٍ لمسيّة عند كل علامة لا كل صفحة.
    @State private var lastTick: Int = 0

    private var shown: Int { dragPage ?? page }

    /// ارتفاع المسطرة نفسها (العلامات والإبرة).
    private static let rulerHeight: CGFloat = 18
    private static let bottomGap: CGFloat = 8

    var body: some View {
        VStack(spacing: 6) {
            labels
            ruler
                .frame(height: Self.rulerHeight)
        }
        .padding(.horizontal, Theme.Space.lg)
        .padding(.top, 8)
        .padding(.bottom, Self.bottomGap)
        .frame(height: height, alignment: .bottom)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            Haptics.tap(enabled: hapticsEnabled)
            onTap()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(for: page))
        .accessibilityValue(loc("صفحة %1$@ من %2$@", page.counterText, Quran.pageCount.counterText))
        .accessibilityHint(loc("اسحب للأعلى أو الأسفل لتقليب الصفحات، أو انقر مرّتين للانتقال إلى موضع"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onTap() }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if page < Quran.pageCount { onJump(page + 1) }
            case .decrement: if page > 1 { onJump(page - 1) }
            @unknown default: break
            }
        }
    }

    // MARK: الحواشي

    private var labels: some View {
        let ref = Quran.firstAyah(ofPage: shown)
        let surahName = Quran.surah(ref.surah)?.name ?? ""
        let juz = Self.juz(ofPage: shown)
        let hizb = Quran.hizb(ofPage: shown)
        // الجزء يمينًا، والصفحة وسورتها في الوسط، والحزب يسارًا (الواجهة من اليمين).
        return ZStack {
            Text(loc("الصفحة %1$@ - سورة %2$@", shown.counterText, surahName))
                .font(Theme.display(12, weight: .semibold, cap: 1.2))
                .foregroundStyle(palette.accent)
                .padding(.horizontal, 64)
            HStack(spacing: 4) {
                Text(loc("الجزء %1$@", juz.counterText))
                Spacer(minLength: 0)
                if Quran.hasHizbData {
                    QuarterMark(quarter: hizb.quarter, tint: palette.secondary)
                        .frame(width: 9, height: 9)
                    Text(loc("الحزب %1$@", hizb.hizb.counterText))
                }
            }
            .font(Theme.display(11, weight: .medium, cap: 1.2))
            .foregroundStyle(palette.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .monospacedDigit()
    }

    // MARK: المسطرة

    private var ruler: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    // خطّ القاعدة الشعريّ.
                    ctx.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)),
                             with: .color(palette.hairline))
                    for tick in Self.ticks {
                        let x = Self.x(of: tick.page, width: size.width)
                        let th: CGFloat = tick.major ? size.height * 0.62 : size.height * 0.34
                        let tw: CGFloat = tick.major ? 1.2 : 1
                        ctx.fill(Path(CGRect(x: x - tw / 2, y: size.height - th, width: tw, height: th)),
                                 with: .color(palette.faint.opacity(tick.major ? 0.75 : 0.45)))
                    }
                }
                // الإبرة: خطٌّ مصمَت بلون التمييز، أطول من كل العلامات.
                Capsule()
                    .fill(palette.accent)
                    .frame(width: 2.5, height: h)
                    .offset(x: Self.x(of: shown, width: w) - 1.25)
                    .animation(dragPage != nil || reduceMotion ? nil : Motion.snappy, value: shown)
            }
            // الحساب بالنقاط من اليسار صراحةً، والصفحة ١ يمينًا مهما كان اتجاه الواجهة.
            .environment(\.layoutDirection, .leftToRight)
            .contentShape(Rectangle())
            .gesture(drag(width: w))
            .overlay(alignment: .topLeading) {
                if let p = dragPage {
                    bubble(for: p)
                        .fixedSize()
                        .alignmentGuide(.leading) { d in
                            // فوق الإبرة، محبوسةً داخل عرض المسطرة.
                            let x = Self.x(of: p, width: w)
                            let left = min(max(x - d.width / 2, 0), max(w - d.width, 0))
                            return -left
                        }
                        .alignmentGuide(.top) { d in d.height + 52 }
                        .environment(\.layoutDirection, .leftToRight)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.92, anchor: .bottom)))
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($dragPage) { v, state, transaction in
                let p = Self.page(atX: v.location.x, width: width)
                let t = Self.tickIndex(of: p)
                if state == nil {
                    // أول السحب: تظهر الفقاعة بحركة، ولا نقرة لمسيّة على علامة البدء.
                    transaction.animation = reduceMotion ? nil : Motion.snappy
                    lastTick = t
                } else if t != lastTick {
                    lastTick = t
                    Haptics.tap(enabled: hapticsEnabled)
                }
                if state != p { state = p }
            }
            .onEnded { v in
                // المعاينة تعود nil وحدها؛ هنا القفز فقط.
                let p = Self.page(atX: v.location.x, width: width)
                if p != page {
                    Haptics.tap(enabled: hapticsEnabled)
                    onJump(p)
                }
            }
    }

    /// معاينة الوجهة أثناء السحب: السورة ورقم أول آيةٍ في الصفحة — بلا نصّ آية.
    private func bubble(for p: Int) -> some View {
        let ref = Quran.firstAyah(ofPage: p)
        return VStack(spacing: 2) {
            Text(loc("سورة %1$@", Quran.surah(ref.surah)?.name ?? ""))
                .font(Theme.display(14, weight: .bold, cap: 1.3))
                .foregroundStyle(palette.ink)
            Text(loc("الآية %1$@ · صفحة %2$@", ref.ayah.counterText, p.counterText))
                .font(Theme.display(11, weight: .medium, cap: 1.3))
                .foregroundStyle(palette.secondary)
                .monospacedDigit()
        }
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.paper))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
    }

    private func accessibilityText(for p: Int) -> String {
        let ref = Quran.firstAyah(ofPage: p)
        let name = Quran.surah(ref.surah)?.name ?? ""
        if Quran.hasHizbData {
            return loc("سورة %1$@ · الجزء %2$@ · الحزب %3$@", name,
                       Self.juz(ofPage: p).counterText, Quran.hizb(ofPage: p).hizb.counterText)
        }
        return loc("سورة %1$@ · الجزء %2$@", name, Self.juz(ofPage: p).counterText)
    }

    // MARK: الحساب

    /// جزء الصفحة بقاعدة الحزب نفسها: الربع الجاري فيها (كل ثمانية أرباعٍ جزء)، فلا
    /// يختلف الجزء والحزب في صفحةٍ يبدأ فيها جزءٌ وسطها (٦٢، ١٢١، ٢٠١، ٥٠٢)، وتوافق
    /// علامات المسطرة. إن غابت بيانات الأرباع فمن أول آيةٍ في الصفحة.
    static func juz(ofPage page: Int) -> Int {
        guard Quran.hasHizbData else { return Quran.juz(of: Quran.firstAyah(ofPage: page)) }
        return (Quran.rub(ofPage: page) - 1) / 8 + 1
    }

    /// علامات المسطرة: بداية كل جزء (طويلة) وكل حزب (قصيرة) بصفحاتها الحقيقية.
    private struct Tick { let page: Int; let major: Bool }
    private static let ticks: [Tick] = {
        if Quran.hasHizbData {
            return (1...Quran.hizbCount).map { Tick(page: Quran.firstPage(ofHizb: $0), major: $0 % 2 == 1) }
        }
        return (1...Quran.juzCount).map { Tick(page: Quran.page(of: Quran.firstAyah(ofJuz: $0)), major: true) }
    }()

    /// صفحات بدايات العلامات مرتّبةً — لمعرفة أيّ علامةٍ تقع فيها الصفحة.
    private static let tickPages: [Int] = ticks.map(\.page)

    private static func tickIndex(of page: Int) -> Int {
        tickPages.lastIndex(where: { $0 <= page }) ?? 0
    }

    /// موضع الصفحة على المسطرة: ١ في الطرف الأيمن، ٦٠٤ في الأيسر.
    static func x(of page: Int, width: CGFloat) -> CGFloat {
        let f = CGFloat(page - 1) / CGFloat(Quran.pageCount - 1)
        return (1 - f) * width
    }

    static func page(atX x: CGFloat, width: CGFloat) -> Int {
        guard width > 0 else { return 1 }
        let f = 1 - min(max(x / width, 0), 1)
        return Int((f * CGFloat(Quran.pageCount - 1)).rounded()) + 1
    }
}

/// مؤشّر الربع بجوار رقم الحزب: دائرةٌ صغيرة يُملأ منها ربعٌ أو نصفٌ أو ثلاثة
/// أرباع، وفي أول الحزب حلقةٌ فارغة. ملءٌ مصمَت بلا تدرّج.
private struct QuarterMark: View {
    let quarter: Int
    let tint: Color

    var body: some View {
        ZStack {
            Circle().strokeBorder(tint, lineWidth: 1)
            if quarter > 0 {
                Sector(fraction: Double(quarter) / 4).fill(tint)
            }
        }
        .accessibilityHidden(true)
    }

    private struct Sector: Shape {
        let fraction: Double
        func path(in rect: CGRect) -> Path {
            var p = Path()
            let c = CGPoint(x: rect.midX, y: rect.midY)
            p.move(to: c)
            p.addArc(center: c, radius: min(rect.width, rect.height) / 2,
                     startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * fraction), clockwise: false)
            p.closeSubpath()
            return p
        }
    }
}
