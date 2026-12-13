import SwiftUI

// MARK: - قطع قسم القرآن على «الحبر الملوّن»
//
// قطعتان صغيرتان تشترك فيهما شاشات القرآن ولا تسعهما InkList العامة:
// - `QuranHeroChip`: دائرة الأيقونة الكبيرة في صدر الحالات الفارغة والمقدّمات —
//   هي رقاقة IconChip نفسها مكبّرةً (صبغةٌ خفيفة ورمزٌ بلون القسم أو العلامة).
// - `QuranListRowSurface`: سطح صفّ قائمة النظام (List) بهيئة InkGroup — ورقٌ وحدٌّ
//   شعري ٠٫٧٥ بنصف قطر Theme، وفاصلٌ يبدأ حيث يبدأ نصّ InkRow — فتبقى «علاماتي»
//   و«تدبّراتي» بالسحب للحذف وهما من عائلة مجموعات المصحف نفسها.

/// دائرة أيقونة كبيرة مسطّحة: صبغة لون القسم (١٣٪ فاتحًا و٢٢٪ داكنًا) والرمز بلونه.
/// تتبع اختيار «موحّد/متعدّد» كسائر الرقائق. زينةٌ لا معنى: مخفيّة عن VoiceOver.
struct QuranHeroChip: View {
    let icon: String
    var tint: Color = Theme.mark
    var size: CGFloat = 72

    var body: some View {
        let c = Theme.iconTint(tint)
        Image(systemName: icon)
            .font(.system(size: size * 0.4, weight: .regular))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(c)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.chipFill(c)))
            .accessibilityHidden(true)
    }
}

/// سطح صفٍّ في قائمة النظام يرسم مع جيرانه بطاقةً واحدة كـInkGroup: الأوّل بزاويتين
/// علويّتين، والأخير بسفليّتين، وحدٌّ شعري على الجانبين بينهما، وفاصلٌ فوق كل صفٍّ
/// إلا الأوّل يبدأ من حيث يبدأ نصّ الصفّ. يُستعمل مع `.listStyle(.plain)` و
/// `.listRowSeparator(.hidden)` وحواشٍ أفقية بقدر `margin`.
struct QuranListRowSurface: View {
    var first: Bool
    var last: Bool
    /// الهامش الأفقي بين حافّة القائمة والبطاقة.
    var margin: CGFloat = Theme.gutter
    var dividerInset: CGFloat = InkRow<EmptyView>.textInset
    var radius: CGFloat = Theme.corner
    /// الألوان قيمًا لا قراءةً ساكنة في الجسم — لتُعاد صبغة السطح مع تبديل الطابع.
    var surface: Color = Theme.surface
    var hairline: Color = Theme.hairline

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: first ? radius : 0,
                                           bottomLeadingRadius: last ? radius : 0,
                                           bottomTrailingRadius: last ? radius : 0,
                                           topTrailingRadius: first ? radius : 0,
                                           style: .circular)
        ZStack(alignment: .top) {
            shape.fill(surface)
            RowEdge(first: first, last: last, radius: radius)
                .stroke(hairline, lineWidth: 0.75)
            if !first {
                Rectangle()
                    .fill(hairline)
                    .frame(height: 0.7)
                    .padding(.leading, dividerInset)
            }
        }
        .padding(.horizontal, margin)
        .accessibilityHidden(true)
    }

    /// حدود الصفّ المفتوحة: الجانبان دائمًا، والأعلى للأوّل، والأسفل للأخير.
    private struct RowEdge: Shape {
        let first: Bool
        let last: Bool
        let radius: CGFloat

        func path(in full: CGRect) -> Path {
            let rect = full.insetBy(dx: 0.375, dy: 0.375)
            let r = min(radius, rect.height / 2, rect.width / 2)
            var p = Path()
            // الجانب الأيسر نزولًا، ثم الأسفل إن كان الأخير.
            p.move(to: CGPoint(x: rect.minX, y: first ? rect.minY + r : full.minY))
            if last {
                p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
                p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY),
                         tangent2End: CGPoint(x: rect.minX + r, y: rect.maxY), radius: r)
                p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.maxY))
                p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
                         tangent2End: CGPoint(x: rect.maxX, y: rect.maxY - r), radius: r)
            } else {
                p.addLine(to: CGPoint(x: rect.minX, y: full.maxY))
                p.move(to: CGPoint(x: rect.maxX, y: full.maxY))
            }
            // الجانب الأيمن صعودًا، ثم الأعلى إن كان الأوّل.
            if first {
                p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + r))
                p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
                         tangent2End: CGPoint(x: rect.maxX - r, y: rect.minY), radius: r)
                p.addLine(to: CGPoint(x: rect.minX + r, y: rect.minY))
                p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY),
                         tangent2End: CGPoint(x: rect.minX, y: rect.minY + r), radius: r)
            } else {
                p.addLine(to: CGPoint(x: rect.maxX, y: full.minY))
            }
            return p
        }
    }
}

extension View {
    /// يُلبس صفّ قائمة النظام سطح `QuranListRowSurface` بحواشيه وفاصله المخفيّ.
    func quranListRow(first: Bool, last: Bool) -> some View {
        self
            .listRowBackground(QuranListRowSurface(first: first, last: last))
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: Theme.gutter, bottom: 0, trailing: Theme.gutter))
    }
}
