import SwiftUI
import AppKit
import CoreText

// صورتا «Header and Search Results» في صفحة المتجر (iOS 27 فما بعد)، بلغة صور المتجر نفسها:
// لون واحد مسطّح، وعنوان بخط «ثمانية» سطره الثاني باللون المميّز، وشاشات حقيقية من التطبيق.
// شغّله من جذر المستودع:  swift store/render-store-header-2.0.swift
//   SHOTS=<مجلد لقطات بديل>   OUT=<مجلد إخراج بديل>   GUIDES=1 يرسم حدود المنطقة الآمنة للمراجعة فقط
//
// مقاسات أبل (Creative assets specifications):
//   Header          21:9  3840×1646، المنطقة الآمنة 1646×661 عند (1097, 493)
//   Search results   3:2  3840×2560، المنطقة الآمنة 2168×1030 عند (836, 765)
// ما كان خارج المنطقة الآمنة قد يُقصّ في بعض الأجهزة، فالعنوان داخلها والشاشات حولها.
// معاينة App Store Connect (ديسمبر 2026): الـHeader يُقصّ في iPhone إلى نحو x 317…3523 بارتفاعه كلّه،
// وفي iPad العرضي إلى نحو y 250…1396 بعرضه كلّه وشريط التنقل فوق وسطه؛ وصورة البحث تُعرض كاملة 3:2.

let root = FileManager.default.currentDirectoryPath
let env = ProcessInfo.processInfo.environment
let shotsDir = env["SHOTS"] ?? "\(root)/store_final/2.0"
let outDir = env["OUT"] ?? "\(root)/store_final/2.0/header"
let guides = env["GUIDES"] == "1"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

// خط «ثمانية» يُفكّ تمويهه في الذاكرة ويُسجَّل لعمر العملية — لا يُكتب ملف خط مكشوف أبدًا.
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
func rgb(_ h: UInt32) -> Color { Color(red: Double((h >> 16) & 255) / 255, green: Double((h >> 8) & 255) / 255, blue: Double(h & 255) / 255) }
func shot(_ name: String) -> NSImage {
    guard let image = NSImage(contentsOfFile: "\(shotsDir)/\(name).png") else { fatalError("missing shot: \(name)") }
    return image
}
func aspect(_ img: NSImage) -> CGFloat {
    guard let r = img.representations.first, r.pixelsWide > 0 else { return img.size.height / img.size.width }
    return CGFloat(r.pixelsHigh) / CGFloat(r.pixelsWide)
}

// ألوان صفحة «أخضر المصحف» في صور المتجر.
let forest = rgb(0x195B43), ink = rgb(0xFAF7EF), gold = rgb(0xE9CB84)
let phoneShadow = rgb(0x08261B).opacity(0.42), rim = rgb(0x4F5A54)

struct Phone: View {
    let img: NSImage; let width: CGFloat
    var body: some View {
        let h = width * aspect(img)
        let bezel = width * 0.019, screenR = width * 0.142
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: screenR + bezel, style: .continuous).fill(rgb(0x1A1D1C))
                .overlay(RoundedRectangle(cornerRadius: screenR + bezel, style: .continuous).strokeBorder(rim, lineWidth: 2.5))
                .frame(width: width + bezel * 2, height: h + bezel * 2)
            Image(nsImage: img).resizable().interpolation(.high).frame(width: width, height: h)
                .clipShape(RoundedRectangle(cornerRadius: screenR, style: .continuous))
                .padding(.top, bezel)
            Capsule().fill(.black).frame(width: width * 0.305, height: width * 0.09).padding(.top, bezel + width * 0.03)
        }
        .compositingGroup()
        .shadow(color: phoneShadow, radius: 44, y: 24)
    }
}

/// هاتف بعرضه ومركزه الأفقي وحافته العليا — ما خرج عن اللوحة يُقصّ.
struct Placed { let shot: String; let width: CGFloat; let centerX: CGFloat; let top: CGFloat }

/// عنوان في سطرين ثانيهما بالذهبي، كما في صور المتجر.
struct Headline: View {
    let lines: (String, String); let size: CGFloat; var sub: String? = nil
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: -size * 0.19) {
                Text(lines.0).font(th(size, "Bold")).foregroundStyle(ink).lineLimit(1).fixedSize()
                Text(lines.1).font(th(size, "Bold")).foregroundStyle(gold).lineLimit(1).fixedSize()
            }
            if let sub {
                Text(sub).font(th(size * 0.32, "Medium")).foregroundStyle(ink.opacity(0.88))
                    .lineLimit(1).fixedSize().padding(.top, size * 0.26)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct Canvas<Content: View>: View {
    let size: CGSize; let safe: CGRect; let phones: [Placed]; @ViewBuilder let content: () -> Content
    var body: some View {
        ZStack(alignment: .topLeading) {
            forest
            ForEach(Array(phones.enumerated()), id: \.offset) { _, p in
                let img = shot(p.shot)
                Phone(img: img, width: p.width).position(x: p.centerX, y: p.top + p.width * aspect(img) / 2)
            }
            content()
            if guides {
                Rectangle().strokeBorder(Color.red, lineWidth: 6).frame(width: safe.width, height: safe.height)
                    .position(x: safe.midX, y: safe.midY)
            }
        }
        .frame(width: size.width, height: size.height).clipped()
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Header 3840×1646

let headerSize = CGSize(width: 3840, height: 1646)
let headerSafe = CGRect(x: 1097, y: 493, width: 1646, height: 661)
// أعمدة شاشات متدرّجة الارتفاع عن يمين العنوان ويساره، خارج المنطقة الآمنة كلّها.
let headerPhones: [Placed] = {
    // العمودان الداخليان يظهران كاملين في iPhone، والخارجيان يظهر نصفهما فيه وكلّهما فيما هو أعرض.
    let w: CGFloat = 480, h = w * 2.174, gap: CGFloat = 76
    func column(_ x: CGFloat, _ first: CGFloat, _ shots: [String]) -> [Placed] {
        shots.enumerated().map { Placed(shot: $1, width: w, centerX: x, top: first + CGFloat($0) * (h + gap)) }
    }
    return column(3005, 330, ["01-home", "06-giving"])
         + column(3555, -400, ["09-dhikr", "02-madinah-page"])
         + column(835, -540, ["03-comfort", "07-prayer"])
         + column(285, 250, ["04-studio", "10-tafsir"])
}()
let header = Canvas(size: headerSize, safe: headerSafe, phones: headerPhones) {
    // اسم التطبيق وعنوان الصورة الأولى («قرآنك وأذكارك وصلاتك») يظهران تحته مباشرة، فلا يكرّرهما:
    // عبارته من السطر الفرعي للصورة الأولى نفسها.
    Headline(lines: ("من الفجر", "إلى الليل"), size: 240).position(x: headerSafe.midX, y: headerSafe.midY)
}

// MARK: - Search results 3840×2560

let searchSize = CGSize(width: 3840, height: 2560)
let searchSafe = CGRect(x: 836, y: 765, width: 2168, height: 1030)
// البطاقة صغيرة في نتائج البحث: عنوان كبير في الوسط، وشاشتان كاملتان عن جانبيه — اليوم والمصحف.
let searchPhones: [Placed] = [
    Placed(shot: "01-home", width: 730, centerX: 3405, top: 366),
    Placed(shot: "02-madinah-page", width: 730, centerX: 435, top: 606),
]
let search = Canvas(size: searchSize, safe: searchSafe, phones: searchPhones) {
    Headline(lines: ("قرآنك وأذكارك", "وصلاتك"), size: 288, sub: "في تطبيق واحد، من الفجر إلى الليل")
        .position(x: searchSafe.midX, y: searchSafe.midY)
}

// MARK: - الإخراج (PNG بلا قناة شفافية — أبل ترفضها)

@MainActor func write<V: View>(_ view: V, _ size: CGSize, _ name: String) {
    let r = ImageRenderer(content: view.environment(\.colorScheme, .light)); r.scale = 1
    guard let image = r.cgImage,
          let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                              bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fatalError("render \(name)") }
    ctx.draw(image, in: CGRect(origin: .zero, size: size))
    guard let opaque = ctx.makeImage(),
          let data = NSBitmapImageRep(cgImage: opaque).representation(using: .png, properties: [:]) else { fatalError("png \(name)") }
    try? data.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png"))
    print("wrote \(name).png")
}
MainActor.assumeIsolated {
    write(header, headerSize, "header")
    write(search, searchSize, "search")
}
