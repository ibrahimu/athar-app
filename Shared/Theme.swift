import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Visual language for أثر — a calm, paper-and-ink palette with a single
/// green accent, tuned so Arabic text stays the loudest thing on screen.
enum Theme {

    /// الطابع الفعّال. يُحدَّث من AtharStore عند التغيير، وتقرأه الألوان أدناه.
    nonisolated(unsafe) static var current: AppTheme = .green

    // MARK: Core palette

    static var ink: Color { .adaptive(light: Color(hex: current.ink.light), dark: Color(hex: current.ink.dark)) }
    static var inkSoft: Color {
        .adaptive(light: Color(hex: current.ink.light).opacity(0.68), dark: Color(hex: current.ink.dark).opacity(0.72))
    }
    /// الحبر الخافت للتوجيهات والوصف الصغير — كان ٤٥٪ فلا يبلغ تباين ٤٫٥:١
    /// على الورق الفاتح؛ رُفع إلى ما يقرأه ضعيف البصر دون أن ينافس الحبر الأساس.
    static var inkFaint: Color {
        .adaptive(light: Color(hex: current.ink.light).opacity(0.62), dark: Color(hex: current.ink.dark).opacity(0.64))
    }

    static var canvas: Color    { .adaptive(light: Color(hex: current.canvas.light),  dark: Color(hex: current.canvas.dark)) }
    static var surface: Color   { .adaptive(light: Color(hex: current.surface.light), dark: Color(hex: current.surface.dark)) }
    static var surfaceAlt: Color { .adaptive(light: Color(hex: current.surfaceAlt.light), dark: Color(hex: current.surfaceAlt.dark)) }

    static var accent: Color { .adaptive(light: Color(hex: current.accent.light), dark: Color(hex: current.accent.dark)) }
    static var accentSoft: Color {
        .adaptive(light: Color(hex: current.accent.light).opacity(0.13),
                  dark:  Color(hex: current.accent.dark).opacity(0.18))
    }
    /// اللون الزخرفي — يتبع الطابع المختار.
    /// لون النص فوق الأزرار الملوّنة — أبيض في الفاتح، خلفية داكنة في الداكن،
    /// لتجاوز فشل التباين (أبيض على لون فاتح ~٢:١).
    static var onAccent: Color {
        .adaptive(light: .white, dark: Color(hex: current.canvas.dark))
    }

    /// توحيد ألوان الأيقونات على اللون المميّز بدل ألوان الأقسام المتعدّدة.
    /// يُحدَّث من AtharStore حسب اختيار المستخدم في «المظهر».
    nonisolated(unsafe) static var unifyIcons: Bool = false

    /// النغمة الثانية للتدرّج — من عائلة اللون المميّز نفسه.
    static var accent2: Color { .adaptive(light: Color(hex: current.accent2.light), dark: Color(hex: current.accent2.dark)) }

    /// لون «إنجاز/إتمام» — مميّز عن الأخضر البراندي حتى لا تُقرأ الحالة المكتملة كأنها «العلامة التجارية».
    /// يُستعمل فقط بشفافية ٠٫٠٨–٠٫١٦.
    static var success: Color { .adaptive(light: Color(hex: 0x3FA37A), dark: Color(hex: 0x5FBF97)) }
    /// لون الخطر الوحيد في التطبيق — للحذف والتصفير وتعذّر التشغيل، بدل أحمر النظام بدرجات متفرّقة.
    static var danger: Color { .adaptive(light: Color(hex: 0xB9483C), dark: Color(hex: 0xE57A6C)) }

    /// الذهبي الزخرفي — يصبح لون الطابع في وضع الأيقونات الموحّد (كله لون واحد).
    static var gold: Color {
        unifyIcons ? accent : .adaptive(light: Color(hex: current.ornament.light), dark: Color(hex: current.ornament.dark))
    }

    /// الذهبي للزخارف والميداليات (يتبع التوحيد كذلك). اسمه «تدرّج» للتوافق مع ما سبق،
    /// وهو اليوم لونٌ مصمت: التصميم مسطّح بلا تدرّجات ولا بريق.
    static var goldGradient: LinearGradient {
        if unifyIcons { return accentGradient }
        return flat(gold)
    }

    /// تعبئة الأزرار الذهبية: الذهبي أعمق قليلًا لونًا واحدًا مصمتًا، فيقرأ النصّ فوقه
    /// بتباينٍ أوضح من الذهبي الفاتح (وكان طرفَ التدرّج القديم الأعمق).
    static var goldButtonGradient: LinearGradient {
        if unifyIcons { return flat(accent) }
        let o = current.ornament
        return flat(.adaptive(light: Color(hex: shaded(o.light, 0.84)), dark: Color(hex: shaded(o.dark, 0.86))))
    }

    /// لونٌ واحد في هيئة `LinearGradient` بوقفتين متطابقتين — يبقي توقيعات الرموز القديمة
    /// (التي تنتظر LinearGradient) تعمل، والناتج تعبئة مسطّحة لا تدرّج فيها.
    static func flat(_ c: Color) -> LinearGradient {
        LinearGradient(colors: [c, c], startPoint: .top, endPoint: .bottom)
    }

    /// مزج لونين مزجًا معتمًا حسب الوضع (فاتح/داكن): `amount` من `top` فوق `base`.
    /// للأسطح المصبوغة: صبغةٌ مصمتة لا شفافية فيها، فلا يطلّ الورق من تحتها.
    static func blend(_ top: Color, over base: Color, amount: Double) -> Color {
        #if canImport(UIKit) && !os(watchOS)
        return Color(UIColor { trait in
            let a = UIColor(top).resolvedColor(with: trait)
            let b = UIColor(base).resolvedColor(with: trait)
            var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
            b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
            let t = CGFloat(amount) * a1
            return UIColor(red: r2 + (r1 - r2) * t, green: g2 + (g1 - g2) * t,
                           blue: b2 + (b1 - b2) * t, alpha: 1)
        })
        #else
        return base
        #endif
    }

    /// اللون نفسه أعمق: كل قناةٍ مضروبةٌ في `factor` (أقل من 1).
    static func shaded(_ hex: UInt32, _ factor: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            UInt32((Double((hex >> shift) & 0xFF) * factor).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    static var hairline: Color { .adaptive(light: Color(hex: current.hairline.light), dark: Color(hex: current.hairline.dark)) }

    // MARK: Fills — تعبئات مسطّحة (أسماء «Gradient» باقية للتوافق، والقيم ألوانٌ مصمتة)

    /// تعبئة البطاقة الافتراضية: سطحٌ مصمت.
    static var surfaceGradient: LinearGradient { flat(surface) }
    /// تعبئة اللون المميّز للأزرار والرقائق المختارة وأقواس الحلقات — لونٌ واحد.
    static var accentGradient: LinearGradient { flat(accent) }
    /// كانت غسالةً علوية متدرّجة؛ صارت شفّافة — الخلفيات مسطّحة.
    static var accentSheen: LinearGradient { flat(.clear) }
    /// سطح مصبوغ بلون قسم — لبطاقات «اللحظة»: صبغة خفيفة مصمتة فوق السطح.
    static func surfaceTint(_ c: Color) -> LinearGradient {
        flat(blend(c, over: surface, amount: 0.08))
    }
    /// لون كل قسم تعبئةً مصمتة — لرؤوس الأقسام وأشرطة التقدّم.
    static func gradient(for key: String) -> LinearGradient {
        if unifyIcons { return accentGradient }   // وضع الأيقونات الموحّد — كله بلون الطابع
        let c: Color
        switch key {
        case "dawn", "fajr":  c = Color(hex: 0xE0A063)
        case "night", "isha": c = Color(hex: 0x3A4F86)
        case "sea", "hifz":   c = Color(hex: 0x2E9AAE)
        case "calm":          c = Color(hex: 0xC06A88)
        case "gold":          c = gold
        case "green":         c = accent
        default:              c = accent(for: key)
        }
        return flat(c)
    }

    // MARK: Category accents — لوحة الأقسام القانونية الوحيدة

    static func accent(for key: String) -> Color {
        // الوضع الموحّد: كل الأيقونات بلون الطابع.
        if unifyIcons { return accent }
        switch key {
        case "dawn", "fajr":  return Color.adaptive(light: Color(hex: 0xC77B36), dark: Color(hex: 0xE0A063))
        case "noon", "dhuhr": return Color.adaptive(light: Color(hex: 0xC79A2E), dark: Color(hex: 0xE6C468))
        case "asr":           return Color.adaptive(light: Color(hex: 0xB77A33), dark: Color(hex: 0xDDA766))
        case "maghrib":       return Color.adaptive(light: Color(hex: 0xB5556A), dark: Color(hex: 0xE08CA0))
        case "dusk":          return Color.adaptive(light: Color(hex: 0x5B5390), dark: Color(hex: 0x9A91D6))
        case "night", "isha": return Color.adaptive(light: Color(hex: 0x2F4A73), dark: Color(hex: 0x7FA3D8))
        case "green":         return accent
        case "gold":          return gold
        case "sea", "hifz":   return Color.adaptive(light: Color(hex: 0x1F6473), dark: Color(hex: 0x5FB7CB))
        case "calm":          return Color.adaptive(light: Color(hex: 0xA0466A), dark: Color(hex: 0xDD8CAA))
        case "success":       return success
        default:              return accent
        }
    }

    // MARK: Typography

    /// خط النص الشرعي: نسخ تقليدي (Noto Naskh Arabic, OFL) — أليق بالقرآن
    /// والأذكار من خط الواجهة، ويغطي كل محارف الرسم العثماني.
    /// يسقط إلى خط النظام إن تعذّر تحميله.
    static func dhikrFont(size: CGFloat, scale: Double = 1) -> Font {
        .custom("NotoNaskhArabic-Regular", size: size * scale, relativeTo: .body)
    }

    /// نسخ بوزن أثقل — لعناوين السور وما يحتاج تمييزًا.
    static func naskhFont(size: CGFloat, scale: Double = 1, bold: Bool = false) -> Font {
        .custom(bold ? "NotoNaskhArabic-Bold" : "NotoNaskhArabic-Medium",
                size: size * scale, relativeTo: .body)
    }

    /// بحجم ثابت لا يتبع حجم خطّ النظام — لما يُصيَّر خارج الشاشة على لوحة بأبعاد
    /// محدّدة (بطاقة القصّة ١٠٨٠×١٩٢٠)، وإلا كبر النصّ مع Dynamic Type وفاض عن الإطار.
    static func dhikrFont(fixed size: CGFloat) -> Font {
        .custom("NotoNaskhArabic-Regular", fixedSize: size)
    }

    static func naskhFont(fixed size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "NotoNaskhArabic-Bold" : "NotoNaskhArabic-Medium", fixedSize: size)
    }

    /// خط الواجهة: يتبع اختيار المستخدم (AppFont.current) لا النص الشرعي —
    /// dhikrFont وnaskhFont أعلاه تبقيان على النسخ مهما تغيّر هذا.
    /// `cap` لتجاوز السقف التلقائي في موضع بعينه لا غير.
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold, cap: CGFloat? = nil) -> Font {
        AppFont.current.font(size: scaled(size, cap: cap), weight: weight)
    }

    /// يتبع حجم خطّ النظام (Dynamic Type) كما تفعل خطوط النسخ، بسقفٍ يمنع
    /// انفجار البطاقات الضيّقة. والسقف طبقتان لأن الخانتين مختلفتان:
    /// ما دون ١٤ زخرفُ واجهة (رقائق، حواشٍ، أرقام صغيرة) يسكن أطرًا ثابتة
    /// فينكسر إن تضاعف؛ وما فوقه نصٌّ يُقرأ (عناوين الصفوف والأزرار والمتن)
    /// فيلزمه أن يبلغ أحجام الإتاحة الكبرى، وسقفُ ١٫٣٥ عليه كان يُبطلها كلّها.
    static func scaled(_ size: CGFloat, cap: CGFloat? = nil) -> CGFloat {
        #if canImport(UIKit)
        let limit = cap ?? (size < 14 ? 1.35 : 1.9)
        return min(UIFontMetrics(forTextStyle: .body).scaledValue(for: size), size * limit)
        #else
        return size
        #endif
    }

    // MARK: Type scale — سلّم خطوط مسمّى (على Theme.display فيتبع خط الواجهة وDynamic Type)
    //
    // ستّ درجات واضحة الفروق بدل أحجامٍ متفرّقة: عنوان كبير جريء، ثم تدرّجٌ هادئ نزولًا.
    // للاستعمال الجديد؛ المواضع القائمة تبقى على أحجامها حتى تُنقل عن قصد.
    // (`Typo` لا `Type`: فـ`Theme.Type` في Swift اسم النوع الوصفي.)

    enum Typo {
        static var largeTitle: Font { Theme.display(30, weight: .bold) }
        static var title: Font      { Theme.display(22, weight: .bold) }
        static var headline: Font   { Theme.display(17, weight: .semibold) }
        static var body: Font       { Theme.display(16, weight: .regular) }
        static var callout: Font    { Theme.display(14, weight: .medium) }
        static var caption: Font    { Theme.display(12, weight: .regular) }
    }

    // MARK: Radius — نصف أقطار متراكزة (سمة iOS الفاخرة)

    enum Radius {
        static let sm: CGFloat = 12   // الرقائق والحبوب
        static let md: CGFloat = 18   // الصفوف والبطاقات الصغيرة
        static let lg: CGFloat = 24   // البطاقات (الافتراضي)
        static let xl: CGFloat = 30   // الأوراق والبطاقات البطلة
    }
    static let corner: CGFloat = Radius.lg   // اسم بديل متوافق مع ما سبق

    // MARK: Space — إيقاع مسافات واحد بدل الأرقام السحرية

    enum Space {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 10
        static let md: CGFloat = 14
        static let lg: CGFloat = 18
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }
    static let gutter: CGFloat = 18

    // MARK: Elevation — عمق خفيض مسطّح

    struct ShadowSpec { let color: Color; let radius: CGFloat; let x: CGFloat; let y: CGFloat }

    enum Elevation { case e0, e1, e2, e3 }

    /// لون ظلّ ثابت من حبر الطابع (داكن) بشفافية منخفضة — كالأصل.
    private static var shadowInk: Color { Color(hex: current.ink.light) }

    static func elevation(_ level: Elevation) -> [ShadowSpec] {
        switch level {
        case .e0: return []
        // عمقٌ خفيض: ظلٌّ واحد قصير بحبر الطابع، بلا ظلال ملوّنة ولا هالات — البطاقة
        // تنفصل عن الورق بحدّها الشعري أولًا، والظلّ تلميحٌ لا أكثر.
        case .e1: return [ShadowSpec(color: shadowInk.opacity(0.035), radius: 4, x: 0, y: 1)]
        case .e2: return [ShadowSpec(color: shadowInk.opacity(0.05), radius: 10, x: 0, y: 4)]
        case .e3: return [ShadowSpec(color: shadowInk.opacity(0.08), radius: 18, x: 0, y: 8)]
        }
    }

    /// ظل ناعم يرفع البطاقة عن الخلفية بلا حدّ صلب — أخفّ على العين من الإطار.
    /// (مُبقى للتوافق؛ الجديد يستعمل atharElevation.)
    static var cardShadow: (color: Color, radius: CGFloat, y: CGFloat) {
        (Color(hex: current.ink.light).opacity(0.055), 14, 5)
    }
}

// MARK: - Elevation modifier

private struct ElevationModifier: ViewModifier {
    let specs: [Theme.ShadowSpec]
    func body(content: Content) -> some View {
        content
            .shadow(color: specs.count > 0 ? specs[0].color : .clear,
                    radius: specs.count > 0 ? specs[0].radius : 0,
                    x: specs.count > 0 ? specs[0].x : 0, y: specs.count > 0 ? specs[0].y : 0)
            .shadow(color: specs.count > 1 ? specs[1].color : .clear,
                    radius: specs.count > 1 ? specs[1].radius : 0,
                    x: specs.count > 1 ? specs[1].x : 0, y: specs.count > 1 ? specs[1].y : 0)
    }
}

extension View {
    /// يرفع العنصر بظلّين متراكبين حسب مستوى العمق.
    func atharElevation(_ level: Theme.Elevation = .e1) -> some View {
        modifier(ElevationModifier(specs: Theme.elevation(level)))
    }
}

// MARK: - Color helpers

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >>  8) & 0xFF) / 255,
            blue:  Double( hex        & 0xFF) / 255,
            opacity: 1
        )
    }

    /// Resolves per colour-scheme without needing an asset catalog entry.
    static func adaptive(light: Color, dark: Color) -> Color {
        #if canImport(UIKit) && !os(watchOS)   // الساعة بلا أنماط واجهة ديناميكية؛ تكتفي بلون الوضع الفاتح
        return Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
        #else
        return light
        #endif
    }

    init(_ name: String, bundle: Bundle?, fallbackLight: Color, fallbackDark: Color) {
        self = .adaptive(light: fallbackLight, dark: fallbackDark)
    }
}

// MARK: - Numerals

extension Int {
    /// Grouped Western digits. Arabic-Indic ٠ renders as a solid dot at display
    /// sizes, which reads as a bullet rather than a number.
    var counterText: String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}
