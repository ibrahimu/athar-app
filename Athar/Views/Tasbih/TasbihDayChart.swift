import SwiftUI

// MARK: - السُّبحة: تسبيح اليوم حبّاتٌ على خيط
//
// لا أعمدة ولا محاور. اليومُ خيطٌ رفيعٌ من الحبر يبدأ من جهة القراءة، تُنظَم عليه
// الحبّات: كل ثلاثٍ وثلاثين حبّةً تُغلق حلقةً كحلقات المسبحة، فإذا تمّت الحلقة
// عُقدت على الخيط عقدةً مصمتة صغيرة، وبقيت الحلقة الجارية مفتوحةً حبّاتٍ حول دائرة:
// ما سُبّح منها مُحبَّر، وما بقي باهت. وبعدها حلقاتُ الهدف التي لم تُسبَّح بعد
// حلقاتٌ فارغة باهتة، فيُرى طولُ الخيط المقصود (الهدف) وما تشرّب منه الحبر.
// وعند نهاية الهدف «شاهدٌ» يتدلّى من الخيط كشاهد المسبحة، فإذا بُلغ ترك الحبرُ أثرَه.
//
// والأعداد الكبيرة تبقى مقروءة: إذا ضاق الخيط صارت كل ثلاث عقدٍ (٩٩ — مسبحةٌ تامّة)
// عقدةً واحدةً أكبر، فإذا ضاق أيضًا جُمع أوّلها عقدةً واحدة كُتب فوقها عدد حبّاتها.
//
// والساعات خفيّة: مسطرةٌ رفيعة من نقط الحبر لساعات اليوم الأربع والعشرين، يُحبَّر فيها
// ما وقعت فيه حبّاتُ الحلقة المختارة — ولمسُ عقدةٍ يختارها.
//
// `compact`: سطرٌ واحد للرئيسية — خيطٌ بطول الهدف، مُحبَّرٌ بقدر التسبيح، وعقدُه عليه.

struct TasbihDayChart: View {
    var compact: Bool = false
    var day: Date = Date()
    /// false: السطر المختصر بلا بطاقته، حين يسكن بطاقةً أخرى (الرئيسية).
    var framed: Bool = true

    @EnvironmentObject private var store: AtharStore

    var body: some View {
        let hours = store.tasbihHours(for: day)
        let total = hours.reduce(0, +)
        let goal = store.tasbihDailyGoal

        if compact {
            TasbihStrandLine(count: total, goal: goal, framed: framed)
        } else {
            TasbihStrandFull(hours: hours, count: total, goal: goal)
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

/// نموذجٌ خالص يرتّب عناصر السُّبحة على خيطٍ بعرضٍ معلوم، بإحداثيات «القراءة»:
/// x يزيد في اتجاه القراءة، ويقلبه الرسمُ في العربية.
struct TasbihStrandLayout {
    static let loop = 33

    enum Kind: Equatable {
        /// حلقةٌ تامّة معقودة.
        case knot
        /// ثلاث حلقاتٍ تامّة (٩٩) في عقدةٍ أكبر.
        case misbaha
        /// عقدةٌ تجمع ما لم يتّسع له الخيط من أوّل اليوم، وفوقها عدد حبّاتها.
        case tally(Int)
        /// الحلقة الجارية مفتوحةً حبّاتٍ حول دائرة.
        case ring
        /// حلقةٌ من الهدف لم تُسبَّح بعد.
        case pending
        /// ثلاث حلقاتٍ من الهدف لم تُسبَّح بعد.
        case pendingMisbaha
    }

    struct Item: Identifiable {
        let id: Int
        let kind: Kind
        /// مدى الحبّات [lo, hi) من أوّل اليوم.
        let lo: Int
        let hi: Int
        /// مركز العنصر على الخيط بإحداثيات القراءة.
        let x: CGFloat
        /// العرض الذي يشغله على الخيط.
        let width: CGFloat

        var isDone: Bool {
            switch kind { case .pending, .pendingMisbaha: return false; default: return true }
        }
    }

    let count: Int
    let goal: Int
    let items: [Item]
    /// الحبّات المحبَّرة في الحلقة الجارية.
    let ringFilled: Int
    let ringDiameter: CGFloat
    /// بداية الخيط ونهايته.
    let threadStart: CGFloat
    let threadEnd: CGFloat
    /// موضع الشاهد (نهاية الهدف).
    let tasselX: CGFloat
    /// حبّة الهدف داخل الحلقة الجارية إن وقع الهدف في وسطها.
    let goalBeadInRing: Int?

    var ring: Item? { items.first { $0.kind == .ring } }
    var reachedGoal: Bool { count >= goal }

    init(count rawCount: Int, goal rawGoal: Int, width: CGFloat, ringDiameter: CGFloat = 56) {
        let count = max(0, rawCount)
        let goal = max(1, rawGoal)
        let L = Self.loop
        self.count = count
        self.goal = goal
        self.ringDiameter = ringDiameter

        // الحلقة الجارية: الناقصة إن وُجدت، وإلا آخر حلقةٍ تمّت تبقى مفتوحةً ليُرى تمامها.
        let done = count / L
        let rem = count % L
        let ci = rem > 0 ? done : max(0, done - 1)
        let filled = rem > 0 ? rem : (count > 0 ? L : 0)
        let goalLoops = (goal + L - 1) / L
        let pendingLoops = max(0, goalLoops - ci - 1)

        let pad: CGFloat = 8
        let gap: CGFloat = 10
        let tasselRoom: CGFloat = 12
        let avail = max(40, width - 2 * pad - ringDiameter - 2 * gap - tasselRoom)

        // وحدات الخيط قبل الحلقة وبعدها بأوزانها؛ العقدة الكبيرة أعرض مرّةً ونصفًا.
        struct Unit { var kind: Kind; var lo: Int; var hi: Int; var weight: CGFloat }

        func doneUnits(grouped: Bool) -> [Unit] {
            guard ci > 0 else { return [] }
            if !grouped {
                return (0..<ci).map { Unit(kind: .knot, lo: $0 * L, hi: ($0 + 1) * L, weight: 1) }
            }
            let groups = ci / 3
            var u = (0..<groups).map { Unit(kind: .misbaha, lo: $0 * 3 * L, hi: ($0 + 1) * 3 * L, weight: 1.5) }
            for k in (groups * 3)..<ci { u.append(Unit(kind: .knot, lo: k * L, hi: (k + 1) * L, weight: 1)) }
            return u
        }

        func pendingUnits(grouped: Bool) -> [Unit] {
            guard pendingLoops > 0 else { return [] }
            let first = ci + 1
            if !grouped {
                return (0..<pendingLoops).map {
                    Unit(kind: .pending, lo: (first + $0) * L, hi: (first + $0 + 1) * L, weight: 1)
                }
            }
            // الحلقات القريبة مفردةً لتكمل الحلقة الجارية مسبحتها، ثم الباقي ثلاثًا ثلاثًا.
            let singles = min(pendingLoops, (3 - (ci + 1) % 3) % 3)
            var u = (0..<singles).map {
                Unit(kind: .pending, lo: (first + $0) * L, hi: (first + $0 + 1) * L, weight: 1)
            }
            var k = first + singles
            while k < first + pendingLoops {
                let n = min(3, first + pendingLoops - k)
                u.append(Unit(kind: n == 3 ? .pendingMisbaha : .pending,
                              lo: k * L, hi: (k + n) * L, weight: n == 3 ? 1.5 : 1))
                k += n
            }
            return u
        }

        let maxBase: CGFloat = 16
        let minBase: CGFloat = 9
        var before: [Unit] = []
        var after: [Unit] = []
        var base: CGFloat = maxBase
        var fitted = false
        for (gDone, gPending) in [(false, false), (true, false), (true, true)] {
            let b = doneUnits(grouped: gDone)
            let a = pendingUnits(grouped: gPending)
            let w = (b + a).reduce(0) { $0 + $1.weight }
            let fit = w > 0 ? avail / w : maxBase
            if fit >= minBase {
                before = b; after = a; base = min(maxBase, fit); fitted = true
                break
            }
        }
        if !fitted {
            // ما زال أطول من الخيط: تُجمع أوائل اليوم في عقدةٍ واحدةٍ يُكتب تحتها عددها.
            before = doneUnits(grouped: true)
            after = pendingUnits(grouped: true)
            base = minBase
            let afterW = after.reduce(0) { $0 + $1.weight }
            // ما بعد الحلقة لا يأخذ أكثر من نصف الخيط.
            let afterRoom = min(afterW * base, avail / 2)
            if afterW * base > afterRoom {
                let keep = max(0, Int(afterRoom / (base * 1.5)))
                after = Array(after.prefix(keep))
            }
            let room = avail - after.reduce(0) { $0 + $1.weight } * base
            let slots = max(1, Int(room / (base * 1.5)))
            if before.count > slots {
                let merged = before.prefix(before.count - slots + 1)
                let lo = merged.first?.lo ?? 0
                let hi = merged.last?.hi ?? 0
                before = [Unit(kind: .tally(hi - lo), lo: lo, hi: hi, weight: 1.5)]
                    + before.suffix(slots - 1)
            }
        }

        var items: [Item] = []
        var cursor = pad
        var id = 0
        for u in before {
            let w = u.weight * base
            items.append(Item(id: id, kind: u.kind, lo: u.lo, hi: u.hi, x: cursor + w / 2, width: w))
            cursor += w; id += 1
        }
        cursor += gap
        items.append(Item(id: id, kind: .ring, lo: ci * L, hi: (ci + 1) * L,
                          x: cursor + ringDiameter / 2, width: ringDiameter + gap))
        id += 1
        cursor += ringDiameter + gap
        for u in after {
            let w = u.weight * base
            items.append(Item(id: id, kind: u.kind, lo: u.lo, hi: u.hi, x: cursor + w / 2, width: w))
            cursor += w; id += 1
        }

        self.items = items
        self.ringFilled = filled
        self.threadStart = pad
        self.threadEnd = cursor + tasselRoom / 2

        // الشاهد بعد العنصر الذي يحمل حبّة الهدف الأخيرة.
        let goalBead = goal - 1
        let host = items.first { goalBead >= $0.lo && goalBead < $0.hi } ?? items.last
        if let host {
            self.tasselX = min(cursor + tasselRoom / 2, host.x + host.width / 2)
        } else {
            self.tasselX = cursor
        }
        let inRing = goalBead - ci * L
        self.goalBeadInRing = (host?.kind == .ring && inRing < L - 1) ? inRing : nil
    }

    /// العنصر تحت نقطة اللمس بإحداثيات القراءة — للحلقات المسبَّحة وحدها.
    func item(at x: CGFloat) -> Item? {
        items.filter(\.isDone).min { abs($0.x - x) < abs($1.x - x) }
            .flatMap { abs($0.x - x) <= max(14, $0.width / 2 + 4) ? $0 : nil }
    }

    /// الساعات التي وقعت فيها حبّاتُ مدى معلوم — الساعات مرتّبةٌ ترتيبَ اليوم، فحبّات
    /// الساعة h هي ما بين مجموع ما قبلها ومجموعه معها.
    static func hours(of lo: Int, _ hi: Int, in buckets: [Int]) -> [Int] {
        var cum = 0
        var out: [Int] = []
        for (h, c) in buckets.enumerated() {
            if c > 0 && cum < hi && cum + c > lo { out.append(h) }
            cum += c
        }
        return out
    }
}

// MARK: - رسم الخيط

/// يرسم السُّبحة بإحداثيات القراءة ويقلبها في العربية — اللوحة لا تنقلب وحدها.
private struct StrandCanvas: View {
    let layout: TasbihStrandLayout
    var selectedID: Int?
    var height: CGFloat

    @Environment(\.layoutDirection) private var direction

    var threadY: CGFloat { layout.ringDiameter / 2 + 4 }

    var body: some View {
        let ink = Theme.ink
        let faint = Theme.inkFaint
        let paper = Theme.surface
        let rtl = direction == .rightToLeft
        Canvas { ctx, size in
            func X(_ x: CGFloat) -> CGFloat { rtl ? size.width - x : x }
            let y = threadY
            let ringItem = layout.ring
            let ringStart = (ringItem?.x ?? 0) - layout.ringDiameter / 2
            let ringEnd = (ringItem?.x ?? 0) + layout.ringDiameter / 2

            // الخيط: مُحبَّرٌ إلى الحلقة الجارية، وباهتٌ بعدها إلى نهاية الهدف.
            func line(_ a: CGFloat, _ b: CGFloat, _ c: Color, _ w: CGFloat) {
                guard b > a else { return }
                var p = Path()
                p.move(to: CGPoint(x: X(a), y: y))
                p.addLine(to: CGPoint(x: X(b), y: y))
                ctx.stroke(p, with: .color(c), lineWidth: w)
            }
            // لا تسبيح بعد: الخيط كلّه باهت، فلا يُرى طرفٌ مُحبَّر قبل الحلقة.
            if layout.count > 0 {
                line(layout.threadStart, ringStart, ink, 1.2)
            } else {
                line(layout.threadStart, ringStart, faint.opacity(0.5), 1)
            }
            line(ringEnd, layout.threadEnd, faint.opacity(0.5), 1)

            // الشاهد: خيطٌ قصير يتدلّى عند نهاية الهدف وفي طرفه حبّة.
            let tx = X(layout.tasselX)
            var tassel = Path()
            tassel.move(to: CGPoint(x: tx, y: y))
            tassel.addLine(to: CGPoint(x: tx, y: y + 14))
            let tasselInk = layout.reachedGoal ? ink : faint.opacity(0.7)
            ctx.stroke(tassel, with: .color(tasselInk), lineWidth: 1)
            let tb = CGRect(x: tx - 2.5, y: y + 13, width: 5, height: 5)
            ctx.fill(Path(ellipseIn: tb), with: .color(tasselInk))

            for item in layout.items {
                let cx = X(item.x)
                switch item.kind {
                case .knot, .misbaha, .tally:
                    let d: CGFloat = item.kind == .knot ? 7 : 11
                    let r = CGRect(x: cx - d / 2, y: y - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: r), with: .color(ink))
                    if item.id == selectedID {
                        let s = r.insetBy(dx: -4, dy: -4)
                        ctx.stroke(Path(ellipseIn: s), with: .color(ink), lineWidth: 1)
                    }
                    if case .tally(let n) = item.kind {
                        // فوق الخيط لا تحته، كي لا يلتقي بالشاهد إن تدلّى عندها.
                        let label = Text(verbatim: n.counterText)
                            .font(Theme.display(10, weight: .semibold))
                            .foregroundStyle(faint)
                        ctx.draw(label, at: CGPoint(x: cx, y: y - 10), anchor: .bottom)
                    }
                case .pending, .pendingMisbaha:
                    let d: CGFloat = item.kind == .pending ? 7 : 10
                    let r = CGRect(x: cx - d / 2, y: y - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: r), with: .color(paper))
                    ctx.stroke(Path(ellipseIn: r.insetBy(dx: 0.5, dy: 0.5)),
                               with: .color(faint.opacity(0.6)), lineWidth: 1)
                case .ring:
                    drawRing(ctx: ctx, center: CGPoint(x: cx, y: y), rtl: rtl,
                             selected: selectedID == nil || selectedID == item.id,
                             ink: ink, faint: faint)
                }
            }
        }
        .frame(height: height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// الحلقة الجارية: ثلاثٌ وثلاثون حبّةً حول دائرة، تبدأ من مدخل الخيط وتعلو فوقها
    /// إلى مخرجه ثم تنزل تحتها راجعةً — المحبَّر منها ما سُبّح.
    private func drawRing(ctx: GraphicsContext, center: CGPoint, rtl: Bool,
                          selected: Bool, ink: Color, faint: Color) {
        let L = TasbihStrandLayout.loop
        let radius = layout.ringDiameter / 2 - 3
        for i in 0..<L {
            // في إحداثيات القراءة: المدخل عند الزاوية π، والأعلى عند 3π/2.
            var a = Double.pi + (Double(i) + 0.5) * 2 * .pi / Double(L)
            if rtl { a = .pi - a }
            let p = CGPoint(x: center.x + radius * CGFloat(cos(a)), y: center.y + radius * CGFloat(sin(a)))
            let inked = i < layout.ringFilled
            let d: CGFloat = inked ? 4.4 : 3
            let r = CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)
            ctx.fill(Path(ellipseIn: r),
                     with: .color(inked ? ink.opacity(selected ? 1 : 0.55) : faint.opacity(0.45)))
            // حبّة الهدف إن وقع الهدف في وسط الحلقة: شرطةٌ قصيرة إلى الخارج.
            if i == layout.goalBeadInRing {
                var t = Path()
                let o1 = CGPoint(x: center.x + (radius + 4) * CGFloat(cos(a)), y: center.y + (radius + 4) * CGFloat(sin(a)))
                let o2 = CGPoint(x: center.x + (radius + 9) * CGFloat(cos(a)), y: center.y + (radius + 9) * CGFloat(sin(a)))
                t.move(to: o1); t.addLine(to: o2)
                ctx.stroke(t, with: .color(layout.reachedGoal ? ink : faint), lineWidth: 1)
            }
        }
    }
}

// MARK: - الصورة الكاملة

struct TasbihStrandFull: View {
    let hours: [Int]
    let count: Int
    let goal: Int

    @EnvironmentObject private var store: AtharStore
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// العقدة المختارة — nil: الحلقة الجارية.
    @State private var selectedID: Int?
    @State private var width: CGFloat = 0
    /// العدد عند ظهور الصفحة — يتحرّك أثرُ الإتمام إن بُلغ الهدف في هذه الزيارة وحدها.
    @State private var countOnAppear: Int?

    private let ringDiameter: CGFloat = 56
    private var canvasHeight: CGFloat { ringDiameter + 30 }

    var body: some View {
        let layout = TasbihStrandLayout(count: count, goal: goal,
                                        width: max(width, 120), ringDiameter: ringDiameter)
        let selection = selection(in: layout)
        let caption = caption(for: selection)

        VStack(alignment: .leading, spacing: Theme.Space.md) {
            header

            StrandCanvas(layout: layout, selectedID: selectedID, height: canvasHeight)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .overlay {
                    // أثرُ الإتمام: يتشرّب الحبر عند الشاهد مرّةً ويبقى.
                    if layout.reachedGoal, width > 0 {
                        let x = direction == .rightToLeft ? width - layout.tasselX : layout.tasselX
                        InkSoak(tint: Theme.ink,
                                origin: UnitPoint(x: x / width,
                                                  y: (ringDiameter / 2 + 4 + 15.5) / canvasHeight),
                                mark: 0, ring: 14, spread: 44,
                                animated: (countOnAppear ?? count) < goal)
                    }
                }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    let x = direction == .rightToLeft ? width - tap.location.x : tap.location.x
                    select(layout.item(at: x))
                })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(loc("السُّبحة"))
                .accessibilityValue(loc("%1$@، %2$@", TasbihDayChart.summary(count: count, goal: goal), caption))
                .accessibilityHint(layout.items.contains { $0.isDone && $0.kind != .ring }
                                   ? loc("مرّر للأعلى أو للأسفل لتنتقل بين الحلقات وساعاتها") : "")
                // VoiceOver: التمرير يتنقّل بين الحلقات المسبَّحة كما يفعل اللمس.
                .accessibilityAdjustableAction { dir in
                    let done = layout.items.filter(\.isDone)
                    guard !done.isEmpty else { return }
                    let current = done.firstIndex { $0.id == (selectedID ?? layout.ring?.id) } ?? done.count - 1
                    let next = dir == .increment ? min(done.count - 1, current + 1)
                             : dir == .decrement ? max(0, current - 1) : current
                    select(done[next])
                }

            Rectangle().fill(Theme.hairline).frame(height: 0.5)

            // الساعات مقروءةٌ في قيمة الخيط أعلاه، فالمسطرة وتعليقها للعين وحدها.
            HourRuler(hours: hours, highlighted: Set(selection?.hours ?? []))
                .accessibilityHidden(true)

            Text(caption)
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
        .onAppear { if countOnAppear == nil { countOnAppear = count } }
        .onChange(of: count) { _, _ in selectedID = nil }
        // معرّفات العقد تتبع عرض الخيط (التجميع يتغيّر)، فلا يبقى اختيارٌ على عقدةٍ أخرى.
        .onChange(of: width) { _, _ in selectedID = nil }
    }

    // MARK: الرأس

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(loc("السُّبحة"))
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Text(count.counterText)
                    .font(Theme.display(40, weight: .bold, cap: 1.6))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(loc("من هدف %1$@", goal.counterText))
                    .font(Theme.display(14, weight: .regular))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 0)
            }
            Text(loopsCaption)
                .font(Theme.display(12, weight: .regular))
                .foregroundStyle(Theme.inkFaint)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(TasbihDayChart.summary(count: count, goal: goal))
        .accessibilityValue(loopsCaption)
    }

    private var loopsCaption: String {
        let L = TasbihStrandLayout.loop
        let done = count / L
        let rem = count % L
        var parts = [loc("حلقاتٌ تامّة: %1$@", done.counterText)]
        if rem > 0 { parts.append(loc("في الجارية: %1$@ من %2$@", rem.counterText, L.counterText)) }
        if count < goal { parts.append(loc("الباقي: %1$@", (goal - count).counterText)) }
        else { parts.append(loc("بلغت الهدف")) }
        return parts.joined(separator: "  ·  ")
    }

    // MARK: الاختيار

    private struct Selection {
        let kind: TasbihStrandLayout.Kind
        let lo: Int
        let hi: Int
        let hours: [Int]
    }

    private func selection(in layout: TasbihStrandLayout) -> Selection? {
        let item = layout.items.first { $0.id == selectedID } ?? layout.ring
        guard let item, count > 0 else { return nil }
        let hi = min(item.hi, count)
        guard hi > item.lo else { return nil }
        return Selection(kind: item.kind, lo: item.lo, hi: hi,
                         hours: TasbihStrandLayout.hours(of: item.lo, hi, in: hours))
    }

    private func select(_ item: TasbihStrandLayout.Item?) {
        guard let item else { return }
        let new = item.kind == .ring ? nil : item.id
        guard new != selectedID else { return }
        if reduceMotion { selectedID = new } else { withAnimation(Motion.snappy) { selectedID = new } }
        Haptics.tap(enabled: store.hapticsEnabled)
    }

    private func caption(for s: Selection?) -> String {
        guard let s else { return loc("لم يُسجَّل تسبيحٌ في هذا اليوم بعد") }
        let L = TasbihStrandLayout.loop
        let first = s.lo / L + 1
        let last = (s.hi - 1) / L + 1
        let title = first == last
            ? loc("الحلقة %1$@", first.counterText)
            : loc("الحلقات %1$@–%2$@", first.counterText, last.counterText)
        let when = s.hours.map(TasbihDayChart.hourShort).joined(separator: "، ")
        return when.isEmpty ? title : loc("%1$@ — في %2$@", title, when)
    }
}

// MARK: - مسطرة الساعات

/// شعرةٌ لساعات اليوم الأربع والعشرين، عليها نقطةُ حبرٍ لكل ساعةٍ سُبّح فيها — أكبرُ
/// قليلًا إن كثر — ويُحبَّر منها ما وقعت فيه الحلقة المختارة ويبهت سائرها.
private struct HourRuler: View {
    let hours: [Int]
    let highlighted: Set<Int>

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let ink = Theme.ink
        let faint = Theme.inkFaint
        let hair = Theme.hairline
        let rtl = direction == .rightToLeft
        let peak = max(1, hours.max() ?? 0)
        VStack(spacing: 4) {
            Canvas { ctx, size in
                let step = size.width / 24
                func X(_ h: Int) -> CGFloat {
                    let x = (CGFloat(h) + 0.5) * step
                    return rtl ? size.width - x : x
                }
                let y = size.height / 2
                var base = Path()
                base.move(to: CGPoint(x: 0, y: y))
                base.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(base, with: .color(hair), lineWidth: 0.5)
                for h in stride(from: 0, through: 23, by: 3) {
                    var t = Path()
                    let tall: CGFloat = h % 6 == 0 ? 4 : 2
                    t.move(to: CGPoint(x: X(h), y: y - tall))
                    t.addLine(to: CGPoint(x: X(h), y: y + tall))
                    ctx.stroke(t, with: .color(hair), lineWidth: 0.5)
                }
                for (h, c) in hours.enumerated() where c > 0 {
                    let share = Double(c) / Double(peak)
                    let d: CGFloat = share > 0.66 ? 6 : (share > 0.33 ? 4.5 : 3.2)
                    let on = highlighted.contains(h)
                    let r = CGRect(x: X(h) - d / 2, y: y - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: r), with: .color(on ? ink : faint.opacity(0.45)))
                }
            }
            .frame(height: 12)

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
            .frame(height: 14)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - السطر المختصر

/// سطرٌ واحد: الخيط بطول الهدف باهتًا، ومُحبَّرٌ منه بقدر التسبيح، وعليه عقدةٌ عند كل
/// حلقةٍ تامّة (أو كل مسبحةٍ تامّة إن ضاق)، وعند نهاية الهدف الشاهد.
struct TasbihStrandLine: View {
    let count: Int
    let goal: Int
    var framed: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(loc("تسبيح اليوم"))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                Spacer(minLength: 0)
                Text(count.counterText)
                    .font(Theme.display(20, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(loc("/ %1$@", goal.counterText))
                    .font(Theme.display(12, weight: .regular))
                    .foregroundStyle(Theme.inkFaint)
            }
            StrandLine(count: count, goal: goal)
                .frame(height: 18)
        }
        .padding(framed ? Theme.Space.lg : 0)
        .background { if framed { TasbihFlatSurface() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TasbihDayChart.summary(count: count, goal: goal))
    }
}

/// الخيط المستقيم وحده — يُستعمل في السطر المختصر.
private struct StrandLine: View {
    let count: Int
    let goal: Int

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let ink = Theme.ink
        let faint = Theme.inkFaint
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
            let L = Double(TasbihStrandLayout.loop)
            let perLoop = len * CGFloat(L / domain)
            let step: Double? = perLoop >= 7 ? L : (perLoop * 3 >= 7 ? L * 3 : nil)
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

// MARK: - الأيام السبعة: سبع سُبَحٍ معلّقة

/// سبعُ سُبَحٍ تتدلّى من قضيبٍ رفيع، الأقدم في جهة البداية واليوم في آخرها. طول كل
/// خيطٍ الباهت هو الهدف، والمحبَّر منه تسبيح يومه، وعقدُه حلقاتُه التامّة.
struct TasbihWeekStrands: View {
    struct Day: Identifiable {
        let date: Date
        let total: Int
        let isToday: Bool
        var id: Date { date }
    }

    let days: [Day]
    let goal: Int

    /// أسماء الأيام من نظام التاريخ العربي لا من نصٍّ مكتوب — بمنطقة الوقت نفسها التي
    /// حُسبت بها بدايات الأيام.
    private static func weekdayFormatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = Calendar.current.timeZone
        f.dateFormat = format
        return f
    }
    private static let initialFormatter = weekdayFormatter("EEEEE")
    private static let nameFormatter = weekdayFormatter("EEEE")

    private func initial(_ d: Date) -> String {
        Self.initialFormatter.timeZone = Calendar.current.timeZone
        return Self.initialFormatter.string(from: d)
    }
    private func name(_ d: Date) -> String {
        Self.nameFormatter.timeZone = Calendar.current.timeZone
        return Self.nameFormatter.string(from: d)
    }

    var body: some View {
        let domain = max(goal, days.map(\.total).max() ?? 0, 1)
        VStack(spacing: 0) {
            // القضيب الذي تتدلّى منه السُّبَح.
            Rectangle().fill(Theme.inkFaint.opacity(0.6)).frame(height: 1)
            HStack(alignment: .top, spacing: 0) {
                ForEach(days) { d in
                    VStack(spacing: 6) {
                        HangingStrand(total: d.total, goal: goal, domain: domain, emphasized: d.isToday)
                            .frame(width: 22, height: 96)
                        Text(d.total.counterText)
                            .font(Theme.display(11, weight: d.isToday ? .bold : .semibold))
                            .foregroundStyle(d.total > 0 ? Theme.ink : Theme.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(verbatim: initial(d.date))
                            .font(Theme.display(12, weight: d.isToday ? .bold : .regular))
                            .foregroundStyle(d.isToday ? Theme.ink : Theme.inkFaint)
                        Circle().fill(d.isToday ? Theme.ink : .clear).frame(width: 3, height: 3)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(d.isToday ? loc("اليوم") : name(d.date))
                    .accessibilityValue(d.total >= goal
                        ? loc("%1$@ تسبيحة، بلغ الهدف", d.total.counterText)
                        : loc("%1$@ تسبيحة", d.total.counterText))
                }
            }
        }
    }
}

/// خيطٌ واحد معلّق: باهتٌ بطول الهدف، ومُحبَّر من أعلاه بقدر التسبيح، وعليه عقدُه،
/// وفي طرف الهدف شاهدٌ صغير يترك أثرًا إن بُلغ.
private struct HangingStrand: View {
    let total: Int
    let goal: Int
    let domain: Int
    let emphasized: Bool

    var body: some View {
        let ink = Theme.ink
        let faint = Theme.inkFaint
        Canvas { ctx, size in
            let cx = size.width / 2
            let len = size.height - 10
            func Y(_ beads: Double) -> CGFloat { len * CGFloat(beads / Double(domain)) }
            func seg(_ a: Double, _ b: Double, _ c: Color, _ w: CGFloat) {
                guard b > a else { return }
                var p = Path()
                p.move(to: CGPoint(x: cx, y: Y(a))); p.addLine(to: CGPoint(x: cx, y: Y(b)))
                ctx.stroke(p, with: .color(c), lineWidth: w)
            }
            let strandInk = emphasized ? ink : ink.opacity(0.8)
            seg(0, Double(goal), faint.opacity(0.45), 1)
            seg(0, Double(total), strandInk, emphasized ? 1.6 : 1.3)

            let L = Double(TasbihStrandLayout.loop)
            let perLoop = Y(L)
            let step: Double? = perLoop >= 5 ? L : (perLoop * 3 >= 5 ? L * 3 : nil)
            if let step, total > 0 {
                let d: CGFloat = step > L ? 5.5 : 4.5
                var k = step
                while k <= Double(total) {
                    let r = CGRect(x: cx - d / 2, y: Y(k) - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: r), with: .color(strandInk))
                    k += step
                }
            }

            // الشاهد في طرف الهدف.
            let gy = Y(Double(goal))
            let reached = total >= goal
            let b = CGRect(x: cx - 2.5, y: gy + 1, width: 5, height: 5)
            ctx.fill(Path(ellipseIn: b), with: .color(reached ? strandInk : faint.opacity(0.6)))
            if reached {
                let ring = CGRect(x: cx - 6, y: gy - 2.5, width: 12, height: 12)
                ctx.stroke(Path(ellipseIn: ring), with: .color(ink.opacity(0.35)), lineWidth: 1)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - سطح مسطّح

/// بطاقة مصمتة بشعرة رفيعة — لا تدرّج ولا بريق.
struct TasbihFlatSurface: View {
    var radius: CGFloat = Theme.Radius.lg

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(Theme.surface)
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 0.5))
    }
}
