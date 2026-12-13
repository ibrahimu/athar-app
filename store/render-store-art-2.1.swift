import SwiftUI
import AppKit
import CoreText

// صور المتجر لأثر 2.1 (iPhone 6.9"، 1320×2868) — الطابع الوردي والهوية «الحبر الملوّن».
// شغّله من جذر المستودع:  swift store/render-store-art-2.1.swift
//   اللقطات الخام في store_final/2.1، والصور النهائية تُكتب في store_final/2.1/art.
//   SHOTS=<مجلد لقطات بديل>   OUT=<مجلد إخراج بديل>   PAGES=1,2,9  (اختياري: صفحات بعينها)
//
// اللغة البصرية: لون واحد مسطّح لكل صفحة — بلا تدرّج ولا نقش ولا شارات — من ألوان الطابع الأخضر
// نفسه (أخضر المصحف، ورق التطبيق، ليله)، وعنوان كبير بخط «ثمانية» في سطرين ثانيهما باللون المميّز،
// وهاتف كبير ينزل تحت حافة الصفحة. الصفحات تتناوب بين الأخضر والورق، والليل للاستوديو والخاتمة.

let root = FileManager.default.currentDirectoryPath
let env = ProcessInfo.processInfo.environment
let shotsDir = env["SHOTS"]                      // إن وُجد: كل لقطة تُطلب باسم ملفها فقط من هذا المجلد
let outDir = env["OUT"] ?? "\(root)/store_final/2.1/art"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

// خط «ثمانية» مرخَّص بشرط ألّا تُعرض ملفاته: يُفكّ تمويهه في الذاكرة ويُسجَّل لعمر هذه العملية،
// كما يفعل التطبيق (FontLoader) — ولا يُكتب على القرص ملف خط مكشوف أبدًا.
let fontKey = Array("athar.thmanyah.2026".utf8)
for face in ["Regular", "Medium", "Bold"] {
    let path = "\(root)/Athar/Resources/Fonts/Obf/thmanyahsans-\(face).bin"
    guard let obf = FileManager.default.contents(atPath: path) else { fatalError("missing font: \(path)") }
    var bytes = [UInt8](obf)
    for i in bytes.indices { bytes[i] ^= fontKey[i % fontKey.count] }
    guard let provider = CGDataProvider(data: Data(bytes) as CFData), let cg = CGFont(provider),
          CTFontManagerRegisterGraphicsFont(cg, nil) else { fatalError("font registration failed: \(face)") }
}
func th(_ size: CGFloat, _ weight: String = "Regular") -> Font { .custom("thmanyahsans-\(weight)", fixedSize: size) }

let W: CGFloat = 1320, H: CGFloat = 2868
let M: CGFloat = 104                               // هامش الصفحة

func shot(_ path: String) -> NSImage? {
    let p = shotsDir.map { "\($0)/\(URL(fileURLWithPath: path).lastPathComponent)" } ?? "\(root)/\(path)"
    return NSImage(contentsOfFile: p)
}
func aspect(_ img: NSImage) -> CGFloat {           // الارتفاع ÷ العرض بالبكسل
    guard let r = img.representations.first, r.pixelsWide > 0 else { return img.size.height / img.size.width }
    return CGFloat(r.pixelsHigh) / CGFloat(r.pixelsWide)
}
func rgb(_ h: UInt32) -> Color { Color(red: Double((h >> 16) & 255) / 255, green: Double((h >> 8) & 255) / 255, blue: Double(h & 255) / 255) }

// MARK: - الألوان

// من جدول الطابع الوردي في التطبيق (AppTheme.rose): المميّز A0466A، والورق FBF3F5، والحبر 241119،
// والليل 160F12. فالصورة واللقطة التي فيها من أسرة واحدة. لا تدرّج ولا نقش.
enum Tone {
    case rose, paper, night
    var bg: Color { switch self { case .rose: rgb(0x8E3D5E); case .paper: rgb(0xF6E9EE); case .night: rgb(0x160F12) } }
    var ink: Color { switch self { case .rose: rgb(0xFFF7FA); case .paper: rgb(0x241119); case .night: rgb(0xF7ECF0) } }
    var accent: Color { switch self { case .rose: rgb(0xF4C8D7); case .paper: rgb(0xA0466A); case .night: rgb(0xDD8CAA) } }
    var shadow: Color { switch self { case .rose: rgb(0x3A1222).opacity(0.40); case .paper: rgb(0x6A3048).opacity(0.16); case .night: Color.black.opacity(0.45) } }
    var rim: Color { switch self { case .rose: rgb(0x5E4651); case .paper: rgb(0x9A8F94); case .night: rgb(0x4A3F44) } }
}

// MARK: - البيانات

/// صفحة واحدة: عنوانٌ قصير واحد فقط — بلا عنوان ثانوي ولا شارة ولا جملة شارحة.
struct PageSpec {
    let tone: Tone
    let title: String
    let shot: String
    var brand = false
}

let P = "store_final/2.1/"
let pages: [PageSpec] = [
    .init(tone: .rose,  title: "يومك",            shot: P + "01-home.png"),
    .init(tone: .paper, title: "صفحة المصحف",     shot: P + "02-mushaf.png"),
    .init(tone: .night, title: "استوديو الآيات",  shot: P + "03-studio.png"),
    .init(tone: .rose,  title: "مواقيت الصلاة",   shot: P + "04-prayer.png"),
    .init(tone: .paper, title: "الأذكار",          shot: P + "05-adhkar.png"),
    .init(tone: .rose,  title: "المسبحة",          shot: P + "06-tasbih.png"),
    .init(tone: .paper, title: "الحديث",           shot: P + "07-hadith.png"),
    .init(tone: .rose,  title: "العطاء",           shot: P + "08-giving.png"),
    .init(tone: .paper, title: "اثنا عشر لونًا",   shot: P + "09-appearance.png"),
    .init(tone: .night, title: "الوضع الليلي",     shot: P + "10-home-dark.png", brand: true),
]
let N = pages.count

// MARK: - مكوّنات

// إطار هاتف مسطّح بنِسب الجهاز: حافة رفيعة، وشاشة بزوايا الجهاز، وجزيرة الشاشة (لقطة المحاكي لا ترسمها).
struct Phone: View {
    let img: NSImage; let width: CGFloat; let tone: Tone
    var body: some View {
        let h = width * aspect(img)
        let bezel = width * 0.019, screenR = width * 0.142
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: screenR + bezel, style: .continuous).fill(rgb(0x1A1D1C))
                .overlay(RoundedRectangle(cornerRadius: screenR + bezel, style: .continuous).strokeBorder(tone.rim, lineWidth: 2.5))
                .frame(width: width + bezel * 2, height: h + bezel * 2)
            Image(nsImage: img).resizable().interpolation(.high).frame(width: width, height: h)
                .clipShape(RoundedRectangle(cornerRadius: screenR, style: .continuous))
                .padding(.top, bezel)
            Capsule().fill(.black).frame(width: width * 0.305, height: width * 0.09).padding(.top, bezel + width * 0.03)
        }
        .compositingGroup()
        .shadow(color: tone.shadow, radius: 44, y: 24)
    }
}

struct Header: View {
    let s: PageSpec
    var body: some View {
        let t = s.tone
        VStack(alignment: .leading, spacing: 34) {
            if s.brand, let icon = NSImage(contentsOfFile: "\(root)/Athar/Resources/Assets.xcassets/AppIcon-rose.appiconset/AppIcon-rose-1024.png") {
                HStack(spacing: 24) {
                    Image(nsImage: icon).resizable().interpolation(.high).frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(t.ink.opacity(0.3), lineWidth: 2))
                    Text("أثر").font(th(60, "Bold")).foregroundStyle(t.ink)
                }
            }
            // نقطة الهوية ثم العنوان — كعناوين الأقسام في التطبيق.
            HStack(alignment: .center, spacing: 30) {
                Circle().fill(t.accent).frame(width: 30, height: 30)
                Text(s.title).font(th(150, "Bold")).foregroundStyle(t.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .frame(width: W - M * 2, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - الصفحة

struct PageView: View {
    let i: Int
    var s: PageSpec { pages[i] }
    var body: some View {
        let top: CGFloat = s.brand ? 640 : 520
        let width: CGFloat = 1040
        ZStack(alignment: .topLeading) {
            s.tone.bg
            if let img = shot(s.shot) {
                Phone(img: img, width: width, tone: s.tone).position(x: W / 2, y: top + width * aspect(img) / 2)
            }
            Header(s: s).frame(width: W, alignment: .top).padding(.top, s.brand ? 150 : 190)
        }
        .frame(width: W, height: H).clipped()
    }
}

// MARK: - الإخراج

let only = env["PAGES"].map { Set($0.split(separator: ",").compactMap { Int($0) }) }
MainActor.assumeIsolated {
    var rendered: [(Int, CGImage)] = []
    for i in 0..<N where only?.contains(i + 1) ?? true {
        let r = ImageRenderer(content: PageView(i: i).environment(\.colorScheme, .light)); r.scale = 1
        // PNG بلا قناة شفافية: المتجر يرفض الصور التي فيها ألفا.
        guard let drawn = r.cgImage,
              let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { print("render failed", i + 1); continue }
        ctx.draw(drawn, in: CGRect(x: 0, y: 0, width: W, height: H))
        guard let cg = ctx.makeImage(), let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { print("render failed", i + 1); continue }
        let name = String(format: "%02d.png", i + 1)
        try? data.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
        rendered.append((i, cg)); print("wrote \(name)")
    }
    // شريط معاينة: الصفحات متجاورة كما في المتجر (الأولى يمينًا)، بربع الحجم.
    if rendered.count > 1 {
        let s: CGFloat = 0.25, tw = W * s, th = H * s
        let ordered = rendered.sorted { $0.0 < $1.0 }
        let strip = NSImage(size: NSSize(width: tw * CGFloat(ordered.count), height: th))
        strip.lockFocus()
        for (k, (_, cg)) in ordered.enumerated() {
            NSImage(cgImage: cg, size: .zero).draw(in: NSRect(x: tw * CGFloat(ordered.count - 1 - k), y: 0, width: tw, height: th))
        }
        strip.unlockFocus()
        if let t = strip.tiffRepresentation, let rep = NSBitmapImageRep(data: t),
           let d = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.86]) {
            try? d.write(to: URL(fileURLWithPath: "\(outDir)/strip.jpg")); print("wrote strip.jpg")
        }
    }
}
