import WidgetKit
import SwiftUI

// MARK: - الحبر على الودجات
//
// لغة «أثر» نفسها (Shared/Ink.swift) على ما يُلمح ولا يُفتح: خطُّ اليوم رفيعًا، ما مضى
// منه مُحبَّر وما بقي باهت، ونقطةٌ لكل صلاة، وعلامة الشمس ☉ عند «الآن». والنقطة
// تمتلئ حبرًا متى سُجّلت الصلاة — فما يُفعل يترك أثره على الخطّ كما يتركه في التطبيق.
//
// الودجة لا تتحرّك: كل مدخلٍ في الخطّ الزمنيّ رسمٌ ثابت، فلا انتشار ولا حركة هنا.
// والمواضع تُحسب يدويًّا ثم تُعكس في العربية — لا يُعوَّل على أن يعكس `.position`
// نفسه مع الاتجاه، فيبدأ اليوم من اليمين يقينًا.

/// حالة نقطة الصلاة على خطّ اليوم في الودجات والنشاط الحيّ — قاعدةٌ واحدة لكليهما:
/// القرص المُحبَّر لا يعني إلا «سُجّلت صلّيتُها» (في وقتها أو متأخّرة) — لا يعني دخول
/// الوقت. وما حان وقته (الحاضرة، أو «حان الآن») حلقةٌ بقلب. وما سُجّل فائتًا صراحةً نقطةٌ
/// باهتة. وما مضى بلا تسجيل لا يُتّهم بالفوات: حلقةٌ فارغة كالقادمة، والحبرُ على الخطّ
/// تحته يقول إن وقتها مضى.
enum WidgetInkState {
    /// سجلّ الصلاة في دفاتر مجموعة التطبيقات (AtharStore يقرؤها من المجموعة نفسها). فإن لم
    /// تُتَح المجموعة للامتداد قرأ المخزن دفاتره الخاصة الفارغة — فلا يُحبَّر شيءٌ ولا يُفوَّت،
    /// بدل أن يُعرض سجلٌّ لا صلة له بما في التطبيق.
    static let logReadable: Bool = UserDefaults(suiteName: AtharStore.appGroup) != nil

    static func dot(for prayer: Prayer, at date: Date, now: Date,
                    current: Prayer?, store: AtharStore = .shared) -> InkDot.State {
        if logReadable {
            switch store.prayerStatus(prayer, on: date) {
            case .onTime, .late: return .inked
            case .missed:        return .missed
            case .none:          break
            }
        }
        if prayer == current, date <= now { return .current }
        return .upcoming
    }

    /// هل سُجّلت هذه الصلاة صلاةً؟ — وحدها تملأ النقطة حبرًا.
    static func isLogged(_ prayer: Prayer, on date: Date, store: AtharStore = .shared) -> Bool {
        guard logReadable else { return false }
        switch store.prayerStatus(prayer, on: date) {
        case .onTime, .late: return true
        default:             return false
        }
    }

    /// حالات الصلوات الخمس على خطٍّ واحد.
    static func dots(on line: DayLine, now: Date, current: Prayer?,
                     store: AtharStore = .shared) -> [Prayer: InkDot.State] {
        var out: [Prayer: InkDot.State] = [:]
        for m in line.prayers {
            out[m.prayer] = dot(for: m.prayer, at: m.date, now: now, current: current, store: store)
        }
        return out
    }
}

// MARK: - خطّ اليوم المستقيم

/// الخطّ الأفقيّ بنقاطه: `InkStroke` مُحبَّرٌ إلى «الآن»، و`InkDot` لكل صلاة بحالتها،
/// وشرطةٌ قصيرة باهتة للشروق، و`InkSunMark` عند الآن. يملأ عرض ما يُقترح عليه.
struct InkDayLineView: View {
    let line: DayLine
    let now: Date
    var states: [Prayer: InkDot.State] = [:]
    /// الحبر: ما مضى من الخطّ والنقاط المُحبَّرة.
    var ink: Color
    /// الخطّ الباهت لما بقي.
    var paper: Color
    /// لون الورق تحت النقاط والشمس — خلفية الودجة نفسها، كي تقطع الخطَّ ولا يظهر عبرها.
    var ground: Color
    var faint: Color
    /// لون علامة الشمس.
    var sun: Color
    var dot: CGFloat = 9
    var weight: CGFloat = 1.5
    var showsSun = true

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, mid = g.size.height / 2
            let rtl = direction == .rightToLeft
            let nowF = line.fraction(of: now)
            let x: (Double) -> CGFloat = { f in rtl ? w * (1 - f) : w * f }
            ZStack(alignment: .topLeading) {
                InkStroke(progress: nowF, weight: weight, ink: ink, paper: paper)
                    .environment(\.layoutDirection, direction)
                    .frame(width: w)
                    .position(x: w / 2, y: mid)

                if let sunrise = line.sunrise {
                    Rectangle().fill(faint)
                        .frame(width: 1, height: dot * 0.8)
                        .position(x: x(sunrise.fraction), y: mid)
                }

                ForEach(line.prayers) { m in
                    InkDot(state: states[m.prayer] ?? .upcoming,
                           size: dot, ink: ink, paper: ground, faint: faint)
                        .position(x: x(m.fraction), y: mid)
                }

                if showsSun {
                    InkSunMark(size: dot + 3, ink: sun, paper: ground)
                        .position(x: x(nowF), y: mid)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - قوس اليوم

/// قوسٌ قصير مسطّح كمسار الشمس: من منتصف الليل إلى منتصف الليل بمقياس الساعة، فأعلاه
/// قرب الظهر. ما مضى مُحبَّر وما بقي باهت، والشمس ☉ عند الآن في فُرجةٍ من القوس —
/// لا ورقَ تحتها، فتصلح بلا خلفية (CarPlay وStandBy والجزيرة). والصلوات نُقَطٌ صغيرة
/// عليه: مصمتةٌ بالحبر ما سُجّل صلاةً وحده، وحلقةٌ لما حان أو للقادمة، وباهتةٌ ما سواها.
struct InkDayArc: View {
    /// موضع الآن من صفرٍ إلى واحد.
    let progress: Double
    /// مواضع الصلوات وحالها.
    var marks: [Mark] = []
    var ink: Color
    var paper: Color
    var sun: Color
    var weight: CGFloat = 2
    var sunSize: CGFloat = 11

    struct Mark: Hashable {
        let fraction: Double
        /// سُجّلت صلاةً — وحدها تُملأ حبرًا.
        let inked: Bool
        /// الصلاة التي تتحدّث عنها الودجة (حان وقتها أو القادمة): حلقةٌ بالحبر.
        let isNext: Bool
    }

    @Environment(\.layoutDirection) private var direction

    var body: some View {
        GeometryReader { g in
            let geo = ArcGeometry(size: g.size, inset: sunSize / 2 + 1,
                                  rtl: direction == .rightToLeft)
            let p = min(1, max(0, progress))
            // فُرجة الشمس على طول القوس، كنسبةٍ منه.
            let gap = geo.length > 0 ? Double(sunSize / 2 + weight) / Double(geo.length) : 0
            ZStack(alignment: .topLeading) {
                if p + gap < 1 {
                    geo.path(from: p + gap, to: 1)
                        .stroke(paper, style: StrokeStyle(lineWidth: weight, lineCap: .round))
                }
                if p - gap > 0 {
                    geo.path(from: 0, to: p - gap)
                        .stroke(ink, style: StrokeStyle(lineWidth: weight, lineCap: .round))
                }
                ForEach(marks, id: \.self) { m in
                    let d = m.isNext ? weight * 3 : weight * 2.2
                    ZStack {
                        if m.inked {
                            Circle().fill(ink)
                        } else if m.isNext {
                            Circle().strokeBorder(ink, lineWidth: max(1, weight * 0.6))
                        } else {
                            Circle().fill(paper)
                        }
                    }
                    .frame(width: d, height: d)
                    .position(geo.point(m.fraction))
                    // ما يقع تحت الشمس يغيب فيها.
                    .opacity(abs(m.fraction - p) < gap ? 0 : 1)
                }
                InkSunMark(size: sunSize, ink: sun, paper: .clear)
                    .position(geo.point(p))
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .accessibilityHidden(true)
    }
}

/// هندسة القوس: قطعةٌ من دائرة متناظرة حول المحور القائم، تسع العرض والارتفاع المتاحين.
/// الزاوية نصفها θ = 2·atan(2H/W) — فارتفاع القوس (السهم) يساوي H تمامًا — بحدٍّ أعلى
/// كي لا يصير نصف دائرة.
private struct ArcGeometry {
    let center: CGPoint
    let radius: CGFloat
    let half: Double
    let width: CGFloat
    let rtl: Bool

    init(size: CGSize, inset: CGFloat, rtl: Bool) {
        let W = max(1, size.width - inset * 2)
        let H = max(1, size.height - inset * 2)
        let half = min(Double.pi * 0.42, 2 * atan(Double(2 * H / W)))
        let r = (W / 2) / CGFloat(sin(half))
        self.half = half
        self.radius = r
        // أعلى القوس عند inset، وطرفاه عند inset + السهم.
        self.center = CGPoint(x: size.width / 2, y: inset + r)
        self.width = size.width
        self.rtl = rtl
    }

    var length: CGFloat { radius * CGFloat(2 * half) }

    /// النقطة عند نسبة f من القوس: من اليسار في اللاتينية ومن اليمين في العربية.
    func point(_ f: Double) -> CGPoint {
        let a = -Double.pi / 2 - half + 2 * half * min(1, max(0, f))
        let x = center.x + radius * CGFloat(cos(a))
        let y = center.y + radius * CGFloat(sin(a))
        return CGPoint(x: rtl ? width - x : x, y: y)
    }

    func path(from a: Double, to b: Double) -> Path {
        var p = Path()
        let steps = 40
        let lo = max(0, a), hi = min(1, b)
        guard hi > lo else { return p }
        p.move(to: point(lo))
        for i in 1...steps {
            p.addLine(to: point(lo + (hi - lo) * Double(i) / Double(steps)))
        }
        return p
    }
}

extension InkDayArc {
    /// القوس من خطّ اليوم بمقياس الساعة. النقطة المصمتة لما سُجّل صلاةً وحده (`states`
    /// بقاعدة WidgetInkState)، والحلقة للصلاة التي تتحدّث عنها الودجة — `focus`: ما حان
    /// وقته أو القادمة — وإلا فالقادمة بعد الآن.
    init(line: DayLine, now: Date, states: [Prayer: InkDot.State] = [:], focus: Prayer? = nil,
         ink: Color, paper: Color, sun: Color,
         weight: CGFloat = 2, sunSize: CGFloat = 11, showsMarks: Bool = true) {
        let ring = focus ?? line.next(after: now)?.prayer
        self.init(progress: line.fraction(of: now),
                  marks: showsMarks ? line.prayers.map { m in
                      Mark(fraction: m.fraction,
                           inked: states[m.prayer] == .inked,
                           isNext: m.prayer == ring)
                  } : [],
                  ink: ink, paper: paper, sun: sun, weight: weight, sunSize: sunSize)
    }
}

// MARK: - سطر التاريخ

/// التاريخان في سطرٍ واحد: الهجريّ بتقويم أم القرى (بتعديل المستخدم) في البداية —
/// اليمين — والميلاديّ في الطرف المقابل، بأرقام لاتينية. التاريخ تحت المحتوى لا ودجةً وحده.
enum WidgetDates {
    /// اليوم الهجريّ بمنطقةٍ بعينها — منطقة المكان، كي يتبدّل مع الميلاديّ في اللحظة
    /// نفسها. `Hijri.components` يحسب بمنطقة الجهاز، فإن اختلفت عن منطقة المكان وقع
    /// التاريخان في يومين مختلفين قرب منتصف الليل. والإزاحة (اختلاف المطالع) هي نفسها.
    static func hijriComponents(_ date: Date, zone: TimeZone) -> (year: Int, month: Int, day: Int) {
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = zone
        let offset = Hijri.offset
        let shifted = offset == 0 ? date : (greg.date(byAdding: .day, value: offset, to: date) ?? date)
        var cal = Calendar(identifier: .islamicUmmAlQura)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day], from: shifted)
        return (c.year ?? 1, c.month ?? 1, c.day ?? 1)
    }

    static func hijri(_ date: Date, zone: TimeZone) -> String {
        let c = hijriComponents(date, zone: zone)
        return loc("%1$@ %2$@ %3$@ هـ", c.day.counterText, Occasions.monthName(c.month), String(c.year))
    }

    static func gregorian(_ date: Date, zone: TimeZone) -> String {
        loc("%1$@ م", WidgetClock.formatter("d MMMM yyyy", zone: zone).string(from: date))
    }

    /// اسم اليوم بمنطقة المكان.
    static func weekday(_ date: Date, zone: TimeZone) -> String {
        WidgetClock.formatter("EEEE", zone: zone).string(from: date)
    }

    /// منتصف الليل القادم بمنطقة المكان — عنده يتبدّل التاريخان معًا.
    static func nextMidnight(after date: Date, zone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let start = cal.startOfDay(for: date)
        return cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
    }
}
