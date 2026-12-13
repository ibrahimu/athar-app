import SwiftUI

/// «حافة المصحف»: الحافة الأمامية لمصحفٍ ورقيّ يُقلَّب بالإبهام — شريطٌ نحيل على
/// طرف الصفحة الخارجيّ، مرسومٌ حوافَّ ورقٍ متراكبة (خطوطًا شعرية). ما قُرئ من المصحف
/// فوق علامة الموضع حبرٌ تشرّب الورق، وما بقي تحتها ورقٌ لم يُمسّ؛ فطولُ كلٍّ منهما
/// هو سُمكُ ما قُرئ وما بقي. الحزب نجمةٌ صغيرة (۞ مرسومةً لا مكتوبة)، والجزء خطٌّ أطول
/// وأثبت. يُسحب الإبهام عليها فتُعاين الوجهة (السورة والجزء والحزب والصفحة) بنقرةٍ
/// لمسيّة عند كل حزب، وعند الإفلات يُقفز إليها. لا نقر عليها: كان النقر في الشريط
/// يفتح «اذهب إلى موضع» بلا قصد؛ ذاك يفتحه سطر الموضع، وVoiceOver بالنقر المزدوج.
///
/// لا تسرق إيماءات الصفحة: في أوضاع الصفحة لا يُقلَّب إلا بسحبٍ عموديّ في الغالب
/// (فالسحب الأفقيّ تقليبُ صفحةٍ لا قفز)، وفي أوضاع القائمة (الآية، والمريحة) يلزم
/// ضغطٌ قصير قبل السحب، فلا يُؤخذ تمريرُ القائمة قرب الحافة على أنه تقليب.
///
/// أيّ الطرفين؟ المصحف يُفتح من اليمين: كعبه يمين الغلاف، فإذا فُتح كانت الأوراق
/// التي لم تُقرأ بعدُ تحت الصفحة اليسرى، وحافتها الأمامية في أقصى اليسار — هناك
/// يضع القارئ إبهامه ليقلّب إلى ما بعد. فالشريط على الحافة اليسرى فعلًا مهما كان
/// اتجاه الواجهة، وفي العَرضة على الحافة الخارجية للصفحة اليسرى. وطولُه من الأعلى
/// (أول المصحف) إلى الأسفل (آخره)، كما يجري الحبر في `InkStroke` العمودي.
///
/// مسطّح: ورقٌ وخطوطٌ شعرية وحبرٌ مصمَت، بلا تدرّج ولا ظلّ.
struct MushafForeEdge: View {
    /// الصفحة الحاليّة في القارئ.
    let page: Int
    let palette: ReadingPalette
    let hapticsEnabled: Bool
    /// أوضاع القائمة: ضغطٌ قصير قبل السحب، لأنّ التمرير العموديّ نفسه تمريرُ القائمة.
    var requiresHold: Bool = false
    /// إجراء VoiceOver: يفتح «اذهب إلى موضع».
    let onTap: () -> Void
    /// إفلاتٌ على صفحةٍ أخرى، أو خطوةٌ من VoiceOver.
    let onJump: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// الصفحة تحت الإبهام أثناء السحب؛ nil إن لم يكن سحب. حالةُ إيماءةٍ لا @State
    /// لتعود nil وحدها إن أُلغي السحب (مكالمة، مركز التحكّم…) فلا تعلق المعاينة.
    @GestureState(resetTransaction: Transaction(animation: Motion.snappy))
    private var dragPage: Int? = nil
    /// آخر حزبٍ عبره السحب — لنقرةٍ لمسيّة عند كل حزب لا كل صفحة.
    @State private var lastTick: Int = 0

    private var shown: Int { dragPage ?? page }

    /// عرض الحافة المرسومة، وعرض منطقة اللمس (أوسع منها قليلًا ليسهل الإمساك، وضيّقةٌ
    /// كي لا تأخذ من الصفحة ما يُقلَّب منه أو يُمرَّر).
    static let edgeWidth: CGFloat = 11
    static let hitWidth: CGFloat = 20
    /// السحب تقليبٌ إن غلب العموديّ الأفقيَّ بهذه النسبة.
    private static let verticalBias: CGFloat = 1.5
    /// مدّة الضغط قبل السحب في أوضاع القائمة.
    private static let holdDuration: Double = 0.2
    /// فسحةٌ عن حافة الشاشة نفسها — زوايا الشاشة مستديرة.
    private static let outerInset: CGFloat = 3

    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in draw(in: &ctx, size: size, current: shown) }
                    .frame(width: Self.edgeWidth)
                    .padding(.leading, Self.outerInset)
                    .accessibilityHidden(true)
                thumb
                    .offset(x: Self.outerInset - 2, y: Self.y(of: shown, height: h) - 1.5)
                    .animation(dragPage != nil || reduceMotion ? nil : Motion.snappy, value: shown)
            }
            .frame(width: Self.hitWidth, height: h, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(scrub(height: h))
            .overlay(alignment: .topLeading) {
                if let p = dragPage {
                    preview(for: p)
                        .fixedSize()
                        .alignmentGuide(.leading) { _ in -(Self.hitWidth + 6) }
                        .alignmentGuide(.top) { d in
                            // بجوار الإبهام، محبوسةً داخل طول الحافة.
                            let y = Self.y(of: p, height: h)
                            return -min(max(y - d.height / 2, 0), max(h - d.height, 0))
                        }
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.94, anchor: .leading)))
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: Self.hitWidth)
        // الحساب بالنقاط من اليسار صراحةً: الحافة يسارٌ فعلًا والمعاينة عن يمينها.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("حافة المصحف: %1$@", Self.accessibilityText(for: page)))
        .accessibilityValue(loc("صفحة %1$@ من %2$@", page.counterText, Quran.pageCount.counterText))
        .accessibilityHint(loc("مرّر بإصبعٍ واحدة للأعلى أو الأسفل لتقليب الصفحات، أو انقر مرّتين للانتقال إلى موضع"))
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

    // MARK: الرسم

    /// حواف الورق، ثم الأجزاء والأحزاب فوقها. ما فوق الموضع بالحبر، وما تحته خافت.
    private func draw(in ctx: inout GraphicsContext, size: CGSize, current: Int) {
        let w = size.width
        let h = size.height
        let cut = Self.y(of: current, height: h)
        // لغة الحبر (Shared/Ink.swift): ما قُرئ حبر، وما بقي باهت. حواف الورق بالحبر
        // الثاني لأنها كثيفة (خطٌّ كل ثلاث نقاط)، والأجزاء والأحزاب بالحبر نفسه.
        let read = palette.secondary
        let unread = palette.faint

        // الخطّ الخارجيّ: حدّ كتلة الورق نفسها، شعريّ.
        ctx.fill(Path(CGRect(x: 0, y: 0, width: 1, height: h)), with: .color(palette.hairline))

        // حواف الورق: خطٌّ شعريٌّ كل ثلاث نقاط، وأطوالها تتناوب قليلًا كما تتفاوت
        // حواف الأوراق المتراكبة فلا تبدو مسطرة.
        let gap: CGFloat = 3
        var y: CGFloat = 0.5
        var i = 0
        while y < h {
            let len = (i % 3 == 0) ? w * 0.72 : (i % 3 == 1 ? w * 0.52 : w * 0.62)
            ctx.fill(Path(CGRect(x: 1, y: y, width: len, height: 0.5)),
                     with: .color(y <= cut ? read : unread))
            y += gap
            i += 1
        }

        // الأجزاء: خطٌّ بعرض الحافة كلّها وأثبت.
        for p in Self.juzPages {
            let yy = Self.y(of: p, height: h)
            ctx.fill(Path(CGRect(x: 0, y: yy - 0.6, width: w, height: 1.2)),
                     with: .color(yy <= cut ? palette.ink : unread))
        }
        // الأحزاب: نجمةٌ ثمانية صغيرة في داخل الحافة — ۞ مرسومةً.
        for p in Self.hizbPages {
            let yy = Self.y(of: p, height: h)
            let s: CGFloat = 5
            let rect = CGRect(x: w - s - 0.5, y: yy - s / 2, width: s, height: s)
            ctx.fill(EightPointStar(innerRatio: 0.55).path(in: rect),
                     with: .color(yy <= cut ? palette.ink : unread))
        }
    }

    /// علامة الموضع: لسانٌ قصير بلون التمييز يبرز من الحافة إلى الصفحة، كخيط
    /// علامةٍ بين ورقتين.
    private var thumb: some View {
        Capsule()
            .fill(palette.accent)
            .frame(width: Self.edgeWidth + 9, height: 3)
            .accessibilityHidden(true)
    }

    /// معاينة الوجهة أثناء السحب: السورة، ثم الجزء والحزب، ثم الصفحة — بلا نصّ آية.
    private func preview(for p: Int) -> some View {
        let ref = Quran.firstAyah(ofPage: p)
        let hizb = Quran.hizb(ofPage: p)
        return VStack(alignment: .leading, spacing: 3) {
            Text(loc("سورة %1$@", Quran.surah(ref.surah)?.name ?? ""))
                .font(Theme.display(15, weight: .bold, cap: 1.3))
                .foregroundStyle(palette.ink)
            HStack(spacing: 5) {
                Text(loc("الجزء %1$@", Self.juz(ofPage: p).counterText))
                if Quran.hasHizbData {
                    Circle().fill(palette.faint).frame(width: 2.5, height: 2.5)
                    QuarterMark(quarter: hizb.quarter, tint: palette.secondary)
                        .frame(width: 9, height: 9)
                    Text(loc("الحزب %1$@", hizb.hizb.counterText))
                }
            }
            .font(Theme.display(11, weight: .medium, cap: 1.3))
            .foregroundStyle(palette.secondary)
            Text(loc("صفحة %1$@", p.counterText))
                .font(Theme.display(11, weight: .semibold, cap: 1.3))
                .foregroundStyle(palette.accent)
        }
        .monospacedDigit()
        .lineLimit(1)
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.paper))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
    }

    /// إيماءة التقليب بقيمةٍ واحدة لكلا الوضعين: قيمة السحب، أو nil ما دام الضغط لم يكتمل.
    private var scrubGesture: AnyGesture<DragGesture.Value?> {
        if requiresHold {
            return AnyGesture(
                LongPressGesture(minimumDuration: Self.holdDuration)
                    .sequenced(before: DragGesture(minimumDistance: 0))
                    .map { v -> DragGesture.Value? in
                        if case .second(true, let d) = v { return d }
                        return nil
                    }
            )
        }
        return AnyGesture(DragGesture(minimumDistance: 4).map { v -> DragGesture.Value? in v })
    }

    /// أهو سحبٌ عموديّ في الغالب؟ بعد الضغط القصير في أوضاع القائمة القصدُ معلوم.
    private func isScrub(_ v: DragGesture.Value) -> Bool {
        if requiresHold { return true }
        return abs(v.translation.height) > Self.verticalBias * abs(v.translation.width)
    }

    private func scrub(height: CGFloat) -> some Gesture {
        scrubGesture
            .updating($dragPage) { value, state, transaction in
                guard let v = value else { return }
                // السحب الأفقيّ تقليبُ صفحةٍ لا قفز: لا يبدأ التقليب إلا عموديًّا.
                if state == nil, !isScrub(v) { return }
                let p = Self.page(atY: v.location.y, height: height)
                let t = Self.tickIndex(of: p)
                if state == nil {
                    // أول السحب: تظهر المعاينة بحركة، ونقرةٌ لمسيّة بعد الضغط في أوضاع
                    // القائمة تقول إنّ الحافة أمسكت؛ ولا نقرة على حزب البدء غير ذلك.
                    transaction.animation = reduceMotion ? nil : Motion.snappy
                    lastTick = t
                    if requiresHold { Haptics.tap(enabled: hapticsEnabled) }
                } else if t != lastTick {
                    lastTick = t
                    Haptics.tap(enabled: hapticsEnabled)
                }
                if state != p { state = p }
            }
            .onEnded { value in
                // المعاينة تعود nil وحدها؛ هنا القفز فقط، وبالشرط نفسه.
                guard let v = value, isScrub(v) else { return }
                let p = Self.page(atY: v.location.y, height: height)
                if p != page {
                    Haptics.tap(enabled: hapticsEnabled)
                    onJump(p)
                }
            }
    }

    // MARK: الحساب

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
    /// يختلف الجزء والحزب في صفحةٍ يبدأ فيها جزءٌ وسطها (٦٢، ١٢١، ٢٠١، ٥٠٢)، وتوافق
    /// علامات الحافة. إن غابت بيانات الأرباع فمن أول آيةٍ في الصفحة.
    static func juz(ofPage page: Int) -> Int {
        guard Quran.hasHizbData else { return Quran.juz(of: Quran.firstAyah(ofPage: page)) }
        return (Quran.rub(ofPage: page) - 1) / 8 + 1
    }

    /// صفحات بدايات الأجزاء (عدا الأول، فهو رأس الحافة) — بقاعدة الحزب إن وُجدت.
    private static let juzPages: [Int] = {
        if Quran.hasHizbData {
            return stride(from: 3, through: Quran.hizbCount, by: 2).map { Quran.firstPage(ofHizb: $0) }
        }
        return (2...Quran.juzCount).map { Quran.page(of: Quran.firstAyah(ofJuz: $0)) }
    }()

    /// صفحات بدايات الأحزاب التي ليست أوّل جزء — الأخرى يعلّمها خطّ الجزء.
    private static let hizbPages: [Int] = {
        guard Quran.hasHizbData else { return [] }
        return stride(from: 2, through: Quran.hizbCount, by: 2).map { Quran.firstPage(ofHizb: $0) }
    }()

    /// صفحات بدايات ما تُنقر عنده النقرة اللمسيّة مرتّبةً: كل حزب، أو كل جزء إن غابت الأحزاب.
    private static let tickPages: [Int] = {
        if Quran.hasHizbData { return (1...Quran.hizbCount).map { Quran.firstPage(ofHizb: $0) } }
        return (1...Quran.juzCount).map { Quran.page(of: Quran.firstAyah(ofJuz: $0)) }
    }()

    private static func tickIndex(of page: Int) -> Int {
        tickPages.lastIndex(where: { $0 <= page }) ?? 0
    }

    /// موضع الصفحة على الحافة: ١ في الأعلى، ٦٠٤ في الأسفل.
    static func y(of page: Int, height: CGFloat) -> CGFloat {
        CGFloat(page - 1) / CGFloat(Quran.pageCount - 1) * height
    }

    static func page(atY y: CGFloat, height: CGFloat) -> Int {
        guard height > 0 else { return 1 }
        let f = min(max(y / height, 0), 1)
        return Int((f * CGFloat(Quran.pageCount - 1)).rounded()) + 1
    }
}

/// سطر الموضع أسفل القارئ: الجزء والصفحة بحبرٍ ثانٍ هادئ، يُنقر لفتح «اذهب إلى
/// موضع». التقليب نفسه على «حافة المصحف»؛ هذا السطر يقول أين أنت فحسب.
struct ReaderPositionLine: View {
    let page: Int
    let palette: ReadingPalette
    let hapticsEnabled: Bool
    let height: CGFloat
    let onTap: () -> Void

    var body: some View {
        let juz = MushafForeEdge.juz(ofPage: page)
        Button {
            Haptics.tap(enabled: hapticsEnabled)
            onTap()
        } label: {
            HStack(spacing: 8) {
                Text(loc("الجزء %1$@", juz.counterText))
                    .foregroundStyle(palette.accent)
                Circle().fill(palette.faint.opacity(0.5)).frame(width: 3, height: 3)
                Text(loc("صفحة %1$@ من %2$@", page.counterText, Quran.pageCount.counterText))
            }
            .font(Theme.display(12, weight: .medium, cap: 1.2))
            .foregroundStyle(palette.secondary)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("الجزء %1$@ · صفحة %2$@ من %3$@", juz.counterText, page.counterText, Quran.pageCount.counterText))
        .accessibilityHint(loc("يفتح الانتقال إلى موضع"))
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
