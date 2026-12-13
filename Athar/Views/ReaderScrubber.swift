import SwiftUI

/// «حافة المصحف»: أثرُ القراءة على طرف الصفحة — خطٌّ شعريٌّ واحد في الهامش خارج
/// إطار المصحف، ما قُرئ منه حبرٌ وما بقي باهت، ونقطةُ حبرٍ صغيرة عند الموضع. لا
/// شيء غير ذلك ساكنًا: الصفحة للنصّ.
///
/// يُسحب الإبهام عليه فتكبر النقطة قليلًا وتظهر بدايات الأجزاء الثلاثين علاماتٍ
/// دقيقة باهتة، والحزب نقرةٌ لمسيّة لا علامة. المعاينة (السورة والجزء والحزب
/// والصفحة) لا تطفو فوق النصّ: تحلّ محلّ سطر الموضع أسفل القارئ ما دام السحب، ثم
/// يعود (`onPreview`). وعند الإفلات يُقفز إليها. لا نقر عليه: ذاك لسطر الموضع،
/// ولـVoiceOver بالنقر المزدوج.
///
/// لا تسرق إيماءات الصفحة: في أوضاع الصفحة لا يُقلَّب إلا بسحبٍ عموديّ في الغالب
/// (فالسحب الأفقيّ تقليبُ صفحةٍ لا قفز)، وفي أوضاع القائمة (الآية، والمريحة) يلزم
/// ضغطٌ قصير قبل السحب، فلا يُؤخذ تمريرُ القائمة قرب الحافة على أنه تقليب.
///
/// أيّ الطرفين؟ المصحف يُفتح من اليمين، فالأوراق التي لم تُقرأ بعدُ حافتها في أقصى
/// اليسار — هناك يضع القارئ إبهامه. فالخطّ على الحافة اليسرى فعلًا مهما كان اتجاه
/// الواجهة، من الأعلى (أول المصحف) إلى الأسفل (آخره).
///
/// مسطّح: خطٌّ وحبرٌ مصمَت، بلا تدرّج ولا ظلّ.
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
    /// الصفحة تحت الإبهام أثناء السحب، ثم nil — يعرضها سطر الموضع مكان نصّه.
    var onPreview: (Int?) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// الصفحة تحت الإبهام أثناء السحب؛ nil إن لم يكن سحب. حالةُ إيماءةٍ لا @State
    /// لتعود nil وحدها إن أُلغي السحب (مكالمة، مركز التحكّم…) فلا تعلق المعاينة.
    @GestureState(resetTransaction: Transaction(animation: Motion.snappy))
    private var dragPage: Int? = nil
    /// آخر حزبٍ عبره السحب — لنقرةٍ لمسيّة عند كل حزب لا كل صفحة.
    @State private var lastTick: Int = 0
    /// الصفحة التي أُفلت عليها ولم يصل إليها القارئ بعد: تبقى النقطة والمعاينة
    /// عليها فلا ترتدّ إلى الموضع القديم لحظةً ثم تقفز. تُمحى حين تصل الصفحة، أو
    /// بعد مهلةٍ قصيرة إن لم تصل.
    @State private var pending: Int? = nil

    private var shown: Int { dragPage ?? pending ?? page }
    /// ما يعرضه سطر الموضع مكان نصّه: الصفحة تحت الإبهام، ثم الوجهة حتى تصل.
    private var previewPage: Int? { dragPage ?? pending }
    private var dragging: Bool { dragPage != nil }

    /// منطقة اللمس: أوسع من الخطّ ليسهل الإمساك، وأضيق من أن تبلغ نصّ الصفحة
    /// (إطار المصحف يبدأ بعد ٨ نقاط، ونصّه بعد ٢٧). شفّافة لا تُرى.
    static let hitWidth: CGFloat = 20
    /// موضع الخطّ من حافة الشاشة: في وسط الهامش، قبل إطار الصفحة.
    private static let lineX: CGFloat = 4
    private static let lineWidth: CGFloat = 1
    /// النقطة ساكنةً وأثناء السحب.
    private static let dotRest: CGFloat = 5
    private static let dotDrag: CGFloat = 8
    /// السحب تقليبٌ إن غلب العموديّ الأفقيَّ بهذه النسبة.
    private static let verticalBias: CGFloat = 1.5
    /// مدّة الضغط قبل السحب في أوضاع القائمة.
    private static let holdDuration: Double = 0.2

    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let d = dragging ? Self.dotDrag : Self.dotRest
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in draw(in: &ctx, size: size, current: shown, ticks: dragging) }
                    .accessibilityHidden(true)
                // الحركة للحجم وحده (تكبر النقطة عند الإمساك)؛ موضعها بلا حركة ليبقى
                // مع حدّ الحبر في الخطّ خطوةً بخطوة.
                Circle()
                    .fill(palette.ink)
                    .frame(width: d, height: d)
                    .animation(reduceMotion ? nil : Motion.snappy, value: dragging)
                    .frame(width: Self.dotDrag, height: Self.dotDrag)
                    .offset(x: Self.lineX - Self.dotDrag / 2, y: Self.y(of: shown, height: h) - Self.dotDrag / 2)
                    .transaction { $0.animation = nil }
                    .accessibilityHidden(true)
            }
            .frame(width: Self.hitWidth, height: h, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(scrub(height: h))
        }
        .frame(width: Self.hitWidth)
        // الحساب بالنقاط من اليسار صراحةً: الحافة يسارٌ فعلًا.
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: previewPage) { _, p in onPreview(p) }
        .onChange(of: page) { _, p in if p == pending { pending = nil } }
        .task(id: pending) {
            // احتياط: إن لم تصل الصفحة (قفزٌ رُفض أو تغيّر الوضع) لا تعلق النقطة.
            guard pending != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { pending = nil }
        }
        .onDisappear { pending = nil; onPreview(nil) }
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

    /// الخطّ: ما فوق الموضع حبر، وما تحته باهت. وأثناء السحب وحده بداياتُ الأجزاء.
    private func draw(in ctx: inout GraphicsContext, size: CGSize, current: Int, ticks: Bool) {
        let h = size.height
        let cut = Self.y(of: current, height: h)
        let x = Self.lineX - Self.lineWidth / 2
        ctx.fill(Path(CGRect(x: x, y: cut, width: Self.lineWidth, height: max(0, h - cut))),
                 with: .color(palette.faint))
        ctx.fill(Path(CGRect(x: x, y: 0, width: Self.lineWidth, height: cut)),
                 with: .color(palette.ink))
        guard ticks else { return }
        let tick: CGFloat = 6
        for p in Self.juzPages {
            let yy = Self.y(of: p, height: h)
            ctx.fill(Path(CGRect(x: Self.lineX - tick / 2, y: yy - 0.35, width: tick, height: 0.7)),
                     with: .color(palette.faint))
        }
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
                // حالة السحب تعود nil وحدها؛ هنا القفز فقط، وبالشرط نفسه. والوجهة
                // تُحفظ قبل القفز لتبقى النقطة والمعاينة عليها حتى تصل الصفحة.
                guard let v = value, isScrub(v) else { return }
                let p = Self.page(atY: v.location.y, height: height)
                if p != page {
                    pending = p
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

    /// صفحات بدايات الأجزاء الثلاثين — بقاعدة الحزب إن وُجدت.
    private static let juzPages: [Int] = {
        if Quran.hasHizbData {
            return stride(from: 1, through: Quran.hizbCount, by: 2).map { Quran.firstPage(ofHizb: $0) }
        }
        return (1...Quran.juzCount).map { Quran.page(of: Quran.firstAyah(ofJuz: $0)) }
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
/// موضع». وأثناء السحب على «حافة المصحف» يصير معاينةَ الوجهة (السورة · الجزء ·
/// الحزب · الصفحة) في المكان نفسه، ثم يعود — فلا يطفو شيءٌ فوق نصّ الصفحة.
struct ReaderPositionLine: View {
    let page: Int
    let palette: ReadingPalette
    let hapticsEnabled: Bool
    let height: CGFloat
    /// الصفحة تحت الإبهام أثناء سحب الحافة؛ nil في غير السحب.
    var preview: Int? = nil
    let onTap: () -> Void

    var body: some View {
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
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
        // أثناء المعاينة لا يُنقر السطر، فلا تلميح.
        .accessibilityHint(preview == nil ? loc("يفتح الانتقال إلى موضع") : "")
    }

    private var positionText: some View {
        let juz = MushafForeEdge.juz(ofPage: page)
        return HStack(spacing: 8) {
            Text(loc("الجزء %1$@", juz.counterText))
                .foregroundStyle(palette.accent)
            separator
            Text(loc("صفحة %1$@ من %2$@", page.counterText, Quran.pageCount.counterText))
        }
    }

    /// المعاينة: اسم السورة بالحبر، والبقيّة بالحبر الثاني — سطرٌ واحد.
    private func previewText(_ p: Int) -> some View {
        let ref = Quran.firstAyah(ofPage: p)
        return HStack(spacing: 8) {
            Text(loc("سورة %1$@", Quran.surah(ref.surah)?.name ?? ""))
                .font(Theme.display(12, weight: .bold, cap: 1.2))
                .foregroundStyle(palette.ink)
            separator
            Text(loc("الجزء %1$@", MushafForeEdge.juz(ofPage: p).counterText))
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

    private var accessibilityText: String {
        if let p = preview { return MushafForeEdge.accessibilityText(for: p) }
        let juz = MushafForeEdge.juz(ofPage: page)
        return loc("الجزء %1$@ · صفحة %2$@ من %3$@", juz.counterText, page.counterText, Quran.pageCount.counterText)
    }
}
