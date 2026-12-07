import SwiftUI
import UIKit

/// لوحة الاستوديو: خلفيةٌ ثم نصّ الآيات ومرجعها. كل مقاسٍ فيها نسبةٌ من عرضها، فالمعاينة
/// الصغيرة والتصدير الكبير رسمٌ واحد. و`time` لحظةُ المقطع المتحرك؛ بلا لحظةٍ تُرسم
/// الصورة كاملةً.
struct AyahStudioCanvas: View {
    struct Layers: OptionSet {
        let rawValue: Int
        static let backdrop = Layers(rawValue: 1)
        static let text = Layers(rawValue: 2)
        static let all: Layers = [.backdrop, .text]
    }

    let design: StudioDesign
    let text: StudioText
    let timeline: StudioTimeline
    var photo: UIImage?
    var time: Double?
    let width: CGFloat
    var layers: Layers = .all
    /// اسمُ القارئ حين يحمل المقطعُ تلاوتَه — يُكتب تحت المرجع.
    var credit: String?

    private var size: CGSize { CGSize(width: width, height: width / design.aspect.ratio) }

    var body: some View {
        ZStack {
            if layers.contains(.backdrop) {
                backdrop
                    .scaleEffect(time.map { timeline.zoom(at: $0) } ?? 1)
            }
            if layers.contains(.text) { foreground }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: الخلفية

    @ViewBuilder
    private var backdrop: some View {
        if design.usesPhoto, let photo {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
                .overlay(Color.black.opacity(design.dim))
        } else {
            ZStack {
                LinearGradient(colors: design.backdrop.colors, startPoint: .top, endPoint: .bottom)
                if design.backdrop.hasStars { stars }
                if let scene = design.backdrop.scene {
                    StudioScenery(scene: scene)
                } else if design.pattern {
                    motif
                }
                // تعتيم الحواف يجمع العين على النص.
                RadialGradient(colors: [.clear, .black.opacity(design.backdrop.isLight ? 0.10 : 0.38)],
                               center: .center, startRadius: size.width * 0.35, endRadius: size.height * 0.75)
            }
            .frame(width: size.width, height: size.height)
        }
    }

    /// نجومٌ ثابتة المواضع: مولّدٌ حسابيّ ببذرةٍ واحدة، فالصورة هي هي في كل رسم.
    private var stars: some View {
        Canvas { ctx, canvas in
            var seed: UInt64 = 0x9E3779B97F4A7C15
            func next() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
            }
            for _ in 0..<90 {
                let x = next() * canvas.width
                let y = next() * canvas.height * 0.72
                let r = (0.6 + next() * 1.5) * canvas.width / 400
                let a = 0.18 + next() * 0.5
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(a)))
            }
        }
        .allowsHitTesting(false)
    }

    /// نجمةٌ ثمانية خافتة مكرّرة — نقشُ التطبيق نفسه.
    private var motif: some View {
        Canvas { ctx, canvas in
            let cell = canvas.width / 5
            let star = cell * 0.46
            let tone: Color = design.backdrop.isLight ? .black : .white
            var row = 0
            var y = -cell / 2
            while y < canvas.height + cell {
                var x = (row % 2 == 0) ? 0 : cell / 2
                while x < canvas.width + cell {
                    let rect = CGRect(x: x - star / 2, y: y - star / 2, width: star, height: star)
                    ctx.stroke(EightPointStar().path(in: rect), with: .color(tone.opacity(0.055)),
                               lineWidth: max(0.5, canvas.width / 700))
                    x += cell
                }
                y += cell * 0.86
                row += 1
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: النص

    /// المشهد المرسوم يأخذ ثلث اللوحة الأسفل، فيُرفع النص ومرجعه إلى ما فوقه — لا يقطع
    /// ظلُّ مئذنةٍ ولا قمّةُ جبلٍ سطرًا من الآية.
    private var hasScenery: Bool { Self.hasScenery(design) }
    private var stageHeight: CGFloat { size.height * (hasScenery ? StudioScenery.skyShare : 1) }
    private var stageTop: CGFloat { hasScenery ? size.height * Self.stageTopShare : 0 }
    private var boxWidth: CGFloat { Self.textBox(design: design, width: size.width).width }

    private var foreground: some View {
        let fontSize = Self.fontSize(text: text.string, design: design, width: size.width)
        let ink = design.ink.color
        let shadow: Color = design.ink.isDark ? .white.opacity(0.35) : .black.opacity(0.55)
        return VStack(spacing: size.width * 0.045) {
            Spacer(minLength: 0)
            Group {
                if timeline.solo, time != nil {
                    soloAyahs(ink: ink)
                } else {
                    Text(attributed(ink: ink))
                        .font(.custom(Self.fontName(design.font), fixedSize: fontSize))
                        .lineSpacing(fontSize * Self.lineSpacingFactor(design.font))
                        .multilineTextAlignment(.center)
                        .frame(width: boxWidth)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .shadow(color: shadow, radius: size.width * 0.012, y: size.width * 0.004)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text.string)

            VStack(spacing: size.width * 0.022) {
                Capsule()
                    .fill(design.ink.isDark ? Color(hex: 0x8A6A2B) : Color(hex: 0xE9C877))
                    .frame(width: size.width * 0.11, height: max(1, size.width * 0.006))
                    .opacity(0.9)
                Text(design.passage.reference)
                    .font(AppFont.current.font(size: size.width * 0.036, weight: .medium))
                    .foregroundStyle(ink.opacity(0.88))
                    .shadow(color: shadow.opacity(0.8), radius: size.width * 0.008)
                if let credit {
                    Text(credit)
                        .font(AppFont.current.font(size: size.width * 0.028, weight: .regular))
                        .foregroundStyle(ink.opacity(0.66))
                        .shadow(color: shadow.opacity(0.8), radius: size.width * 0.008)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, stageTop)
        .frame(width: size.width, height: stageHeight)
        .frame(width: size.width, height: size.height, alignment: .top)
        .overlay(alignment: .bottom) {
            if design.signature {
                Text(loc("أثر"))
                    .font(AppFont.current.font(size: size.width * 0.03, weight: .semibold))
                    .foregroundStyle(ink.opacity(0.55))
                    .padding(.bottom, size.height * 0.035)
            }
        }
    }

    /// «آية آية»: كل آيةٍ وحدها في وسط اللوحة بحجمٍ واحد للجميع (حجمُ أطولها)، مرصوصةً
    /// فوق بعضها والظاهرةُ منها واحدة — فلا يقفز المرجعُ تحتها حين تتبدّل الآية.
    private func soloAyahs(ink: Color) -> some View {
        let fontSize = Self.soloFontSize(text: text, design: design, width: size.width)
        return ZStack {
            ForEach(0..<text.ayahCount, id: \.self) { k in
                let alpha = time.map { timeline.ayahOpacity(k, at: $0) } ?? 1
                if alpha > 0.001 {
                    Text(text.ayahString(k))
                        .font(.custom(Self.fontName(design.font), fixedSize: fontSize))
                        .lineSpacing(fontSize * Self.lineSpacingFactor(design.font))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ink)
                        .frame(width: boxWidth)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(alpha)
                }
            }
        }
        .frame(width: boxWidth, height: Self.soloHeight(text: text, design: design, width: size.width))
    }

    /// النصّ كلّه مرسومٌ دائمًا والكلماتُ التي لم يحن وقتها شفّافة — فلا يتحرّك سطرٌ
    /// حين تظهر كلمة.
    private func attributed(ink: Color) -> AttributedString {
        var out = AttributedString(text.string)
        out.foregroundColor = ink
        guard let time, timeline.duration > 0 else { return out }
        for (i, word) in text.words.enumerated() {
            let alpha = timeline.opacity(word: i, at: time)
            guard alpha < 1, let range = Range(word, in: out) else { continue }
            out[range].foregroundColor = ink.opacity(alpha)
        }
        return out
    }

    // MARK: القياس

    static func fontName(_ font: StudioFont) -> String {
        font == .mushaf ? MadinahTypesetter.fontName : "NotoNaskhArabic-Regular"
    }

    /// النسخ بتشكيله الكامل يحتاج تباعدًا أوسع من خطّ المصحف.
    static func lineSpacingFactor(_ font: StudioFont) -> CGFloat { font == .mushaf ? 0.28 : 0.62 }

    static func hasScenery(_ design: StudioDesign) -> Bool { !design.usesPhoto && design.backdrop.scene != nil }
    private static let stageTopShare: CGFloat = 0.05

    /// صندوق النص للوحةٍ بهذا العرض — هو هو في المعاينة والتصدير وفحص المقروئية.
    static func textBox(design: StudioDesign, width: CGFloat) -> CGSize {
        let height = width / design.aspect.ratio
        let boxHeight: CGFloat
        if hasScenery(design) {
            boxHeight = height * StudioScenery.skyShare - height * stageTopShare - width * 0.15
        } else {
            boxHeight = height * (design.aspect == .story ? 0.64 : 0.68)
        }
        return CGSize(width: width * 0.84, height: boxHeight)
    }

    /// دون هذا الحجم (نسبةً من عرض صندوق النص) لا تُقرأ الآية في صورةٍ على الهاتف.
    static let readableShare: CGFloat = 0.030
    /// أرضيّة البحث أصغر من حدّ المقروئية عمدًا: لا يُقصّ من الآية حرفٌ ولا تنزل على
    /// المشهد مهما طالت، والحكمُ بأنها تُقرأ أو لا تُقرأ لـ`isReadable`.
    private static let floorShare: CGFloat = 0.014

    private struct SizeKey: Hashable {
        let text: String
        let font: StudioFont
        let width: Int
        let height: Int
    }
    private static var sizeCache: [SizeKey: CGFloat] = [:]

    /// حجم الخط لهذا التصميم. القياسُ بحثٌ ثنائيّ بـTextKit، فيُحفظ ناتجه: المعاينة
    /// المتحركة ترسم ثلاثين إطارًا في الثانية والنصُّ والصندوق لا يتبدّلان بينها.
    static func fontSize(text: String, design: StudioDesign, width: CGFloat) -> CGFloat {
        let box = textBox(design: design, width: width)
        let key = SizeKey(text: text, font: design.font,
                          width: Int((box.width * 8).rounded()), height: Int((box.height * 8).rounded()))
        if let hit = sizeCache[key] { return hit }
        let fitted = fittedFontSize(text: text, font: design.font, width: box.width, height: box.height)
        if sizeCache.count >= 256 { sizeCache.removeAll(keepingCapacity: true) }
        sizeCache[key] = fitted
        return fitted
    }

    /// هذا التصميم يعرض آياتِه واحدةً واحدة («آية آية» لأكثر من آية).
    static func isSolo(text: StudioText, design: StudioDesign) -> Bool {
        design.motion == .byAyah && text.ayahCount > 1
    }

    /// حجمُ «آية آية»: أصغرُ ما تحتاجه آيةٌ من آيات المقطع وحدها — فهو واحدٌ للجميع
    /// ويسع أطولَها، وأكبرُ كثيرًا من حجم المقطع مجتمعًا.
    static func soloFontSize(text: StudioText, design: StudioDesign, width: CGFloat) -> CGFloat {
        (0..<text.ayahCount)
            .map { fontSize(text: text.ayahString($0), design: design, width: width) }
            .min() ?? fontSize(text: text.string, design: design, width: width)
    }

    private static var soloHeightCache: [SizeKey: CGFloat] = [:]

    /// ارتفاعُ أطول آيةٍ بذلك الحجم: به يثبت مكانُ المرجع تحتها. محفوظٌ كالحجم: المعاينة
    /// تسأل عنه في كل إطار.
    static func soloHeight(text: StudioText, design: StudioDesign, width: CGFloat) -> CGFloat {
        let box = textBox(design: design, width: width)
        let key = SizeKey(text: text.string, font: design.font,
                          width: Int((box.width * 8).rounded()), height: Int((box.height * 8).rounded()))
        if let hit = soloHeightCache[key] { return hit }
        let size = soloFontSize(text: text, design: design, width: width)
        let tallest = (0..<text.ayahCount)
            .compactMap { textHeight(text.ayahString($0), font: design.font, size: size, width: box.width) }
            .max() ?? box.height
        let height = min(box.height, tallest * 1.08)
        if soloHeightCache.count >= 64 { soloHeightCache.removeAll(keepingCapacity: true) }
        soloHeightCache[key] = height
        return height
    }

    /// هل يسع هذا التصميمُ نصَّه بحجمٍ يُقرأ؟ يُقاس على عرض التصدير، فالحكمُ على ما سيُحفظ.
    static func isReadable(text: StudioText, design: StudioDesign) -> Bool {
        let width: CGFloat = 360
        let box = textBox(design: design, width: width)
        let size = isSolo(text: text, design: design)
            ? soloFontSize(text: text, design: design, width: width)
            : fontSize(text: text.string, design: design, width: width)
        return size >= box.width * readableShare
    }

    /// أكبر حجمٍ يسع النصَّ في صندوقه: بحثٌ ثنائيّ بقياس TextKit، وهامشُ أمانٍ لأن
    /// قياس SwiftUI يزيد عليه قليلًا.
    static func fittedFontSize(text: String, font: StudioFont, width: CGFloat, height: CGFloat) -> CGFloat {
        var low = width * floorShare
        var high = width * (font == .mushaf ? 0.125 : 0.105)
        func fits(_ size: CGFloat) -> Bool {
            guard let measured = textHeight(text, font: font, size: size, width: width) else { return true }
            return measured * 1.08 <= height
        }
        if fits(high) { return high }
        for _ in 0..<12 {
            let mid = (low + high) / 2
            if fits(mid) { low = mid } else { high = mid }
        }
        return low
    }

    /// ارتفاع النص بهذا الحجم في هذا العرض بقياس TextKit؛ و`nil` إن غاب الخط.
    static func textHeight(_ text: String, font: StudioFont, size: CGFloat, width: CGFloat) -> CGFloat? {
        guard let uiFont = UIFont(name: fontName(font), size: size) else { return nil }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = size * lineSpacingFactor(font)
        paragraph.baseWritingDirection = .rightToLeft
        return NSAttributedString(string: text, attributes: [.font: uiFont, .paragraphStyle: paragraph])
            .boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                          options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height
    }
}

// MARK: - المشاهد المرسومة

/// ظلالُ مآذن أو كثبان أو جبال أسفل اللوحة — رسمٌ بالشيفرة، كل مقاسٍ فيه نسبةٌ من اللوحة،
/// فالمصغّرة والتصدير رسمٌ واحد.
struct StudioScenery: View {
    let scene: StudioBackdrop.Scene

    /// حصّة السماء من ارتفاع اللوحة: فوقها النص، وتحتها المشهد لا يعلوها.
    static let skyShare: CGFloat = 0.67

    var body: some View {
        Canvas { ctx, canvas in
            switch scene {
            case .minarets:  Self.minarets(&ctx, canvas)
            case .dunes:     Self.dunes(&ctx, canvas)
            case .mountains: Self.mountains(&ctx, canvas)
            }
        }
        .allowsHitTesting(false)
    }

    /// وحدة القياس: عرض اللوحة، وتصغر في اللوحات القصيرة حتى يبقى المشهد في ثلثها الأسفل.
    private static func unit(_ c: CGSize) -> CGFloat { min(c.width, c.height * 0.55) }

    private static func minarets(_ ctx: inout GraphicsContext, _ c: CGSize) {
        let w = c.width, h = c.height, u = unit(c), mid = w / 2
        let ground = h * 0.915
        var skyline = Path()
        skyline.addRect(CGRect(x: 0, y: ground, width: w, height: h - ground))
        // القاعة والقبة الوسطى.
        let hallTop = ground - u * 0.085
        skyline.addRect(CGRect(x: mid - u * 0.20, y: hallTop, width: u * 0.40, height: u * 0.09))
        let dome = u * 0.125
        let domeTop = hallTop - dome * 0.92
        skyline.addEllipse(in: CGRect(x: mid - dome, y: domeTop, width: dome * 2, height: dome * 1.84))
        skyline.addRect(CGRect(x: mid - u * 0.004, y: domeTop - u * 0.03, width: u * 0.008, height: u * 0.04))
        // قبتان جانبيتان.
        for x in [mid - u * 0.255, mid + u * 0.255] {
            let r = u * 0.058
            skyline.addEllipse(in: CGRect(x: x - r, y: ground - r * 0.95, width: r * 2, height: r * 1.9))
        }
        // مئذنتان: بدنٌ وشرفتان وجوسقٌ وقمّة.
        for x in [mid - u * 0.365, mid + u * 0.365] {
            let mw = u * 0.036, mh = u * 0.34
            let top = ground - mh
            skyline.addRect(CGRect(x: x - mw / 2, y: top, width: mw, height: mh))
            skyline.addRect(CGRect(x: x - mw * 0.95, y: top + mh * 0.20, width: mw * 1.9, height: mw * 0.34))
            skyline.addRect(CGRect(x: x - mw * 0.85, y: top + mh * 0.52, width: mw * 1.7, height: mw * 0.30))
            skyline.addRect(CGRect(x: x - mw * 0.32, y: top - mw * 1.25, width: mw * 0.64, height: mw * 1.3))
            skyline.move(to: CGPoint(x: x - mw * 0.46, y: top - mw * 1.2))
            skyline.addLine(to: CGPoint(x: x, y: top - mw * 3.0))
            skyline.addLine(to: CGPoint(x: x + mw * 0.46, y: top - mw * 1.2))
            skyline.closeSubpath()
        }
        ctx.fill(skyline, with: .color(Color(hex: 0x05081A)))
        // هلالٌ صغير على رأس القبة.
        let m = u * 0.042
        let disc = CGRect(x: mid - m / 2, y: domeTop - u * 0.03 - m * 0.92, width: m, height: m)
        let crescent = Path(ellipseIn: disc).subtracting(Path(ellipseIn: disc.offsetBy(dx: 0, dy: -m * 0.30)))
        ctx.fill(crescent, with: .color(Color(hex: 0xE9C877)))
    }

    private static func dunes(_ ctx: inout GraphicsContext, _ c: CGSize) {
        let w = c.width, h = c.height, u = unit(c)
        // وهجُ شمسٍ عند الأفق.
        let sun = CGPoint(x: w * 0.5, y: h * 0.71)
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - u * 0.6, y: sun.y - u * 0.6, width: u * 1.2, height: u * 1.2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE3AC).opacity(0.55), .clear]),
                                       center: sun, startRadius: 0, endRadius: u * 0.6))
        let tones: [Color] = [Color(hex: 0x9A5A3C), Color(hex: 0x7A4330), Color(hex: 0x562D27), Color(hex: 0x33191C)]
        for (i, tone) in tones.enumerated() {
            let fi = CGFloat(i)
            let base = h * (0.71 + fi * 0.072)
            let amp = u * (0.032 + fi * 0.012)
            let turns = CGFloat.pi * (1.3 + fi * 0.45)
            let phase = fi * 1.9 + 0.6
            ridge(&ctx, c, tone) { t in base + sin(t * turns + phase) * amp }
        }
    }

    private static func mountains(_ ctx: inout GraphicsContext, _ c: CGSize) {
        let h = c.height, u = unit(c)
        let tones: [Color] = [Color(hex: 0x6C7BA6), Color(hex: 0x4A5A88), Color(hex: 0x2C3962), Color(hex: 0x141C3A)]
        for (i, tone) in tones.enumerated() {
            let fi = CGFloat(i)
            let base = h * (0.76 + fi * 0.06)
            let amp = u * (0.16 - fi * 0.02)
            ridge(&ctx, c, tone) { t in
                // مجموعُ موجاتٍ بقيمتها المطلقة: قممٌ حادّة لا تلالٌ مستديرة.
                let wave = sin(t * 5.1 + fi * 2.3) * 0.56 + sin(t * 11.7 + fi * 4.1) * 0.28 + sin(t * 23.3 + fi * 1.7) * 0.14
                return base - (1 - abs(wave)) * amp
            }
        }
    }

    /// طبقةٌ ممتلئة من خطّ قمّتها إلى أسفل اللوحة.
    private static func ridge(_ ctx: inout GraphicsContext, _ c: CGSize, _ tone: Color,
                              height: (CGFloat) -> CGFloat) {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: c.height))
        let step = max(0.5, c.width / 180)
        var x: CGFloat = 0
        while x < c.width + step {
            path.addLine(to: CGPoint(x: x, y: height(x / c.width)))
            x += step
        }
        path.addLine(to: CGPoint(x: c.width, y: c.height))
        path.closeSubpath()
        ctx.fill(path, with: .color(tone))
    }
}
