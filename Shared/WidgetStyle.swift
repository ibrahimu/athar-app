import SwiftUI

/// هوية أثر البصرية في الويدجتات: لونٌ مسطّح واحد يتبع ساعة اليوم، ودوائر أثر القطرة
/// خطوطًا رفيعة — بلا تدرّج ولا وهج، على نسق المطبوعة الهادئة.
enum AtharStyle {

    /// لحظة اليوم — تُشتق من أوقات الصلاة لا من الساعة، فتصدق مع كل موقع.
    /// و`theme` لوحةٌ ثابتة بألوان طابع التطبيق المختار، لمن أراد الويدجت بلون التطبيق لا بلون الوقت.
    enum Moment {
        case night, dawn, morning, noon, afternoon, sunset, theme

        /// اللوحة التي تلبسها الويدجتات والنشاط الحيّ فعلًا: اختيار المستخدم («لون الويدجت» في
        /// المظهر) إن كان ثابتًا، وإلا لحظة اليوم. نقطة واحدة تمرّ بها كل الويدجتات وشاشة القفل،
        /// فلا تختلف ألوانهما مهما اختار.
        static func resolved(at date: Date, times: PrayerTimes?) -> Moment {
            AtharStore.shared.widgetPalette.fixedMoment ?? at(date, times: times)
        }

        static func at(_ date: Date, times: PrayerTimes?) -> Moment {
            guard let t = times,
                  let fajr = t[.fajr], let sunrise = t[.sunrise], let dhuhr = t[.dhuhr],
                  let asr = t[.asr], let maghrib = t[.maghrib]
            else { return .night }
            if date < fajr        { return .night }
            if date < sunrise     { return .dawn }
            if date < dhuhr       { return .morning }
            if date < asr         { return .noon }
            if date < maghrib     { return .afternoon }
            return .sunset
        }

        /// لون الخلفية المسطّح — هادئ لا صارخ، يبقى النص فوقه مقروءًا. لونٌ واحد لكل لحظة:
        /// لا تدرّج ولا وهج، فالهويّة في اللون نفسه وفي ترتيب الكتابة فوقه.
        var background: Color {
            switch self {
            case .night:     return Color(hex: 0x0E1626)
            case .dawn:      return Color(hex: 0x262A45)
            case .morning:   return Color(hex: 0x154536)
            case .noon:      return Color(hex: 0x173D30)
            case .afternoon: return Color(hex: 0x37301F)
            case .sunset:    return Color(hex: 0x352133)
            // ورق الطابع الداكن — العمق نفسه الذي للّحظات، فالنص فوقه مقروء.
            case .theme:     return Color(hex: AtharStore.shared.effectiveTheme.canvas.dark)
            }
        }

        /// الاسم القديم باقٍ لمن يقرؤه (النشاط الحيّ يأخذ أوّله لونَ خلفيته): لونان متطابقان،
        /// فمن رسمه تدرّجًا رسمه مسطّحًا.
        var gradient: [Color] { [background, background] }

        /// خطٌّ رفيع فوق الخلفية — للفواصل ومسارات الخطوط الزمنية.
        var hairline: Color { ink.opacity(0.14) }

        /// لون التمييز فوق الخلفية.
        var tint: Color {
            switch self {
            case .night:     return Color(hex: 0x8FB4E8)
            case .dawn:      return Color(hex: 0xB9A7E0)
            case .morning:   return Color(hex: 0x6FD3A6)
            case .noon:      return Color(hex: 0x7FD9AE)
            case .afternoon: return Color(hex: 0xE0B06A)
            case .sunset:    return Color(hex: 0xE39BB4)
            case .theme:
                // لون الطابع بعد خطوة التباين نفسها التي لـ`Theme.mark`، فلا يغيب الخطّ
                // والنقاط على ورق الطابع الداكن إن كان لون الطابع داكنًا.
                let t = AtharStore.shared.effectiveTheme
                return Color(hex: Theme.markHex(t.accent.dark, on: t.canvas.dark))
            }
        }

        var ink: Color { Color(hex: 0xF4F6F5) }
        var inkSoft: Color { Color(hex: 0xF4F6F5).opacity(0.62) }

        var caption: String {
            switch self {
            case .night:     return "قيام الليل"
            case .dawn:      return "قبل الفجر"
            case .morning:   return "بورك لأمتي في بكورها"
            case .noon:      return "طاب يومك"
            case .afternoon: return "أذكار المساء"
            case .sunset:    return "حصّن ليلتك"
            case .theme:     return "طاب يومك"
            }
        }
    }

    /// «لون الويدجت» في المظهر: يتبع وقت الصلاة (الافتراضي)، أو طابع التطبيق، أو لوحة ثابتة من
    /// لوحات اللحظات (الظهر يُستغنى عنه: أخضره قريب من الصباح).
    enum WidgetPalette: String, CaseIterable, Identifiable {
        case auto, theme, night, dawn, morning, afternoon, sunset

        var id: String { rawValue }

        /// اللوحة الثابتة إن كانت، وإلا nil (= لحظة اليوم).
        var fixedMoment: Moment? {
            switch self {
            case .auto:      return nil
            case .theme:     return .theme
            case .night:     return .night
            case .dawn:      return .dawn
            case .morning:   return .morning
            case .afternoon: return .afternoon
            case .sunset:    return .sunset
            }
        }

        var title: String {
            switch self {
            case .auto:      return loc("يتغيّر مع وقت الصلاة")
            case .theme:     return loc("لون التطبيق")
            case .night:     return loc("أزرق ليلي")
            case .dawn:      return loc("بنفسجي")
            case .morning:   return loc("أخضر")
            case .afternoon: return loc("ذهبي")
            case .sunset:    return loc("وردي")
            }
        }

        var shortTitle: String {
            switch self {
            case .auto:  return loc("مع الوقت")
            case .theme: return loc("لون التطبيق")
            default:     return title
            }
        }

        var detail: String {
            switch self {
            case .auto:  return loc("أزرق ليلي قبل الفجر، ثم بنفسجي، ثم أخضر في الصباح، وذهبي بعد العصر، ووردي بعد المغرب — حسب مواقيت مدينتك.")
            case .theme: return loc("ألوان التطبيق التي اخترتها، ثابتة طوال اليوم.")
            default:     return loc("لون ثابت لا يتغيّر مع الوقت.")
            }
        }
    }

    /// أثر القطرة: حلقات متمددة — الشعار نفسه، خافتًا خلف المحتوى.
    struct Ripples: View {
        var tint: Color
        var center: UnitPoint = .init(x: 0.86, y: 0.22)
        var scale: CGFloat = 1

        var body: some View {
            GeometryReader { g in
                let c = CGPoint(x: g.size.width * center.x, y: g.size.height * center.y)
                ZStack {
                    ForEach(0..<4, id: \.self) { i in
                        let r = (28.0 + Double(i) * 26.0) * scale
                        Circle()
                            .stroke(tint.opacity(0.16 - Double(i) * 0.03), lineWidth: 1)
                            .frame(width: r * 2, height: r * 2)
                            .position(c)
                    }
                    Circle()
                        .fill(tint.opacity(0.20))
                        .frame(width: 9 * scale, height: 9 * scale)
                        .position(c)
                }
            }
            .allowsHitTesting(false)
        }
    }

    /// نجمة ثمانية — نفس زخرفة المصحف في التطبيق، لركن الويدجت كنسيج باهت.
    struct Star: Shape {
        var innerRatio: CGFloat = 0.62
        func path(in rect: CGRect) -> Path {
            let c = CGPoint(x: rect.midX, y: rect.midY)
            let R = min(rect.width, rect.height) / 2
            let r = R * innerRatio
            var p = Path()
            for i in 0..<16 {
                let radius = i.isMultiple(of: 2) ? R : r
                let a = (.pi / 8) * CGFloat(i) - .pi / 2
                let pt = CGPoint(x: c.x + cos(a) * radius, y: c.y + sin(a) * radius)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            return p
        }
    }

    /// خلفية الويدجت كاملة: لون اللحظة المسطّح، وحلقات الأثر خطوطًا رفيعة باهتة،
    /// ونجمة زخرفية باهتة في الركن السفلي — بلا تدرّج ولا وهج.
    struct Backdrop: View {
        let moment: Moment
        var rippleScale: CGFloat = 1

        var body: some View {
            ZStack {
                moment.background

                // نجمة زخرفية باهتة في الركن السفلي (اتجاه عربي: أسفل اليمين)
                GeometryReader { g in
                    Star(innerRatio: 0.66)
                        .stroke(moment.ink.opacity(0.05), lineWidth: 1)
                        .frame(width: g.size.width * 0.5, height: g.size.width * 0.5)
                        .position(x: g.size.width * 0.12, y: g.size.height * 0.9)
                }

                Ripples(tint: moment.tint, scale: rippleScale)
            }
        }
    }
}
