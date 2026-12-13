import SwiftUI
import UIKit
import CoreText

/// علامة رأس الآية بصيغة الأرقام المختارة.
///
/// نصّ المجمع يحمل العلامة محرفَ U+06DD تليه أرقامٌ هندية، وخطّ المجمع يجمعهما في
/// زخرفةٍ واحدة — ولا يجمعها مع الأرقام الغربية. فإذا كانت الصيغة غربية رُسمت الدائرة
/// وحدها (وعرضها عرض الزخرفة نفسه، فلا يتغيّر رصّ السطر) ورُسم الرقم في وسطها.
/// زخرفة الرقم واجهةٌ لا نصّ: كلمات الآية لا تُمسّ، وملف الخطّ لا يُعدَّل.
enum AyahMarker {
    static let ring = "\u{06DD}"

    /// هل تُرسم الأرقام بأيدينا؟ في الصيغة الهندية يكفي خطّ المجمع.
    static var drawsOwnDigits: Bool { Digits.style == .latn }

    enum Piece: Equatable {
        case text(String)
        case marker(Int)
    }

    /// يقسم النصّ إلى قطعٍ وعلامات: كل U+06DD تليه أرقامٌ هندية علامةٌ برقمها.
    static func pieces(_ s: String) -> [Piece] {
        var out: [Piece] = []
        var buffer = String.UnicodeScalarView()
        let scalars = Array(s.unicodeScalars)
        var i = 0
        while i < scalars.count {
            let u = scalars[i]
            if u.value == 0x06DD {
                var j = i + 1
                var n = 0
                while j < scalars.count, (0x0660...0x0669).contains(scalars[j].value) {
                    n = n * 10 + Int(scalars[j].value - 0x0660)
                    j += 1
                }
                if j > i + 1 {
                    if !buffer.isEmpty { out.append(.text(String(buffer))); buffer = String.UnicodeScalarView() }
                    out.append(.marker(n))
                    i = j
                    continue
                }
            }
            buffer.append(u)
            i += 1
        }
        if !buffer.isEmpty { out.append(.text(String(buffer))) }
        return out
    }

    // MARK: القياس

    private struct Metrics {
        let ring: CTLine
        let advance: CGFloat
        /// حدود رسم الدائرة من خطّ الأساس (الأعلى موجب).
        let bounds: CGRect
        let digitFont: CTFont
        let digitFontSmall: CTFont
    }

    private static func metrics(fontName: String, size: CGFloat) -> Metrics {
        let font = CTFontCreateWithName(fontName as CFString, size, nil)
        let ring = MadinahTypesetter.ctLine(ring, font: font)
        let advance = MadinahTypesetter.width(of: ring)
        var bounds = CTLineGetImageBounds(ring, nil)
        if bounds.isNull || bounds.isEmpty {
            bounds = CGRect(x: 0, y: -CTFontGetDescent(font) * 0.3, width: advance, height: size * 0.9)
        }
        return Metrics(ring: ring, advance: advance, bounds: bounds,
                       digitFont: CTFontCreateWithName(fontName as CFString, size * 0.40, nil),
                       digitFontSmall: CTFontCreateWithName(fontName as CFString, size * 0.32, nil))
    }

    /// يرسم العلامة بالرقم الغربي، وأصلُ `origin` بداية الكلمة على خطّ أساسها، في سياقٍ
    /// أصلُه أعلى اليسار — كما يرسم `MadinahTypesetter.draw` كلماتِ الصفحة.
    static func draw(number: Int, fontName: String, size: CGFloat, at origin: CGPoint,
                     squeeze: CGFloat = 1, in cg: CGContext) {
        let m = metrics(fontName: fontName, size: size)
        MadinahTypesetter.draw(m.ring, at: origin, squeeze: squeeze, in: cg)
        let s = String(number)
        let digits = MadinahTypesetter.ctLine(s, font: s.count >= 3 ? m.digitFontSmall : m.digitFont)
        let db = CTLineGetImageBounds(digits, nil)
        let center = CGPoint(x: origin.x + m.bounds.midX * squeeze, y: origin.y - m.bounds.midY)
        MadinahTypesetter.draw(digits, at: CGPoint(x: center.x - db.midX, y: center.y + db.midY), in: cg)
    }

    // MARK: الصورة

    private static let cache = NSCache<NSString, UIImage>()

    /// العلامة صورةً بقدر زخرفتها، وما تحت خطّ الأساس منها في `baselineOffset`.
    static func image(number: Int, fontName: String, size: CGFloat, color: UIColor = .black)
        -> (image: UIImage, baselineOffset: CGFloat) {
        let m = metrics(fontName: fontName, size: size)
        let key = "\(number)|\(fontName)|\(size)|\(color.hashValue)" as NSString
        let offset = m.bounds.minY
        if let hit = cache.object(forKey: key) { return (hit, offset) }
        let canvas = CGSize(width: max(1, m.advance), height: max(1, m.bounds.height))
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: canvas, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(color.cgColor)
            draw(number: number, fontName: fontName, size: size,
                 at: CGPoint(x: 0, y: m.bounds.maxY), in: cg)
        }
        cache.setObject(image, forKey: key)
        return (image, offset)
    }

    // MARK: النصّ

    /// نصٌّ منسَّق لأدوات UIKit: العلامات مرفقاتٌ مرسومة إن كانت الصيغة غربية.
    static func attributed(_ text: String, fontName: String, size: CGFloat, color: UIColor,
                           attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        guard drawsOwnDigits, text.unicodeScalars.contains(where: { $0.value == 0x06DD }) else {
            return NSAttributedString(string: text, attributes: attributes)
        }
        let out = NSMutableAttributedString()
        for piece in pieces(text) {
            switch piece {
            case .text(let s):
                out.append(NSAttributedString(string: s, attributes: attributes))
            case .marker(let n):
                let drawn = image(number: n, fontName: fontName, size: size, color: color)
                let attachment = NSTextAttachment()
                attachment.image = drawn.image
                attachment.bounds = CGRect(x: 0, y: drawn.baselineOffset,
                                           width: drawn.image.size.width, height: drawn.image.size.height)
                let a = NSMutableAttributedString(attachment: attachment)
                a.addAttributes(attributes, range: NSRange(location: 0, length: a.length))
                out.append(a)
            }
        }
        return out
    }

    /// نصٌّ لـ SwiftUI بخطّ المجمع: العلامات صورٌ تتبع لون النصّ إن كانت الصيغة غربية.
    /// `size` الحجم بعد مقياس حجم النصّ.
    static func text(_ text: String, fontName: String, size: CGFloat) -> Text {
        guard drawsOwnDigits, text.unicodeScalars.contains(where: { $0.value == 0x06DD }) else {
            return Text(text)
        }
        var out = Text(verbatim: "")
        for piece in pieces(text) {
            switch piece {
            case .text(let s):
                out = Text("\(out)\(Text(verbatim: s))")
            case .marker(let n):
                let drawn = image(number: n, fontName: fontName, size: size)
                let mark = Text(Image(uiImage: drawn.image.withRenderingMode(.alwaysTemplate))
                    .renderingMode(.template))
                    .baselineOffset(drawn.baselineOffset)
                out = Text("\(out)\(mark)")
            }
        }
        return out
    }

    /// حجم الخطّ بعد مقياس حجم النصّ — لتوافق صورةُ العلامة الخطَّ المتدرّج `relativeTo: .body`.
    static func scaled(_ size: CGFloat, _ dynamicType: DynamicTypeSize) -> CGFloat {
        UIFontMetrics(forTextStyle: .body)
            .scaledValue(for: size, compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicType)))
    }
}
