import SwiftUI

// MARK: - الحبر: لغة «أثر» البصرية
//
// الاسمُ نفسه هو الفكرة: كلُّ عملٍ يترك أثرًا. فالشاشات كلّها تُرسم بلغةٍ واحدة —
// خطٌّ رفيعٌ من الحبر على الورق، ونُقطُ حبرٍ عليه. و«الحبر الملوّن»: المتنُ بالحبر،
// والعلامات كلّها (النقطة، وما بلغه الخطّ، والحاضر، والقوس) بلون الطابع `Theme.mark`
// فتتبع اختيار المستخدم من الطوابع الاثني عشر. والمسار الباهت يبقى محايدًا. ما مضى من الخطّ مُشبَعٌ بالحبر
// وما بقي باهت، والنقطة حلقةٌ فارغة تنتظر ثم تمتلئ، والإتمامُ حبرٌ ينتشر في الورق
// ثم يجفّ علامةً صغيرةً تبقى. مسطّحٌ كلّه: تعبئاتٌ مصمتة، ولا تدرّج ولا وهج ولا
// ظلّ، والحركة شفافيةٌ وتحجيمٌ فقط، وتسقط إلى الحال الأخيرة مع «تقليل الحركة».
//
// يُبنى في التطبيق والودجات والساعة معًا: لا واجهات خاصة بالتطبيق هنا.

// MARK: - خطّ اليوم

/// نموذجٌ خالص لخطّ يومٍ واحد بمنطقة المكان: يضع الصلوات الخمس والشروق على خطٍّ من
/// صفرٍ إلى واحد، ويعطي موضع أيّ لحظة («الآن» = موضع الشمس) عليه.
///
/// **المدى**: من منتصف ليل اليوم إلى منتصف ليل غده بمنطقة المكان التي حُسبت بها
/// المواقيت (لا منطقة الجهاز) — يومٌ مدنيٌّ كامل، فلا تقع لحظةٌ من اليوم خارجه، ويوم
/// تبديل التوقيت الصيفيّ ثلاثٌ وعشرون ساعةً أو خمسٌ وعشرون كما هو.
///
/// **التوزيع** (`Spacing`):
/// - `.clock`: بمقياس الساعة الحقّ — الموضع نسبةُ ما مضى من اليوم. صادقٌ لكنّ المغرب
///   والعشاء يتقاربان.
/// - `.even`: الصلوات الخمس على أعمدةٍ متساوية (مركز العمود i عند (i+½)/5)، وكل لحظةٍ
///   في قطعتها بنسبة ما مضى منها؛ قبل الفجر في الهامش الأوّل بنسبة ما مضى من الليل،
///   وبعد العشاء في الهامش الأخير إلى منتصف الليل. والشروق بنسبته من قطعة الفجر–الظهر.
///   هو توزيع ودجة «خطّ الصلوات»، ومنه استُخرج.
struct DayLine {

    enum Spacing { case clock, even }

    /// علامةٌ على الخطّ: صلاةٌ أو الشروق.
    struct Mark: Identifiable, Hashable {
        let prayer: Prayer
        let date: Date
        /// الموضع من بداية الخطّ (صفر) إلى نهايته (واحد).
        let fraction: Double
        /// الشروق علامةٌ للعلم لا صلاة.
        var isPrayer: Bool { prayer.isPrayer }
        var id: Prayer { prayer }
    }

    /// منتصف ليل اليوم بمنطقة المكان.
    let start: Date
    /// منتصف ليل الغد بمنطقة المكان.
    let end: Date
    let zone: TimeZone
    let spacing: Spacing
    /// الصلوات الخمس والشروق بترتيبها.
    let marks: [Mark]

    /// الصلوات الخمس وحدها.
    var prayers: [Mark] { marks.filter(\.isPrayer) }
    var sunrise: Mark? { mark(for: .sunrise) }

    func mark(for prayer: Prayer) -> Mark? { marks.first { $0.prayer == prayer } }

    /// آخر صلاةٍ دخل وقتها عند هذه اللحظة — nil قبل الفجر.
    func current(at date: Date) -> Mark? { prayers.last { $0.date <= date } }

    /// الصلاة القادمة في هذا اليوم — nil بعد العشاء.
    func next(after date: Date) -> Mark? { prayers.first { $0.date > date } }

    /// موضع لحظةٍ على الخطّ، محصورٌ في صفرٍ إلى واحد.
    func fraction(of date: Date) -> Double {
        switch spacing {
        case .clock:
            let span = end.timeIntervalSince(start)
            guard span > 0 else { return 0 }
            return Self.clamp(date.timeIntervalSince(start) / span)
        case .even:
            return Self.interpolate(date, anchors: anchors)
        }
    }

    // MARK: البناء

    /// من مواقيت يومٍ محسوبة. يُرجع nil إن نقصت صلاةٌ من الخمس (العروض العالية).
    init?(times: [Prayer: Date], zone: TimeZone, spacing: Spacing = .clock) {
        let five = Prayer.allCases.filter(\.isPrayer)
        guard let fajr = times[.fajr], five.allSatisfy({ times[$0] != nil }) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let start = cal.startOfDay(for: fajr)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        self.start = start
        self.end = end
        self.zone = zone
        self.spacing = spacing

        // نقاط الارتكاز للتوزيع المتساوي: منتصف الليل، ثم الصلوات على أعمدتها، ثم منتصف الليل.
        var a: [(Date, Double)] = [(start, 0)]
        for (i, p) in five.enumerated() { a.append((times[p]!, (Double(i) + 0.5) / 5)) }
        a.append((end, 1))
        self.anchors = a

        let ordered = Prayer.allCases.compactMap { p in times[p].map { (p, $0) } }
        var built: [Mark] = []
        for (p, d) in ordered {
            let f: Double
            switch spacing {
            case .clock: f = Self.clamp(d.timeIntervalSince(start) / max(1, end.timeIntervalSince(start)))
            case .even:  f = Self.interpolate(d, anchors: a)
            }
            built.append(Mark(prayer: p, date: d, fraction: f))
        }
        self.marks = built
    }

    init?(times: PrayerTimes, zone: TimeZone, spacing: Spacing = .clock) {
        self.init(times: times.times, zone: zone, spacing: spacing)
    }

    /// مواقيت يوم `date` من المخزن بمنطقة المكان — كما تحسبها الشاشات والودجات والتنبيهات.
    init?(store: AtharStore, date: Date = Date(), spacing: Spacing = .clock) {
        guard let t = store.prayerTimes(for: date) else { return nil }
        self.init(times: t.times, zone: store.placeTimeZone, spacing: spacing)
    }

    // MARK: داخلي

    private let anchors: [(Date, Double)]

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

    /// خطّيٌّ قطعةً قطعة بين نقاط الارتكاز.
    private static func interpolate(_ date: Date, anchors: [(Date, Double)]) -> Double {
        guard let first = anchors.first, let last = anchors.last else { return 0 }
        if date <= first.0 { return first.1 }
        if date >= last.0 { return last.1 }
        for i in 0..<(anchors.count - 1) where date < anchors[i + 1].0 {
            let (d0, f0) = anchors[i], (d1, f1) = anchors[i + 1]
            let t = date.timeIntervalSince(d0) / max(1, d1.timeIntervalSince(d0))
            return f0 + (f1 - f0) * clamp(t)
        }
        return last.1
    }
}

// MARK: - خطّ الحبر

/// الخطّ الرفيع: الورق كلّه بلون باهت، وما بلغه الحبر (`progress`) أدكن.
/// أفقيًّا يبدأ من بداية السطر (اليمين في العربية — SwiftUI يعكس مع الاتجاه)،
/// وعموديًّا من الأعلى. يملأ ما يقترحه المضيف على طول المحور، وسُمكه `weight`.
struct InkStroke: View {
    var axis: Axis = .horizontal
    /// ما بلغه الحبر من صفرٍ إلى واحد.
    var progress: Double = 0
    var weight: CGFloat = 1.5
    /// ما بلغه الحبر — لون العلامة. ومن مرّر `Theme.ink` صراحةً أخذ لون العلامة كذلك.
    var ink: Color = Theme.mark
    var paper: Color = Theme.hairline

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = CGFloat(min(1, max(0, progress)))
        GeometryReader { g in
            ZStack(alignment: axis == .horizontal ? .leading : .top) {
                Rectangle().fill(paper)
                Rectangle().fill(Theme.marked(ink))
                    .frame(width: axis == .horizontal ? g.size.width * p : nil,
                           height: axis == .vertical ? g.size.height * p : nil)
            }
        }
        .frame(width: axis == .vertical ? weight : nil,
               height: axis == .horizontal ? weight : nil)
        .animation(reduceMotion ? nil : Motion.smooth, value: progress)
        .accessibilityHidden(true)
    }
}

// MARK: - نقطة الحبر

/// نقطةٌ على الخطّ بحالاتها: حلقةٌ فارغة تنتظر، وحلقةٌ مُحبَّرة بقلبٍ صغير للحاضرة،
/// وقرصٌ مصمت لما امتلأ، ونقطةٌ باهتة صغيرة لما فات. والورقُ داخل الحلقة بلون
/// `paper` كي تقطع الخطَّ تحتها ولا يظهر عبرها.
struct InkDot: View {
    enum State: Hashable {
        /// لم يحن بعد: حلقة باهتة.
        case upcoming
        /// الحاضرة الآن: حلقة مُحبَّرة وقلبٌ صغير.
        case current
        /// امتلأت: قرصٌ مصمت.
        case inked
        /// فاتت: نقطةٌ صغيرة باهتة.
        case missed
    }

    var state: State
    var size: CGFloat = 10
    /// لون الحلقة المُحبَّرة والقلب — لون العلامة (والحبر الصريح يصير إليه).
    var ink: Color = Theme.mark
    var paper: Color = Theme.surface
    var faint: Color = Theme.inkFaint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let line = max(1, size * 0.14)
        let ink = Theme.marked(self.ink)
        ZStack {
            Circle().fill(paper)
            // الحلقة: باهتة للقادمة، مُحبَّرة للحاضرة والممتلئة.
            Circle()
                .strokeBorder(state == .upcoming ? faint.opacity(0.7) : ink, lineWidth: line)
                .opacity(state == .missed ? 0 : 1)
            // الحبر يتشرّب من القلب: قلبٌ صغير للحاضرة، والقرص كلّه للممتلئة.
            Circle().fill(ink)
                .scaleEffect(state == .inked ? 1 : (state == .current ? 0.38 : 0.001))
                .opacity(state == .inked || state == .current ? 1 : 0)
            // ما فات: نقطةٌ باهتة صغيرة في مكانها بلا حلقة.
            Circle().fill(faint.opacity(0.55))
                .scaleEffect(0.42)
                .opacity(state == .missed ? 1 : 0)
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : Motion.arrive, value: state)
        .accessibilityHidden(true)
    }
}

// MARK: - علامة الشمس

/// علامة «الآن» على خطّ اليوم: قرصٌ مصمت بلون العلامة في هالةٍ باهتة منه، بينهما فُرجةٌ
/// من الورق. كانت حلقةً بقلبٍ صغير فتُشبه نقطةَ الصلاة الحاضرة بجوارها، فينتهي الخطّ
/// بحلقتين لا يُعرف أيّهما «الآن». يُوضَع فوق الخطّ عند `DayLine.fraction(of: now)`.
struct InkSunMark: View {
    var size: CGFloat = 12
    var ink: Color = Theme.mark
    var paper: Color = Theme.surface

    var body: some View {
        let ink = Theme.marked(self.ink)
        return ZStack {
            Circle().fill(paper)
            Circle().fill(ink.opacity(0.22))
            Circle().fill(paper).frame(width: size * 0.66, height: size * 0.66)
            Circle().fill(ink).frame(width: size * 0.5, height: size * 0.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - تشرّب الحبر (الإتمام)

/// علامة الإتمام: قطرةٌ تقع عند `origin` فينتشر حبرها في الورق قرصًا باهتًا ثم يغيب
/// فيه، ويبقى مكانها أثرٌ صغير — نقطةٌ مصمتة (`mark`) وحولها خطُّ جفافٍ رفيع (`ring`)
/// كحافّة الحبر حين يجفّ. يملأ الإطار الذي يقترحه المضيف؛ والانتشار بقطر أصغر بُعدَيه
/// ما لم يُحدَّد `spread`. يتحرّك مرّةً عند الظهور، ومع «تقليل الحركة» يظهر الأثرُ
/// الباقي فورًا بلا انتشار. لا يأخذ اللمس ويخفى عن VoiceOver — يعلن المضيفُ الإتمام.
struct InkSoak: View {
    /// لون الحبر المنتشر والأثر الباقي — لون العلامة (والحبر الصريح يصير إليه).
    var tint: Color = Theme.mark
    /// نقطة وقوع القطرة داخل الإطار.
    var origin: UnitPoint = .center
    /// قطر النقطة الباقية — صفرٌ: لا نقطة (حين يحمل المضيف علامته في المركز).
    var mark: CGFloat = 8
    /// قطر خطّ الجفاف الباقي — nil: ضعفا النقطة ونصف، وصفرٌ: لا خطّ.
    var ring: CGFloat? = nil
    /// قطر الانتشار الأقصى — nil: أصغر بُعدَي الإطار.
    var spread: CGFloat? = nil
    /// false: يُرسم الأثرُ الباقي وحده بلا حركة (لإعادة عرض إتمامٍ سابق).
    var animated: Bool = true

    @State private var phase: Phase = .dry
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase { case dry, wet, settled }

    var body: some View {
        GeometryReader { g in
            let pt = CGPoint(x: g.size.width * origin.x, y: g.size.height * origin.y)
            let s = spread ?? min(g.size.width, g.size.height)
            let r = ring ?? mark * 2.5
            let tint = Theme.marked(self.tint)
            ZStack {
                // الانتشار: قرصٌ مصمت باهت يتّسع ويغيب في الورق.
                Circle().fill(tint.opacity(0.16))
                    .frame(width: s, height: s)
                    .scaleEffect(phase == .dry ? 0.05 : 1)
                    .opacity(phase == .wet ? 1 : 0)
                    .position(pt)
                // خطّ الجفاف الباقي.
                if r > 0 {
                    Circle().strokeBorder(tint.opacity(0.35), lineWidth: 1)
                        .frame(width: r, height: r)
                        .scaleEffect(phase == .dry ? 0.4 : 1)
                        .opacity(phase == .dry ? 0 : 1)
                        .position(pt)
                }
                // النقطة الباقية.
                if mark > 0 {
                    Circle().fill(tint)
                        .frame(width: mark, height: mark)
                        .scaleEffect(phase == .dry ? 0.001 : 1)
                        .opacity(phase == .dry ? 0 : 1)
                        .position(pt)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear(perform: soak)
    }

    private func soak() {
        guard phase == .dry else { return }
        guard animated, !reduceMotion else { phase = .settled; return }
        // القطرة تقع فينتشر حبرها، ثم يتشرّبه الورق ويبقى الأثر.
        // الطوران متتاليان لا متزامنان: لو كُتبا في لحظةٍ واحدة لدمجهما SwiftUI فلا يُرى الانتشار.
        withAnimation(.easeOut(duration: 0.45)) {
            phase = .wet
        } completion: {
            withAnimation(.easeIn(duration: 0.6)) { phase = .settled }
        }
    }
}

extension View {
    /// يضع `InkSoak` فوق المضيف متى صار `isOn` صحيحًا — يتشرّب الحبر مرّةً ويبقى أثره
    /// ما دام صحيحًا. انظر `InkSoak` للمعاملات.
    func inkSoak(_ isOn: Bool,
                 tint: Color = Theme.mark,
                 origin: UnitPoint = .center,
                 mark: CGFloat = 8,
                 ring: CGFloat? = nil,
                 spread: CGFloat? = nil) -> some View {
        overlay {
            if isOn {
                InkSoak(tint: tint, origin: origin, mark: mark, ring: ring, spread: spread)
            }
        }
    }
}

// MARK: - دائرة الحبر (العدّاد)

/// حلقة العدّ: مسارٌ شعريٌّ باهت، وما بلغه العدّ قوسٌ بلون العلامة، وعلى رأس القوس
/// نقطةٌ صغيرة كرأس القلم. تملأ ما يقترحه المضيف (مربّعًا بأصغر بُعدَيه)، والقوس يبدأ
/// من الثانية عشرة ويدور مع عقارب الساعة في كلّ اتجاه للواجهة. مع «تقليل الحركة»
/// يقفز إلى موضعه بلا حركة، ويخفى عن VoiceOver — يعلن المضيفُ العدد.
struct InkCircle: View {
    let progress: Double
    /// قطر نقطة رأس القوس.
    var dotSize: CGFloat = 6
    var lineWidth: CGFloat = 2
    var tint: Color = Theme.mark

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = min(1, max(0, progress))
        let tint = Theme.marked(self.tint)
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            let r = side / 2
            let a = (p * 2 * .pi) - .pi / 2
            ZStack {
                Circle()
                    .stroke(Theme.inkFaint.opacity(0.3), lineWidth: 1)
                Circle()
                    .trim(from: 0, to: p)
                    .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if p > 0 {
                    Circle().fill(tint)
                        .frame(width: dotSize, height: dotSize)
                        .position(x: side / 2 + r * CGFloat(cos(a)), y: side / 2 + r * CGFloat(sin(a)))
                }
            }
            .frame(width: side, height: side)
            // `position` تنقلب في العربية والقوس لا ينقلب، فتقع النقطة في غير رأس الحبر.
            // الحلقة كلّها تُرسم يسارًا فيلتقيان، والتقدّم مع عقارب الساعة على حاله.
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: progress)
        .accessibilityHidden(true)
    }
}
