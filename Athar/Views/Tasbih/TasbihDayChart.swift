import SwiftUI

// MARK: - السُّبحة: تسبيح اليوم حبّاتٌ على خيط
//
// لا أعمدة ولا محاور. اليومُ خيطٌ أفقيٌّ رفيع من الحبر يعبر البطاقة، يبدأ من جهة القراءة
// (اليمين). عليه: الحلقات التامّة عُقدًا مصمتة في كلٍّ منها «33»، ثم الحلقة الجارية
// إحدى عشرة حبّةً متباعدة (كلّ حبّةٍ ثلاث)، ثم ما بقي من الهدف خيطًا باهتًا وحده. وتحته
// شعرةٌ للساعات عليها شَرطُ حبرٍ لما سُبّح فيه — تخفى ما لم يُسبَّح بعد.
//
// `compact`: سطرٌ واحد للرئيسية — خيطٌ بطول الهدف، مُحبَّرٌ بقدر التسبيح، وعقدُه عليه.

/// ألوان الطابع لرسوم المسبحة، تُقرأ من Theme عند إنشائها — قيمةً افتراضية تُحسب في جسم
/// الأب — لا في جسم الرسم: SwiftUI لا يعيد رسم بنيةٍ لم تتغيّر مدخلاتها، فلو قُرئ Theme
/// داخلها لبقي لون الطابع القديم بعد تبديله. ولأنها مدخلٌ متساوٍ، تبديلُ الطابع يغيّرها فيُعاد الرسم.
struct TasbihInk: Equatable {
    var mark = Theme.mark
    var ink = Theme.ink
    var inkSoft = Theme.inkSoft
    var inkFaint = Theme.inkFaint
    var surface = Theme.surface
    var hairline = Theme.hairline
    var chip = Theme.chipFill(Theme.mark)
}

struct TasbihDayChart: View {
    var compact: Bool = false
    var day: Date = Date()
    /// false: السطر المختصر بلا بطاقته، حين يسكن بطاقةً أخرى (الرئيسية).
    var framed: Bool = true
    var palette = TasbihInk()

    @EnvironmentObject private var store: AtharStore

    var body: some View {
        let hours = store.tasbihHours(for: day)
        let total = hours.reduce(0, +)
        let goal = store.tasbihDailyGoal

        if compact {
            TasbihStrandLine(count: total, goal: goal, framed: framed, palette: palette)
        } else {
            TasbihStrandFull(hours: hours, count: total, goal: goal, palette: palette)
        }
    }

    // MARK: نصوص مشتركة — أرقام غربية و«ص/م»

    /// «2:00 م» — بداية الساعة.
    static func hourText(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return loc("%1$@:00 %2$@", String(h12), hour < 12 ? loc("ص") : loc("م"))
    }

    /// «6 م» — لعلامات المسطرة.
    static func hourShort(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return loc("%1$@ %2$@", String(h12), hour < 12 ? loc("ص") : loc("م"))
    }

    /// «سبّحت اليوم 140 من 300» — خلاصة VoiceOver.
    static func summary(count: Int, goal: Int) -> String {
        loc("سبّحت اليوم %1$@ من %2$@", count.counterText, goal.counterText)
    }
}

// MARK: - نموذج الخيط

/// نموذجٌ خالص يرتّب السُّبحة على خيطٍ أفقيّ بعرضٍ معلوم، بإحداثيات «القراءة»
/// (x يزيد في اتجاه القراءة، ويقلبه الرسمُ في العربية فيبدأ الخيط من اليمين).
///
/// من أوّل الخيط، بينها فُرَجٌ متساوية:
/// ١. الحلقات التامّة عُقدًا مصمتة في كلٍّ منها «33». فإن لم تتّسع صارت عقدةً واحدة
///    مستطيلة الطرفين كُتب فيها عددُ حبّاتها كلّه.
/// ٢. الحلقة الجارية إحدى عشرة حبّةً صغيرة متباعدة، كلّ حبّةٍ ثلاث تسبيحات: المحبَّر ما
///    تمّ، والحلقة الباهتة ما بقي إلى تمام الثلاث والثلاثين.
/// ٣. ما بقي من الهدف: لا عُقد، بل يمتدّ الخيط الباهت وحده بطولٍ يناسبه.
struct TasbihStrand {
    static let loop = 33
    /// حبّات الحلقة الجارية المرسومة، وكلّ حبّةٍ `loop / beads` تسبيحات.
    static let beads = 11
    static var perBead: Int { loop / beads }

    static let knot: CGFloat = 18
    static let knotGap: CGFloat = 4
    static let bead: CGFloat = 3.2
    private static let groupGap: CGFloat = 14
    private static let margin: CGFloat = 4
    /// طول الخيط الباهت لكل حلقةٍ باقية من الهدف، وأقصره.
    private static let pendingStep: CGFloat = 14
    private static let pendingMin: CGFloat = 16

    enum Done: Equatable {
        case none
        /// عُقدٌ مفردة بعددها.
        case knots(Int)
        /// عقدةٌ واحدة تجمع ما تمّ، وعرضها.
        case tally(beads: Int, width: CGFloat)
    }

    let count: Int
    let goal: Int
    let done: Done
    /// تسبيحات الحلقة الجارية، و nil إن لم تُرسم (بُلغ الهدف عند تمام حلقة).
    let current: Int?
    let beadPitch: CGFloat

    /// بدايات المجموعات بإحداثيات القراءة.
    let doneStart: CGFloat
    let beadsStart: CGFloat
    /// نهاية الخيط الباهت: طول الهدف.
    let contentEnd: CGFloat
    /// آخر موضعٍ مُحبَّر على الخيط — إليه يمتدّ الحبر.
    let inkEnd: CGFloat

    var reachedGoal: Bool { count >= goal }

    init(count rawCount: Int, goal rawGoal: Int, width: CGFloat) {
        let L = Self.loop
        let count = max(0, rawCount)
        let goal = max(1, rawGoal)
        self.count = count
        self.goal = goal

        let doneLoops = count / L
        let rem = count % L
        let showCurrent = !(rem == 0 && count >= goal && count > 0)
        let goalLoops = (goal + L - 1) / L
        let pendingLoops = max(0, goalLoops - doneLoops - (showCurrent ? 1 : 0))

        let avail = max(80, width - 2 * Self.margin)
        // حبّاتٌ متباعدة بفُرَجٍ ظاهرة، لا تأخذ أكثر من ثلث الخيط تقريبًا.
        let pitch = min(13, max(8, avail * 0.36 / CGFloat(Self.beads)))
        let beadsW = showCurrent ? pitch * CGFloat(Self.beads) : 0

        let kStep = Self.knot + Self.knotGap
        func knotsW(_ n: Int) -> CGFloat { n > 0 ? CGFloat(n - 1) * kStep + Self.knot : 0 }

        let groups = (doneLoops > 0 ? 1 : 0) + (showCurrent ? 1 : 0) + (pendingLoops > 0 ? 1 : 0)
        var room = avail - beadsW - CGFloat(max(0, groups - 1)) * Self.groupGap

        // ١. الحلقات التامّة.
        var done: Done = .none
        var doneW: CGFloat = 0
        if doneLoops > 0 {
            let reserve: CGFloat = pendingLoops > 0 ? Self.pendingMin : 0
            let full = knotsW(doneLoops)
            if full <= room - reserve {
                done = .knots(doneLoops); doneW = full
            } else {
                let beads = doneLoops * L
                let w = max(Self.knot + 12, CGFloat(beads.counterText.count) * 6.5 + 14)
                done = .tally(beads: beads, width: w); doneW = w
            }
            room -= doneW
        }

        // ٣. ما بقي من الهدف: خيطٌ باهت بطولٍ يناسبه، لا يتجاوز ما بقي من العرض.
        var pendingW: CGFloat = 0
        if pendingLoops > 0 {
            let fit = max(0, room)
            pendingW = max(min(Self.pendingMin, fit), min(fit, CGFloat(pendingLoops) * Self.pendingStep))
        }

        var x = Self.margin
        self.doneStart = x
        if doneW > 0 { x += doneW + (beadsW > 0 || pendingW > 0 ? Self.groupGap : 0) }
        self.beadsStart = x
        if beadsW > 0 { x += beadsW }
        if pendingW > 0 { x += (beadsW > 0 ? Self.groupGap : 0) + pendingW }
        self.contentEnd = x

        self.done = done
        self.current = showCurrent ? rem : nil
        self.beadPitch = pitch

        // الحبر يمتدّ من أوّل الخيط إلى ما بلغه التسبيح في الحلقة الجارية.
        if count == 0 {
            self.inkEnd = 0
        } else if showCurrent && rem > 0 {
            self.inkEnd = beadsStart + beadsW * CGFloat(rem) / CGFloat(L)
        } else if doneW > 0 {
            self.inkEnd = doneStart + doneW
        } else {
            self.inkEnd = 0
        }
    }

    /// مركز الحبّة i من الحلقة الجارية.
    func beadX(_ i: Int) -> CGFloat { beadsStart + (CGFloat(i) + 0.5) * beadPitch }

    /// الساعات التي وقعت فيها حبّات اليوم.
    static func activeHours(_ buckets: [Int]) -> [Int] {
        buckets.indices.filter { buckets[$0] > 0 }
    }
}

// MARK: - رسم الخيط

/// يرسم السُّبحة بإحداثيات القراءة ويقلبها في العربية — اللوحة لا تنقلب وحدها.
private struct StrandCanvas: View {
    let strand: TasbihStrand
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction

    static let height: CGFloat = 30

    var body: some View {
        // الحبّات والعقد والخيط المسبَّح بلون الطابع؛ الخيط الباقي باهت.
        let ink = palette.mark
        let faint = palette.inkFaint
        let paper = palette.surface
        let rtl = direction == .rightToLeft
        let s = strand
        Canvas { ctx, size in
            func X(_ x: CGFloat) -> CGFloat { rtl ? size.width - x : x }
            let y = size.height / 2

            func line(_ a: CGFloat, _ b: CGFloat, _ c: Color, _ w: CGFloat) {
                guard b > a else { return }
                var p = Path()
                p.move(to: CGPoint(x: X(a), y: y))
                p.addLine(to: CGPoint(x: X(b), y: y))
                ctx.stroke(p, with: .color(c), lineWidth: w)
            }
            func disc(_ cx: CGFloat, _ d: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: X(cx) - d / 2, y: y - d / 2, width: d, height: d))
            }

            // الخيط بطول الهدف: باهتٌ كلّه، ومُحبَّرٌ من أوّله إلى ما سُبّح.
            line(0, s.contentEnd, faint.opacity(0.35), 1)
            line(0, s.inkEnd, ink, 1.2)

            // ١. الحلقات التامّة.
            switch s.done {
            case .none: break
            case .knots(let n):
                for k in 0..<n {
                    let cx = s.doneStart + TasbihStrand.knot / 2 + CGFloat(k) * (TasbihStrand.knot + TasbihStrand.knotGap)
                    ctx.fill(disc(cx, TasbihStrand.knot), with: .color(ink))
                    let label = Text(verbatim: TasbihStrand.loop.counterText)
                        .font(Theme.display(9, weight: .semibold, cap: 1))
                        .foregroundStyle(paper)
                    ctx.draw(label, at: CGPoint(x: X(cx), y: y))
                }
            case .tally(let beads, let w):
                let h = TasbihStrand.knot
                let mid = s.doneStart + w / 2
                let r = CGRect(x: X(mid) - w / 2, y: y - h / 2, width: w, height: h)
                ctx.fill(Path(roundedRect: r, cornerRadius: h / 2), with: .color(ink))
                let label = Text(verbatim: beads.counterText)
                    .font(Theme.display(10, weight: .semibold, cap: 1))
                    .foregroundStyle(paper)
                ctx.draw(label, at: CGPoint(x: X(mid), y: y))
            }

            // ٢. الحلقة الجارية: حبّةٌ لكل ثلاث — المحبَّرة ما تمّ، والحلقة الباهتة ما بقي.
            if let filled = s.current {
                let d = TasbihStrand.bead
                for i in 0..<TasbihStrand.beads {
                    let p = disc(s.beadX(i), d)
                    if (i + 1) * TasbihStrand.perBead <= filled {
                        ctx.fill(p, with: .color(ink))
                    } else {
                        ctx.fill(p, with: .color(paper))
                        ctx.stroke(p, with: .color(faint.opacity(0.8)), lineWidth: 0.8)
                    }
                }
            }
        }
        .frame(height: Self.height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: - الصورة الكاملة

struct TasbihStrandFull: View {
    let hours: [Int]
    let count: Int
    let goal: Int
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction
    @State private var width: CGFloat = 0
    /// العدد عند ظهور الصفحة — يتحرّك أثرُ الإتمام إن بُلغ الهدف في هذه الزيارة وحدها.
    @State private var countOnAppear: Int?

    var body: some View {
        let strand = TasbihStrand(count: count, goal: goal, width: max(width, 160))

        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            header

            StrandCanvas(strand: strand, palette: palette)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .overlay {
                    // أثرُ الإتمام: يتشرّب الحبر عند آخر الخيط المسبَّح مرّةً ويبقى.
                    if strand.reachedGoal, width > 0 {
                        let end = min(width - 6, strand.contentEnd + 10)
                        let x = direction == .rightToLeft ? width - end : end
                        // x مقلوبٌ هنا بالفعل، و`position` داخل InkSoak تنقلب وحدها في
                        // العربية؛ فيُثبَّت اتجاهها يسارًا لئلا يُقلب مرّتين فيقع في أوّل الخيط.
                        InkSoak(tint: palette.mark,
                                origin: UnitPoint(x: x / width, y: 0.5),
                                mark: 5, ring: 13, spread: 44,
                                animated: (countOnAppear ?? count) < goal)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
                .padding(.vertical, Theme.Space.xs)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(loc("السُّبحة"))
                .accessibilityValue(loopsCaption)

            // لا مسطرة ساعاتٍ فارغة: تظهر حين يُسبَّح في ساعةٍ ما.
            if hours.contains(where: { $0 > 0 }) {
                HourRuler(hours: hours, palette: palette)
            }
        }
        .onAppear { if countOnAppear == nil { countOnAppear = count } }
    }

    // MARK: الرأس

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(loc("السُّبحة"))
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(palette.inkFaint)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Text(count.counterText)
                    .font(Theme.display(40, weight: .bold, cap: 1.6))
                    .foregroundStyle(palette.ink)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(loc("من هدف %1$@", goal.counterText))
                    .font(Theme.display(14, weight: .regular))
                    .foregroundStyle(palette.inkSoft)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(TasbihDayChart.summary(count: count, goal: goal))
    }

    private var loopsCaption: String {
        let L = TasbihStrand.loop
        let done = count / L
        let rem = count % L
        var parts = [loc("حلقاتٌ تامّة: %1$@", done.counterText)]
        if rem > 0 { parts.append(loc("في الجارية: %1$@ من %2$@", rem.counterText, L.counterText)) }
        if count < goal { parts.append(loc("الباقي: %1$@", (goal - count).counterText)) }
        else { parts.append(loc("بلغت الهدف")) }
        return parts.joined(separator: "، ")
    }
}

// MARK: - مسطرة الساعات

/// شعرةٌ واحدة لساعات اليوم الأربع والعشرين، عليها شَرطةُ حبرٍ صغيرة لكل ساعةٍ سُبّح
/// فيها — أطولُ قليلًا إن كثر — وتحتها أربع علاماتٍ باهتة للساعات.
private struct HourRuler: View {
    let hours: [Int]
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let ink = palette.mark
        let faint = palette.inkFaint
        let hair = palette.hairline
        let rtl = direction == .rightToLeft
        let peak = max(1, hours.max() ?? 0)
        VStack(spacing: 5) {
            Canvas { ctx, size in
                let step = size.width / 24
                func X(_ h: Int) -> CGFloat {
                    let x = (CGFloat(h) + 0.5) * step
                    return rtl ? size.width - x : x
                }
                let y = size.height - 0.375
                var base = Path()
                base.move(to: CGPoint(x: 0, y: y))
                base.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(base, with: .color(hair), lineWidth: 0.75)
                for (h, c) in hours.enumerated() where c > 0 {
                    let share = CGFloat(c) / CGFloat(peak)
                    var t = Path()
                    t.move(to: CGPoint(x: X(h), y: y))
                    t.addLine(to: CGPoint(x: X(h), y: y - (3 + 5 * share)))
                    ctx.stroke(t, with: .color(ink), lineWidth: 1.2)
                }
            }
            .frame(height: 9)

            GeometryReader { g in
                ForEach([0, 6, 12, 18], id: \.self) { h in
                    let x = (CGFloat(h) + 0.5) * g.size.width / 24
                    Text(TasbihDayChart.hourShort(h))
                        .font(Theme.display(10, weight: .regular))
                        .foregroundStyle(faint)
                        .fixedSize()
                        .position(x: rtl ? g.size.width - x : x, y: g.size.height / 2)
                }
            }
            .frame(height: 13)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("ساعات التسبيح"))
        .accessibilityValue(TasbihStrand.activeHours(hours).map(TasbihDayChart.hourShort).joined(separator: "، "))
    }
}

// MARK: - السطر المختصر

/// سطرٌ واحد: الخيط بطول الهدف باهتًا، ومُحبَّرٌ منه بقدر التسبيح، وعليه عقدةٌ عند كل
/// حلقةٍ تامّة (أو كل مسبحةٍ تامّة إن ضاق)، وعند نهاية الهدف الشاهد.
struct TasbihStrandLine: View {
    let count: Int
    let goal: Int
    var framed: Bool = true
    var palette = TasbihInk()

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(loc("تسبيح اليوم"))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(palette.inkFaint)
                Spacer(minLength: 0)
                Text(count.counterText)
                    .font(Theme.display(20, weight: .bold))
                    .foregroundStyle(palette.ink)
                    .contentTransition(.numericText())
                Text(loc("/ %1$@", goal.counterText))
                    .font(Theme.display(12, weight: .regular))
                    .foregroundStyle(palette.inkFaint)
            }
            StrandLine(count: count, goal: goal, palette: palette)
                .frame(height: 18)
        }
        .padding(framed ? Theme.Space.lg : 0)
        .background { if framed { TasbihFlatSurface(palette: palette) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TasbihDayChart.summary(count: count, goal: goal))
    }
}

/// الخيط المستقيم وحده — يُستعمل في السطر المختصر.
private struct StrandLine: View {
    let count: Int
    let goal: Int
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let ink = palette.mark
        let faint = palette.inkFaint
        let rtl = direction == .rightToLeft
        Canvas { ctx, size in
            let pad: CGFloat = 6
            let len = size.width - 2 * pad
            let domain = Double(max(goal, count, 1))
            func X(_ beads: Double) -> CGFloat {
                let x = pad + len * CGFloat(beads / domain)
                return rtl ? size.width - x : x
            }
            let y = size.height / 2 - 2
            func seg(_ a: Double, _ b: Double, _ c: Color, _ w: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: X(a), y: y)); p.addLine(to: CGPoint(x: X(b), y: y))
                ctx.stroke(p, with: .color(c), lineWidth: w)
            }
            seg(0, Double(max(goal, count)), faint.opacity(0.45), 1)
            if count > 0 { seg(0, Double(count), ink, 1.5) }

            // العقد: كل حلقة، أو كل مسبحةٍ إن تقاربت العقد، ولا عقد إن تقاربت أيضًا.
            let L = Double(TasbihStrand.loop)
            let perLoop = len * CGFloat(L / domain)
            // عقدةٌ لكل حلقة إن تباعدت ١٦ نقطة فأكثر، وإلا فلكل ٩٩، وإلا فلا عقد —
            // لئلا يصير الخيط سطرَ نقاطٍ مع الأهداف الكبيرة.
            let step: Double? = perLoop >= 16 ? L : (perLoop * 3 >= 16 ? L * 3 : nil)
            if let step {
                var k = step
                let d: CGFloat = step > L ? 6 : 4.5
                while k <= Double(max(goal, count)) {
                    let done = k <= Double(count)
                    let r = CGRect(x: X(k) - d / 2, y: y - d / 2, width: d, height: d)
                    if done { ctx.fill(Path(ellipseIn: r), with: .color(ink)) }
                    else {
                        ctx.stroke(Path(ellipseIn: r.insetBy(dx: 0.5, dy: 0.5)),
                                   with: .color(faint.opacity(0.6)), lineWidth: 1)
                    }
                    k += step
                }
            }

            // الشاهد عند نهاية الهدف، وأثرٌ باقٍ حوله إن بُلغ.
            let gx = X(Double(goal))
            let reached = count >= goal
            var t = Path()
            t.move(to: CGPoint(x: gx, y: y)); t.addLine(to: CGPoint(x: gx, y: y + 7))
            ctx.stroke(t, with: .color(reached ? ink : faint.opacity(0.7)), lineWidth: 1)
            let b = CGRect(x: gx - 2, y: y + 6.5, width: 4, height: 4)
            ctx.fill(Path(ellipseIn: b), with: .color(reached ? ink : faint.opacity(0.7)))
            if reached {
                let ring = CGRect(x: gx - 5.5, y: y + 3, width: 11, height: 11)
                ctx.stroke(Path(ellipseIn: ring), with: .color(ink.opacity(0.35)), lineWidth: 1)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: - الأيام السبعة: سبعة خيوطٍ قصيرة

/// سبعة أسطر، لكل يومٍ خيطٌ قصير: اسم اليوم، ثم خيطٌ باهتٌ بطول الهدف مُحبَّرٌ منه
/// بقدر تسبيح اليوم وعليه عقدةٌ عند كل حلقةٍ تامّة، ثم المجموع. لا أعمدة.
struct TasbihWeekStrands: View {
    struct Day: Identifiable {
        let date: Date
        let total: Int
        let isToday: Bool
        var id: Date { date }
    }

    let days: [Day]
    let goal: Int
    var palette = TasbihInk()

    /// أسماء الأيام من نظام التاريخ العربي لا من نصٍّ مكتوب — بمنطقة الوقت نفسها التي
    /// حُسبت بها بدايات الأيام.
    private static let nameFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "EEEE"
        return f
    }()

    private func name(_ d: Date) -> String {
        Self.nameFormatter.timeZone = Calendar.current.timeZone
        return Self.nameFormatter.string(from: d)
    }

    var body: some View {
        let domain = max(goal, days.map(\.total).max() ?? 0, 1)
        VStack(spacing: Theme.Space.sm) {
            ForEach(days) { d in
                HStack(spacing: Theme.Space.md) {
                    Text(d.isToday ? loc("اليوم") : name(d.date))
                        .font(Theme.display(13, weight: d.isToday ? .bold : .regular))
                        .foregroundStyle(d.isToday ? palette.ink : palette.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 58, alignment: .leading)
                    MiniStrand(total: d.total, goal: goal, domain: domain, emphasized: d.isToday, palette: palette)
                        .frame(height: 14)
                    Text(d.total.counterText)
                        .font(Theme.display(13, weight: d.total > 0 ? .semibold : .regular))
                        .foregroundStyle(d.total > 0 ? palette.ink : palette.inkFaint)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 44, alignment: .trailing)
                }
                .frame(minHeight: 22)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(d.isToday ? loc("اليوم") : name(d.date))
                .accessibilityValue(d.total >= goal
                    ? loc("%1$@ تسبيحة، بلغ الهدف", d.total.counterText)
                    : loc("%1$@ تسبيحة", d.total.counterText))
            }
        }
    }
}

/// خيطٌ أفقيٌّ قصير: باهتٌ بطول الهدف، ومُحبَّرٌ من أوّله بقدر التسبيح، وعليه عقدةٌ
/// مصمتة عند كل حلقةٍ تامّة (أو كل ٩٩ إن تقاربت، ولا شيء إن تزاحمت)، وفي طرف الهدف حبّةٌ تمتلئ إن بُلغ.
private struct MiniStrand: View {
    let total: Int
    let goal: Int
    let domain: Int
    let emphasized: Bool
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let ink = palette.mark
        let faint = palette.inkFaint
        let paper = palette.surface
        let rtl = direction == .rightToLeft
        Canvas { ctx, size in
            let pad: CGFloat = 4
            let len = size.width - 2 * pad
            func X(_ beads: Double) -> CGFloat {
                let x = pad + len * CGFloat(beads / Double(domain))
                return rtl ? size.width - x : x
            }
            let y = size.height / 2
            func seg(_ a: Double, _ b: Double, _ c: Color, _ w: CGFloat) {
                guard b > a else { return }
                var p = Path()
                p.move(to: CGPoint(x: X(a), y: y)); p.addLine(to: CGPoint(x: X(b), y: y))
                ctx.stroke(p, with: .color(c), lineWidth: w)
            }
            let strandInk = emphasized ? ink : ink.opacity(0.85)
            seg(0, Double(goal), faint.opacity(0.35), 1)
            seg(0, Double(total), strandInk, emphasized ? 1.6 : 1.3)

            let L = Double(TasbihStrand.loop)
            let perLoop = len * CGFloat(L / Double(domain))
            // عقدةٌ لكل حلقة إن تباعدت ١٦ نقطة فأكثر، وإلا فلكل ٩٩، وإلا فلا عقد —
            // لئلا يصير الخيط سطرَ نقاطٍ مع الأهداف الكبيرة.
            let step: Double? = perLoop >= 16 ? L : (perLoop * 3 >= 16 ? L * 3 : nil)
            if let step, total > 0 {
                let d: CGFloat = step > L ? 6 : 5
                var k = step
                while k <= Double(total) {
                    let r = CGRect(x: X(k) - d / 2, y: y - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: r), with: .color(strandInk))
                    k += step
                }
            }

            // طرف الهدف: حبّةٌ فارغة تمتلئ إن بُلغ.
            let gx = X(Double(goal))
            let r = CGRect(x: gx - 3, y: y - 3, width: 6, height: 6)
            if total >= goal {
                ctx.fill(Path(ellipseIn: r), with: .color(strandInk))
            } else {
                ctx.fill(Path(ellipseIn: r), with: .color(paper))
                ctx.stroke(Path(ellipseIn: r.insetBy(dx: 0.5, dy: 0.5)),
                           with: .color(faint.opacity(0.6)), lineWidth: 1)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: - سطح مسطّح

/// بطاقة مصمتة بشعرة رفيعة — لا تدرّج ولا بريق.
struct TasbihFlatSurface: View {
    var radius: CGFloat = Theme.corner
    var palette = TasbihInk()

    var body: some View {
        // سطح InkGroup نفسه: ورقٌ وحدٌّ شعري ٠٫٧٥.
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(palette.surface)
            .overlay(shape.strokeBorder(palette.hairline, lineWidth: 0.75))
    }
}
