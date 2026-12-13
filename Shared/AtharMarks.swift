import SwiftUI

// MARK: - الكعبة (🕋) — مكعّب أحادي اللون بحزام (فراغ) — مبسّطة

/// ظِلّ الكعبة: مربّع بفراغ أفقيّ رفيع في ثلثه الأعلى (الحزام) — لون واحد يتلوّن.
struct KaabaShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) * 0.74
        let x = rect.midX - s/2, y = rect.midY - s/2
        var p = Path()
        p.addRect(CGRect(x: x, y: y, width: s, height: s))                    // الجسم
        p.addRect(CGRect(x: x, y: y + s*0.22, width: s, height: s*0.085))     // فراغ الحزام (even-odd)
        return p
    }
}

/// علامة الكعبة بلون واحد (للبطاقات).
struct KaabaMark: View {
    var color: Color = Theme.ink
    var body: some View {
        KaabaShape().fill(style: FillStyle(eoFill: true)).foregroundStyle(color)
    }
}

// MARK: - المسجد النبوي — قبّة على رقبة وقاعدة، يعلوها هلال

/// ظِلّ القبّة الخضراء: قاعدة عريضة، فرقبة، فقبّة مدبّبة قليلًا، فساقٌ رفيع يحمل هلالًا
/// مفتوحًا إلى أعلى. الأجزاء تُضمّ (union) فتصلح للتعبئة الزوجية الفردية كالكعبة.
struct NabawiDomeShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) * 0.92
        let cx = rect.midX
        let bottom = rect.midY + s * 0.42

        let baseW = s * 0.80, baseH = s * 0.13
        let drumW = s * 0.54, drumH = s * 0.13
        let domeW = s * 0.58, domeH = s * 0.34
        let stemW = s * 0.045, stemH = s * 0.09
        let moonD = s * 0.15

        let baseTop = bottom - baseH
        let drumTop = baseTop - drumH
        let apex = drumTop - domeH
        let moonBottom = apex - stemH

        var base = Path()
        base.addRect(CGRect(x: cx - baseW/2, y: baseTop, width: baseW, height: baseH + 0.001))
        var drum = Path()
        drum.addRect(CGRect(x: cx - drumW/2, y: drumTop, width: drumW, height: drumH + 0.5))

        var dome = Path()
        dome.move(to: CGPoint(x: cx - domeW/2, y: drumTop + 0.5))
        dome.addCurve(to: CGPoint(x: cx, y: apex),
                      control1: CGPoint(x: cx - domeW/2, y: drumTop - domeH * 0.78),
                      control2: CGPoint(x: cx - domeW * 0.16, y: apex + domeH * 0.10))
        dome.addCurve(to: CGPoint(x: cx + domeW/2, y: drumTop + 0.5),
                      control1: CGPoint(x: cx + domeW * 0.16, y: apex + domeH * 0.10),
                      control2: CGPoint(x: cx + domeW/2, y: drumTop - domeH * 0.78))
        dome.closeSubpath()

        var stem = Path()
        stem.addRect(CGRect(x: cx - stemW/2, y: moonBottom - moonD * 0.15,
                            width: stemW, height: stemH + moonD * 0.15 + domeH * 0.08))

        // هلال مفتوح إلى أعلى: دائرة تُطرح منها دائرة مزاحة إلى أعلى.
        let outer = Path(ellipseIn: CGRect(x: cx - moonD/2, y: moonBottom - moonD,
                                           width: moonD, height: moonD))
        let inner = Path(ellipseIn: CGRect(x: cx - moonD * 0.42, y: moonBottom - moonD * 1.22,
                                           width: moonD * 0.84, height: moonD * 0.84))
        let moon = outer.subtracting(inner)

        return base.union(drum).union(dome).union(stem).union(moon)
    }
}

// MARK: - سجّادة الصلاة — مستطيل طوليّ بشريطين (علويّ وسفليّ) طالعين للأطراف

/// ظِلّ سجّادة: مستطيل طوليّ بعرض موحّد، مقسوم بشريطين علويّ وسفليّ (طرفا السجّادة)
/// يفصلهما عن الجسم فراغان رفيعان. الثلاثة بنفس العرض.
struct PrayerMatShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width * 0.60
        let x = rect.midX - w/2
        let top = rect.minY + rect.height * 0.06
        let bot = rect.maxY - rect.height * 0.06
        let total = bot - top
        let barH = total * 0.14          // ارتفاع الشريطين
        let gap  = total * 0.05          // الفراغ بين الشريط والجسم
        var p = Path()
        p.addRect(CGRect(x: x, y: top, width: w, height: barH))                                   // شريط علويّ
        p.addRect(CGRect(x: x, y: top + barH + gap, width: w, height: total - 2*(barH+gap)))      // الجسم
        p.addRect(CGRect(x: x, y: bot - barH, width: w, height: barH))                            // شريط سفليّ
        return p
    }
}

// MARK: - تحويل شكل إلى أيقونة تبويب (قالب أحادي اللون يتلوّن مع الاختيار)

enum AtharIconRenderer {
    /// الرمزان المرسومان — يُبنيان مرة واحدة عند أول استعمال، فلا يومض
    /// رمز بديل (مكعّب) قبل ظهور الرمز الصحيح في الشريط.
    @MainActor static let prayerMat: Image = templateImage(PrayerMatShape())
    @MainActor static let kaaba: Image = templateImage(KaabaShape())

    @MainActor
    static func templateImage(_ shape: some Shape, size: CGFloat = 27) -> Image {
        let r = ImageRenderer(content:
            shape.fill(style: FillStyle(eoFill: true)).frame(width: size, height: size))
        r.scale = 3
        #if canImport(UIKit)
        if let ui = r.uiImage?.withRenderingMode(.alwaysTemplate) { return Image(uiImage: ui) }
        #endif
        return Image(systemName: "square")
    }
}

// MARK: - رمز التبويب الموحّد

/// رمز التبويب كما يظهر في الشريط السفلي تمامًا — تستعمله شاشة الترتيب أيضًا
/// حتى لا تختلف صورة التبويب بين المكانين (الصلاة سجّادة، والحج كعبة، لا مكعّب).
struct TabGlyph: View {
    let tab: AppTab
    var size: CGFloat = 15

    @ViewBuilder
    var body: some View {
        switch tab {
        case .prayer:
            PrayerMatShape().fill(style: FillStyle(eoFill: true))
                .frame(width: size * 1.2, height: size * 1.2)
        case .hajj:
            KaabaShape().fill(style: FillStyle(eoFill: true))
                .frame(width: size * 1.2, height: size * 1.2)
        default:
            Image(systemName: tab.icon).font(.system(size: size))
        }
    }
}
