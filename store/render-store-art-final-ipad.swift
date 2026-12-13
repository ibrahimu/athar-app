import SwiftUI
import AppKit
import CoreText

// صور المتجر النهائية لأثر 2.1 على iPad 13" (2064×2752).
// اللغة البصرية نفسها لصور iPhone في render-store-art-final.swift: ألوان الطابع الأخضر المسطّحة (غابة، ورق، ليل)،
// وعنوان قصير واحد بنقطة الهوية — بلا عنوان ثانوي ولا شارة ولا سطر شارح، وبلا ظلال.
// وإطار iPad من render-store-art-2.0-wide.swift.
// شغّله من جذر المستودع:  swift store/render-store-art-final-ipad.swift
//   اللقطات الخام في store_final/2.1/ipad-green، والصور النهائية تُكتب في store_final/2.1/art-ipad-final.
//   SHOTS=<مجلد لقطات بديل>   OUT=<مجلد إخراج بديل>   PAGES=1,2,7  (اختياري: صفحات بعينها)

let root = FileManager.default.currentDirectoryPath
let env = ProcessInfo.processInfo.environment
let shotsDir = env["SHOTS"]                      // إن وُجد: كل لقطة تُطلب باسم ملفها فقط من هذا المجلد
let outDir = env["OUT"] ?? "\(root)/store_final/2.1/art-ipad-final"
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

let W: CGFloat = 2064, H: CGFloat = 2752
let K: CGFloat = 1.3                               // مقياس الخط والهوامش نسبةً إلى صفحة iPhone
let M: CGFloat = 104 * K                           // هامش الصفحة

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

// من جدول الطابع الأخضر في التطبيق (AppTheme.green) — كصور iPhone حرفًا بحرف.
enum Tone {
    case forest, paper, night
    var bg: Color { switch self { case .forest: rgb(0x195B43); case .paper: rgb(0xF2EDE0); case .night: rgb(0x0D1411) } }
    var ink: Color { switch self { case .forest: rgb(0xFAF7EF); case .paper: rgb(0x14201B); case .night: rgb(0xEDF2EF) } }
    var accent: Color { switch self { case .forest: rgb(0xE9CB84); case .paper: rgb(0x1F6B4F); case .night: rgb(0xE9CB84) } }
    var rim: Color { switch self { case .forest: rgb(0x4F5A54); case .paper: rgb(0x8E938F); case .night: rgb(0x424A45) } }
}

// MARK: - البيانات

enum Layout {
    case pad(shot: String)                      // iPad واحد في الوسط ينزل تحت حافة الصفحة
    case fan(center: String, sides: [String])   // ثلاثة أجهزة متراكبة، الأوسط فوق والجانبيان خلفه أنزل
}

/// صفحة واحدة: عنوانٌ قصير واحد فقط.
struct PageSpec {
    let tone: Tone
    let title: String
    var brand = false
    let layout: Layout
}

let I = "store_final/2.1/ipad-green/"

let pages: [PageSpec] = [
    .init(tone: .forest, title: "يومك",           layout: .pad(shot: I + "01-home.png")),
    .init(tone: .paper,  title: "صفحة المصحف",    layout: .pad(shot: I + "02-mushaf.png")),
    .init(tone: .forest, title: "مواقيت الصلاة",  layout: .pad(shot: I + "03-prayer.png")),
    .init(tone: .paper,  title: "الأذكار",         layout: .pad(shot: I + "04-adhkar.png")),
    .init(tone: .forest, title: "افهم ما تقرأ",    layout: .pad(shot: I + "05-tafsir.png")),
    .init(tone: .paper,  title: "العطاء",          layout: .pad(shot: I + "06-giving.png")),
    .init(tone: .paper,  title: "اثنا عشر لونًا",
          layout: .fan(center: I + "home-sea.png", sides: [I + "home-rose.png", I + "home-amber.png"])),
    .init(tone: .night,  title: "بلا إعلانات", brand: true, layout: .pad(shot: I + "08-home-dark.png")),
]
let N = pages.count

let headerTop: CGFloat = 200      // أعلى العنوان
let contentTop: CGFloat = 590     // أعلى المحتوى تحت العنوان

// MARK: - مكوّنات

// إطار iPad مسطّح: حافة متساوية من كل الجهات، وزوايا الجهاز، بلا جزيرة ولا ظل.
struct Pad: View {
    let img: NSImage; let width: CGFloat; let tone: Tone
    var body: some View {
        let h = width * aspect(img)
        let bezel = width * 0.026, screenR = width * 0.03
        ZStack {
            RoundedRectangle(cornerRadius: screenR + bezel, style: .continuous).fill(rgb(0x1A1D1C))
                .overlay(RoundedRectangle(cornerRadius: screenR + bezel, style: .continuous).strokeBorder(tone.rim, lineWidth: 3))
                .frame(width: width + bezel * 2, height: h + bezel * 2)
            Image(nsImage: img).resizable().interpolation(.high).frame(width: width, height: h)
                .clipShape(RoundedRectangle(cornerRadius: screenR, style: .continuous))
        }
        .compositingGroup()
    }
    static func outerHeight(_ img: NSImage, _ width: CGFloat) -> CGFloat { width * aspect(img) + width * 0.026 * 2 }
}

struct Header: View {
    let s: PageSpec
    var body: some View {
        let t = s.tone
        VStack(alignment: .leading, spacing: 34 * K) {
            if s.brand, let icon = NSImage(contentsOfFile: "\(root)/Athar/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png") {
                HStack(spacing: 24 * K) {
                    Image(nsImage: icon).resizable().interpolation(.high).frame(width: 96 * K, height: 96 * K)
                        .clipShape(RoundedRectangle(cornerRadius: 22 * K, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22 * K, style: .continuous).strokeBorder(t.ink.opacity(0.3), lineWidth: 2))
                    Text("أثر").font(th(60 * K, "Bold")).foregroundStyle(t.ink)
                }
            }
            // نقطة الهوية ثم العنوان — كعناوين الأقسام في التطبيق.
            HStack(alignment: .center, spacing: 30 * K) {
                Circle().fill(t.accent).frame(width: 30 * K, height: 30 * K)
                Text(s.title).font(th(150 * K, "Bold")).foregroundStyle(t.ink)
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
    var top: CGFloat { s.brand ? contentTop + 150 : contentTop }
    var body: some View {
        ZStack(alignment: .topLeading) {
            s.tone.bg
            content.frame(width: W, height: H, alignment: .topLeading)
            Header(s: s).frame(width: W, alignment: .top).padding(.top, s.brand ? headerTop - 50 : headerTop)
        }
        .frame(width: W, height: H).clipped()
    }

    @ViewBuilder var content: some View {
        let t = s.tone
        switch s.layout {
        case let .pad(path):
            if let img = shot(path) {
                let width: CGFloat = 1700
                Pad(img: img, width: width, tone: t).position(x: W / 2, y: top + Pad.outerHeight(img, width) / 2)
            }

        case let .fan(center, sides):
            // الأوسط فوق، والجانبيان خلفه أنزل قليلًا: يظهر من كلٍّ شريطٌ عريض بلون طابعه.
            let cw: CGFloat = 1240, sw: CGFloat = 1160, dx: CGFloat = 700, drop: CGFloat = 360
            ZStack {
                ForEach(Array([sides.first, sides.dropFirst().first].enumerated()), id: \.offset) { k, p in
                    if let p, let img = shot(p) {
                        // RTL: الأول يمينًا.
                        Pad(img: img, width: sw, tone: t)
                            .position(x: W / 2 + (k == 0 ? dx : -dx), y: top + 40 + drop + Pad.outerHeight(img, sw) / 2)
                    }
                }
                if let img = shot(center) {
                    Pad(img: img, width: cw, tone: t).position(x: W / 2, y: top + 40 + Pad.outerHeight(img, cw) / 2)
                }
            }
            .frame(width: W, height: H)
        }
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
    // شريط معاينة: الصفحات متجاورة كما في المتجر (الأولى يمينًا)، بعرض 400 بكسل لكلٍّ.
    if rendered.count > 1 {
        let tw = 400, th = Int((CGFloat(tw) * H / W).rounded())
        let ordered = rendered.sorted { $0.0 < $1.0 }
        guard let ctx = CGContext(data: nil, width: tw * ordered.count, height: th, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
        ctx.interpolationQuality = .high
        for (k, (_, cg)) in ordered.enumerated() {
            ctx.draw(cg, in: CGRect(x: tw * (ordered.count - 1 - k), y: 0, width: tw, height: th))
        }
        if let img = ctx.makeImage(),
           let d = NSBitmapImageRep(cgImage: img).representation(using: .jpeg, properties: [.compressionFactor: 0.86]) {
            try? d.write(to: URL(fileURLWithPath: "\(outDir)/strip.jpg")); print("wrote strip.jpg")
        }
    }
}
