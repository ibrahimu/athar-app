import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// أيقونات أثر البديلة — الأيقونة الأصلية نفسها بورقٍ آخر.
// شغّله من جذر المستودع:  swift store/render-app-icons.swift
//
// كانت البدائل تُرسم من جديد بمعادلةٍ «تقارب» الأصل، فخرجت قطرةً أسمن وحلقاتٍ أضيق
// ووهجًا له حافّة — تشبه الأصل ولا تساويه، ويفضحها أن تجاوره في المنتقي.
// فصار المولّد لا يرسم شيئًا: يفكّ أيقونة المتجر المنشورة إلى طبقتين (حبر الحلقات،
// ولون القطرة ووهجها) فوق ورقها المتدرّج، ثم يعيد تركيبهما على ورق كل طابع.
// الشكل إذن شكل الأصل بكسلًا ببكسل، والذي يتبدّل اللون وحده.
//
// التفكيك: كل بكسل في الأصل = ورق + أ·(حبر الحلقات − ورق) + ب·(القطرة − ورق).
// الورق تدرّجٌ خطّي قُطري معلوم الطرفين، فيبقى مجهولان (أ، ب) لثلاث قنوات — يُحلّان
// بأصغر المربعات. وإعادة تركيب الأصل من طبقتيه تطابقه بفارق درجتين من ٢٥٥ على الأكثر؛
// والمولّد يتحقق من ذلك في كل تشغيل، فإن بُدّلت أيقونة المتجر يومًا توقّف ولم يكتب.

// MARK: ثوابت الأصل (مقيسة من AppIcon-1024.png)

typealias RGB = (r: Double, g: Double, b: Double)

func rgb(_ hex: UInt32) -> RGB {
    (Double((hex >> 16) & 0xFF), Double((hex >> 8) & 0xFF), Double(hex & 0xFF))
}

let paperTop: RGB    = (10.01, 53.03, 39.02)     // أعلى اليسار  ≈ #0A3527
let paperBottom: RGB = (27.99, 105.97, 75.98)    // أسفل اليمين ≈ #1C6A4C — وهو لون الطابع الأخضر نفسه
let ringInk: RGB     = rgb(0xD8BA70)             // ذهب الحلقات؛ أشدّها حضورًا ٧٥٪ منه
let dropInk: RGB     = rgb(0xF7EED6)             // كريميّ القطرة ووهجها
let maxRebuildError  = 3.0                       // من ٢٥٥

// MARK: البدائل

struct IconSpec {
    let name: String       // اسم مجموعة الأصول: AppIcon-<الطابع>
    let title: String      // الاسم العربي في المنتقي
    let top: UInt32        // ورق أعلى اليسار
    let bottom: UInt32     // ورق أسفل اليمين
    let ring: UInt32       // حبر الحلقات
}

// قاعدة الورق هي قاعدة الأصل: أسفلُ اليمين لونُ الطابع، وأعلى اليسار هو نفسه أعمق
// (إضاءة أقلّ بـ٠٫١٧ وتشبّع ٦٠٪ في OKLCH) — فالعمق واحد في الاثني عشر والصبغة للطابع.
// والحلقات ذهبٌ على كل ورق كما في الأصل، يُفتَّح قليلًا حيث الورق فاتح أو دافئ كي لا يذوب فيه.
// الأخضر ليس هنا: أيقونة المتجر المنشورة تبقى ملفَّها هي.
let specs: [IconSpec] = [
    .init(name: "AppIcon-night",     title: "ليلي",    top: 0x070E1B, bottom: 0x263750, ring: 0xD8BA70),
    .init(name: "AppIcon-sand",      title: "رملي",    top: 0x554934, bottom: 0x907853, ring: 0xF0DCA6),
    .init(name: "AppIcon-sea",       title: "بحري",    top: 0x0B313E, bottom: 0x156379, ring: 0xD8BA70),
    .init(name: "AppIcon-rose",      title: "وردي",    top: 0x552933, bottom: 0x9A4A61, ring: 0xE9C894),
    .init(name: "AppIcon-indigo",    title: "نيلي",    top: 0x171F41, bottom: 0x354A89, ring: 0xD8BA70),
    .init(name: "AppIcon-charcoal",  title: "فحمي",    top: 0x24292D, bottom: 0x4E575D, ring: 0xD6C08A),
    .init(name: "AppIcon-plum",      title: "برقوقي",  top: 0x2F1025, bottom: 0x6A315A, ring: 0xD8BA70),
    .init(name: "AppIcon-olive",     title: "زيتوني",  top: 0x2F3612, bottom: 0x5E6720, ring: 0xE2CA80),
    .init(name: "AppIcon-mint",      title: "نعناعي",  top: 0x1B4F49, bottom: 0x1E8879, ring: 0xEAD496),
    .init(name: "AppIcon-honey",     title: "عسلي",    top: 0x5B3D17, bottom: 0xA0661B, ring: 0xF2DDA2),
    .init(name: "AppIcon-violet",    title: "بنفسجي",  top: 0x35274A, bottom: 0x644F91, ring: 0xDABD75),
]

// MARK: قراءة الأصل

func loadPixels(_ path: String) -> [UInt8] {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil),
          image.width == 1024, image.height == 1024 else {
        fatalError("تعذّرت قراءة الأصل ١٠٢٤×١٠٢٤: \(path)")
    }
    var buf = [UInt8](repeating: 0, count: 1024 * 1024 * 4)
    let ctx = CGContext(data: &buf, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 1024 * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    return buf
}

// MARK: التفكيك

let side = 1024
let n = side * side

/// موضع البكسل على قُطر التدرّج: ٠ أعلى اليسار، ١ أسفل اليمين.
@inline(__always) func diagonal(_ i: Int) -> Double {
    Double(i % side + i / side) / Double(2 * (side - 1))
}

@inline(__always) func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
    (a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t)
}

func decompose(_ px: [UInt8]) -> (ring: [Double], drop: [Double]) {
    var ring = [Double](repeating: 0, count: n), drop = [Double](repeating: 0, count: n)
    for i in 0..<n {
        let paper = mix(paperTop, paperBottom, diagonal(i))
        let d: RGB = (Double(px[i * 4]) - paper.r, Double(px[i * 4 + 1]) - paper.g, Double(px[i * 4 + 2]) - paper.b)
        let vg: RGB = (ringInk.r - paper.r, ringInk.g - paper.g, ringInk.b - paper.b)
        let vc: RGB = (dropInk.r - paper.r, dropInk.g - paper.g, dropInk.b - paper.b)
        let a11 = vg.r * vg.r + vg.g * vg.g + vg.b * vg.b
        let a12 = vg.r * vc.r + vg.g * vc.g + vg.b * vc.b
        let a22 = vc.r * vc.r + vc.g * vc.g + vc.b * vc.b
        let b1 = vg.r * d.r + vg.g * d.g + vg.b * d.b
        let b2 = vc.r * d.r + vc.g * d.g + vc.b * d.b
        let det = a11 * a22 - a12 * a12
        var a = (b1 * a22 - b2 * a12) / det
        var c = (a11 * b2 - a12 * b1) / det
        // لا حبر سالب: ما خرج دون الصفر يُصفَّر ويُعاد حلّ الآخر وحده.
        if a < 0 { a = 0; c = b2 / a22 }
        if c < 0 { c = 0; a = b1 / a11 }
        ring[i] = min(max(a, 0), 1)
        drop[i] = min(max(c, 0), 1)
    }
    return (ring, drop)
}

// MARK: التركيب

func compose(_ layers: (ring: [Double], drop: [Double]), top: RGB, bottom: RGB, ring: RGB, drop: RGB) -> [UInt8] {
    var out = [UInt8](repeating: 255, count: n * 4)
    @inline(__always) func byte(_ v: Double) -> UInt8 { UInt8(min(max(v.rounded(), 0), 255)) }
    for i in 0..<n {
        let paper = mix(top, bottom, diagonal(i))
        let a = layers.ring[i], c = layers.drop[i]
        out[i * 4]     = byte(paper.r + a * (ring.r - paper.r) + c * (drop.r - paper.r))
        out[i * 4 + 1] = byte(paper.g + a * (ring.g - paper.g) + c * (drop.g - paper.g))
        out[i * 4 + 2] = byte(paper.b + a * (ring.b - paper.b) + c * (drop.b - paper.b))
    }
    return out
}

/// PNG بلا قناة شفافية: المتجر لا يقبل أيقونةً شفافة، والمعتمة لا تحتاج قناتها.
func writePNG(_ rgba: [UInt8], to path: String) {
    var data = rgba
    let ctx = CGContext(data: &data, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let image = ctx.makeImage()!
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL,
                                               UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("تعذّرت الكتابة: \(path)") }
}

/// معاينة المنتقي داخل التطبيق: الأيقونة نفسها مصغّرةً في مجموعة صورٍ عاديّة.
/// مجموعات الأيقونات لا يفتحها `UIImage(named:)`، فلا تُعرض في التطبيق إلا من هنا.
let previewSide = 192
func writePreview(_ rgba: [UInt8], choice: String, assets: String) {
    var data = rgba
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let info = CGImageAlphaInfo.noneSkipLast.rawValue
    let full = CGContext(data: &data, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                         space: space, bitmapInfo: info)!.makeImage()!
    let small = CGContext(data: nil, width: previewSide, height: previewSide, bitsPerComponent: 8,
                          bytesPerRow: previewSide * 4, space: space, bitmapInfo: info)!
    small.interpolationQuality = .high
    small.draw(full, in: CGRect(x: 0, y: 0, width: previewSide, height: previewSide))
    let name = "IconPreview-\(choice)"
    let dir = "\(assets)/\(name).imageset"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(dir)/\(name).png") as CFURL,
                                               UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, small.makeImage()!, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("تعذّرت الكتابة: \(name)") }
    let contents = """
    {
      "images" : [
        {
          "filename" : "\(name).png",
          "idiom" : "universal"
        }
      ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }
    """
    try! contents.write(toFile: "\(dir)/Contents.json", atomically: true, encoding: .utf8)
}

// MARK: التشغيل

let root = FileManager.default.currentDirectoryPath
let assets = "\(root)/Athar/Resources/Assets.xcassets"
let original = loadPixels("\(assets)/AppIcon.appiconset/AppIcon-1024.png")
let layers = decompose(original)

// الحارس: الأصل يُعاد تركيبه من طبقتيه ويُقابَل بنفسه قبل أن يُكتب شيء.
let rebuilt = compose(layers, top: paperTop, bottom: paperBottom, ring: ringInk, drop: dropInk)
var worst = 0.0
for i in 0..<n { for ch in 0..<3 { worst = max(worst, abs(Double(rebuilt[i * 4 + ch]) - Double(original[i * 4 + ch]))) } }
guard worst <= maxRebuildError else {
    fatalError("الأصل لا يُعاد تركيبه من طبقتيه (أقصى فارق \(worst)) — هل بُدّلت أيقونة المتجر؟ لم يُكتب شيء.")
}
print("الأصل يُعاد تركيبه بفارق أقصاه \(Int(worst)) من ٢٥٥")
writePreview(original, choice: "original", assets: assets)

for s in specs {
    let dir = "\(assets)/\(s.name).appiconset"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let file = "\(s.name)-1024.png"
    let pixels = compose(layers, top: rgb(s.top), bottom: rgb(s.bottom), ring: rgb(s.ring), drop: dropInk)
    writePNG(pixels, to: "\(dir)/\(file)")
    writePreview(pixels, choice: String(s.name.dropFirst("AppIcon-".count)), assets: assets)
    let contents = """
    {
      "images" : [
        {
          "filename" : "\(file)",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        }
      ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }
    """
    try! contents.write(toFile: "\(dir)/Contents.json", atomically: true, encoding: .utf8)
    print("كُتبت \(s.name) — \(s.title)")
}
print("تمّ: \(specs.count) أيقونة")
