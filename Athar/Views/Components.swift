import SwiftUI

// MARK: - Screen background

/// خلفية الشاشة: ورقٌ مصمت بنقش هندسي محفور ناعم جدًا (يُحسّ ولا يُقرأ).
/// مسطّحة تمامًا: لا وهج ولا غسالة لونية. `tint` و`secondary` باقيان في التوقيع
/// حتى لا تنكسر الشاشات التي تمرّر لونها، ولا يُرسم بهما شيء.
struct AtharBackground: View {
    var tint: Color = Theme.accent
    var secondary: Color? = nil
    var motif: Bool = true

    var body: some View {
        Theme.canvas
            .overlay { if motif { PaperMotif().allowsHitTesting(false) } }  // نقش الورق كامل الصفحة
            .ignoresSafeArea()
    }
}

// MARK: - نقش الورق (تبليط هندسي محفور، ناعم)

/// نقش الورق — يتبع اختيار المستخدم (نجوم/سادة/موج/تعريشة). كله باهت جدًا
/// بخطوط حادّة نظيفة، «يُحسّ لا يُقرأ»، ويُرسم مرّة عبر Canvas بلا تبكسل.
struct PaperMotif: View {
    var tint: Color = Theme.ink
    var pattern: BackgroundPattern = BackgroundPattern.current
    var intensity: Double = 1        // مضاعف للمعاينات في الإعدادات
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let op = (scheme == .dark ? 0.028 : 0.020) * intensity
        Group {
            switch pattern {
            case .plain:
                Color.clear
            case .stars:
                Canvas { ctx, size in
                    let cell: CGFloat = 96, r: CGFloat = 20
                    let color = tint.opacity(op)
                    var row = 0; var y: CGFloat = -cell / 2
                    while y < size.height + cell {
                        let off: CGFloat = row.isMultiple(of: 2) ? 0 : cell / 2
                        var x: CGFloat = -cell / 2 + off
                        while x < size.width + cell {
                            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                            ctx.fill(EightPointStar(innerRatio: 0.64).path(in: rect), with: .color(color))
                            x += cell
                        }
                        y += cell * 0.86; row += 1
                    }
                }
            case .waves:
                Canvas { ctx, size in
                    // حلقات أثر القطرة من الزاوية العليا اليمنى (هوية «أثر»)
                    let c = CGPoint(x: size.width * 0.9, y: size.height * 0.12)
                    let color = tint.opacity(op * 0.9)
                    var r: CGFloat = 40
                    while r < size.width * 1.7 {
                        let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                        ctx.stroke(Path(ellipseIn: rect), with: .color(color), lineWidth: 1.2)
                        r += 46
                    }
                }
            case .lattice:
                Canvas { ctx, size in
                    // تعريشة قُطرية متشابكة
                    let step: CGFloat = 52
                    let color = tint.opacity(op * 0.85)
                    var d: CGFloat = -size.height
                    while d < size.width + size.height {
                        var p1 = Path(); p1.move(to: CGPoint(x: d, y: 0)); p1.addLine(to: CGPoint(x: d + size.height, y: size.height))
                        ctx.stroke(p1, with: .color(color), lineWidth: 0.9)
                        var p2 = Path(); p2.move(to: CGPoint(x: d, y: 0)); p2.addLine(to: CGPoint(x: d - size.height, y: size.height))
                        ctx.stroke(p2, with: .color(color), lineWidth: 0.9)
                        d += step
                    }
                }
            case .dots:
                Canvas { ctx, size in
                    // نقاط ناعمة منتظمة
                    let cell: CGFloat = 40, r: CGFloat = 2.4
                    let color = tint.opacity(op * 1.15)
                    var row = 0; var y: CGFloat = cell / 2
                    while y < size.height + cell {
                        let off: CGFloat = row.isMultiple(of: 2) ? 0 : cell / 2
                        var x: CGFloat = cell / 2 + off
                        while x < size.width + cell {
                            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                     with: .color(color))
                            x += cell
                        }
                        y += cell; row += 1
                    }
                }
            case .scales:
                Canvas { ctx, size in
                    // حراشف — أقواس متراكبة صفًّا بعد صف (زخرفة إسلامية)
                    let r: CGFloat = 30
                    let color = tint.opacity(op * 0.9)
                    var row = 0; var y: CGFloat = 0
                    while y < size.height + r {
                        let off: CGFloat = row.isMultiple(of: 2) ? 0 : r
                        var x: CGFloat = -r + off
                        while x < size.width + r {
                            var arc = Path()
                            arc.addArc(center: CGPoint(x: x, y: y), radius: r,
                                       startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                            ctx.stroke(arc, with: .color(color), lineWidth: 0.9)
                            x += r * 2
                        }
                        y += r; row += 1
                    }
                }
            }
        }
    }
}

// MARK: - زخرفة نجمية مفردة (لزوايا البطاقات البطلة والأيقونات)

/// نجمة ثمانية واحدة كبيرة كعلامة مائية باهتة جدًا. السقف المطلق للشفافية ٠٫٠٥.
struct GeometryMotif: View {
    var tint: Color = Theme.ink
    var intensity: Double = 1
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let base = (scheme == .dark ? 0.05 : 0.035) * intensity
        GeometryReader { g in
            let s = min(g.size.width, g.size.height) * 1.1
            EightPointStar(innerRatio: 0.68)
                .fill(tint.opacity(min(0.06, base)))
                .frame(width: s, height: s)
                .position(x: g.size.width * 0.84, y: g.size.height * 0.32)
        }
        .clipped()
    }
}

extension View {
    /// زخرفة هندسية باهتة خلف العنصر (خلف الأيقونات وزوايا البطاقات البطلة).
    func motifTexture(_ tint: Color = Theme.ink, intensity: Double = 1) -> some View {
        background(GeometryMotif(tint: tint, intensity: intensity))
    }
}

// MARK: - Card

struct AtharCard<Content: View>: View {
    var padding: CGFloat = 18
    var elevation: Theme.Elevation = .e1
    var tint: Color? = nil            // بطاقة «لحظة» مصبوغة بلون قسمها
    var radius: CGFloat = Theme.Radius.lg
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CardSurface(radius: radius, tint: tint, elevation: elevation))
    }
}

/// سطح البطاقة الموحّد: تعبئة مصمتة + حدّ شعري + عمق خفيض. لا تدرّج ولا بريق.
/// مصدر واحد يرثه كل سطح في التطبيق.
struct CardSurface: View {
    var radius: CGFloat = Theme.Radius.lg
    var tint: Color? = nil
    var elevation: Theme.Elevation = .e1
    /// ألوان السطح تُمرَّر قيمًا لا تُقرأ ساكنةً في الجسم: SwiftUI يتخطّى جسم
    /// البطاقة إن تساوت مدخلاتها، فتبقى بلون الثيم السابق بعد تبديله.
    var surface: Color = Theme.surface
    /// باقٍ للتوافق مع من يمرّره؛ السطح لونٌ واحد الآن.
    var surfaceAlt: Color = Theme.surfaceAlt
    var hairline: Color = Theme.hairline

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(tint.map { Theme.blend($0, over: surface, amount: 0.08) } ?? surface)
            .overlay(shape.strokeBorder(hairline.opacity(0.8), lineWidth: 0.75))
            .atharElevation(elevation)
    }
}

// MARK: - Progress ring

struct ProgressRing: View {
    var progress: Double
    var color: Color
    var lineWidth: CGFloat = 8
    /// باقيان في التوقيع للتوافق، ولا أثر لهما: القوس لونٌ مصمت بلا توهّج.
    var gradient: Bool = false
    var ticks: Int = 0                // علامات خافتة حول المسار (مثل أجزاء المصحف)
    var glow: Bool = false

    private var p: Double { min(1, max(0, progress)) }   // صفرٌ حقيقي: لا شرطة عند البداية

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.16), lineWidth: lineWidth)

            if ticks > 0 {
                // العلامات على محيط الحلقة لا في مركزها: كانت الإزاحة نصفَ نقطةٍ لا
                // نصفَ قطر، فتكدّست كلّها بقعةً تحت الرقم ولم يُرَ على المسار شيء.
                GeometryReader { geo in
                    let r = min(geo.size.width, geo.size.height) / 2
                    ForEach(0..<ticks, id: \.self) { i in
                        Capsule()
                            .fill(color.opacity(0.22))
                            .frame(width: lineWidth * 0.14, height: lineWidth * 0.5)
                            .offset(y: -(r - lineWidth / 2))
                            .rotationEffect(.degrees(Double(i) / Double(ticks) * 360))
                            .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                }
                .allowsHitTesting(false)
            }

            Circle()
                .trim(from: 0, to: p)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(Motion.smooth, value: progress)
        }
        // الحلقة تدور مع الزمن من الثانية عشرة يمينًا — لا تُعكس مع اتجاه الواجهة،
        // وإلا بدأت من السادسة وصعدت يسارًا كما ظهر في لقطات المراجعة.
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var tint: Color = Theme.accent
    var action: (() -> Void)?
    var actionTitle: String = loc("الكل")

    var body: some View {
        HStack(spacing: 9) {
            // شارة بلون القسم على الحافة البادئة (يمين في العربية)
            Capsule()
                .fill(tint)
                .frame(width: 3, height: 16)
            Text(title)
                .font(Theme.display(19, weight: .bold))
                .foregroundStyle(Theme.ink)
                // سمة العنوان تُتيح القفز بين الأقسام بمسحة واحدة بدل المرور على كل صفّ.
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button(actionTitle, action: action)
                    .font(Theme.display(14, weight: .medium))
                    .foregroundStyle(tint)
                    // «الكل» سطرٌ نحيل لا يبلغ ثلثي هدف اللمس؛ تُوسَّع منطقته دون تكبير نصّه.
                    .tapTarget()
            }
        }
    }
}

// MARK: - Readable width

extension View {
    /// Caps content at a comfortable measure so iPad does not stretch cards edge to edge.
    func readableWidth(_ max: CGFloat = 680) -> some View {
        frame(maxWidth: max)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - هدف اللمس

extension View {
    /// يرفع منطقة اللمس إلى ٤٤ نقطة (أدنى ما يطاله الإصبع) من غير أن يمسّ ما يُرسم
    /// داخلها — فالأزرار النصّية الصغيرة تبقى بمظهرها ويصير الخطأ فيها أندر.
    func tapTarget(_ minHeight: CGFloat = 44) -> some View {
        frame(minHeight: minHeight)
            .contentShape(Rectangle())
    }
}

// MARK: - Sheet chrome

/// كسوة الأوراق الموحّدة: خلفية بلون اللوح فلا تطلّ حافّة النظام البيضاء من خلف
/// محتوانا الملوّن، وزوايا الأوراق الكبيرة، ومقبض السحب من النظام (فلا مقبض
/// مرسوم باليد داخل المحتوى)، وتثبيت اتجاه الواجهة — الأوراق لا ترثه من الجذر.
/// تُطبَّق على محتوى كل .sheet مع إبقاء مقاساته (presentationDetents) كما هي.
struct AtharSheetChrome: ViewModifier {
    @EnvironmentObject private var store: AtharStore

    func body(content: Content) -> some View {
        content
            .presentationBackground(Theme.canvas)
            .presentationCornerRadius(Theme.Radius.xl)
            .presentationDragIndicator(.visible)
            .environment(\.layoutDirection, AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection)
    }
}

extension View {
    /// كسوة الأوراق الموحّدة — انظر AtharSheetChrome.
    func atharSheetChrome() -> some View { modifier(AtharSheetChrome()) }
}

// MARK: - Haptics

enum Haptics {
    static func tap(enabled: Bool) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func step(enabled: Bool) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
    static func done(enabled: Bool) {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

// MARK: - Settings building blocks
//
// شاشة الإعدادات كانت Form افتراضيًا وسط تصميم مخصص. هذه اللبنات تجعلها
// من نفس نسيج بقية التطبيق: بطاقات هادئة، فواصل شعرية، ومساحة تتنفّس.

/// عنوان مجموعة: صغير، خافت، ومتباعد الحروف.
struct SettingsGroupTitle: View {
    let text: String
    var tint: Color = Theme.accent
    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(tint.opacity(0.85))
                .frame(width: 7, height: 7)
            Text(text)
                .font(Theme.display(12, weight: .semibold))
                .foregroundStyle(tint.opacity(0.85))
                // عنوان المجموعة عنوانٌ حقيقة: يقفز إليه VoiceOver بدل تصفّح الصفوف صفًّا صفًّا.
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// بطاقة تضمّ صفوفًا، بفواصل شعرية بينها تلقائيًا.
struct SettingsCard<Content: View>: View {
    /// ألوان السطح قيمًا (لا قراءةً ساكنة) حتى تُعاد صبغة البطاقة مع الثيم — كما في CardSurface.
    var surface: Color = Theme.surface
    var surfaceAlt: Color = Theme.surfaceAlt   // باقٍ للتوافق؛ البطاقة لونٌ واحد
    var hairline: Color = Theme.hairline
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(hairline.opacity(0.8), lineWidth: 0.75)
            )
            .atharElevation(.e1)
    }
}

/// فاصل شعري مُزاح ليحاذي بداية النص لا حافة البطاقة.
struct SettingsDivider: View {
    /// بداية الخط من الحافة البادئة — ٦٠ لصفوف IconChip؛ والقوائم ذات المؤشّر
    /// الدائري الصغير (٤٦) تمرّر مقاسها حتى يبدأ الخط حيث يبدأ نصّها.
    var inset: CGFloat = 60
    var body: some View {
        Rectangle()
            .fill(Theme.hairline.opacity(0.55))
            .frame(height: 0.7)
            .padding(.leading, inset)
    }
}

// MARK: - رقاقة الأيقونة الموحّدة

/// أيقونة في دائرة ناعمة بلون قسمها — بثلاثة أحجام لا أكثر، فلا تتفرّق الرقاقات
/// إلى ثماني مقاسات وثلاث شفافيات كما كانت: صغيرة للصفوف، متوسّطة للبلاطات،
/// كبيرة لصفوف الروابط البارزة.
struct IconChip: View {
    enum Size: CGFloat { case sm = 32, md = 40, lg = 46 }
    let icon: String
    var tint: Color = Theme.accent
    var size: Size = .md

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size.rawValue * 0.45, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size.rawValue, height: size.rawValue)
            .background(Circle().fill(tint.opacity(0.13)))
            // الرقاقة زينة الصفّ لا معناه: من دون هذا يقرأ VoiceOver اسم الرمز
            // («text.book.closed.fill») قبل العنوان، وهو لغوٌ لا يفيد السامع.
            .accessibilityHidden(true)
    }
}

/// صف رابط بارز داخل بطاقة: رقاقة كبيرة، عنوان ووصف، وسهم — بدل أربع نسخ يدوية.
struct AtharLinkRow: View {
    let icon: String
    var tint: Color = Theme.accent
    let title: String
    var subtitle: String? = nil
    var padding: CGFloat = 16

    var body: some View {
        AtharCard(padding: padding) {
            HStack(spacing: 14) {
                IconChip(icon: icon, tint: tint, size: .lg)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Theme.display(17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
    }
}

/// صف إعداد: أيقونة في دائرة ملوّنة ناعمة، عنوان، ووصف اختياري، ثم عنصر التحكم.
struct SettingsRow<Trailing: View>: View {
    let icon: String
    var tint: Color = Theme.accent
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 13) {
            IconChip(icon: icon, tint: tint, size: .sm)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.display(16, weight: .regular))
                    .foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(icon: String, tint: Color = Theme.accent, title: String, subtitle: String? = nil) {
        self.init(icon: icon, tint: tint, title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// قيمة نصية هادئة في نهاية الصف.
struct SettingsValue: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Theme.display(15, weight: .medium))
            .foregroundStyle(Theme.inkSoft)
            .monospacedDigit()
    }
}

// MARK: - Settings picker
//
// القوائم المنسدلة كانت تلتف وتغطّي الصفوف تحتها حين يطول اسم الخيار.
// هذا الصف يعرض المختار مختصرًا، ويفتح شاشة اختيار مريحة فيها الشرح كاملًا.

protocol SettingsChoice: Hashable, Identifiable {
    var title: String { get }
    var shortTitle: String { get }
    var detail: String { get }
}

struct SettingsPickerRow<T: SettingsChoice>: View {
    let icon: String
    var tint: Color = Theme.accent
    let title: String
    let options: [T]
    @Binding var selection: T

    var body: some View {
        NavigationLink {
            SettingsChoiceList(title: title, options: options, selection: $selection)
        } label: {
            SettingsRow(icon: icon, tint: tint, title: title) {
                HStack(spacing: 6) {
                    Text(selection.shortTitle)
                        .font(Theme.display(15, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct SettingsChoiceList<T: SettingsChoice>: View {
    let title: String
    let options: [T]
    @Binding var selection: T
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AtharBackground()
            ScrollView {
                VStack(spacing: 8) {
                    SettingsCard {
                        ForEach(Array(options.enumerated()), id: \.element.id) { i, option in
                            Button {
                                selection = option
                                dismiss()
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    // الدائرة الفارغة كانت بلون الحدّ الشعري (نحو ١٫٣:١ على الورق)
                                    // فلا تكاد تُرى؛ الحبر الخافت يُظهر الخيار غير المختار.
                                    // وهي مخفيّة عن قارئ الشاشة لأن الصفّ نفسه يحمل سمة «مختار».
                                    Image(systemName: selection == option ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundStyle(selection == option ? Theme.accent : Theme.inkFaint)
                                        .padding(.top, 1)
                                        .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(option.title)
                                            .font(Theme.display(16, weight: selection == option ? .semibold : .regular))
                                            .foregroundStyle(Theme.ink)
                                            .multilineTextAlignment(.leading)
                                        Text(option.detail)
                                            .font(Theme.display(12))
                                            .foregroundStyle(Theme.inkFaint)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selection == option ? .isSelected : [])

                            if i < options.count - 1 { SettingsDivider() }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

// MARK: - زخرفة إسلامية

/// نجمة ثمانية (رَبّ) — الشكل التقليدي حول أرقام السور في المصاحف.
struct EightPointStar: Shape {
    var innerRatio: CGFloat = 0.62

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let R = min(rect.width, rect.height) / 2
        let r = R * innerRatio
        var p = Path()
        for i in 0..<16 {
            let radius = i.isMultiple(of: 2) ? R : r
            let angle = (.pi / 8) * CGFloat(i) - .pi / 2
            let pt = CGPoint(x: c.x + cos(angle) * radius, y: c.y + sin(angle) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// ميدالية رقم السورة: نجمة مزدوجة الحدّ بلونٍ مصمت، كما في حاشية المصحف.
struct SurahMedallion: View {
    let number: Int
    var size: CGFloat = 46
    // لون الطابع يُمرَّر كقيمة (لا يُقرأ ساكنًا) ليُعاد رسم النجمة فور تبديل الثيم.
    var tint: Color = Theme.accent

    var body: some View {
        ZStack {
            EightPointStar()
                .fill(tint.opacity(0.12))
            EightPointStar()
                .stroke(tint, lineWidth: 1.4)
            EightPointStar(innerRatio: 0.72)
                .stroke(tint.opacity(0.35), lineWidth: 0.7)
                .padding(5)
            Text(number.counterText)
                .font(.system(size: size * 0.28, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - فاصلة الآية

/// ميدالية نهاية الآية — دائرة مزخرفة بالرقم داخلها، كما في المصحف المطبوع.
/// (القوسان ﴿﴾ للاقتباس في النص العادي، لا لترقيم الآي.)
struct AyahMedallion: View {
    let number: Int
    var size: CGFloat = 26
    var tint: Color = Theme.gold

    private var arabicDigits: String {
        let ar = Array("٠١٢٣٤٥٦٧٨٩")
        return String(String(number).compactMap { c in
            c.wholeNumberValue.map { ar[$0] }
        })
    }

    var body: some View {
        ZStack {
            // إطار خارجي بأشعة دقيقة — زخرفة المصاحف المعتادة
            ForEach(0..<12, id: \.self) { i in
                Capsule()
                    .fill(tint.opacity(0.5))
                    .frame(width: size * 0.055, height: size * 0.13)
                    .offset(y: -size * 0.435)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            Circle()
                .stroke(tint.opacity(0.85), lineWidth: max(0.8, size * 0.035))
                .frame(width: size * 0.76, height: size * 0.76)
            Circle()
                .fill(tint.opacity(0.10))
                .frame(width: size * 0.76, height: size * 0.76)
            Text(arabicDigits)
                .font(.system(size: size * 0.36, weight: .medium))
                .foregroundStyle(tint)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(width: size * 0.64)
        }
        .frame(width: size, height: size)
        .accessibilityLabel(loc("الآية %1$@", number.counterText))
    }
}

/// مطابقة لغات الواجهة لبروتوكول الاختيار — هنا لأن البروتوكول في هدف
/// التطبيق وAppLanguage في الملفات المشتركة مع الويدجت.
extension AppLanguage: SettingsChoice {}

// MARK: - أزرار موحّدة (مسطّحة)

/// الزر الأساسي (CTA): تعبئة مصمتة بلون القسم، نص onAccent، بلا ظلّ ولا توهّج.
/// `gradient` و`glowTint` باقيان للتوافق؛ الأول تعبئةٌ (مسطّحة في رموز Theme)، والثاني لا يُرسم.
struct AtharPrimaryButton: View {
    let title: String
    var icon: String? = nil
    var gradient: LinearGradient = Theme.accentGradient
    var glowTint: Color = Theme.accent
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title)
            }
            .font(Theme.display(16, weight: .semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(gradient))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
        }
        .pressable()
    }
}

extension View {
    /// خلفية زر مصمتة — لأي Label/نص زرّ قائم. `glow` باقٍ للتوافق ولا يُرسم ظلًّا.
    func gradientButton(_ gradient: LinearGradient = Theme.accentGradient,
                        glow: Color = Theme.accent,
                        radius: CGFloat = Theme.Radius.md) -> some View {
        self
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(gradient))
    }

    /// زر ثانوي ناعم: صبغة خفيفة، نصّ بلون القسم، حدّ شعري.
    func softButton(_ tint: Color = Theme.accent, radius: CGFloat = Theme.Radius.md) -> some View {
        self
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(tint.opacity(0.18), lineWidth: 0.5))
            )
    }
}

// MARK: - مكافأة الإتمام (بذوق، بلا مبالغة)

/// حلقة لمرّة واحدة عند إتمام صغير — قرصٌ باهت بحدٍّ رفيع يتمدّد ويتلاشى في نصف ثانية.
/// مسطّحة: لا تدرّج شعاعي ولا وهج. ومع «تقليل الحركة» تتلاشى في مكانها دون تمدّد.
struct CompletionBloom: View {
    var tint: Color = Theme.accent
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.10))
            Circle().strokeBorder(tint.opacity(0.45), lineWidth: 1.5)
        }
        .scaleEffect(reduceMotion ? 1 : (on ? 1.3 : 0.8))
        .opacity(on ? 0 : 1)
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { on = true }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// علامة احتفاء لذُرى الإنجاز الحقيقية فقط (ختم المراجعة، إتمام الورد، ختم القرآن،
/// بلوغ هدف التسبيح): قرصٌ باهت بحلقتين رفيعتين وحلقة أشعّة نجمية تظهر بنبضة واحدة.
/// مسطّحة بلا توهّج، لا قصاصات ولا حلقات لانهائية، وتتلطّف مع «تقليل الحركة».
struct CelebrationHalo: View {
    var tint: Color = Theme.gold
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // المقاسات تُشتقّ من الإطار الذي يقترحه المضيف لا من أرقام ثابتة: الحلقة
        // الخارجية تملأ أصغر بُعدَيه، والبقية بنِسَب التصميم الأصلي (١٨٠ / ٢٣٦ / ٧٠)،
        // فلا تخرج الحلقات من إطارٍ صغير لتقطع النصّ المجاور.
        GeometryReader { geo in
            let outer = min(geo.size.width, geo.size.height)
            let s = outer / 236
            ZStack {
                Circle()
                    .fill(tint.opacity(0.08))
                    .frame(width: 180 * s, height: 180 * s)
                Circle()
                    .stroke(tint.opacity(0.30), lineWidth: 1)
                    .frame(width: 180 * s, height: 180 * s)
                Circle()
                    .stroke(tint.opacity(0.18), lineWidth: 0.75)
                    .frame(width: max(0, outer - 0.75), height: max(0, outer - 0.75))

                ForEach(0..<12, id: \.self) { i in
                    Capsule()
                        .fill(tint.opacity(0.5))
                        .frame(width: max(1.5, 2.5 * s), height: max(6, 12 * s))
                        .offset(y: -70 * s)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .scaleEffect(shown ? 1 : 0.85)
        .opacity(shown ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            if reduceMotion { shown = true }
            else { withAnimation(.spring(response: 0.55, dampingFraction: 0.7)) { shown = true } }
        }
    }
}

// MARK: - أنماط أزرار مسطّحة (للاستعمال الجديد)

/// النمط الأساسي المسطّح: تعبئة مصمتة بلون الطابع، نصّ onAccent، بلا ظلّ.
/// يخفت قليلًا عند الضغط ويصغر صغرًا طفيفًا (إلا مع «تقليل الحركة»).
struct AtharPrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent
    var radius: CGFloat = Theme.Radius.md
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        configuration.label
            .font(Theme.Typo.headline)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, Theme.Space.lg)
            .background(shape.fill(tint))
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.98 : 1))
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// النمط الثانوي المسطّح: سطحٌ مصمت بحدّ شعري، ونصّ بلون الطابع.
struct AtharSecondaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent
    var radius: CGFloat = Theme.Radius.md
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        configuration.label
            .font(Theme.Typo.headline)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, Theme.Space.lg)
            .background(shape.fill(configuration.isPressed ? Theme.surfaceAlt : Theme.surface))
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 1))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.98 : 1))
            .animation(Motion.press, value: configuration.isPressed)
    }
}

extension View {
    /// زرّ أساسي مسطّح — انظر AtharPrimaryButtonStyle.
    func atharPrimary(_ tint: Color = Theme.accent) -> some View {
        buttonStyle(AtharPrimaryButtonStyle(tint: tint))
    }
    /// زرّ ثانوي مسطّح — انظر AtharSecondaryButtonStyle.
    func atharSecondary(_ tint: Color = Theme.accent) -> some View {
        buttonStyle(AtharSecondaryButtonStyle(tint: tint))
    }
}

// MARK: - مكدّس تنقّل اختياري

/// يلفّ المحتوى بمكدّس تنقّل، إلا حين يُعرض القسم داخل مكدّس قائم
/// (كفتحه من شاشة «الأقسام») فيُترك بلا مكدّس ثانٍ يضاعف شريط العنوان.
struct MaybeStack<Content: View>: View {
    let embedded: Bool
    @ViewBuilder var content: Content

    var body: some View {
        if embedded { content } else { NavigationStack { content } }
    }
}

// MARK: - حافة التمرير العلوية

/// المحتوى الممرَّر يتلاشى تحت شريط العنوان، فلا يُقرأ نصٌّ خلف العنوان ولا خلف زرّ الرجوع.
/// قناعٌ على المحتوى لا طلاءٌ فوقه: الخلفية (وهج القسم ونقش الورق) تبقى كما هي حتى أعلى
/// الشاشة، فلا تظهر كتلةٌ بلون الورق ولا حافةٌ لها. الطلاء القديم كان يبلغ نصف شفافيته عند
/// سطر العنوان نفسه فيتراكب «خط الواجهة» مع «الإعدادات»، ولو زيد لصار شريطًا مصمتًا.
/// الارتفاع يُقاس من المنطقة الآمنة (شريط الحالة + شريط العنوان) لا برقمٍ ثابت. وأثر الحافة
/// الذي يرسمه iOS 26 تلقائيًا يُطفأ صراحةً — كان هو مصدر الكتلة التي رآها إبراهيم.
struct PaperTopEdge: ViewModifier {
    /// طول التلاشي كله، وأغلبه داخل أسفل الشريط نفسه.
    var fade: CGFloat = 26
    /// ما يمتدّ منه تحت الشريط — قليلٌ عمدًا: أول عنوان في الصفحة يبدأ بعد الشريط بنحو عشر
    /// نقاط، ولو طال لبهت العنوان والصفحة ساكنة لم تُمرَّر.
    var below: CGFloat = 8

    func body(content: Content) -> some View {
        let faded = content.mask {
            GeometryReader { geo in
                let total = max(1, geo.safeAreaInsets.top + below)
                VStack(spacing: 0) {
                    LinearGradient(stops: Self.stops(total: total, fade: fade),
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: total)
                    Color.black
                }
                .ignoresSafeArea()
            }
        }
        if #available(iOS 26, *) {
            faded.scrollEdgeEffectHidden(true, for: .top)
        } else {
            faded
        }
    }

    /// القناع: شفافٌ (يُخفي) حتى يبدأ التلاشي، ثم يظهر المحتوى على مرحلتين حتى لا تُرى للحافة بداية.
    static func stops(total: CGFloat, fade: CGFloat) -> [Gradient.Stop] {
        let hidden = max(0, total - fade) / total
        let knee = max(hidden, (total - fade * 0.45) / total)
        return [
            .init(color: .black.opacity(0),    location: 0),
            .init(color: .black.opacity(0),    location: hidden),
            .init(color: .black.opacity(0.38), location: knee),
            .init(color: .black,               location: 1),
        ]
    }
}

extension View {
    /// تدرّج الورق العلوي المشترك — لكل شاشة ذات شريط عنوان ومحتوى يمرّ تحته.
    func paperTopEdge(fade: CGFloat = 26) -> some View { modifier(PaperTopEdge(fade: fade)) }
}
