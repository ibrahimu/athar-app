import SwiftUI
import CoreText

/// صفحةٌ من مصحف المدينة كما اعتادتها العين: خمسة عشر سطرًا بالرسم العثماني
/// بخطّ المجمع، داخل إطارٍ مزخرف برأسه (السورة ورقم الصفحة والجزء).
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
    /// نقرةٌ في غير آية (الهامش، الإطار، رأس الصفحة وذيلها): تبدّل «القراءة الصافية».
    var onTapEmpty: () -> Void = {}

    @EnvironmentObject private var store: AtharStore
    @Environment(\.layoutDirection) private var direction
    /// القلّاب يسمّي الورقة حاويةً للقارئ الصوتي، فلا يُعاد اسمها عنوانًا داخلها.
    @Environment(\.mushafPageLabeled) private var pageLabeled
    /// «القراءة الصافية»: الصفحة وإطارها وحدهما — بلا سطر الرأس ولا ثنية الركن.
    @Environment(\.mushafPure) private var pure
    /// الآيات التي كشفها القارئ بالنقر في وضع الحفظ (تُنسى مع الصفحة).
    @State private var revealed: Set<String> = []

    /// ما تحت الإطار يساوي ما فوقه، فلا تبدو الصفحة محشورةً في الذيل.
    private static let breathing: CGFloat = 14
    /// ما فوق الإطار مثل ما تحته — مقيسًا من أسفل أزرار الشريط المرئيّة لا من حدّ
    /// المنطقة الآمنة، فذاك تحتها بنحو ما تحت الإطار؛ فلا يُزاد عليه. وفي «القراءة
    /// الصافية» لا شريط، فيُفسح من حدّ الشاشة الآمن.
    private var topPad: CGFloat { pure ? Self.breathing : 0 }

    var body: some View {
        GeometryReader { geo in
            let bottomPad = bottomInset + Self.breathing
            // الصفحة تُلاءم فوق المشغّل أيضًا: صفحة المدينة سطورها الخمسة عشر ثابتة، فتصغر
            // كلّها بنسبتها ولا يُعاد رصّ شيء — فلا يضيع موضع القارئ كما في الرصّ المتّصل.
            // كان المشغّل يعلو آخر سطرين منها ورقمَها وحافّة إطارها.
            let roomy = CGSize(width: geo.size.width,
                               height: max(0, geo.size.height - bottomPad - topPad))
            let above = CGSize(width: roomy.width, height: max(0, roomy.height - playerOverlay))
            // على الشاشات الصغيرة قد لا تتّسع الصفحة فوق المشغّل إلا بتكبيرٍ وتمرير — فتبقى
            // ملاءمتُها بلا مشغّل، ويُفسح لها بالحشو والتمرير كما كان.
            let fitsAbove = !MadinahPageMetrics.fit(available: above).scrolls
                || MadinahPageMetrics.fit(available: roomy).scrolls
            let refit = playerOverlay > 0 && fitsAbove
            let available = refit ? above : roomy
            let metrics = MadinahPageMetrics.fit(available: available, pure: pure)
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
                    .padding(.top, topPad)
                    .padding(.bottom, bottomPad + playerOverlay)
                    // ما حول الصفحة من ورقٍ سادة يُنقر للقراءة الصافية؛ والآيات في اللوحة أولى بنقرتها.
                    .contentShape(Rectangle())
                    .onTapGesture { onTapEmpty() }
            }
            .scrollIndicators(.hidden)
            // الصفحة الداخلة كاملةً لا تُمرَّر كالمطبوع؛ ويُطلق التمرير إن طالت (الهاتف المائل).
            .scrollDisabled(!metrics.scrolls && (refit || playerOverlay == 0))
        }
    }

    /// ثنية الركن تُرسم في الإطار نفسه (`paintFrame`) فتتبع الورقة في التقليب.
    /// تغيب في العَرضة حيث الكعب يدلّ على الجهة، وفي «القراءة الصافية».
    private var folds: Bool { spineOnLeft == nil && !pure }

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
        guard let word = layout.word(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y)) else { onTapEmpty(); return }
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
        paintFrame(ctx, size: size, marks: hizbMarkCentres(origin: origin, layout: layout))
        if !pure {
            // إن افتُتحت الصفحة بلافتة سورة فاسمها فيها، فلا يُعاد في الرأس فوقها.
            paintHeader(ctx, size: size, source: layout.page, book: book,
                        showTitle: layout.lines.first?.source.kind != .header)
        }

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
        let ownDigits = AyahMarker.drawsOwnDigits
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
                    let at = CGPoint(x: origin.x + w.rect.minX, y: origin.y + w.baseline)
                    if w.word.isEnd, ownDigits {
                        // الأرقام الغربية: الدائرة من الخطّ والرقم في وسطها، بعرض الزخرفة نفسه.
                        AyahMarker.draw(number: w.word.ayah, fontName: MadinahTypesetter.fontName,
                                        size: layout.fontSize, at: at, squeeze: w.squeeze, in: cg)
                    } else {
                        MadinahTypesetter.draw(w.line, at: at, squeeze: w.squeeze, in: cg)
                    }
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
    }

    /// الإطار: شريطٌ ملوَّن بين خطّين، تجري فيه معيّناتٌ صغيرة، ونجمةٌ في كل ركن.
    /// مرسومٌ كلّه هنا (لا صورة مصحفٍ منسوخة) فيتبع سِمة القراءة ولونها.
    ///
    /// الركن مربّعٌ يلتقي فيه الشريطان: النجمة في وسطه تمامًا وبينها وبين الخطّين فسحةٌ
    /// واحدة، واستدارة الحدّ الخارجي أصغر من أن تقترب من رأسها — فتجلس الأركان الأربعة
    /// داخل الإطار متماثلةً بأي مقاس.
    ///
    /// علامة الربع نجمةٌ في الشريط نفسه عند سطرها، في الجهة الخارجية من الصفحة (يمين
    /// الوترية ويسار الشفعية) — تحلّ محلّ معيّنات موضعها ولا تمسّ خطَّي الإطار.
    private func paintFrame(_ ctx: GraphicsContext, size: CGSize, marks: [CGFloat]) {
        let band = MadinahPageMetrics.band
        let outer = CGRect(origin: .zero, size: size)
        let inner = outer.insetBy(dx: band, dy: band)
        let accent = palette.accent
        let outerRadius: CGFloat = 4

        var strip = Path(roundedRect: outer, cornerRadius: outerRadius, style: .continuous)
        strip.addPath(Path(roundedRect: inner, cornerRadius: 2, style: .continuous))
        ctx.fill(strip, with: .color(accent.opacity(isDark ? 0.18 : 0.10)), style: FillStyle(eoFill: true))

        ctx.stroke(Path(roundedRect: outer.insetBy(dx: 0.7, dy: 0.7), cornerRadius: outerRadius, style: .continuous),
                   with: .color(accent.opacity(0.70)), lineWidth: 1.4)
        ctx.stroke(Path(roundedRect: inner, cornerRadius: 2, style: .continuous),
                   with: .color(accent.opacity(0.60)), lineWidth: 0.9)
        ctx.stroke(Path(roundedRect: inner.insetBy(dx: 2.5, dy: 2.5), cornerRadius: 1.5, style: .continuous),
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
        // وسط الشريط الحقّ: بين الحدّ الداخلي للخطّ الخارجي (١٫٤) والحدّ الخارجي للداخلي —
        // لا نصف الشريط، فذاك أدنى إلى الخطّ الخارجي فتكاد رؤوس النجمة تمسّه.
        let mid = (1.4 + band - 0.45) / 2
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
        let right = Self.isRightPage(page)
        let markX = right ? size.width - mid : mid
        // النجمة تحلّ في خانة المعيّن الأقرب إلى سطرها (لا بين خانتين)، فيجري الشريط
        // معيّنًا فنجمةً فمعيّنًا بفسحتين متساويتين.
        let starSlots = Set(marks.map { y in
            min(ny - 1, max(0, Int(((y - inner.minY) / dy).rounded(.down))))
        })
        for i in 0..<ny {
            let y = inner.minY + dy * (CGFloat(i) + 0.5)
            let star = starSlots.contains(i)
            if !(star && !right) { motif.addPath(lozenge(CGPoint(x: mid, y: y), 2.5)) }
            if !(star && right) { motif.addPath(lozenge(CGPoint(x: size.width - mid, y: y), 2.5)) }
        }
        ctx.fill(motif, with: .color(accent.opacity(0.50)))

        for i in starSlots {
            let s = Self.hizbStar
            let y = inner.minY + dy * (CGFloat(i) + 0.5)
            let r = CGRect(x: markX - s / 2, y: y - s / 2, width: s, height: s)
            ctx.fill(EightPointStar(innerRatio: 0.5).path(in: r), with: .color(accent.opacity(0.85)))
        }

        // نجمة الركن في وسط مربّع الركن، وبينها وبين كلٍّ من الخطّين فسحةٌ واحدة —
        // إلا الركن المطويّ.
        let star = band * 0.5
        let corners = [CGPoint(x: mid, y: mid), CGPoint(x: size.width - mid, y: mid),
                       CGPoint(x: mid, y: size.height - mid), CGPoint(x: size.width - mid, y: size.height - mid)]
        for (i, c) in corners.enumerated() where !(folds && i == (right ? 1 : 0)) {
            let r = CGRect(x: c.x - star / 2, y: c.y - star / 2, width: star, height: star)
            ctx.fill(EightPointStar(innerRatio: 0.5).path(in: r), with: .color(accent.opacity(0.85)))
        }
        if folds { paintFold(ctx, size: size, right: right) }
    }

    /// ثنية الركن: تُعرف بها الصفحة يمنى أم يسرى كما في الكتاب — ركنُ الإطار الخارجيّ
    /// الأعلى (يمين الوترية ويسار الشفعية) مطويٌّ إلى داخل الصفحة: يُقصّ مثلّثه فيبدو
    /// الورق، وينقلب على مربّع الركن مثلّثًا أغمق قليلًا بخطٍّ شعريّ. لا يتجاوز مربّع
    /// الركن، فلا يمسّ معيّنًا ولا حرفًا.
    private func paintFold(_ ctx: GraphicsContext, size: CGSize, right: Bool) {
        let e = MadinahPageMetrics.band - 0.5
        let cx: CGFloat = right ? size.width : 0
        let sx: CGFloat = right ? -1 : 1
        let a = CGPoint(x: cx + sx * e, y: 0)          // على الحدّ الأعلى
        let b = CGPoint(x: cx, y: e)                   // على الحدّ الجانبي
        let d = CGPoint(x: cx + sx * e, y: e)          // رأس الطيّة داخل المربّع
        var square = Path()
        square.addRect(CGRect(x: min(cx, a.x), y: 0, width: e, height: e))
        var erase = ctx
        erase.blendMode = .clear
        erase.fill(square, with: .color(.black))

        var flap = Path()
        flap.move(to: a); flap.addLine(to: d); flap.addLine(to: b); flap.closeSubpath()
        ctx.fill(flap, with: .color(palette.ink.opacity(isDark ? 0.12 : 0.08)))
        ctx.stroke(flap, with: .color(palette.accent.opacity(0.70)),
                   style: StrokeStyle(lineWidth: 0.9, lineJoin: .round))
    }

    /// رأس الصفحة: سطرٌ واحد هادئ فوق النصّ بلا خرطوشات — اسم السورة يمينًا، ورقم
    /// الصفحة في الوسط، والجزء (وموضع الحزب إن حلّ فيها) يسارًا. يصغر الخطّ معًا إن
    /// ضاق جانبٌ عن نصّه، فلا يُقصّ شيء.
    private func paintHeader(_ ctx: GraphicsContext, size: CGSize, source: MadinahPage, book: MadinahBook,
                             showTitle: Bool = true) {
        let band = MadinahPageMetrics.band
        let area = CGRect(x: band + 8, y: band + 3, width: size.width - 2 * band - 16,
                          height: MadinahPageMetrics.header - 6)
        let ink = palette.accent.opacity(0.78)
        let hizb = source.marks.first.map { Self.hizbLabel($0.rub) }
        let dot: CGFloat = 1.7
        let gap: CGFloat = 7

        var scale: CGFloat = 1
        while true {
            let quran = Font.custom(MadinahTypesetter.fontName, fixedSize: 13.5 * scale)
            let label = Font.custom(MadinahTypesetter.fontName, fixedSize: 12.5 * scale)
            let title = ctx.resolve(Text(book.title(source.firstSurah)).font(quran).foregroundColor(ink))
            let juz = ctx.resolve(Text(loc("الجزء %1$@", source.juz.counterText)).font(label).foregroundColor(ink))
            let rub = hizb.map { ctx.resolve(Text($0).font(label).foregroundColor(ink)) }
            // رقم الصفحة بخطّ المجمع كأرقام الجزء والحزب بجانبه، فلا يختلف وجها الأرقام في سطرٍ واحد.
            let number = ctx.resolve(Text(page.counterText).font(label).foregroundColor(ink))

            let titleW = showTitle ? title.measure(in: area.size).width : 0
            let juzW = juz.measure(in: area.size).width
            let rubW = rub?.measure(in: area.size).width ?? 0
            let numW = number.measure(in: area.size).width
            let leftW = juzW + (rub == nil ? 0 : 2 * gap + 2 * dot + rubW)
            let side = (area.width - numW) / 2 - 12
            guard max(titleW, leftW) > side, scale > 0.7 else {
                let y = area.midY
                if showTitle { ctx.draw(title, at: CGPoint(x: area.maxX, y: y), anchor: .trailing) }
                ctx.draw(number, at: CGPoint(x: area.midX, y: y), anchor: .center)
                ctx.draw(juz, at: CGPoint(x: area.minX, y: y), anchor: .leading)
                if let rub {
                    let d = CGPoint(x: area.minX + juzW + gap + dot, y: y)
                    ctx.fill(Path(ellipseIn: CGRect(x: d.x - dot, y: d.y - dot, width: 2 * dot, height: 2 * dot)),
                             with: .color(palette.accent.opacity(0.45)))
                    ctx.draw(rub, at: CGPoint(x: d.x + dot + gap, y: y), anchor: .leading)
                }
                return
            }
            scale -= 0.05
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

    /// الوترية يمنى والشفعية يسرى، كما في المصحف المطبوع.
    static func isRightPage(_ page: Int) -> Bool { !page.isMultiple(of: 2) }

    /// قطر نجمة الربع في شريط الإطار: بين خطّيه فسحةٌ تزيد على النقطة من كل جهة.
    static let hizbStar: CGFloat = 7.6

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

    /// مواضع علامات الربع على طول الإطار: وسط سطر مبدئه.
    private func hizbMarkCentres(origin: CGPoint, layout: MadinahPageLayout) -> [CGFloat] {
        layout.page.marks.compactMap { mark in
            layout.lines.first(where: { $0.source.number == mark.line }).map { origin.y + $0.rect.midY }
        }
    }
}

/// آيةٌ خارج صفحتها (خيارات الآية، رأس ورقة التفسير): بخطّ المجمع ونصّه وعلامة
/// رأسها كسائر الآيات خارج المصحف، أيًّا كان وضع القراءة. الرسم نفسه في `AyahText`.
struct MushafAyahText: View {
    let ref: AyahRef
    var size: CGFloat = 19
    var scale: Double = 1
    var color: Color = Theme.ink

    var body: some View {
        AyahText(ref: ref, size: size, scale: scale, color: color)
    }
}

private struct MushafPageLabeledKey: EnvironmentKey {
    static let defaultValue = false
}

private struct MushafPureKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// الورقة مسمّاةٌ من حاويتها (القلّاب) — فلا يُنطق اسمها مرّتين.
    var mushafPageLabeled: Bool {
        get { self[MushafPageLabeledKey.self] }
        set { self[MushafPageLabeledKey.self] = newValue }
    }

    /// «القراءة الصافية»: تُخفي الصفحةُ ما حول نصّها وإطارها (رأسها وذيلها).
    var mushafPure: Bool {
        get { self[MushafPureKey.self] }
        set { self[MushafPureKey.self] = newValue }
    }
}
