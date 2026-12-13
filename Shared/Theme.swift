import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Visual language for أثر — «حبرٌ ملوّن»: paper and ink for the text, and the
/// chosen theme's colour (`mark`) for every mark — dots, strokes, rings, icons.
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
    /// طرف الخلفية السفلي — الورق أعمق وأدفأ قليلًا (انظر AppTheme.canvasDeep). لما يُلصق
    /// بأسفل الشاشة مصمتًا (أشرطة سفلية) فيوافق نهاية التدرّج.
    static var canvasDeep: Color { canvasDeep(for: current) }
    static func canvasDeep(for t: AppTheme) -> Color {
        .adaptive(light: Color(hex: t.canvasDeep.light), dark: Color(hex: t.canvasDeep.dark))
    }
    /// تدرّج خلفيات الشاشات الوحيد: ورق الطابع أعلى الشاشة يعمق ويدفأ نحو أسفلها.
    /// للخلفيات وحدها — البطاقات والأسطح مصمتة.
    static var canvasGradient: LinearGradient { canvasGradient(for: current) }
    static func canvasGradient(for t: AppTheme) -> LinearGradient {
        let top = Color.adaptive(light: Color(hex: t.canvas.light), dark: Color(hex: t.canvas.dark))
        return LinearGradient(stops: [.init(color: top, location: 0.08),
                                      .init(color: canvasDeep(for: t), location: 1)],
                              startPoint: .top, endPoint: .bottom)
    }
    static var surface: Color   { .adaptive(light: Color(hex: current.surface.light), dark: Color(hex: current.surface.dark)) }
    static var surfaceAlt: Color { .adaptive(light: Color(hex: current.surfaceAlt.light), dark: Color(hex: current.surfaceAlt.dark)) }

    static var accent: Color { .adaptive(light: Color(hex: current.accent.light), dark: Color(hex: current.accent.dark)) }
    /// كانت صبغةً من اللون المميّز؛ صارت ورقًا ثانويًا محايدًا — لغة الحبر لا تصبغ الأسطح،
    /// واللون المميّز للتأكيد الصغير وحده (كلمة رابط، العنصر الحاضر)، لا تعبئةً.
    static var accentSoft: Color { surfaceAlt }

    // MARK: Mark — «حبرٌ ملوّن»: لون العلامات الواحد

    /// لون العلامات في لغة الحبر — النقطة المُحبَّرة، وما بلغه الخطّ، وأقواس الحلقات،
    /// والحاضرُ الآن، والمختار، والزرّ الأساسي، وأيقونات الوضع الموحّد. هو لون الطابع
    /// نفسه فيتبع اختيار المستخدم في الطوابع الاثني عشر فاتحًا وداكنًا؛ والمتنُ يبقى حبرًا.
    ///
    /// وحيث يقصر لون الطابع عن تباين ٤٫٥:١ على سطح البطاقة (العسليّ والنعناعيّ
    /// والزيتونيّ في الفاتح) يُعمَّق من لونه نفسه حتى يبلغه — لا يسقط إلى الحبر الأسود —
    /// فيُقرأ خطًّا رفيعًا بسُمك ١٫٥ ونصًّا صغيرًا على رقاقةٍ مختارة.
    static var mark: Color {
        .adaptive(light: Color(hex: markHex(current.accent.light, on: current.surface.light)),
                  dark: Color(hex: markHex(current.accent.dark, on: current.surface.dark)))
    }

    /// صبغة رقاقة الأيقونة: دائرةٌ مصمتة خفيفة من لون العلامة (أو لون القسم) —
    /// ١٣٪ في الفاتح و٢٢٪ في الداكن حيث يغيب اللون الخفيف في الورق الداكن.
    static func chipFill(_ tint: Color) -> Color {
        .adaptive(light: tint.opacity(0.13), dark: tint.opacity(0.22))
    }

    /// يُعمَّق `hex` بخطواتٍ من لونه حتى يبلغ `minimum` تباينًا على `surface`.
    /// والألوان الداكنة على الورق الداكن تُرفع نحو الأبيض بالطريقة نفسها إن قصرت.
    static func markHex(_ hex: UInt32, on surface: UInt32, minimum: Double = 4.5) -> UInt32 {
        var c = hex
        let darkPaper = luminance(surface) < 0.2
        var step = 0
        while contrast(c, surface) < minimum && step < 20 {
            c = darkPaper ? lifted(c, 0.08) : shaded(c, 0.94)
            step += 1
        }
        return c
    }

    /// النصوع النسبيّ (WCAG) للون سداسيّ.
    static func luminance(_ hex: UInt32) -> Double {
        func lin(_ shift: UInt32) -> Double {
            let v = Double((hex >> shift) & 0xFF) / 255
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(16) + 0.7152 * lin(8) + 0.0722 * lin(0)
    }

    /// نسبة التباين (WCAG) بين لونين.
    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// اللون نفسه أفتح: كل قناةٍ تقترب من الأبيض بمقدار `amount`.
    static func lifted(_ hex: UInt32, _ amount: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let v = Double((hex >> shift) & 0xFF)
            return UInt32((v + (255 - v) * amount).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    /// هل `c` هو الحبر نفسه (Theme.ink) فاتحًا وداكنًا؟ — لتتحوّل العلامات التي كانت
    /// تُمرِّر الحبرَ صراحةً إلى لون العلامة دون أن تُمسّ مواضع استدعائها.
    static func isInk(_ c: Color) -> Bool { same(c, ink) }

    /// هل اللونان واحدٌ فاتحًا وداكنًا؟
    static func same(_ c: Color, _ other: Color) -> Bool {
        #if canImport(UIKit) && !os(watchOS)
        for style in [UIUserInterfaceStyle.light, .dark] {
            let t = UITraitCollection(userInterfaceStyle: style)
            let a = UIColor(c).resolvedColor(with: t), b = UIColor(other).resolvedColor(with: t)
            var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            guard a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
                  b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else { return false }
            if abs(r1 - r2) > 0.004 || abs(g1 - g2) > 0.004 || abs(b1 - b2) > 0.004 || abs(a1 - a2) > 0.004 {
                return false
            }
        }
        return true
        #else
        let env = EnvironmentValues()
        return c.resolve(in: env) == other.resolve(in: env)
        #endif
    }

    /// لون العلامة من لونٍ مُمرَّر: الحبرُ ولونُ الطابع الخام يصيران لون العلامة (`mark`)،
    /// وما سواهما (لون قسمٍ في الوضع المتعدّد، أو لون الخطر) يبقى كما هو.
    static func marked(_ c: Color) -> Color { (isInk(c) || same(c, accent)) ? mark : c }

    /// لون الأيقونة ورأس القسم من لونٍ مُمرَّر، باختيار المستخدم في «المظهر»:
    /// الموحّد — لون العلامة لكلّ شيء؛ المتعدّد — لون القسم المُمرَّر كما هو.
    /// ولون الخطر يبقى في الحالين: تحذيرٌ لا زينة.
    static func iconTint(_ c: Color) -> Color {
        if same(c, danger) { return danger }
        return unifyIcons ? mark : marked(c)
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

    /// كان الذهبيّ الزخرفيّ صبغةً للأيقونات والرقائق والخلفيات؛ صار لون العلامة نفسه
    /// فيتبع الطابع. الذهبيّ الحقّ باقٍ في `ornament` لزخرفة المصحف وحدها.
    static var gold: Color { mark }

    /// ذهبيّ زخرفة المصحف — ميدالية الآية وإطار الصفحة. يصير لون العلامة في الوضع الموحّد.
    static var ornament: Color {
        unifyIcons ? mark : .adaptive(light: Color(hex: current.ornament.light), dark: Color(hex: current.ornament.dark))
    }

    /// اسمه «تدرّج» للتوافق مع ما سبق، وهو لونٌ مصمت بلون العلامة.
    static var goldGradient: LinearGradient { flat(mark) }

    /// الزرّ الأساسي: لون العلامة مصمتًا ونصّه onAccent — زرٌّ واحد للتطبيق كلّه.
    static var goldButtonGradient: LinearGradient { flat(mark) }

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
    //
    // لغة «الحبر الملوّن» (Shared/Ink.swift): ورقٌ وحبرٌ للمتن، ولون العلامة (`mark`) لما
    // يُعلَّم. فرموز التعبئة هنا تعود ورقًا أو لون العلامة، فترث الشاشات القديمة الهويّة
    // نفسها من مصدرها: الأزرار والرقائق المختارة وأقواس الحلقات بلون العلامة مصمتًا
    // ونصّها onAccent، والأسطح ورقٌ لا صبغة فيه.

    /// تعبئة البطاقة الافتراضية: سطحٌ مصمت.
    static var surfaceGradient: LinearGradient { flat(surface) }
    /// تعبئة الأزرار والرقائق المختارة وأقواس الحلقات — لون العلامة مصمتًا.
    static var accentGradient: LinearGradient { flat(mark) }
    /// كانت غسالةً علوية متدرّجة؛ صارت شفّافة — الخلفيات مسطّحة.
    static var accentSheen: LinearGradient { flat(.clear) }
    /// كان سطحًا مصبوغًا بلون القسم؛ صار الورق نفسه — لا أسطح ملوّنة في لغة الحبر.
    /// `c` باقٍ في التوقيع للتوافق ولا يُرسم.
    static func surfaceTint(_ c: Color) -> LinearGradient { flat(surface) }
    /// تعبئة الأزرار وأشرطة التقدّم: لون العلامة مصمتًا لكلّ الأقسام — فنصّ onAccent فوقه
    /// يبلغ تباينه دائمًا (ألوان الأقسام الفاتحة كالظهر لا تحمل نصًّا أبيض).
    /// `key` باقٍ في التوقيع للتوافق.
    static func gradient(for key: String) -> LinearGradient { flat(mark) }

    // MARK: Category accents — لوحة الأقسام القانونية الوحيدة

    /// لون القسم في الوضع المتعدّد. اللون الخام لا يُرسم كما هو: الفاتحُ منه على الورق
    /// (الظهر والفجر والذهبيّ الزخرفيّ ~٢٫٥–٣٫٣:١) يُعمَّق من لونه نفسه بـ`markHex`
    /// حتى يبلغ `minimum` على سطح البطاقة — ٣:١ للرموز والخطوط والنقاط (WCAG 1.4.11)،
    /// ومن يرسم به نصًّا دون ١٨ نقطة يمرّر ٤٫٥. الألوان التي تبلغه أصلًا تبقى كما هي.
    static func accent(for key: String, minimum: Double = 3) -> Color {
        // الوضع الموحّد: كل الأيقونات بلون العلامة (لون الطابع).
        if unifyIcons { return mark }
        return sectionColor(key, minimum: minimum)
    }

    /// لون القسم كما يُرسم في الوضع المتعدّد، أيًّا كان اختيار «موحّد/متعدّد» الحاضر —
    /// لمعاينة الوضع المتعدّد في «المظهر» دون نسخ أرقامه هناك.
    static func sectionColor(_ key: String, minimum: Double = 3) -> Color {
        guard let pair = sectionHex(key) else { return mark }
        return .adaptive(light: Color(hex: markHex(pair.light, on: current.surface.light, minimum: minimum)),
                         dark: Color(hex: markHex(pair.dark, on: current.surface.dark, minimum: minimum)))
    }

    /// لوحة الأقسام القانونية الوحيدة (فاتح، داكن) قبل التعميق. nil: لون العلامة.
    private static func sectionHex(_ key: String) -> (light: UInt32, dark: UInt32)? {
        switch key {
        case "dawn", "fajr":  return (0xC77B36, 0xE0A063)
        case "noon", "dhuhr": return (0xC79A2E, 0xE6C468)
        case "asr":           return (0xB77A33, 0xDDA766)
        case "maghrib":       return (0xB5556A, 0xE08CA0)
        case "dusk":          return (0x5B5390, 0x9A91D6)
        case "night", "isha": return (0x2F4A73, 0x7FA3D8)
        case "gold":          return (current.ornament.light, current.ornament.dark)
        case "sea", "hifz":   return (0x1F6473, 0x5FB7CB)
        case "calm":          return (0xA0466A, 0xDD8CAA)
        case "success":       return (0x3FA37A, 0x5FBF97)
        default:              return nil   // "green" وما لا يُعرف: لون العلامة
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

    // MARK: Elevation — لا عمق: ورقٌ مسطّح
    //
    // لغة الحبر بلا ظلال ولا ارتفاع: السطح ينفصل عن الورق بحدّه الشعري وحده.
    // المستويات باقية في الواجهة حتى تبنى مواضع الاستدعاء كما هي، وكلّها لا تُرسم شيئًا.

    struct ShadowSpec { let color: Color; let radius: CGFloat; let x: CGFloat; let y: CGFloat }

    enum Elevation { case e0, e1, e2, e3 }

    /// كلّ المستويات بلا ظلّ.
    static func elevation(_ level: Elevation) -> [ShadowSpec] { [] }

    /// مُبقى للتوافق: ظلٌّ شفّاف بلا نصف قطر — لا يُرسم شيئًا.
    static var cardShadow: (color: Color, radius: CGFloat, y: CGFloat) { (.clear, 0, 0) }
}

// MARK: - Elevation modifier

extension View {
    /// كان يرفع العنصر بظلّ؛ لغة الحبر مسطّحة فلا يفعل شيئًا. باقٍ لتبنى مواضع الاستدعاء.
    func atharElevation(_ level: Theme.Elevation = .e1) -> some View { self }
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
    /// Grouped digits in the chosen style (Digits): Western by default, Arabic-Indic
    /// for whoever picks «٠١٢٣٤٥٦٧٨٩» in settings.
    var counterText: String {
        Digits.string(Int.counterFormatter.string(from: NSNumber(value: self)) ?? "\(self)")
    }

    /// يُبنى مرّةً — كان يُبنى في كل نداء، والنداءات في كل صفّ وكل ضغطة مسبحة.
    private static let counterFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        return f
    }()
}
