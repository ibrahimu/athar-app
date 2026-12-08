import SwiftUI
import AppKit
import CoreText

// «خيط اليوم» — صور المتجر لأثر 2.0 كبانوراما واحدة متصلة (iPhone 6.9"، 1320×2868).
// شغّله من جذر المستودع:  swift store/render-store-art-2.0.swift
//   اللقطات الخام في store_final/2.0، والصور النهائية تُكتب في store_final/2.0/art.
//   SHOTS=<مجلد لقطات بديل>   OUT=<مجلد إخراج بديل>   PAGES=1,2,9  (اختياري: صفحات بعينها)
//
// الفكرة: الصور العشر شريحة واحدة تُقرأ من اليمين إلى اليسار كما يعرضها متجر العربية،
// ولون الخلفية يمشي مع يوم المسلم من الفجر إلى الليل، وخيط ذهبي واحد يعبر الصفحات بلا انقطاع،
// وهاتفٌ يجلس على حدّ صفحتين. كل صفحة وحدها: عنوان قصير بفائدة واحدة، وتخطيط يتغيّر إيقاعه.

let root = FileManager.default.currentDirectoryPath
let env = ProcessInfo.processInfo.environment
let shotsDir = env["SHOTS"]                      // إن وُجد: كل لقطة تُطلب باسم ملفها فقط من هذا المجلد
let outDir = env["OUT"] ?? "\(root)/store_final/2.0/art"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
for f in ["NotoNaskhArabic-Bold", "NotoNaskhArabic-Regular", "NotoNaskhArabic-Medium"] {
    CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "\(root)/Athar/Resources/Fonts/\(f).ttf") as CFURL, .process, nil)
}

let W: CGFloat = 1320, H: CGFloat = 2868

func shot(_ path: String) -> NSImage? {
    let p = shotsDir.map { "\($0)/\(URL(fileURLWithPath: path).lastPathComponent)" } ?? "\(root)/\(path)"
    return NSImage(contentsOfFile: p)
}
func aspect(_ img: NSImage) -> CGFloat {           // الارتفاع ÷ العرض بالبكسل
    guard let r = img.representations.first, r.pixelsWide > 0 else { return img.size.height / img.size.width }
    return CGFloat(r.pixelsHigh) / CGFloat(r.pixelsWide)
}

// MARK: - البيانات

struct Chip { let icon: String; let text: String }
struct Card { let icon: String; let title: String; var note: String? = nil; var image: String? = nil; var focusY: CGFloat = 0.3; var span: Int = 1 }

enum Layout {
    case hero(shot: String, chips: [Chip], footer: [String])               // هاتف كامل تحيط به أبواب التطبيق
    case loupe(shot: String, lens: CGPoint, facts: [Chip])                 // شاشة مكبّرة تنزف من الأسفل وعدسة (موضعها على الصفحة) تكبّر ما تحتها
    case tilted(shot: String, angle: Double, chips: [Chip])                // هاتف مائل وكلمات على جانبه
    case pair(back: String, front: String, chips: [Chip])                  // هاتفان متراكبان
    case single(shot: String, x: CGFloat, chips: [Chip])                   // هاتف واحد بموضع أفقي (يترك مكانًا لهاتف الحدّ)
    case full(shot: String, chips: [Chip])                                 // هاتف كامل في الوسط: صفحة المصحف تُرى كلها بلا قصّ
    case split(shots: [String], labels: [String])                          // شاشتان مقصوصتان كبطاقتين طويلتين
    case bento(cards: [Card])                                              // شبكة بطاقات صغيرة
    case closing(shot: String, chips: [Chip])                              // خاتمة الليل: الهلال وما يطمئن المستخدم
}

struct PageSpec { let kicker: String?; let headline: String; let sub: String; let layout: Layout }

// هاتفٌ يجلس على الحدّ بين صفحتين: after = رقم الصفحة (من 0) التي يبدأ بعد حافتها اليسرى.
struct SeamPhone { let shot: String; let after: Int; let shift: CGFloat; let width: CGFloat; let top: CGFloat; let angle: Double }

// ألوان حواف الصفحات: N+1 لونًا، الصفحة i تتدرج من edges[i] (يمينها) إلى edges[i+1] (يسارها) — فتلتقي الحواف بلا خط.
// مسار اليوم يُروى بالإضاءة لا بالصبغة: كحليّ ما قبل الفجر، فأخضر المصحف يُضيء حتى الظهر، ثم يعود إلى كحليّ الليل.
// كانت الحواف تمرّ بالزيتوني فالبنّي فالصدئ لتحكي العصر والمغرب — والدافئ إذا أُعتم صار طينًا، وما بين
// الأخضر والبنّي عَكَرٌ لا لون. فبقيت الصبغات في أسرة واحدة باردة (كحلي ← فيروزي ← أخضر ← فيروزي ← كحلي)،
// وهي أسرة الأيقونة نفسها؛ والذهب للخيط وحده.
func rgb(_ h: UInt32) -> Color { Color(red: Double((h >> 16) & 255) / 255, green: Double((h >> 8) & 255) / 255, blue: Double(h & 255) / 255) }
let edges: [Color] = [0x10233F, 0x0F3D44, 0x0E4A3D, 0x14573F, 0x1A6148, 0x165A45, 0x0F4E44, 0x0E4048, 0x11314C, 0x16244E, 0x121735].map(rgb)
let gold = rgb(0xE8C77A)

let NEW = "جديد في 2.0"
let P = "store_final/2.0/"

let pages: [PageSpec] = [
    .init(kicker: nil, headline: "قرآنك وأذكارك وصلاتك", sub: "في تطبيق واحد، من الفجر إلى الليل",
          layout: .hero(shot: P + "01-home.png",
                        chips: [.init(icon: "book.closed.fill", text: "المصحف"), .init(icon: "sun.horizon.fill", text: "الأذكار"),
                                .init(icon: "clock.fill", text: "المواقيت"), .init(icon: "text.book.closed.fill", text: "التفسير"),
                                .init(icon: "quote.opening", text: "الحديث"), .init(icon: "applewatch", text: "الساعة")],
                        footer: ["بلا إعلانات", "بلا حسابات", "عربي بالكامل"])),
    .init(kicker: NEW, headline: "المصحف كما تعرفه", sub: "مصحف المدينة صفحةً بصفحة",
          layout: .full(shot: P + "02-madinah-page.png",
                        chips: [.init(icon: "doc.text.fill", text: "604 صفحات"), .init(icon: "line.3.horizontal", text: "15 سطرًا"),
                                .init(icon: "seal.fill", text: "خط مجمع الملك فهد")])),
    .init(kicker: NEW, headline: "اقرأ بلا تعب", sub: "خط كبير يتحرك وحده بالسرعة التي تختارها",
          layout: .single(shot: P + "03-comfort.png", x: 0.5,
                          chips: [.init(icon: "textformat.size", text: "خط كبير"), .init(icon: "play.fill", text: "يتحرك وحده"),
                                  .init(icon: "figure.and.child.holdinghands", text: "لكبار السن")])),
    .init(kicker: NEW, headline: "آيةٌ على صورتك", sub: "بخط المصحف، صورةً أو مقطعًا تصحبه التلاوة",
          layout: .pair(back: P + "05-studio-motion.png", front: P + "04-studio.png",
                        chips: [.init(icon: "photo.fill", text: "صورتك أو خلفية جاهزة"), .init(icon: "waveform", text: "مقطع مع التلاوة"),
                                .init(icon: "square.and.arrow.up.fill", text: "شاركها")])),
    .init(kicker: NEW, headline: "باب خير كل يوم", sub: "يدلّك عليه أثر عبر منصات التبرع الرسمية",
          layout: .single(shot: P + "06-giving.png", x: 0.5,
                          chips: [.init(icon: "heart.fill", text: "منصات رسمية"), .init(icon: "bell.fill", text: "تذكير هادئ اختياري"),
                                  .init(icon: "lock.shield.fill", text: "أثر لا يجمع التبرعات")])),
    .init(kicker: nil, headline: "الصلاة في وقتها", sub: "وإذا وصلت مدينة أخرى رحّب بك بمواقيتها",
          layout: .single(shot: P + "07-prayer.png", x: 0.67,
                          chips: [.init(icon: "bell.badge.fill", text: "تنبيه لكل صلاة"), .init(icon: "building.2.fill", text: "أسماء المدن بالعربية")])),
    .init(kicker: nil, headline: "أذكارك في وقتها", sub: "الصباح والمساء والنوم وبعد الصلاة",
          layout: .single(shot: P + "09-dhikr.png", x: 0.33, chips: [.init(icon: "sunrise.fill", text: "الصباح"), .init(icon: "moon.stars.fill", text: "المساء"), .init(icon: "bed.double.fill", text: "النوم")])),
    .init(kicker: nil, headline: "افهم ما تقرأ", sub: "تفسير لكل آية، وحديث كل يوم",
          layout: .split(shots: [P + "10-tafsir.png", P + "11-hadith.png"], labels: ["التفسير", "الحديث"])),
    .init(kicker: nil, headline: "معك أينما كنت", sub: "على الشاشة الرئيسية، وفي ساعتك، وفي محفظتك",
          layout: .bento(cards: [
            .init(icon: "applewatch", title: "Apple Watch", note: "الصلاة القادمة والمسبحة", image: P + "watch-1-prayer.png", focusY: 0.42),
            .init(icon: "square.grid.2x2.fill", title: "ودجات", note: "للرئيسية وشاشة القفل"),
            .init(icon: "location.north.line.fill", title: "القبلة", note: "بوصلة حيّة"),
            .init(icon: "wallet.pass.fill", title: "Apple Wallet", note: "آياتك وأذكارك بطاقات", image: P + "wallet-list.png", focusY: 0.45),
            .init(icon: "circle.hexagongrid.fill", title: "المسبحة", note: "تسبيحك بلمسة، وعدّك محفوظ", image: P + "14-tasbih.png", focusY: 0.47),
            .init(icon: "paintpalette.fill", title: "12 طابعًا", note: "فاتح وداكن", image: P + "12-appearance.png", focusY: 0.30, span: 2),
          ])),
    .init(kicker: nil, headline: "بلا إعلانات ولا حسابات", sub: "نزّله وابدأ من أول دقيقة",
          layout: .closing(shot: P + "13-prayer-dark.png",
                           chips: [.init(icon: "nosign", text: "بلا إعلانات"), .init(icon: "person.crop.circle.badge.xmark", text: "بلا حسابات"),
                                   .init(icon: "circle.lefthalf.filled", text: "فاتح وداكن")])),
]

let seams: [SeamPhone] = [
    // بين «الصلاة» و«الأذكار»: قائمة الأذكار تجلس على الحدّ (بلا نصٍّ مقدّس فيها، فتحتمل الإمالة).
    .init(shot: P + "08-adhkar.png", after: 5, shift: 0, width: 640, top: 1420, angle: 5),
]

let N = pages.count
func pageOrigin(_ i: Int) -> CGFloat { CGFloat(N - 1 - i) * W }   // الصفحة الأولى أقصى اليمين
// الخيط الذهبي: منحنى واحد بإحداثيات البانوراما (gx)، ومنه تُحسب مواضع «الخرز» على كل صفحة.
func threadY(_ gx: CGFloat, base: CGFloat = 905, amp: CGFloat = 70) -> CGFloat { base + amp * sin(gx / (W * 1.35) * .pi * 2 + 0.6) }

// MARK: - الخلفية المتصلة

struct Backdrop: View {
    let i: Int
    var body: some View {
        let ox = pageOrigin(i)
        ZStack {
            LinearGradient(colors: [edges[i], edges[i + 1]], startPoint: .trailing, endPoint: .leading)
            // ظلّ علوي وسفلي ثابت لكل الصفحات (لا يكسر الاتصال)
            LinearGradient(colors: [.black.opacity(0.25), .clear, .clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
            Canvas { ctx, size in
                // نقش النجمة الثمانية على شبكة عالمية، فيتصل عبر الحدود
                let step: CGFloat = 264
                let first = (ox / step).rounded(.down) * step
                var gx = first
                while gx < ox + W + step {
                    var gy: CGFloat = step / 2
                    while gy < H + step {
                        let c = CGPoint(x: gx - ox, y: gy)
                        for rot in [0.0, Double.pi / 4] {
                            var p = Path()
                            p.addRect(CGRect(x: -46, y: -46, width: 92, height: 92))
                            ctx.stroke(p.applying(CGAffineTransform(rotationAngle: rot)).applying(CGAffineTransform(translationX: c.x, y: c.y)),
                                       with: .color(.white.opacity(0.035)), lineWidth: 2)
                        }
                        gy += step
                    }
                    gx += step
                }
                // الخيط الذهبي: منحنى واحد عبر البانوراما كلها
                func y(_ g: CGFloat, _ base: CGFloat, _ amp: CGFloat) -> CGFloat { threadY(g, base: base, amp: amp) }
                for (base, amp, wdt, op) in [(CGFloat(905), CGFloat(70), CGFloat(5), 0.9), (960, 92, 2, 0.35), (1010, 60, 1.5, 0.2)] {
                    var p = Path()
                    var x: CGFloat = -10
                    p.move(to: CGPoint(x: x, y: y(ox + x, base, amp)))
                    while x <= W + 10 { x += 8; p.addLine(to: CGPoint(x: x, y: y(ox + x, base, amp))) }
                    ctx.stroke(p, with: .color(gold.opacity(op)), lineWidth: wdt)
                }
            }
        }
        .frame(width: W, height: H)
    }
}

// MARK: - مكوّنات

struct Phone: View {
    let img: NSImage; let width: CGFloat
    var body: some View {
        let h = width * aspect(img)
        let bezel = width * 0.035
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.16, style: .continuous).fill(Color(white: 0.06))
                .overlay(RoundedRectangle(cornerRadius: width * 0.16, style: .continuous).stroke(Color(white: 0.42), lineWidth: 4))
                .frame(width: width + bezel * 2, height: h + bezel * 2)
            Image(nsImage: img).resizable().frame(width: width, height: h)
                .clipShape(RoundedRectangle(cornerRadius: width * 0.13, style: .continuous))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.5), radius: 60, y: 34)
    }
}

// قصّ لقطة بتكبير وتركيز: zoom=1 تعني أن عرض اللقطة = عرض الإطار.
struct Crop: View {
    let img: NSImage; let w: CGFloat; let h: CGFloat; var zoom: CGFloat = 1; var focus = CGPoint(x: 0.5, y: 0.5)
    var body: some View {
        let iw = w * zoom, ih = iw * aspect(img)
        let ox = min(0, max(w - iw, w / 2 - focus.x * iw))
        let oy = min(0, max(h - ih, h / 2 - focus.y * ih))
        Image(nsImage: img).resizable().frame(width: iw, height: ih)
            .offset(x: ox, y: oy)
            .frame(width: w, height: h, alignment: .topLeading).clipped()
    }
}

struct ChipView: View {
    let c: Chip; var size: CGFloat = 40; var solid = false
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: c.icon).font(.system(size: size * 0.85, weight: .semibold)).foregroundStyle(solid ? Color(white: 0.1) : gold)
            Text(c.text).font(.custom("NotoNaskhArabic-Bold", size: size)).foregroundStyle(solid ? Color(white: 0.1) : .white)
                .fixedSize().padding(.vertical, 4)
        }
        .padding(.horizontal, size * 0.85).padding(.vertical, size * 0.32)
        .background(Capsule().fill(solid ? gold : Color.black.opacity(0.32)))
        .overlay(Capsule().stroke(solid ? .clear : gold.opacity(0.45), lineWidth: 2.5))
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// خرز على الخيط: كل شارة تجلس على المنحنى في موضعها، الأولى يمينًا.
struct Beads: View {
    let i: Int; let chips: [Chip]; var size: CGFloat = 42
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<chips.count, id: \.self) { k in
                let x = W - (W - 60) * (CGFloat(k) + 0.5) / CGFloat(chips.count) - 30
                ChipView(c: chips[k], size: size).position(x: x, y: threadY(pageOrigin(i) + x))
            }
        }
        .frame(width: W, height: H, alignment: .topLeading)
    }
}

// عقد الصفحة الأولى: دائرة بأيقونة على الخيط واسم الباب تحتها.
struct Nodes: View {
    let i: Int; let chips: [Chip]
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<chips.count, id: \.self) { k in
                let x = W - (W - 40) * (CGFloat(k) + 0.5) / CGFloat(chips.count) - 20
                VStack(spacing: 8) {
                    Image(systemName: chips[k].icon).font(.system(size: 50, weight: .semibold)).foregroundStyle(gold)
                        .frame(width: 124, height: 124)
                        .background(Circle().fill(edges[i].mix(with: .black, by: 0.35)))
                        .overlay(Circle().stroke(gold, lineWidth: 4))
                    Text(chips[k].text).font(.custom("NotoNaskhArabic-Bold", size: 38)).foregroundStyle(.white).fixedSize()
                }
                .position(x: x, y: threadY(pageOrigin(i) + x) + 44)
            }
        }
        .frame(width: W, height: H, alignment: .topLeading)
    }
}

struct Headline: View {
    let s: PageSpec; var center = false
    var body: some View {
        VStack(alignment: center ? .center : .leading, spacing: 18) {
            if let k = s.kicker {
                Text(k).font(.custom("NotoNaskhArabic-Bold", size: 40)).foregroundStyle(Color(white: 0.1))
                    .padding(.horizontal, 30).padding(.vertical, 6).background(Capsule().fill(gold))
            }
            Text(s.headline).font(.custom("NotoNaskhArabic-Bold", size: 138)).foregroundStyle(.white)
                .lineSpacing(0).minimumScaleFactor(0.7).lineLimit(2).padding(.vertical, 10)
                .multilineTextAlignment(center ? .center : .leading)
            Text(s.sub).font(.custom("NotoNaskhArabic-Medium", size: 52)).foregroundStyle(.white.opacity(0.84))
                .lineLimit(2).multilineTextAlignment(center ? .center : .leading)
        }
        .frame(width: W - 180, alignment: center ? .center : .leading)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - الصفحة

struct PageView: View {
    let i: Int
    var s: PageSpec { pages[i] }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(i: i)
            content.frame(width: W, height: H, alignment: .topLeading)
            ForEach(Array(seams.enumerated()), id: \.offset) { _, sp in
                if sp.after == i || sp.after + 1 == i, let img = shot(sp.shot) {
                    let gx = pageOrigin(sp.after) + sp.shift          // الحافة اليسرى للصفحة after
                    Phone(img: img, width: sp.width).rotationEffect(.degrees(sp.angle))
                        .position(x: gx - pageOrigin(i), y: sp.top + sp.width * aspect(img) / 2)
                }
            }
            Headline(s: s).position(x: W / 2, y: 470)
        }
        .frame(width: W, height: H).clipped()
    }

    @ViewBuilder var content: some View {
        switch s.layout {
        case let .hero(path, chips, footer):
            if let img = shot(path) {
                Phone(img: img, width: 800).position(x: W / 2, y: 1150 + 800 * aspect(img) / 2)
            }
            Nodes(i: i, chips: chips)
            // هوية التطبيق: الأيقونة واسمه في الزاوية الفارغة مقابل العنوان
            if let icon = NSImage(contentsOfFile: "\(root)/Athar/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png") {
                VStack(spacing: 6) {
                    Image(nsImage: icon).resizable().frame(width: 170, height: 170)
                        .clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 40, style: .continuous).stroke(.white.opacity(0.25), lineWidth: 2))
                        .shadow(color: .black.opacity(0.4), radius: 24, y: 12)
                    Text("أثر").font(.custom("NotoNaskhArabic-Bold", size: 52)).foregroundStyle(gold)
                }
                .position(x: 200, y: 300)
            }
            HStack(spacing: 22) { ForEach(footer, id: \.self) { ChipView(c: .init(icon: "checkmark", text: $0), size: 42, solid: true) } }
                .environment(\.layoutDirection, .rightToLeft)
                .position(x: W / 2, y: 2700)

        case let .loupe(path, lens, facts):
            if let img = shot(path) {
                // الشاشة أعرض من الصفحة قليلًا فتنزف من الأسفل، والعدسة فوق الموضع الذي تكبّره بالضبط.
                let pw: CGFloat = 1080, top: CGFloat = 1130, cx = W / 2 + 40
                Phone(img: img, width: pw).position(x: cx, y: top + pw * aspect(img) / 2)
                let f = CGPoint(x: (lens.x - (cx - pw / 2)) / pw, y: (lens.y - top) / (pw * aspect(img)))
                ZStack {
                    Circle().fill(Color(white: 0.97))
                    Crop(img: img, w: 600, h: 600, zoom: 2.4, focus: f).clipShape(Circle())
                    Circle().stroke(gold, lineWidth: 12)
                }
                .frame(width: 600, height: 600).shadow(color: .black.opacity(0.55), radius: 40, y: 20)
                .position(lens)
            }
            Beads(i: i, chips: facts)

        case let .tilted(path, angle, chips):
            if let img = shot(path) {
                Phone(img: img, width: 900).rotationEffect(.degrees(angle)).position(x: W / 2 - 60, y: 1180 + 900 * aspect(img) / 2)
            }
            Beads(i: i, chips: chips)

        case let .pair(back, front, chips):
            // قائمان بلا إمالة: على الشاشتين آيةٌ، والآية لا تُمال.
            if let b = shot(back) { Phone(img: b, width: 620).position(x: 370, y: 1330 + 620 * aspect(b) / 2) }
            if let f = shot(front) { Phone(img: f, width: 700).position(x: 900, y: 1160 + 700 * aspect(f) / 2) }
            Beads(i: i, chips: chips, size: 36)

        case let .single(path, x, chips):
            if let img = shot(path) { Phone(img: img, width: 740).position(x: W * x, y: 1160 + 740 * aspect(img) / 2) }
            Beads(i: i, chips: chips)

        case let .full(path, chips):
            if let img = shot(path) { Phone(img: img, width: 780).position(x: W / 2, y: 1090 + 780 * aspect(img) / 2) }
            Beads(i: i, chips: chips)

        case let .split(paths, labels):
            HStack(spacing: 40) {
                ForEach(0..<paths.count, id: \.self) { k in
                    if let img = shot(paths[k]) {
                        VStack(spacing: 22) {
                            Text(labels[k]).font(.custom("NotoNaskhArabic-Bold", size: 56)).foregroundStyle(gold)
                            Crop(img: img, w: 590, h: 1640, zoom: 1.0, focus: CGPoint(x: 0.5, y: 0.42))
                                .clipShape(RoundedRectangle(cornerRadius: 60, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 60, style: .continuous).stroke(.white.opacity(0.25), lineWidth: 3))
                                .shadow(color: .black.opacity(0.45), radius: 40, y: 24)
                        }
                        .offset(y: k == 0 ? 0 : 140)
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .position(x: W / 2, y: 1080 + 960)

        case let .bento(cards):
            BentoGrid(cards: cards).position(x: W / 2, y: 1060 + 860)

        case let .closing(path, chips):
            Image(systemName: "moon.fill").font(.system(size: 190)).foregroundStyle(gold)
                .shadow(color: gold.opacity(0.6), radius: 60).position(x: 200, y: 240)
            if let img = shot(path) { Phone(img: img, width: 760).position(x: W / 2, y: 1180 + 760 * aspect(img) / 2) }
            Beads(i: i, chips: chips)
        }
    }
}

struct BentoCard: View {
    let c: Card; let w: CGFloat; let h: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 56, style: .continuous).fill(Color.black.opacity(0.28))
            // صورة البطاقة داخل إطار مستقل أعلاها، والنص تحتها على أرضية هادئة — لا نص فوق لقطة.
            if let p = c.image, let img = shot(p) {
                let wide = c.span == 2
                let iw = wide ? w * 0.5 : w - 48, ih = wide ? h - 48 : h - 250
                Crop(img: img, w: iw, h: ih, zoom: wide ? 1.15 : 1.0, focus: CGPoint(x: 0.5, y: c.focusY))
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                    .offset(x: 24, y: 24)
            }
            VStack(alignment: .leading, spacing: 2) {
                Spacer(minLength: 0)
                if c.image == nil {
                    Image(systemName: c.icon).font(.system(size: 60, weight: .semibold)).foregroundStyle(gold)
                        .frame(width: 112, height: 112).background(Circle().fill(gold.opacity(0.14))).padding(.bottom, 18)
                }
                Text(c.title).font(c.title.unicodeScalars.first.map { $0.isASCII } == true ? .system(size: 54, weight: .bold) : .custom("NotoNaskhArabic-Bold", size: 56)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                if let n = c.note { Text(n).font(.custom("NotoNaskhArabic-Medium", size: 36)).foregroundStyle(.white.opacity(0.82)).lineLimit(2) }
            }
            .padding(44).frame(width: c.span == 2 ? w * 0.45 : w, height: h, alignment: .bottomLeading)
            .environment(\.layoutDirection, .rightToLeft)
            .frame(width: w, height: h, alignment: c.span == 2 ? .bottomTrailing : .trailing)
            RoundedRectangle(cornerRadius: 56, style: .continuous).stroke(gold.opacity(0.35), lineWidth: 2.5)
        }
        .frame(width: w, height: h)
    }
}

// شبكة ثابتة: عمودان، والبطاقة ذات span 2 تأخذ صفًّا كاملًا. ترتيب RTL: الأولى يمينًا.
struct BentoGrid: View {
    let cards: [Card]
    var body: some View {
        let gap: CGFloat = 32, cw: CGFloat = (W - 140 - gap) / 2
        // بطاقة الساعة طويلة يمينًا، وبجانبها بطاقتان قصيرتان؛ ثم المحفظة طويلة يسارًا وبجانبها واحدة؛ ثم عريضة.
        VStack(spacing: gap) {
            HStack(spacing: gap) {
                BentoCard(c: cards[0], w: cw, h: 700)
                VStack(spacing: gap) { BentoCard(c: cards[1], w: cw, h: 334); BentoCard(c: cards[2], w: cw, h: 334) }
            }
            HStack(spacing: gap) {
                BentoCard(c: cards[4], w: cw, h: 560)
                BentoCard(c: cards[3], w: cw, h: 560)
            }
            BentoCard(c: cards[5], w: W - 140, h: 420)
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - الإخراج

let only = env["PAGES"].map { Set($0.split(separator: ",").compactMap { Int($0) }) }
MainActor.assumeIsolated {
    var rendered: [(Int, CGImage)] = []
    for i in 0..<N where only?.contains(i + 1) ?? true {
        let r = ImageRenderer(content: PageView(i: i).environment(\.colorScheme, .dark)); r.scale = 1
        guard let cg = r.cgImage, let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { print("render failed", i + 1); continue }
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
        if let t = strip.tiffRepresentation, let rep = NSBitmapImageRep(data: t), let d = rep.representation(using: .png, properties: [:]) {
            try? d.write(to: URL(fileURLWithPath: "\(outDir)/strip.png")); print("wrote strip.png")
        }
    }
}
