import SwiftUI
import AppKit
import CoreText

// صور المتجر النهائية لأثر 2.1 (iPhone 6.9"، 1320×2868).
// شغّله من جذر المستودع:  swift store/render-store-art-final.swift
//   اللقطات الخام في store_final/2.1/green، والصور النهائية تُكتب في store_final/2.1/art-final.
//   SHOTS=<مجلد لقطات بديل>   OUT=<مجلد إخراج بديل>   PAGES=1,2,9  (اختياري: صفحات بعينها)
//
// اللغة البصرية: تخطيطات 2.0 المتنوعة (هاتف، شرائح، بطاقات، ومروحة الألوان) بألوان الطابع الأخضر الأصل،
// وعنوان 2.1: عنوان قصير واحد بنقطة الهوية — بلا عنوان ثانوي ولا شارة ولا سطر شارح. ألوان مسطّحة بلا ظلال.

let root = FileManager.default.currentDirectoryPath
let env = ProcessInfo.processInfo.environment
let shotsDir = env["SHOTS"]                      // إن وُجد: كل لقطة تُطلب باسم ملفها فقط من هذا المجلد
let outDir = env["OUT"] ?? "\(root)/store_final/2.1/art-final"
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

// من جدول الطابع الأخضر في التطبيق (AppTheme.green): المميّز 1F6B4F، والورق F7F4EC، والحبر 14201B، والليل 0E1512.
enum Tone {
    case forest, paper, night
    var bg: Color { switch self { case .forest: rgb(0x195B43); case .paper: rgb(0xF2EDE0); case .night: rgb(0x0D1411) } }
    var ink: Color { switch self { case .forest: rgb(0xFAF7EF); case .paper: rgb(0x14201B); case .night: rgb(0xEDF2EF) } }
    var accent: Color { switch self { case .forest: rgb(0xE9CB84); case .paper: rgb(0x1F6B4F); case .night: rgb(0xE9CB84) } }
    var rim: Color { switch self { case .forest: rgb(0x4F5A54); case .paper: rgb(0x8E938F); case .night: rgb(0x424A45) } }
}

// MARK: - البيانات

/// شريحة أفقية من لقطة: من `from` إلى `to` من ارتفاعها، تُقصّ عند فراغٍ بين المكوّنات لا في وسط سطر.
struct Slice { let image: String; let from: CGFloat; let to: CGFloat }
struct Card { let title: String; let image: String; var zoom: CGFloat = 1; var focus = CGPoint(x: 0.5, y: 0.3); var dark = false; var watch = false }

enum Layout {
    case phone(shot: String)                    // هاتف واحد في الوسط ينزل تحت حافة الصفحة
    case stack(slices: [Slice])                 // شرائح من الشاشة بعرض الصفحة بلا إطار
    case bento(cards: [Card])                   // أربع بطاقات، كلٌّ بلقطة حقيقية
    case fan(center: String, sides: [String])   // ثلاثة هواتف متراكبة قليلًا، الأوسط فوق
}

/// صفحة واحدة: عنوانٌ قصير واحد فقط.
struct PageSpec {
    let tone: Tone
    let title: String
    var brand = false
    let layout: Layout
}

let G = "store_final/2.1/green/"
let MU = "store_final/2.1/multi/"   // الرئيسية بالأخضر فاتحًا وداكنًا: 01-home و10-home-dark وhome-sea في green/ ليست لقطات الرئيسية

let pages: [PageSpec] = [
    .init(tone: .forest, title: "يومك",           layout: .phone(shot: MU + "01-home.png")),
    .init(tone: .paper,  title: "صفحة المصحف",    layout: .phone(shot: G + "02-mushaf.png")),
    .init(tone: .night,  title: "استوديو الآيات", layout: .phone(shot: G + "03-studio.png")),
    .init(tone: .forest, title: "مواقيت الصلاة",  layout: .phone(shot: G + "04-prayer.png")),
    .init(tone: .paper,  title: "الأذكار",         layout: .phone(shot: G + "05-adhkar.png")),
    .init(tone: .forest, title: "افهم ما تقرأ",
          layout: .stack(slices: [.init(image: G + "09-tafsir.png", from: 0.175, to: 0.773),
                                  .init(image: G + "07-hadith.png", from: 0.128, to: 0.372)])),
    .init(tone: .paper,  title: "العطاء",          layout: .phone(shot: G + "08-giving.png")),
    .init(tone: .forest, title: "معك أينما كنت",
          layout: .bento(cards: [
            .init(title: "Apple Watch", image: G + "watch-1-prayer.png", dark: true, watch: true),
            .init(title: "ودجات", image: G + "15-widget.png", focus: CGPoint(x: 0.5, y: 0.3)),
            .init(title: "Apple Wallet", image: G + "wallet-list.png", focus: CGPoint(x: 0.5, y: 0.45)),
            .init(title: "المسبحة", image: G + "06-tasbih.png", focus: CGPoint(x: 0.5, y: 0.47)),
          ])),
    .init(tone: .paper,  title: "اثنا عشر لونًا",
          layout: .fan(center: MU + "01-home.png", sides: [G + "home-rose.png", G + "home-amber.png"])),
    .init(tone: .night,  title: "بلا إعلانات", brand: true, layout: .phone(shot: MU + "10-home-dark.png")),
]
let N = pages.count

let headerTop: CGFloat = 190      // أعلى العنوان
let contentTop: CGFloat = 520     // أعلى المحتوى تحت العنوان

// MARK: - مكوّنات

// إطار هاتف مسطّح بنِسب الجهاز: حافة رفيعة، وشاشة بزوايا الجهاز، وجزيرة الشاشة. بلا ظل.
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
    }
}

// قصّ لقطة بتكبير وتركيز: zoom=1 تعني أن عرض اللقطة = عرض الإطار.
struct Crop: View {
    let img: NSImage; let w: CGFloat; let h: CGFloat; var zoom: CGFloat = 1; var focus = CGPoint(x: 0.5, y: 0.5)
    var body: some View {
        let iw = w * zoom, ih = iw * aspect(img)
        let ox = min(0, max(w - iw, w / 2 - focus.x * iw))
        let oy = min(0, max(h - ih, h / 2 - focus.y * ih))
        Image(nsImage: img).resizable().interpolation(.high).frame(width: iw, height: ih)
            .offset(x: ox, y: oy)
            .frame(width: w, height: h, alignment: .topLeading).clipped()
            .environment(\.layoutDirection, .leftToRight)
    }
}

struct Header: View {
    let s: PageSpec
    var body: some View {
        let t = s.tone
        VStack(alignment: .leading, spacing: 34) {
            if s.brand, let icon = NSImage(contentsOfFile: "\(root)/Athar/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png") {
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
    var top: CGFloat { s.brand ? contentTop + 120 : contentTop }
    var body: some View {
        ZStack(alignment: .topLeading) {
            s.tone.bg
            content.frame(width: W, height: H, alignment: .topLeading)
            Header(s: s).frame(width: W, alignment: .top).padding(.top, s.brand ? headerTop - 40 : headerTop)
        }
        .frame(width: W, height: H).clipped()
    }

    @ViewBuilder var content: some View {
        let t = s.tone
        switch s.layout {
        case let .phone(path):
            if let img = shot(path) {
                let width: CGFloat = 1040
                Phone(img: img, width: width, tone: t).position(x: W / 2, y: top + width * aspect(img) / 2)
            }

        case let .stack(slices):
            let w = W - M * 2
            VStack(spacing: 32) {
                ForEach(Array(slices.enumerated()), id: \.offset) { _, sl in
                    if let img = shot(sl.image) {
                        let full = w * aspect(img)
                        Image(nsImage: img).resizable().interpolation(.high).frame(width: w, height: full)
                            .offset(y: -sl.from * full)
                            .frame(width: w, height: (sl.to - sl.from) * full, alignment: .top).clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
                    }
                }
            }
            .frame(width: W, height: H - top, alignment: .top).padding(.top, top)

        case let .bento(cards):
            Bento(tone: t, cards: cards).position(x: W / 2, y: top + Bento.height / 2)

        case let .fan(center, sides):
            let cw: CGFloat = 860, sw: CGFloat = 760
            ZStack {
                ForEach(Array(sides.enumerated()), id: \.offset) { k, p in
                    if let img = shot(p) {
                        let dir: CGFloat = k == 0 ? 1 : -1           // الأول يمينًا (RTL)
                        Phone(img: img, width: sw, tone: t)
                            .rotationEffect(.degrees(Double(6 * dir)))
                            .position(x: W / 2 + dir * 380, y: top + 300 + sw * aspect(img) / 2)
                    }
                }
                if let img = shot(center) {
                    Phone(img: img, width: cw, tone: t).position(x: W / 2, y: top + 100 + cw * aspect(img) / 2)
                }
            }
            .frame(width: W, height: H)
        }
    }
}

// MARK: - شبكة «معك أينما كنت»

struct Tile: View {
    let c: Card; let w: CGFloat; let h: CGFloat
    var body: some View {
        let fill = c.dark ? Tone.night.bg : rgb(0xFFFDF8)
        let ink = c.dark ? Tone.night.ink : Tone.paper.ink
        let textH: CGFloat = 150, inset: CGFloat = 28
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 56, style: .continuous).fill(fill)
            if let img = shot(c.image) {
                if c.watch {
                    let sw: CGFloat = 340, sh = sw * aspect(img)
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(rgb(0x2A2E2C)).frame(width: 16, height: 70).offset(x: (sw + 40) / 2 + 4, y: -sh * 0.16)
                        RoundedRectangle(cornerRadius: 94, style: .continuous).fill(rgb(0x1A1D1C)).frame(width: sw + 40, height: sh + 40)
                            .overlay(RoundedRectangle(cornerRadius: 94, style: .continuous).strokeBorder(rgb(0x424A45), lineWidth: 2.5))
                        Image(nsImage: img).resizable().interpolation(.high).frame(width: sw, height: sh)
                            .clipShape(RoundedRectangle(cornerRadius: 76, style: .continuous))
                    }
                    .frame(width: w, height: h - textH).environment(\.layoutDirection, .leftToRight)
                } else {
                    Crop(img: img, w: w - inset * 2, h: h - textH - inset, zoom: c.zoom, focus: c.focus)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .padding(.top, inset)
                }
            }
            Text(c.title).font(th(c.title.first?.isASCII == true ? 50 : 56, "Bold")).foregroundStyle(ink).lineLimit(1)
                .padding(.horizontal, 44).padding(.bottom, 44)
                .frame(width: w, height: h, alignment: .bottomLeading)
        }
        .frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
    }
}

// أربع بطاقات متساوية في صفّين. ترتيب RTL: الأولى أعلى اليمين.
struct Bento: View {
    static let tileH: CGFloat = 1000, gap: CGFloat = 28
    static var height: CGFloat { tileH * 2 + gap }
    let tone: Tone; let cards: [Card]
    var body: some View {
        let cw = (W - M * 2 - Self.gap) / 2
        VStack(spacing: Self.gap) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<2, id: \.self) { col in
                        let k = row * 2 + col
                        if cards.indices.contains(k) { Tile(c: cards[k], w: cw, h: Self.tileH) }
                    }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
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
    // شريط معاينة: الصفحات متجاورة كما في المتجر (الأولى يمينًا)، بربع الحجم (330 بكسل لكلٍّ).
    if rendered.count > 1 {
        let tw = 330, th = Int((CGFloat(tw) * H / W).rounded())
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
