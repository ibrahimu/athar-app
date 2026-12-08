import AppKit
import CoreText

// شرائط البطاقات القرآنية في Apple Wallet بخط المصحف.
//
//   swiftc store/wallet/quran-strips/main.swift Athar/Models/MadinahLayout.swift -o strips
//   strips <جذر المشروع> <مجلد الإخراج>
//
// النصّ نصُّ المجمع من جدول التطبيق نفسه (mushaf_madinah.bin) وبدالّته نفسها
// `MadinahBook.text(surah:ayah:withMarker:)` — فلا يُكتب هنا حرفٌ من القرآن، ولا
// يُعطى خطُّ المجمع غير نصّه. والخطّ ملفّ المجمع كما هو، يُسجَّل للعملية فقط.
// يُخرج لكل بطاقة <id>/strip@2x.png و<id>/strip@3x.png بمقاس الشريط الموقَّع.

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let outDir = URL(fileURLWithPath: CommandLine.arguments[2])

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

let fontURL = root.appendingPathComponent("Athar/Resources/Mushaf/KFGQPC Hafs V30.ttf")
CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
guard (CTFontCopyPostScriptName(MadinahTypesetter.font(size: 20)) as String) == MadinahTypesetter.fontName
else { fail("خط المصحف لم يُسجَّل") }

let packed = try Data(contentsOf: root.appendingPathComponent("Athar/Resources/Mushaf/mushaf_madinah.bin"))
guard let book = MadinahBook.decode(try (packed as NSData).decompressed(using: .zlib) as Data)
else { fail("تعذّر فكّ جدول المصحف") }

struct Card: Decodable {
    let id: String, kind: String
    let surah: Int?, from: Int?, to: Int?
    let bg: String?, fg: String?, label: String?
}
let cards = try JSONDecoder().decode(
    [Card].self,
    from: Data(contentsOf: root.appendingPathComponent("Athar/Resources/WalletPasses/passes.json")))

func color(_ hex: String?, _ fallback: UInt32) -> CGColor {
    let v = hex.flatMap { UInt32($0, radix: 16) } ?? fallback
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

// مقاس الشريط بالنقاط كما وُقّع أول مرة، وهوامشه وخطّه السفلي الرفيع.
let W: CGFloat = 375, H: CGFloat = 144
let inset: CGFloat = 16
let textTop: CGFloat = 7, textBottom: CGFloat = 136
let ruleY: CGFloat = 143, ruleHeight: CGFloat = 2.0 / 3
let leading = CGFloat(Double(ProcessInfo.processInfo.environment["LEADING"] ?? "") ?? 1.62)
let maxSize = CGFloat(Double(ProcessInfo.processInfo.environment["MAXSIZE"] ?? "") ?? 24)

func attributed(_ text: String, size: CGFloat, ink: CGColor) -> NSAttributedString {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.baseWritingDirection = .rightToLeft
    style.minimumLineHeight = size * leading
    style.maximumLineHeight = size * leading
    return NSAttributedString(string: text, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): MadinahTypesetter.font(size: size),
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink,
        NSAttributedString.Key(kCTLanguageAttributeName as String): "ar",
        .paragraphStyle: style,
    ])
}

func frame(_ value: NSAttributedString, width: CGFloat) -> (frame: CTFrame, lines: Int) {
    let setter = CTFramesetterCreateWithAttributedString(value)
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 4000), transform: nil)
    let f = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), path, nil)
    return (f, (CTFrameGetLines(f) as! [CTLine]).count)
}

for card in cards where card.kind == "quran" {
    guard let surah = card.surah, let from = card.from, let to = card.to, from <= to
    else { fail("\(card.id): بلا مرجع") }
    var parts: [String] = []
    for ayah in from...to {
        guard let text = book.text(surah: surah, ayah: ayah, withMarker: true)
        else { fail("\(card.id): آية \(surah):\(ayah) ليست في الجدول") }
        parts.append(text)
    }
    let text = parts.joined(separator: " ")
    let paper = color(card.bg, 0xF7F2E7), ink = color(card.fg, 0x14362C)
    // لون الخطّ الرفيع كما في الشريط الموقَّع لورق البطاقات القرآنية.
    let rule = CGColor(srgbRed: 215 / 255, green: 199 / 255, blue: 171 / 255, alpha: 1)

    // أكبر حجمٍ تسع أسطرُه ارتفاعَ الشريط.
    let available = textBottom - textTop
    var size = maxSize
    var lines = frame(attributed(text, size: size, ink: ink), width: W - inset * 2).lines
    while size > 9, CGFloat(lines) * size * leading > available {
        size -= 0.25
        lines = frame(attributed(text, size: size, ink: ink), width: W - inset * 2).lines
    }
    let block = CGFloat(lines) * size * leading
    // الآية لا تُقصّ: إن لم يسعها الشريط عند أصغر حجم فلا بطاقة.
    guard block <= available else { fail("\(card.id): لا يسعها الشريط") }
    print("\(card.id): \(size) pt × \(lines)")

    for scale in [4, 6] {   // الملفّان @2x و@3x بضعف دقّتهما، كما في البطاقات الموقَّعة
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let cg = CGContext(data: nil, width: Int(W) * scale, height: Int(H) * scale, bitsPerComponent: 8,
                                 bytesPerRow: 0, space: space,
                                 bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fail("سياق الرسم") }
        cg.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        cg.setFillColor(paper); cg.fill(CGRect(x: 0, y: 0, width: W, height: H))
        cg.setFillColor(rule)
        cg.fill(CGRect(x: inset, y: H - ruleY - ruleHeight, width: W - inset * 2, height: ruleHeight))
        // الكتلة موسَّطة رأسيًّا في مساحة النصّ؛ أصل CoreText من أسفل.
        let top = textTop + (available - block) / 2
        let rect = CGRect(x: inset, y: H - top - block, width: W - inset * 2, height: block)
        let setter = CTFramesetterCreateWithAttributedString(attributed(text, size: size, ink: ink))
        let f = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0),
                                         CGPath(rect: rect.insetBy(dx: 0, dy: -size), transform: nil), nil)
        guard CTFrameGetVisibleStringRange(f).length == (text as NSString).length else {
            fail("\(card.id): نصّ مقطوع")
        }
        cg.saveGState()
        cg.translateBy(x: 0, y: -size)   // المستطيل وُسّع من أعلاه وأسفله كي لا يُسقط CoreText سطرًا عند الحافة
        CTFrameDraw(f, cg)
        cg.restoreGState()
        guard let image = cg.makeImage() else { fail("صورة") }
        let rep = NSBitmapImageRep(cgImage: image)
        let folder = outDir.appendingPathComponent(card.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try rep.representation(using: .png, properties: [:])!
            .write(to: folder.appendingPathComponent("strip@\(scale / 2)x.png"))
    }
}
