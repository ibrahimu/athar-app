import SwiftUI

// MARK: - تسبيح اليوم: خطٌّ واحد يصعد نحو الهدف
//
// رسمٌ واحد: خطٌّ تراكميّ لما سُبّح منذ أوّل حبّةٍ اليوم إلى الآن، يصعد نحو شعرة الهدف
// المنقّطة في أعلاه. المحور الأفقي يبدأ من ساعة أوّل تسبيح وينتهي عند «الآن» (أو عند
// آخر ساعةٍ سُبّح فيها ليومٍ مضى)، فلا فراغ لساعاتٍ لم يُسبَّح فيها. والارتفاع كلّه هو
// الهدف: ما بين رأس الخطّ والشعرة هو الباقي. قبل أوّل حبّة: مسارٌ فارغٌ رفيع وحده.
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
            TasbihDayProgress(hours: hours, count: total, goal: goal, day: day, palette: palette)
        }
    }

    // MARK: نصوص مشتركة — بصيغة الأرقام المختارة و«ص/م»

    /// «2:00 م» — بداية الساعة.
    static func hourText(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return Digits.string(loc("%1$@:00 %2$@", String(h12), hour % 24 < 12 ? loc("ص") : loc("م")))
    }

    /// «6 م» — لعلامات المحور.
    static func hourShort(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return loc("%1$@ %2$@", h12.digits, hour % 24 < 12 ? loc("ص") : loc("م"))
    }

    /// «سبّحت اليوم 140 من 300» — خلاصة VoiceOver.
    static func summary(count: Int, goal: Int) -> String {
        loc("سبّحت اليوم %1$@ من %2$@", count.counterText, goal.counterText)
    }
}

/// طول الحلقة — تُعقد عليه الخيوط المختصرة (الرئيسية والأيام السبعة).
enum TasbihStrand {
    static let loop = 33
}

// MARK: - نموذج الخطّ

/// نموذجٌ خالص لخطّ اليوم التراكميّ بالساعات (أعدادٌ عشرية: ٢٫٥ = الثانية والنصف).
/// تسبيحُ كلّ ساعةٍ يُوزَّع على امتدادها، وتسبيح الساعة الجارية يبلغ رأسَه عند «الآن».
struct TasbihDayCurve: Equatable {
    struct Point: Equatable {
        let hour: Double
        let total: Int
    }

    let points: [Point]
    /// بداية المحور: ساعة أوّل تسبيح.
    let start: Double
    /// رأس الخطّ: الآن، أو نهاية آخر ساعةٍ سُبّح فيها ليومٍ مضى.
    let end: Double
    /// نهاية المحور — لا تقلّ عن نصف ساعةٍ بعد البداية لئلا ينضغط الخطّ في نقطة.
    let axisEnd: Double
    let total: Int
    let goal: Int
    /// أعلى المحور الرأسي: الهدف، أو المجموع إن جاوزه.
    let ceiling: Int
    let isLive: Bool

    /// nil إن لم يُسبَّح في اليوم شيء.
    /// - now: ساعة الآن العشرية إن كان اليوم هو اليوم الجاري، وإلا nil.
    init?(hours: [Int], goal rawGoal: Int, now: Double?) {
        guard hours.count == 24,
              let first = hours.firstIndex(where: { $0 > 0 }),
              let last = hours.lastIndex(where: { $0 > 0 }) else { return nil }

        let total = hours.reduce(0, +)
        let goal = max(1, rawGoal)

        // الرأس لا يسبق الساعة التي سُجّلت فيها آخر حبّة (إن تغيّرت الساعة أو المنطقة).
        var end = now.map { max($0, Double(last) + 0.05) } ?? Double(last + 1)
        end = min(24, end)
        var start = Double(first)
        // أوّل دقائق الساعة: تُضمّ الساعة السابقة لئلا يكون المحور شعرةً.
        if end - start < 0.5, first > 0 { start -= 1 }

        var pts = [Point(hour: start, total: 0)]
        var cum = 0
        for h in Int(start)..<24 {
            cum += hours[h]
            let t = Double(h + 1)
            if t >= end { break }
            pts.append(Point(hour: t, total: cum))
        }
        pts.append(Point(hour: end, total: total))

        self.points = pts
        self.start = start
        self.end = end
        self.axisEnd = max(end, start + 0.5)
        self.total = total
        self.goal = goal
        self.ceiling = max(goal, total)
        self.isLive = now != nil
    }

    var reachedGoal: Bool { total >= goal }

    /// علامة وسطى على المحور إن اتّسع لأربع ساعاتٍ فأكثر.
    var middleHour: Int? {
        guard axisEnd - start >= 4 else { return nil }
        return Int(((start + axisEnd) / 2).rounded())
    }
}

// MARK: - الرسم

/// هندسة اللوحة بإحداثيات الشاشة (مقلوبةً في العربية): مشتركةٌ بين الرسم وأثر الإتمام.
private struct CurveFrame {
    let curve: TasbihDayCurve
    let size: CGSize
    let rtl: Bool

    static let padX: CGFloat = 6
    static let top: CGFloat = 18
    static let bottom: CGFloat = 4

    var baseY: CGFloat { size.height - Self.bottom }

    func x(_ hour: Double) -> CGFloat {
        let len = size.width - 2 * Self.padX
        let span = max(0.01, curve.axisEnd - curve.start)
        let v = Self.padX + len * CGFloat((hour - curve.start) / span)
        return rtl ? size.width - v : v
    }

    func y(_ total: Int) -> CGFloat {
        let h = baseY - Self.top
        return baseY - h * CGFloat(Double(total) / Double(max(1, curve.ceiling)))
    }

    var tip: CGPoint { CGPoint(x: x(curve.end), y: y(curve.total)) }
}

private struct CurveCanvas: View {
    let curve: TasbihDayCurve
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction

    static let height: CGFloat = 112

    var body: some View {
        let ink = palette.mark
        let faint = palette.inkFaint
        let hair = palette.hairline
        let paper = palette.surface
        let rtl = direction == .rightToLeft
        let c = curve
        Canvas { ctx, size in
            let f = CurveFrame(curve: c, size: size, rtl: rtl)
            let left = CurveFrame.padX, right = size.width - CurveFrame.padX

            // خطّ القاعدة.
            var base = Path()
            base.move(to: CGPoint(x: left, y: f.baseY))
            base.addLine(to: CGPoint(x: right, y: f.baseY))
            ctx.stroke(base, with: .color(hair), lineWidth: 0.75)

            // شعرة الهدف المنقّطة، ورقمه عند أوّلها.
            let gy = f.y(c.goal)
            var goalLine = Path()
            goalLine.move(to: CGPoint(x: left, y: gy))
            goalLine.addLine(to: CGPoint(x: right, y: gy))
            ctx.stroke(goalLine, with: .color(faint.opacity(c.reachedGoal ? 0.9 : 0.6)),
                       style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
            let goalLabel = ctx.resolve(Text(verbatim: c.goal.counterText)
                .font(Theme.display(10, weight: .medium))
                .foregroundStyle(faint))
            ctx.draw(goalLabel, at: CGPoint(x: rtl ? right : left, y: gy - 3),
                     anchor: rtl ? .bottomTrailing : .bottomLeading)

            // المساحة تحت الخطّ: صبغةٌ مسطّحة واحدة، والخطّ فوقها.
            var line = Path()
            for (i, p) in c.points.enumerated() {
                let pt = CGPoint(x: f.x(p.hour), y: f.y(p.total))
                if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
            }
            var area = line
            area.addLine(to: CGPoint(x: f.x(c.end), y: f.baseY))
            area.addLine(to: CGPoint(x: f.x(c.start), y: f.baseY))
            area.closeSubpath()
            ctx.fill(area, with: .color(ink.opacity(0.12)))
            ctx.stroke(line, with: .color(ink),
                       style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // رأس الخطّ.
            let tip = f.tip
            let r: CGFloat = 4.5
            let dot = Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: 2 * r, height: 2 * r))
            ctx.fill(dot, with: .color(ink))
            ctx.stroke(dot, with: .color(paper), lineWidth: 1.5)
        }
        .frame(height: Self.height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// علامات المحور: ساعة البداية عند أوّله، و«الآن» (أو ساعة النهاية) عند آخره، ووسطٌ إن اتّسع.
private struct CurveAxis: View {
    let curve: TasbihDayCurve
    var palette = TasbihInk()

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let rtl = direction == .rightToLeft
        // «الآن» لا تُكتب إلا حيث الرأس: إن امتدّ المحور بعده (أوّل نصف ساعةٍ بعد منتصف الليل)
        // كُتبت ساعة نهاية المحور فلا ينفصل الاسم عن النقطة.
        let endText = curve.isLive && curve.end >= curve.axisEnd ? loc("الآن") : TasbihDayChart.hourShort(Int(curve.axisEnd.rounded()))
        ZStack {
            HStack(spacing: 0) {
                label(TasbihDayChart.hourShort(Int(curve.start)))
                Spacer(minLength: Theme.Space.sm)
                label(endText)
            }
            if let mid = curve.middleHour {
                GeometryReader { g in
                    let f = CurveFrame(curve: curve, size: g.size, rtl: rtl)
                    label(TasbihDayChart.hourShort(mid))
                        .position(x: f.x(Double(mid)), y: g.size.height / 2)
                }
            }
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    private func label(_ s: String) -> some View {
        Text(s)
            .font(Theme.display(10, weight: .regular))
            .foregroundStyle(palette.inkFaint)
            .lineLimit(1)
            .fixedSize()
    }
}

// MARK: - الصورة الكاملة

struct TasbihDayProgress: View {
    let hours: [Int]
    let count: Int
    let goal: Int
    var day: Date = Date()
    var palette = TasbihInk()

    /// العدد عند ظهور الصفحة — يتحرّك أثرُ الإتمام إن بُلغ الهدف في هذه الزيارة وحدها.
    @State private var countOnAppear: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            header
            if Calendar.current.isDateInToday(day) {
                // الرأس يتقدّم مع الوقت ولو لم يُسبَّح.
                TimelineView(.everyMinute) { tl in
                    progress(now: Self.fractionalHour(tl.date))
                }
            } else {
                progress(now: nil)
            }
        }
        .onAppear { if countOnAppear == nil { countOnAppear = count } }
    }

    private static func fractionalHour(_ d: Date) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
    }

    @ViewBuilder
    private func progress(now: Double?) -> some View {
        if let curve = TasbihDayCurve(hours: hours, goal: goal, now: now) {
            VStack(spacing: Theme.Space.xs) {
                CurveCanvas(curve: curve, palette: palette)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        if curve.reachedGoal {
                            GeometryReader { g in
                                // النقطة محسوبةٌ مقلوبةً بالفعل؛ فيُثبَّت اتجاه InkSoak يسارًا
                                // لئلا تقلبها `position` مرّةً ثانية.
                                let tip = CurveFrame(curve: curve, size: g.size,
                                                     rtl: direction == .rightToLeft).tip
                                InkSoak(tint: palette.mark,
                                        origin: UnitPoint(x: tip.x / max(1, g.size.width),
                                                          y: tip.y / max(1, g.size.height)),
                                        mark: 0, ring: 15, spread: 48,
                                        animated: (countOnAppear ?? count) < goal)
                            }
                            .environment(\.layoutDirection, .leftToRight)
                            .allowsHitTesting(false)
                        }
                    }
                CurveAxis(curve: curve, palette: palette)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loc("السُّبحة"))
            .accessibilityValue(caption(curve))
        } else {
            // قبل أوّل حبّة: مسارٌ فارغٌ بطول الهدف.
            Capsule()
                .fill(palette.hairline)
                .frame(height: 4)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    @Environment(\.layoutDirection) private var direction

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

    private func caption(_ c: TasbihDayCurve) -> String {
        var parts = [loc("منذ %1$@", TasbihDayChart.hourShort(Int(c.start)))]
        if count < goal { parts.append(loc("الباقي: %1$@", (goal - count).counterText)) }
        else { parts.append(loc("بلغت الهدف")) }
        return parts.joined(separator: "، ")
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
                Text(loc("من %1$@", goal.counterText))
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
                let goalX = X(Double(goal))
                while k <= Double(max(goal, count)) {
                    // عقدةٌ تلاصق شاهد الهدف تُقرأ معه خطّافًا: تُترك.
                    if abs(X(k) - goalX) < 6 { k += step; continue }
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

            // الهدف حلقةٌ صغيرة على الخيط نفسه (مصمتةٌ إن بُلغ) — لا خطّافٌ ينزل عنه.
            let gx = X(Double(goal))
            let reached = count >= goal
            let ring = CGRect(x: gx - 3.5, y: y - 3.5, width: 7, height: 7)
            if reached {
                ctx.fill(Path(ellipseIn: ring), with: .color(ink))
            } else {
                // الورق تحت الحلقة كي لا يخترقها الخيط الباهت.
                ctx.blendMode = .destinationOut
                ctx.fill(Path(ellipseIn: ring), with: .color(.black))
                ctx.blendMode = .normal
                ctx.stroke(Path(ellipseIn: ring.insetBy(dx: 0.5, dy: 0.5)),
                           with: .color(faint.opacity(0.8)), lineWidth: 1)
            }
            // رأس التقدّم: نقطةٌ بلون العلامة عند العدّ الحاضر، كخطّ الصلوات.
            if count > 0, count < goal {
                let h = CGRect(x: X(Double(count)) - 2, y: y - 2, width: 4, height: 4)
                ctx.fill(Path(ellipseIn: h), with: .color(ink))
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
        f.locale = Digits.locale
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
