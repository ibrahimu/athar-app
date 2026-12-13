import SwiftUI
import CoreText

/// صفحةٌ من مصحف المدينة كما اعتادتها العين: خمسة عشر سطرًا بالرسم العثماني
/// بخطّ المجمع، داخل إطارٍ مزخرف برأسه (السورة والجزء) وذيله (رقم الصفحة).
///
/// تُرسم الصفحة كلّها في لوحةٍ واحدة — مئةٌ وخمسون كلمة لو كانت كلٌّ منها عرضًا
/// لثقل التقليب — وموضع كل كلمةٍ محسوبٌ في `MadinahPageLayout`، فمنه النقر
/// على الآية وتظليلها وعلامتها، كما في بقيّة أوضاع المصحف.
struct MadinahPageView: View {
    let page: Int
    let palette: ReadingPalette
    let bookmarks: Set<AyahRef>
    let highlights: [String: String]
    var noted: Set<AyahRef> = []
    var playing: AyahRef? = nil
    var selected: AyahRef? = nil
    let isDark: Bool
    /// ما يعلو حافّة الصفحة السفلية من شريط الموضع.
    var bottomInset: CGFloat = 0
    /// وما زاده مشغّل التلاوة: تُلاءم الصفحة فوقه (تصغر بنسبتها، والرصّ ثابت).
    var playerOverlay: CGFloat = 0
    let onTapAyah: (AyahRef) -> Void
    /// في العَرضة: جهة الكعب من هذه الصفحة (يسارًا لليمنى، ويمينًا لليسرى). تُلاصقه
    /// الصفحة كما في المصحف المفتوح، ويُرسم عنده خطٌّ بطولها. `nil` للصفحة المفردة.
    var spineOnLeft: Bool? = nil

    @EnvironmentObject private var store: AtharStore
    @Environment(\.layoutDirection) private var direction
    /// القلّاب يسمّي الورقة حاويةً للقارئ الصوتي، فلا يُعاد اسمها عنوانًا داخلها.
    @Environment(\.mushafPageLabeled) private var pageLabeled
    /// الآيات التي كشفها القارئ بالنقر في وضع الحفظ (تُنسى مع الصفحة).
    @State private var revealed: Set<String> = []

    private static let breathing: CGFloat = 8
    private static let topPad: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            let bottomPad = bottomInset + Self.breathing
            // الصفحة تُلاءم فوق المشغّل أيضًا: صفحة المدينة سطورها الخمسة عشر ثابتة، فتصغر
            // كلّها بنسبتها ولا يُعاد رصّ شيء — فلا يضيع موضع القارئ كما في الرصّ المتّصل.
            // كان المشغّل يعلو آخر سطرين منها ورقمَها وحافّة إطارها.
            let roomy = CGSize(width: geo.size.width,
                               height: max(0, geo.size.height - bottomPad - Self.topPad))
            let above = CGSize(width: roomy.width, height: max(0, roomy.height - playerOverlay))
            // على الشاشات الصغيرة قد لا تتّسع الصفحة فوق المشغّل إلا بتكبيرٍ وتمرير — فتبقى
            // ملاءمتُها بلا مشغّل، ويُفسح لها بالحشو والتمرير كما كان.
            let fitsAbove = !MadinahPageMetrics.fit(available: above).scrolls
                || MadinahPageMetrics.fit(available: roomy).scrolls
            let refit = playerOverlay > 0 && fitsAbove
            let available = refit ? above : roomy
            let metrics = MadinahPageMetrics.fit(available: available)
            let hug = spineAlignment
            ScrollView(.vertical) {
                sheet(metrics)
                    .frame(width: metrics.pageSize.width, height: metrics.pageSize.height)
                    .padding(hug == .leading ? .leading : .trailing, spineOnLeft == nil ? 0 : Self.spineGap)
                    .frame(maxWidth: .infinity, minHeight: available.height, alignment: hug)
                    .overlay(alignment: hug) {
                        if spineOnLeft != nil {
                            Rectangle().fill(palette.hairline)
                                .frame(width: 1, height: metrics.pageSize.height)
                        }
                    }
                    .padding(.top, Self.topPad)
                    .padding(.bottom, bottomPad + playerOverlay)
            }
            .scrollIndicators(.hidden)
            // الصفحة الداخلة كاملةً لا تُمرَّر كالمطبوع؛ ويُطلق التمرير إن طالت (الهاتف المائل).
            .scrollDisabled(!metrics.scrolls && (refit || playerOverlay == 0))
        }
    }

    /// بين حافّة الصفحة وكعبها — فسحةٌ تفصل إطارَي الصفحتين ولا تبعدهما.
    private static let spineGap: CGFloat = 10

    /// محاذاة الصفحة في نصفها: نحو الكعب في العَرضة، وفي الوسط إن كانت وحدها.
    /// الكعب جهةٌ مطلقة، والمحاذاة تتبع اتجاه البيئة.
    private var spineAlignment: Alignment {
        guard let left = spineOnLeft else { return .center }
        return left == (direction == .rightToLeft) ? .trailing : .leading
    }

    @ViewBuilder
    private func sheet(_ metrics: MadinahPageMetrics) -> some View {
        if let book = MadinahMushaf.book, let source = book.page(page) {
            let layout = MadinahLayoutCache.layout(page: source, book: book, size: metrics.textSize)
            let refs = Self.refs(in: layout)
            Canvas { ctx, size in
                paint(ctx, size: size, metrics: metrics, layout: layout, book: book)
            }
            // اللوحة تُرسم بإحداثياتٍ مطلقة (السطر من اليمين محسوبٌ في الرصّ)،
            // فلا تُعكس مع اتجاه البيئة.
            .environment(\.layoutDirection, .leftToRight)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { point in
                tap(at: point, metrics: metrics, layout: layout)
            }
            .animation(Motion.snappy, value: selected)
            // قارئ الشاشة لا يرى في اللوحة شيئًا: يُقدَّم له زرٌّ لكل آية بترتيب الآي.
            .accessibilityRepresentation {
                VStack {
                    if !pageLabeled {
                        Text(Self.accessibilityLabel(page: page))
                            .accessibilityAddTraits(.isHeader)
                    }
                    ForEach(refs, id: \.id) { ref in
                        Button(Quran.text(ref) ?? "") { onTapAyah(ref) }
                            .accessibilityLabel(ayahLabel(ref))
                            .accessibilityHint(loc("يفتح خيارات الآية"))
                    }
                }
            }
        }
    }

    /// ما يُنطق عن الصفحة: «سورة البقرة، صفحة 2، الجزء 1» — من بيانات الصفحات المضمّنة
    /// (أول آية فيها) لا من نصّ مكتوب، فيصلح للقلّاب ولغيره ولو لم تُحمَّل حزمة المدينة.
    static func accessibilityLabel(page: Int) -> String {
        let p = max(1, min(Quran.pageCount, page))
        let first = Quran.firstAyah(ofPage: p)
        let name = Quran.surah(first.surah)?.name ?? ""
        return loc("سورة %1$@، صفحة %2$@، الجزء %3$@",
                   name, p.counterText, Quran.juz(of: first).counterText)
    }

    // MARK: الآيات

    /// آيات الصفحة بترتيب ورودها.
    private static func refs(in layout: MadinahPageLayout) -> [AyahRef] {
        var out: [AyahRef] = []
        for line in layout.lines {
            for w in line.words {
                let ref = AyahRef(surah: w.word.surah, ayah: w.word.ayah)
                if out.last != ref { out.append(ref) }
            }
        }
        return out
    }

    private func ayahLabel(_ ref: AyahRef) -> String {
        let base = loc("%1$@ — الآية %2$@", Quran.text(ref) ?? "", ref.ayah.counterText)
        return noted.contains(ref) ? loc("%1$@ · لديك تدبّر هنا", base) : base
    }

    /// لون شريط الآية: المنقورة أولًا، ثم الجارية في التلاوة، ثم تظليل القارئ.
    private func bandColor(_ ref: AyahRef) -> Color? {
        if ref == selected { return palette.accent.opacity(0.22) }
        if ref == playing { return palette.accent.opacity(0.18) }
        return highlights[ref.id].flatMap(HighlightColor.init(rawValue:))?.color(dark: isDark)
    }

    /// هل تُخفى هذه الكلمة في وضع الحفظ؟ القاعدة قاعدة بقيّة الأوضاع نفسها.
    private func isHidden(_ w: MadinahWord, book: MadinahBook) -> Bool {
        guard !w.isEnd, store.hifzHide != .off,
              !revealed.contains(AyahRef(surah: w.surah, ayah: w.ayah).id) else { return false }
        let count = book.wordCount(surah: w.surah, ayah: w.ayah)
        guard count >= 3 else { return false }
        switch store.hifzHide {
        case .off:   return false
        case .words: return (w.index + w.ayah) % 3 == 2
        case .ends:  return w.index >= Int(Double(count) * 0.6)
        }
    }

    private func tap(at point: CGPoint, metrics: MadinahPageMetrics, layout: MadinahPageLayout) {
        let origin = metrics.textOrigin
        guard let word = layout.word(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y)) else { return }
        let ref = AyahRef(surah: word.surah, ayah: word.ayah)
        // في وضع الحفظ: النقرة الأولى تكشف الآية، والثانية تفتح خياراتها.
        if store.hifzHide != .off, !revealed.contains(ref.id) {
            withAnimation(Motion.snappy) { _ = revealed.insert(ref.id) }
        } else {
            onTapAyah(ref)
        }
    }

    // MARK: الرسم

    private func paint(_ ctx: GraphicsContext, size: CGSize, metrics: MadinahPageMetrics,
                       layout: MadinahPageLayout, book: MadinahBook) {
        let origin = metrics.textOrigin
        paintFrame(ctx, size: size)
        paintHeader(ctx, size: size, source: layout.page, book: book)
        paintFooter(ctx, size: size)

        // أشرطة التظليل خلف النصّ: مستطيلٌ لكل سطرٍ من الآية، يستدير طرفاه
        // الخارجيان فقط (بدء الآية يمينًا وختامها يسارًا) فتلتحم الأسطر كتلةً واحدة.
        for ref in Self.refs(in: layout) {
            guard let color = bandColor(ref) else { continue }
            let rects = layout.bands(surah: ref.surah, ayah: ref.ayah)
            var path = Path()
            for (i, r) in rects.enumerated() {
                let rect = r.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: -2, dy: 0)
                let radius = min(7, rect.height / 2)
                let first = i == 0, last = i == rects.count - 1
                path.addPath(UnevenRoundedRectangle(topLeadingRadius: last ? radius : 0,
                                                    bottomLeadingRadius: last ? radius : 0,
                                                    bottomTrailingRadius: first ? radius : 0,
                                                    topTrailingRadius: first ? radius : 0,
                                                    style: .continuous).path(in: rect))
            }
            ctx.fill(path, with: .color(color))
        }

        // لافتات السور.
        for line in layout.lines where line.source.kind == .header {
            paintBanner(ctx, rect: line.rect.offsetBy(dx: origin.x, dy: origin.y))
        }

        // النصّ: حبرٌ للكلمات، ولون الطابع لرؤوس الآي وأسماء السور.
        let ink = UIColor(palette.ink).cgColor
        let accent = UIColor(palette.accent).cgColor
        var plates = Path()
        ctx.withCGContext { cg in
            for line in layout.lines {
                if let c = line.centered {
                    cg.setFillColor(line.source.kind == .header ? accent : ink)
                    MadinahTypesetter.draw(c.line, at: CGPoint(x: origin.x + c.origin.x, y: origin.y + c.origin.y), in: cg)
                }
                for w in line.words {
                    if isHidden(w.word, book: book) {
                        let r = w.rect.offsetBy(dx: origin.x, dy: origin.y)
                        plates.addRoundedRect(in: r.insetBy(dx: 1, dy: r.height * 0.2),
                                              cornerSize: CGSize(width: 6, height: 6), style: .continuous)
                        continue
                    }
                    cg.setFillColor(w.word.isEnd ? accent : ink)
                    MadinahTypesetter.draw(w.line, at: CGPoint(x: origin.x + w.rect.minX, y: origin.y + w.baseline),
                                           squeeze: w.squeeze, in: cg)
                }
            }
        }
        // الكلمة المخفيّة تبقى بمكانها (فلا يتغيّر رصّ السطر) وتُغطّى بلوحٍ ناعم.
        if !plates.isEmpty {
            ctx.fill(plates, with: .color(palette.accent.opacity(0.14)))
            ctx.stroke(plates, with: .color(palette.accent.opacity(0.35)),
                       style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }

        paintAyahMarks(ctx, origin: origin, layout: layout)
        paintHizbMarks(ctx, size: size, origin: origin, layout: layout)
    }

    /// الإطار: شريطٌ ملوَّن بين خطّين، تجري فيه معيّناتٌ صغيرة، ونجمةٌ في كل ركن.
    /// مرسومٌ كلّه هنا (لا صورة مصحفٍ منسوخة) فيتبع سِمة القراءة ولونها.
    private func paintFrame(_ ctx: GraphicsContext, size: CGSize) {
        let band = MadinahPageMetrics.band
        let outer = CGRect(origin: .zero, size: size)
        let inner = outer.insetBy(dx: band, dy: band)
        let accent = palette.accent

        var strip = Path(roundedRect: outer, cornerRadius: 9, style: .continuous)
        strip.addPath(Path(roundedRect: inner, cornerRadius: 3, style: .continuous))
        ctx.fill(strip, with: .color(accent.opacity(isDark ? 0.18 : 0.10)), style: FillStyle(eoFill: true))
        ctx.stroke(Path(roundedRect: outer.insetBy(dx: 0.7, dy: 0.7), cornerRadius: 9, style: .continuous),
                   with: .color(accent.opacity(0.70)), lineWidth: 1.4)
        ctx.stroke(Path(roundedRect: inner, cornerRadius: 3, style: .continuous),
                   with: .color(accent.opacity(0.60)), lineWidth: 0.9)
        ctx.stroke(Path(roundedRect: inner.insetBy(dx: 2.5, dy: 2.5), cornerRadius: 2, style: .continuous),
                   with: .color(accent.opacity(0.22)), lineWidth: 0.5)

        func lozenge(_ c: CGPoint, _ r: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: c.x, y: c.y - r))
            p.addLine(to: CGPoint(x: c.x + r, y: c.y))
            p.addLine(to: CGPoint(x: c.x, y: c.y + r))
            p.addLine(to: CGPoint(x: c.x - r, y: c.y))
            p.closeSubpath()
            return p
        }
        let mid = band / 2
        let step: CGFloat = 11
        var motif = Path()
        let nx = max(1, Int(inner.width / step))
        let dx = inner.width / CGFloat(nx)
        for i in 0..<nx {
            let x = inner.minX + dx * (CGFloat(i) + 0.5)
            motif.addPath(lozenge(CGPoint(x: x, y: mid), 2.5))
            motif.addPath(lozenge(CGPoint(x: x, y: size.height - mid), 2.5))
        }
        let ny = max(1, Int(inner.height / step))
        let dy = inner.height / CGFloat(ny)
        for i in 0..<ny {
            let y = inner.minY + dy * (CGFloat(i) + 0.5)
            motif.addPath(lozenge(CGPoint(x: mid, y: y), 2.5))
            motif.addPath(lozenge(CGPoint(x: size.width - mid, y: y), 2.5))
        }
        ctx.fill(motif, with: .color(accent.opacity(0.50)))

        for c in [CGPoint(x: mid, y: mid), CGPoint(x: size.width - mid, y: mid),
                  CGPoint(x: mid, y: size.height - mid), CGPoint(x: size.width - mid, y: size.height - mid)] {
            let r = CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)
            ctx.fill(EightPointStar(innerRatio: 0.55).path(in: r), with: .color(accent.opacity(0.85)))
        }
    }

    /// رأس الصفحة: اسم السورة يمينًا والجزء يسارًا في خرطوشتين، وبينهما موضع الحزب إن حلّ فيها.
    private func paintHeader(_ ctx: GraphicsContext, size: CGSize, source: MadinahPage, book: MadinahBook) {
        let band = MadinahPageMetrics.band
        let area = CGRect(x: band + 6, y: band + 4, width: size.width - 2 * band - 12,
                          height: MadinahPageMetrics.header - 7)
        let font = Font.custom(MadinahTypesetter.fontName, fixedSize: min(15, area.height * 0.66))
        let title = ctx.resolve(Text(book.title(source.firstSurah)).font(font).foregroundColor(palette.accent))
        let juz = ctx.resolve(Text(loc("الجزء %1$@", source.juz.counterText)).font(font).foregroundColor(palette.accent))

        func cartouche(_ text: GraphicsContext.ResolvedText, trailing: Bool) -> CGRect {
            let w = min(area.width * 0.46, text.measure(in: area.size).width + 22)
            let rect = CGRect(x: trailing ? area.maxX - w : area.minX, y: area.minY, width: w, height: area.height)
            let shape = Path(roundedRect: rect, cornerRadius: rect.height / 2, style: .continuous)
            ctx.fill(shape, with: .color(palette.accent.opacity(isDark ? 0.14 : 0.07)))
            ctx.stroke(shape, with: .color(palette.accent.opacity(0.40)), lineWidth: 0.7)
            ctx.draw(text, at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center)
            return rect
        }
        let right = cartouche(title, trailing: true)
        let left = cartouche(juz, trailing: false)

        if let mark = source.marks.first {
            let label = ctx.resolve(Text(Self.hizbLabel(mark.rub))
                .font(Theme.display(10.5, weight: .medium)).foregroundColor(palette.secondary))
            let room = right.minX - left.maxX - 12
            if label.measure(in: area.size).width <= room {
                ctx.draw(label, at: CGPoint(x: (left.maxX + right.minX) / 2, y: area.midY), anchor: .center)
            }
        }
    }

    /// موضع الربع من حزبه: «الحزب ٣» في مبدئه، ثم ربعه ونصفه وثلاثة أرباعه.
    static func hizbLabel(_ rub: Int) -> String {
        let hizb = ((rub - 1) / 4 + 1).counterText
        switch (rub - 1) % 4 {
        case 0:  return loc("الحزب %1$@", hizb)
        case 1:  return loc("ربع الحزب %1$@", hizb)
        case 2:  return loc("نصف الحزب %1$@", hizb)
        default: return loc("ثلاثة أرباع الحزب %1$@", hizb)
        }
    }

    /// ذيل الصفحة: رقمها في خرطوشةٍ وسط الإطار.
    private func paintFooter(_ ctx: GraphicsContext, size: CGSize) {
        let band = MadinahPageMetrics.band
        let h = MadinahPageMetrics.footer - 8
        let text = ctx.resolve(Text(page.counterText)
            .font(.system(size: 12.5, weight: .semibold, design: .rounded)).monospacedDigit()
            .foregroundColor(palette.secondary))
        let w = text.measure(in: size).width + 24
        let rect = CGRect(x: (size.width - w) / 2, y: size.height - band - MadinahPageMetrics.footer + 4,
                          width: w, height: h)
        let shape = Path(roundedRect: rect, cornerRadius: h / 2, style: .continuous)
        ctx.fill(shape, with: .color(palette.accent.opacity(isDark ? 0.14 : 0.07)))
        ctx.stroke(shape, with: .color(palette.accent.opacity(0.40)), lineWidth: 0.7)
        ctx.draw(text, at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center)
    }

    /// لافتة السورة: مستطيلٌ بخطّين ونجمتين يحمل اسمها بضبط المجمع.
    private func paintBanner(_ ctx: GraphicsContext, rect line: CGRect) {
        let rect = line.insetBy(dx: 0, dy: max(2, line.height * 0.10))
        let shape = Path(roundedRect: rect, cornerRadius: 5, style: .continuous)
        ctx.fill(shape, with: .color(palette.accent.opacity(isDark ? 0.16 : 0.09)))
        ctx.stroke(shape, with: .color(palette.accent.opacity(0.60)), lineWidth: 1)
        ctx.stroke(Path(roundedRect: rect.insetBy(dx: 2.5, dy: 2.5), cornerRadius: 3, style: .continuous),
                   with: .color(palette.accent.opacity(0.28)), lineWidth: 0.5)
        let star = min(9, rect.height * 0.34)
        for x in [rect.minX + 14, rect.maxX - 14] {
            let r = CGRect(x: x - star / 2, y: rect.midY - star / 2, width: star, height: star)
            ctx.fill(EightPointStar(innerRatio: 0.55).path(in: r), with: .color(palette.accent.opacity(0.60)))
        }
    }

    /// العلامة المرجعية وورقة التدبّر عند رأس الآية — صغيرتان لا تحجبان حرفًا.
    private func paintAyahMarks(_ ctx: GraphicsContext, origin: CGPoint, layout: MadinahPageLayout) {
        guard !bookmarks.isEmpty || !noted.isEmpty else { return }
        for line in layout.lines {
            for w in line.words where w.word.isEnd {
                let ref = AyahRef(surah: w.word.surah, ayah: w.word.ayah)
                let rect = w.rect.offsetBy(dx: origin.x, dy: origin.y)
                if bookmarks.contains(ref) {
                    var symbol = ctx.resolve(Image(systemName: "bookmark.fill"))
                    symbol.shading = .color(palette.accent)
                    ctx.draw(symbol, in: CGRect(x: rect.midX - 3.5, y: rect.minY + 1, width: 7, height: 9))
                }
                if noted.contains(ref) {
                    var symbol = ctx.resolve(Image(systemName: "leaf.fill"))
                    symbol.shading = .color(palette.accent.opacity(0.8))
                    ctx.draw(symbol, in: CGRect(x: rect.midX - 4, y: rect.maxY - 9, width: 8, height: 8))
                }
            }
        }
    }

    /// علامة الربع في هامش الإطار عند سطرها — كما تقف في هامش المطبوع.
    private func paintHizbMarks(_ ctx: GraphicsContext, size: CGSize, origin: CGPoint, layout: MadinahPageLayout) {
        let mid = MadinahPageMetrics.band / 2
        for mark in layout.page.marks {
            guard let line = layout.lines.first(where: { $0.source.number == mark.line }) else { continue }
            let c = CGPoint(x: size.width - mid, y: origin.y + line.rect.midY)
            let disc = CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)
            ctx.fill(Path(ellipseIn: disc), with: .color(palette.paper))
            ctx.stroke(Path(ellipseIn: disc), with: .color(palette.accent.opacity(0.75)), lineWidth: 1)
            ctx.fill(EightPointStar(innerRatio: 0.5).path(in: disc.insetBy(dx: 3, dy: 3)),
                     with: .color(palette.accent))
        }
    }
}

/// آيةٌ خارج صفحتها بالخطّ الذي يقرأ به صاحبها: من اختار مصحف المدينة يراها
/// بخطّ المجمع ونصّه وعلامة رأسها، كما كانت في الصفحة التي نقرها — لا بخطٍّ
/// آخر يوهم أنها غيرها. ومن على وضعٍ آخر يراها بخطّه. الرسم نفسه في `AyahText`.
struct MushafAyahText: View {
    let ref: AyahRef
    var size: CGFloat = 19
    var scale: Double = 1
    var color: Color = Theme.ink

    var body: some View {
        AyahText(ref: ref, size: size, scale: scale, color: color, rule: .reader)
    }
}

private struct MushafPageLabeledKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// الورقة مسمّاةٌ من حاويتها (القلّاب) — فلا يُنطق اسمها مرّتين.
    var mushafPageLabeled: Bool {
        get { self[MushafPageLabeledKey.self] }
        set { self[MushafPageLabeledKey.self] = newValue }
    }
}
