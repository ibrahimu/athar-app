import SwiftUI
import AppKit
import CoreText

// صور المتجر لأثر 2.0 على iPad 13" (2064×2752) وiPhone Duo (2007×2853) — اللغة البصرية نفسها
// لصور iPhone في render-store-art-2.0.swift: لون مسطّح واحد، وعنوان «ثمانية» في سطرين، وجهاز ينزل
// تحت حافة الصفحة. شغّله من جذر المستودع:
//   DEVICE=ipad swift store/render-store-art-2.0-wide.swift   → store_final/2.0/art-ipad
//   DEVICE=duo  swift store/render-store-art-2.0-wide.swift   → store_final/2.0/art-duo
//   SHOTS_IPAD=<مجلد لقطات iPad>   OUT=<مجلد إخراج بديل>   PAGES=1,2  (اختياري)
// لقطات iPad في store_final/2.0/ipad. وصفحات Duo تُبنى من لقطات iPhone الحقيقية نفسها، هاتفين في كل صفحة.

let root = FileManager.default.currentDirectoryPath
let env = ProcessInfo.processInfo.environment
let isPad = (env["DEVICE"] ?? "ipad") == "ipad"
let shotsDir: String? = nil
let outDir = env["OUT"] ?? "\(root)/store_final/2.0/\(isPad ? "art-ipad" : "art-duo")"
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

let W: CGFloat = isPad ? 2064 : 2007, H: CGFloat = isPad ? 2752 : 2853
let K: CGFloat = 1.3                               // مقياس الخط والهوامش نسبةً إلى صفحة iPhone
let M: CGFloat = 104 * K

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

// كلها من جدول الطابع الأخضر في التطبيق (AppTheme.green): المميّز 1F6B4F، والورق F7F4EC، والحبر 14201B،
// وليل التطبيق 0E1512، والذهبي للزخرفة. فالصورة واللقطة التي فيها من أسرة واحدة.
// لونان مميّزان لا ثالث لهما: الذهبي على الداكن، وأخضر المصحف على الورق.
enum Tone {
    case forest, paper, night
    var bg: Color { switch self { case .forest: rgb(0x195B43); case .paper: rgb(0xF2EDE0); case .night: rgb(0x0D1411) } }
    var ink: Color { switch self { case .forest: rgb(0xFAF7EF); case .paper: rgb(0x14201B); case .night: rgb(0xEDF2EF) } }
    var accent: Color { switch self { case .forest: rgb(0xE9CB84); case .paper: rgb(0x1F6B4F); case .night: rgb(0xE9CB84) } }
    /// ظلّ الهاتف من لون الصفحة نفسها لا أسود: الأسود يعكّر الأخضر ويبدو لصقًا على الورق.
    var shadow: Color { switch self { case .forest: rgb(0x08261B).opacity(0.42); case .paper: rgb(0x5A4E30).opacity(0.18); case .night: Color.black.opacity(0.45) } }
    var rim: Color { switch self { case .forest: rgb(0x4F5A54); case .paper: rgb(0x8E938F); case .night: rgb(0x424A45) } }
    var isDark: Bool { self != .paper }
}

// MARK: - البيانات

/// شريحة أفقية من لقطة: من `from` إلى `to` من ارتفاع الشاشة، تُقصّ عند فراغٍ بين المكوّنات لا في وسط سطر.
struct Slice { let image: String; let from: CGFloat; let to: CGFloat }
struct Card { let title: String; let note: String; let image: String; var zoom: CGFloat = 1; var focus = CGPoint(x: 0.5, y: 0.3); var dark = false; var watch = false }


enum Layout {
    case pad(shot: String, width: CGFloat)                     // iPad واحد في الوسط ينزل تحت الحافة
    case pair(String, String, width: CGFloat)                  // هاتفان متجاوران، الثاني أنزل قليلًا
    case phone(shot: String, width: CGFloat)
    case bento(cards: [Card])
}

struct PageSpec {
    let tone: Tone
    var label: String? = nil
    let lines: [String]
    let sub: String
    var fact: String? = nil
    var brand = false
    let layout: Layout
}

let NEW = "جديد في 2.0"
let P = "store_final/2.0/"
let I = "store_final/2.0/ipad/"
let top: CGFloat = 1170

let padPages: [PageSpec] = [
    .init(tone: .forest, lines: ["قرآنك وأذكارك", "وصلاتك"], sub: "في تطبيق واحد، من الفجر إلى الليل",
          layout: .pad(shot: I + "01-home.png", width: 1640)),
    .init(tone: .paper, label: NEW, lines: ["المصحف", "كما تعرفه"], sub: "مصحف المدينة صفحةً بصفحة",
          layout: .pad(shot: I + "02-madinah-page.png", width: 1640)),
    .init(tone: .forest, label: NEW, lines: ["التفسير", "بجانب الصفحة"], sub: "الصفحة وتفسيرها معًا على الشاشة الكبيرة",
          layout: .pad(shot: I + "03-mushaf-tafsir.png", width: 1640)),
    .init(tone: .paper, label: NEW, lines: ["اقرأ", "بلا تعب"], sub: "خط كبير يتحرك وحده بالسرعة التي تختارها",
          layout: .pad(shot: I + "04-comfort.png", width: 1640)),
    .init(tone: .forest, lines: ["الصلاة", "في وقتها"], sub: "وإذا وصلت مدينة أخرى رحّب بك بمواقيتها",
          layout: .pad(shot: I + "05-prayer.png", width: 1640)),
    .init(tone: .paper, label: NEW, lines: ["باب خير", "كل يوم"], sub: "يدلّك عليه أثر عبر منصات التبرع الرسمية", fact: "أثر لا يجمع التبرعات",
          layout: .pad(shot: I + "07-giving.png", width: 1640)),
    .init(tone: .forest, lines: ["أذكارك", "في وقتها"], sub: "الصباح والمساء والنوم وبعد الصلاة",
          layout: .pad(shot: I + "06-dhikr.png", width: 1640)),
    .init(tone: .night, lines: ["بلا إعلانات", "ولا حسابات"], sub: "نزّله وابدأ من أول دقيقة", brand: true,
          layout: .pad(shot: I + "08-home-dark.png", width: 1640)),
]

let duoPages: [PageSpec] = [
    .init(tone: .forest, lines: ["قرآنك وأذكارك", "وصلاتك"], sub: "في تطبيق واحد، من الفجر إلى الليل",
          layout: .pair(P + "01-home.png", P + "07-prayer.png", width: 760)),
    .init(tone: .paper, label: NEW, lines: ["المصحف", "كما تعرفه"], sub: "صفحة المدينة، أو خط كبير يتحرك وحده",
          layout: .pair(P + "02-madinah-page.png", P + "03-comfort.png", width: 760)),
    .init(tone: .night, label: NEW, lines: ["آيةٌ", "على صورتك"], sub: "بخط المصحف، صورةً أو مقطعًا تصحبه التلاوة",
          layout: .pair(P + "04-studio.png", P + "05-studio-motion.png", width: 760)),
    .init(tone: .paper, label: NEW, lines: ["باب خير", "كل يوم"], sub: "يدلّك عليه أثر عبر منصات التبرع الرسمية", fact: "أثر لا يجمع التبرعات",
          layout: .phone(shot: P + "06-giving.png", width: 880)),
    .init(tone: .forest, lines: ["افهم", "ما تقرأ"], sub: "تفسير لكل آية، وحديث كل يوم",
          layout: .pair(P + "10-tafsir.png", P + "11-hadith.png", width: 760)),
    .init(tone: .paper, lines: ["أذكارك", "في وقتها"], sub: "الصباح والمساء والنوم وبعد الصلاة",
          layout: .pair(P + "09-dhikr.png", P + "08-adhkar.png", width: 760)),
    .init(tone: .forest, lines: ["معك", "أينما كنت"], sub: "على الشاشة الرئيسية، وفي ساعتك، وفي محفظتك",
          layout: .bento(cards: [
            .init(title: "Apple Watch", note: "الصلاة القادمة والمسبحة", image: P + "watch-1-prayer.png", dark: true, watch: true),
            .init(title: "ودجات", note: "للرئيسية وشاشة القفل", image: P + "15-widget.png", zoom: 1.0, focus: CGPoint(x: 0.5, y: 0.3)),
            .init(title: "Apple Wallet", note: "آياتك وأذكارك بطاقات", image: P + "wallet-list.png", zoom: 1.0, focus: CGPoint(x: 0.5, y: 0.45)),
            .init(title: "المسبحة", note: "تسبيحك بلمسة، وعدّك محفوظ", image: P + "14-tasbih.png", zoom: 1.0, focus: CGPoint(x: 0.5, y: 0.47)),
          ])),
    .init(tone: .night, lines: ["بلا إعلانات", "ولا حسابات"], sub: "نزّله وابدأ من أول دقيقة", brand: true,
          layout: .pair(P + "13-home-dark.png", P + "13-prayer-dark.png", width: 760)),
]
let pages = isPad ? padPages : duoPages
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

// إطار iPad مسطّح: حافة متساوية من كل الجهات، وزوايا الجهاز، بلا جزيرة.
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
        .shadow(color: tone.shadow, radius: 56, y: 30)
    }
}

struct Header: View {
    let s: PageSpec
    var body: some View {
        let t = s.tone
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                if s.brand, let icon = NSImage(contentsOfFile: "\(root)/Athar/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png") {
                    HStack(spacing: 26 * K) {
                        Image(nsImage: icon).resizable().interpolation(.high).frame(width: 104 * K, height: 104 * K)
                            .clipShape(RoundedRectangle(cornerRadius: 24 * K, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 24 * K, style: .continuous).strokeBorder(t.ink.opacity(0.35), lineWidth: 2))
                        Text("أثر").font(th(64 * K, "Bold")).foregroundStyle(t.ink)
                    }
                } else if let l = s.label {
                    HStack(spacing: 16 * K) {
                        Circle().fill(t.accent).frame(width: 18 * K, height: 18 * K)
                        Text(l).font(th(54 * K, "Bold")).foregroundStyle(t.accent)
                    }
                }
            }
            .frame(width: W - M * 2, height: 104 * K)
            VStack(alignment: .leading, spacing: -34 * K) {
                ForEach(Array(s.lines.enumerated()), id: \.offset) { k, line in
                    Text(line).font(th(178 * K, "Bold")).foregroundStyle(k == s.lines.count - 1 ? t.accent : t.ink)
                        .lineLimit(1).fixedSize()
                }
            }
            .padding(.top, 50 * K)
            Text(s.sub).font(th(57 * K, "Medium")).foregroundStyle(t.ink.opacity(0.88))
                .lineLimit(2).multilineTextAlignment(.leading).padding(.top, 40 * K)
            if let f = s.fact {
                Text(f).font(th(46 * K, "Medium")).foregroundStyle(t.ink.opacity(0.72)).padding(.top, 14 * K)
            }
        }
        .frame(width: W - M * 2, alignment: .topLeading)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - الصفحة

struct PageView: View {
    let i: Int
    var s: PageSpec { pages[i] }
    var body: some View {
        ZStack(alignment: .topLeading) {
            s.tone.bg
            content.frame(width: W, height: H, alignment: .topLeading)
            Header(s: s).frame(width: W, alignment: .top).padding(.top, 110 * K)
        }
        .frame(width: W, height: H).clipped()
    }

    @ViewBuilder var content: some View {
        let t = s.tone
        let y0 = top + (s.fact == nil ? 0 : 70)
        switch s.layout {
        case let .pad(path, width):
            if let img = shot(path) {
                Pad(img: img, width: width, tone: t).position(x: W / 2, y: y0 + width * aspect(img) / 2)
            }
        case let .phone(path, width):
            if let img = shot(path) {
                Phone(img: img, width: width, tone: t).position(x: W / 2, y: y0 + width * aspect(img) / 2)
            }
        case let .pair(a, b, width):
            // RTL: الأولى يمينًا وأعلى، والثانية يسارًا أنزل قليلًا.
            let gap: CGFloat = 120
            if let ia = shot(a), let ib = shot(b) {
                Phone(img: ia, width: width, tone: t).position(x: W / 2 + (width + gap) / 2, y: y0 + width * aspect(ia) / 2)
                Phone(img: ib, width: width, tone: t).position(x: W / 2 - (width + gap) / 2, y: y0 + 170 + width * aspect(ib) / 2)
            }
        case let .bento(cards):
            Bento(tone: t, cards: cards).position(x: W / 2, y: y0 + Bento.height / 2)
        }
    }
}

// MARK: - شبكة «معك أينما كنت»

struct Tile: View {
    let c: Card; let w: CGFloat; let h: CGFloat
    var body: some View {
        let fill = c.dark ? Tone.night.bg : rgb(0xFFFDF8)
        let ink = c.dark ? Tone.night.ink : Tone.paper.ink
        let textH: CGFloat = 196, inset: CGFloat = 28
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 56, style: .continuous).fill(fill)
            if let img = shot(c.image) {
                if c.watch {
                    // الساعة بهيكلها: شاشة اللقطة داخل إطار داكن وتاج جانبي.
                    let sw: CGFloat = 330, sh = sw * aspect(img)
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
            VStack(alignment: .leading, spacing: 6) {
                // اللاتيني في هذا الخط أعلى قامةً من العربي عند الحجم نفسه، فيُصغَّر ليستويا.
                Text(c.title).font(th(c.title.first?.isASCII == true ? 46 : 52, "Bold")).foregroundStyle(ink).lineLimit(1)
                Text(c.note).font(th(37, "Medium")).foregroundStyle(ink.opacity(0.78)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 40).padding(.bottom, 38)
            .frame(width: w, height: h, alignment: .bottomLeading)
        }
        .frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
    }
}

struct Bento: View {
    static let tileH: CGFloat = 790, gap: CGFloat = 32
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
