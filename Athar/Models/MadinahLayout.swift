import Foundation
import CoreGraphics
import CoreText

// صفحة مصحف المدينة كما طُبعت: خمسة عشر سطرًا، كل سطرٍ بكلماته في موضعها.
//
// النصّ نصُّ مجمع الملك فهد لطباعة المصحف الشريف (الملف المرافق لخطّ حفص
// العثماني، الإصدار ٣)، ومواضع الأسطر من بيانات quran.com لمصحف المدينة.
// لا يُكتب هنا حرفٌ من القرآن: كلّه يُقرأ من الملف المضمَّن كما هو.
//
// هذا الملف حسابٌ صِرف (CoreText وCoreGraphics) لا يعرف SwiftUI ولا المخزن،
// كي يُجرَّب خارج التطبيق ويُختبر بأعراض الأجهزة كلّها.

// MARK: - البيانات

struct MadinahWord: Equatable {
    let text: String
    let surah: Int
    let ayah: Int
    /// علامة رأس الآية (۝ برقمها) لا كلمة.
    let isEnd: Bool
    /// ترتيب الكلمة في آيتها (من صفر) — يثبت عبر الأسطر والصفحات.
    let index: Int
}

enum MadinahLineKind: Int { case text = 0, header = 1, basmala = 2 }

struct MadinahLine {
    /// رقم السطر في الصفحة (١–١٥).
    let number: Int
    let kind: MadinahLineKind
    /// سورة العنوان أو البسملة — صفر في أسطر النصّ.
    let surah: Int
    /// نصّ البسملة حين يخالف المعهود (التين والقدر: «بِّسۡمِ» موصولةً بما قبلها).
    let text: String?
    let words: [MadinahWord]
}

struct MadinahMark: Equatable {
    let line: Int
    /// رقم الربع (١–٢٤٠): كل أربعة حزب، وكل ثمانية جزء.
    let rub: Int
}

struct MadinahPage {
    let number: Int
    let juz: Int
    let firstSurah: Int
    let firstAyah: Int
    let lines: [MadinahLine]
    let marks: [MadinahMark]

    /// الفاتحة وأول البقرة: أسطرٌ قليلة موسَّطة في لوحةٍ مزخرفة، لا خمسة عشر.
    var isOpening: Bool { number <= 2 }
}

struct MadinahBook {
    let basmala: String
    /// «سُورَةُ الفَاتِحَةِ» … بضبط المجمع.
    let titles: [String]
    let pages: [MadinahPage]
    /// عدد آيات كل سورة — مستخرَجٌ من الجدول نفسه، ليُعرف آخر سطرٍ في السورة.
    let ayahCounts: [Int]
    /// عدد كلمات كل آية (بلا علامة رأسها) — لوضع الحفظ الذي يخفي أواخر الآي.
    let wordCounts: [Int: Int]

    /// الصفحة التي تبدأ فيها كل آية — لاستخراج نصّها خارج صفحتها.
    let ayahPages: [Int: Int]

    static func key(_ surah: Int, _ ayah: Int) -> Int { surah * 1000 + ayah }

    /// نصّ الآية بترميز المجمع كما في صفحاتها (وبعلامة رأسها إن طُلبت) — لتُعرض
    /// بخطّ المصحف خارج الصفحة. الآية الطويلة تمتدّ على صفحتين، فيُتابَع إليها.
    func text(surah: Int, ayah: Int, withMarker: Bool = false) -> String? {
        guard let start = ayahPages[Self.key(surah, ayah)] else { return nil }
        var out: [String] = []
        for n in start...(start + 2) {
            guard let p = page(n) else { break }
            for line in p.lines {
                for w in line.words where w.surah == surah && w.ayah == ayah {
                    if w.isEnd {
                        var text = out.joined(separator: " ")
                        // مسافةٌ لا تنكسر: العلامة لا تنزل وحدها إلى سطر.
                        if withMarker { text += "\u{00A0}" + w.text }
                        return text
                    }
                    out.append(w.text)
                }
            }
        }
        return out.isEmpty ? nil : out.joined(separator: " ")
    }

    func wordCount(surah: Int, ayah: Int) -> Int { wordCounts[Self.key(surah, ayah)] ?? 0 }

    func ayahCount(_ surah: Int) -> Int {
        ayahCounts.indices.contains(surah - 1) ? ayahCounts[surah - 1] : 0
    }

    func page(_ n: Int) -> MadinahPage? {
        pages.indices.contains(n - 1) ? pages[n - 1] : nil
    }

    func title(_ surah: Int) -> String {
        titles.indices.contains(surah - 1) ? titles[surah - 1] : ""
    }

    private struct Raw: Decodable {
        struct Line: Decodable { let n: Int; let k: Int?; let s: Int?; let t: String?; let r: [Int]? }
        struct Page: Decodable { let l: [Line]; let m: [[Int]]; let j: Int; let f: [Int] }
        let basmala: String
        let titles: [String]
        let pages: [Page]
    }

    /// يفكّ الجدول من JSON. عدّاد الكلمة في آيتها يجري عبر الأسطر والصفحات،
    /// فالآية التي تبدأ في ذيل صفحةٍ تُكمل عدَّها في التي تليها.
    static func decode(_ data: Data) -> MadinahBook? {
        guard let raw = try? JSONDecoder().decode(Raw.self, from: data) else { return nil }
        var pages: [MadinahPage] = []
        pages.reserveCapacity(raw.pages.count)
        var running = (surah: 0, ayah: 0, next: 0)
        for (i, p) in raw.pages.enumerated() {
            var lines: [MadinahLine] = []
            for l in p.l {
                let kind = MadinahLineKind(rawValue: l.k ?? 0) ?? .text
                guard kind == .text, let t = l.t, let r = l.r else {
                    lines.append(MadinahLine(number: l.n, kind: kind, surah: l.s ?? 0, text: l.t, words: []))
                    continue
                }
                let parts = t.split(separator: " ", omittingEmptySubsequences: true)
                var words: [MadinahWord] = []
                words.reserveCapacity(parts.count)
                var at = 0
                var j = 0
                while j + 2 < r.count {
                    let (s, a, n) = (r[j], r[j + 1], r[j + 2])
                    if running.surah != s || running.ayah != a { running = (s, a, 0) }
                    for _ in 0..<n where at < parts.count {
                        let text = String(parts[at])
                        let isEnd = text.unicodeScalars.first?.value == 0x06DD
                        words.append(MadinahWord(text: text, surah: s, ayah: a, isEnd: isEnd, index: running.next))
                        running.next += 1
                        at += 1
                    }
                    j += 3
                }
                lines.append(MadinahLine(number: l.n, kind: .text, surah: 0, text: nil, words: words))
            }
            let marks = p.m.compactMap { $0.count == 2 ? MadinahMark(line: $0[0], rub: $0[1]) : nil }
            pages.append(MadinahPage(number: i + 1, juz: p.j,
                                     firstSurah: p.f.first ?? 1, firstAyah: p.f.count > 1 ? p.f[1] : 1,
                                     lines: lines, marks: marks))
        }
        var counts = [Int](repeating: 0, count: raw.titles.count)
        var wordCounts: [Int: Int] = [:]
        wordCounts.reserveCapacity(6236)
        var ayahPages: [Int: Int] = [:]
        ayahPages.reserveCapacity(6236)
        for p in pages {
            for l in p.lines {
                for w in l.words where counts.indices.contains(w.surah - 1) {
                    if w.index == 0 { ayahPages[key(w.surah, w.ayah)] = p.number }
                    counts[w.surah - 1] = max(counts[w.surah - 1], w.ayah)
                    // علامة رأس الآية آخر وحداتها، فترتيبها هو عدد الكلمات قبلها.
                    if w.isEnd { wordCounts[key(w.surah, w.ayah)] = w.index }
                }
            }
        }
        return MadinahBook(basmala: raw.basmala, titles: raw.titles, pages: pages,
                           ayahCounts: counts, wordCounts: wordCounts, ayahPages: ayahPages)
    }
}

// MARK: - الرصّ

struct MadinahPlacedWord {
    let word: MadinahWord
    /// موضع الكلمة في إحداثيات الصفحة (الأصل أعلى اليسار).
    let rect: CGRect
    /// خطّ الأساس من أعلى الصفحة.
    let baseline: CGFloat
    /// ضغطٌ أفقي يسير للسطر الذي يطول عن العرض (١ = بلا ضغط).
    let squeeze: CGFloat
    let line: CTLine
}

struct MadinahPlacedLine {
    let source: MadinahLine
    /// شريط السطر كاملًا بعرض الصفحة.
    let rect: CGRect
    let baseline: CGFloat
    let words: [MadinahPlacedWord]
    /// نصّ العنوان أو البسملة موسَّطًا — nil في أسطر النصّ.
    let centered: (line: CTLine, origin: CGPoint, width: CGFloat)?
}

struct MadinahPageLayout {
    let page: MadinahPage
    let size: CGSize
    let fontSize: CGFloat
    let lineHeight: CGFloat
    let lines: [MadinahPlacedLine]

    /// الكلمة عند نقطة: السطر بشريطه كاملًا، ثم أقرب كلمةٍ أفقيًّا — فالفراغ
    /// بين كلمتين لمسةٌ على أقربهما لا لمسةٌ ضائعة.
    func word(at point: CGPoint) -> MadinahWord? {
        guard let line = lines.first(where: { $0.rect.minY <= point.y && point.y < $0.rect.maxY }),
              !line.words.isEmpty else { return nil }
        var best: MadinahPlacedWord?
        var bestDistance = CGFloat.greatestFiniteMagnitude
        for w in line.words {
            let d = point.x < w.rect.minX ? w.rect.minX - point.x
                  : point.x > w.rect.maxX ? point.x - w.rect.maxX : 0
            if d < bestDistance { bestDistance = d; best = w }
        }
        // خارج طرفَي السطر الموسَّط بمسافةٍ بعيدة: لا آية هناك.
        return bestDistance <= lineHeight ? best?.word : nil
    }

    /// مستطيلات الآية سطرًا سطرًا (من أول كلمةٍ لها في السطر إلى آخرها، بما
    /// بينهما من فراغ الضبط) — لشريط التظليل.
    func bands(surah: Int, ayah: Int) -> [CGRect] {
        var out: [CGRect] = []
        for line in lines {
            var union: CGRect?
            for w in line.words where w.word.surah == surah && w.word.ayah == ayah {
                union = union.map { $0.union(w.rect) } ?? w.rect
            }
            if let union {
                out.append(CGRect(x: union.minX, y: line.rect.minY, width: union.width, height: line.rect.height))
            }
        }
        return out
    }

    /// علامة رأس الآية في هذه الصفحة إن وقعت فيها.
    func endMarker(surah: Int, ayah: Int) -> MadinahPlacedWord? {
        for line in lines {
            if let w = line.words.first(where: { $0.word.isEnd && $0.word.surah == surah && $0.word.ayah == ayah }) {
                return w
            }
        }
        return nil
    }
}

enum MadinahTypesetter {
    static let fontName = "KFGQPCHAFSUthmanicScript-Regula"

    /// عرض السطر التامّ بوحدة حجم الخطّ: حجم الخطّ = عرض الصفحة ÷ هذا.
    ///
    /// في المطبوع يساوي الخطّاط بين الأسطر بمدّ الحروف، وخطّ الحاسوب واحدُ
    /// القياس فتتفاوت أسطره طولًا (بين ١٢ و٢٠ من هذه الوحدة). فيُختار العرض
    /// قرب الوسط، ويُسوّى السطر عليه بثلاثة: فراغ الكلمات أولًا، ثم مطٌّ أفقي
    /// يسير للحروف، ثم ضغطٌ يسير لما طال — وكلٌّ بحدٍّ لا تلحظه العين.
    static let emsPerLine: CGFloat = 17.0
    /// فراغ الكلمات بوحدة حجم الخطّ: أدناه، ومعتدله، وما يُمدّ إليه قبل مطّ الحروف.
    static let minGap: CGFloat = 0.10
    static let normalGap: CGFloat = 0.22
    static let softGap: CGFloat = 0.36
    /// أقصى مطٍّ أفقي للحروف.
    static let maxStretch: CGFloat = 1.12
    /// خاتمة السورة القصيرة تُوسَّط كما في المطبوع بدل أن تُمطّ على العرض.
    static let centerBelow: CGFloat = 0.72
    /// والسطر الذي لا يملأ العرض إلا بفراغٍ فاحش يُوسَّط كذلك.
    static let maxGap: CGFloat = 1.5
    /// نسبة ارتفاع السطر إلى حجم الخطّ: أدناها وأعدلها.
    static let minLeading: CGFloat = 1.62
    static let idealLeading: CGFloat = 1.86

    static func font(size: CGFloat) -> CTFont {
        CTFontCreateWithName(fontName as CFString, size, nil)
    }

    /// حجم الخطّ الذي يملأ العرض.
    static func fontSize(forWidth width: CGFloat) -> CGFloat { width / emsPerLine }

    static func ctLine(_ text: String, font: CTFont) -> CTLine {
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
            NSAttributedString.Key(kCTLanguageAttributeName as String): "ar",
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    }

    static func width(of line: CTLine) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    /// ضبط سطرٍ واحد على العرض: فراغ الكلمات، ومعامل عرض الحروف (١ = كما هي)،
    /// وهل يُوسَّط. `sum` مجموع أعراض الكلمات و`count` عددها، بوحدة النقاط.
    static func justify(sum: CGFloat, count: Int, width: CGFloat, fontSize: CGFloat,
                        endsSurah: Bool, forceCenter: Bool = false)
        -> (gap: CGFloat, scale: CGFloat, centered: Bool) {
        let gaps = CGFloat(max(0, count - 1))
        let natural = sum + gaps * normalGap * fontSize
        if natural > width {
            // يطول: يضيق الفراغ إلى أدناه، ثم تُضغط الحروف.
            let tight = sum + gaps * minGap * fontSize
            if tight <= width { return ((width - sum) / max(1, gaps), 1, false) }
            // بلا حدٍّ أدنى: السطر لا يخرج عن الصفحة أبدًا، وما يبلغ هذا الضغط إلا أسطرٌ معدودة.
            let scale = width / tight
            return (minGap * fontSize * scale, scale, false)
        }
        if forceCenter || gaps == 0 || (endsSurah && natural < width * centerBelow) {
            return (normalGap * fontSize, 1, true)
        }
        // يقصر: يتّسع الفراغ إلى حدّه اللطيف، ثم تُمطّ الحروف، ثم يأخذ الفراغ ما بقي.
        let soft = sum + gaps * softGap * fontSize
        if soft >= width { return ((width - sum) / gaps, 1, false) }
        let scale = min(maxStretch, (width - gaps * softGap * fontSize) / sum)
        let gap = (width - sum * scale) / gaps
        if gap > maxGap * fontSize { return (normalGap * fontSize, 1, true) }
        return (gap, scale, false)
    }

    /// يرصّ الصفحة في مستطيل النصّ `size`: خمسة عشر سطرًا متساوية الارتفاع،
    /// كل سطرٍ مضبوطٌ على الحافّتين كالمطبوع.
    static func layout(page: MadinahPage, book: MadinahBook, size: CGSize) -> MadinahPageLayout {
        // صفحتا الافتتاح أسطرٌ قليلة موسَّطة: يُترك لأطولها هامشٌ يسير عن الحافّتين.
        let reference = page.isOpening ? size.width * 0.96 : size.width
        var fontSize = fontSize(forWidth: reference)
        let slots = CGFloat(page.isOpening ? 8 : 15)
        var lineHeight = size.height / slots
        // الارتفاع أضيق من أن يحمل الخطّ بتباعده الأدنى: يصغر الخطّ ليدخل.
        if lineHeight < fontSize * minLeading { fontSize = lineHeight / minLeading }
        // والأوسع لا يُفرَّق فوق المعقول: الأسطر تتوسّط الارتفاع.
        if page.isOpening { lineHeight = min(lineHeight, fontSize * 2.5) }
        let font = font(size: fontSize)
        let titleFont = self.font(size: fontSize * 0.86)
        let ascent = CTFontGetAscent(font), descent = CTFontGetDescent(font)
        let blockHeight = lineHeight * slots
        let top = (size.height - blockHeight) / 2
        let firstNumber = page.lines.first?.number ?? 1

        var placed: [MadinahPlacedLine] = []
        placed.reserveCapacity(page.lines.count)
        for line in page.lines {
            let slot = CGFloat(page.isOpening ? line.number - firstNumber : line.number - 1)
            let rect = CGRect(x: 0, y: top + slot * lineHeight, width: size.width, height: lineHeight)
            // خطّ الأساس يوسّط جسم الحرف (صعوده وهبوطه) في شريط السطر.
            let baseline = rect.minY + (lineHeight - (ascent + descent)) / 2 + ascent

            switch line.kind {
            case .header, .basmala:
                let text = line.kind == .header ? book.title(line.surah) : (line.text ?? book.basmala)
                let ct = ctLine(text, font: line.kind == .header ? titleFont : font)
                let w = width(of: ct)
                let origin = CGPoint(x: (size.width - w) / 2, y: baseline)
                placed.append(MadinahPlacedLine(source: line, rect: rect, baseline: baseline, words: [],
                                                centered: (ct, origin, w)))
            case .text:
                let cts = line.words.map { ctLine($0.text, font: font) }
                let widths = cts.map { width(of: $0) }
                let total = widths.reduce(0, +)
                let last = line.words.last
                let endsSurah = last.map { $0.isEnd && $0.ayah == book.ayahCount($0.surah) } ?? false
                let fit = justify(sum: total, count: widths.count, width: size.width, fontSize: fontSize,
                                  endsSurah: endsSurah, forceCenter: page.isOpening)
                let gap = fit.gap
                let squeeze = fit.scale
                let used = total * squeeze + CGFloat(max(0, widths.count - 1)) * gap
                var right = fit.centered ? (size.width + used) / 2 : size.width
                var words: [MadinahPlacedWord] = []
                words.reserveCapacity(cts.count)
                for (i, ct) in cts.enumerated() {
                    let w = widths[i] * squeeze
                    let x = right - w
                    words.append(MadinahPlacedWord(word: line.words[i],
                                                   rect: CGRect(x: x, y: rect.minY, width: w, height: lineHeight),
                                                   baseline: baseline, squeeze: squeeze, line: ct))
                    right = x - gap
                }
                placed.append(MadinahPlacedLine(source: line, rect: rect, baseline: baseline, words: words, centered: nil))
            }
        }
        return MadinahPageLayout(page: page, size: size, fontSize: fontSize, lineHeight: lineHeight, lines: placed)
    }

    /// يرسم كلمةً في سياقٍ أصلُه أعلى اليسار (سياق SwiftUI وUIKit).
    static func draw(_ line: CTLine, at origin: CGPoint, squeeze: CGFloat = 1, in cg: CGContext) {
        cg.saveGState()
        cg.translateBy(x: origin.x, y: origin.y)
        cg.scaleBy(x: squeeze, y: -1)
        cg.textMatrix = .identity
        cg.textPosition = .zero
        CTLineDraw(line, cg)
        cg.restoreGState()
    }
}

// MARK: - مقاس الصفحة

/// مقاس صفحة المصحف في المتاح من الشاشة: عرض النصّ وارتفاعه، وما حوله من إطار.
///
/// الصفحة المطبوعة ثابتة النسبة، والشاشات لا: الهاتف القائم يسعها كاملة،
/// والمائل أقصر من أن يحملها فتُمرَّر، واللوح أعرض من أن تملأه فتتوسّطه.
struct MadinahPageMetrics: Equatable {
    /// سُمك شريط الإطار المزخرف.
    static let band: CGFloat = 12
    /// ما بين الإطار والنصّ أفقيًّا.
    static let pad: CGFloat = 7
    /// رأس الصفحة (السورة ورقم الصفحة والجزء) داخل الإطار، وتحت النصّ فسحةٌ يسيرة —
    /// رقم الصفحة صار في الرأس فلا ذيل له.
    static let header: CGFloat = 26
    static let footer: CGFloat = 12
    /// ما بين حافّة الشاشة والإطار.
    static let outer: CGFloat = 8
    /// أعرض نصٍّ يُقرأ: فوقه يكبر الخطّ عن حاجة العين (اللوح).
    static let maxTextWidth: CGFloat = 620
    static let maxLeading: CGFloat = 2.05
    /// دون هذه النسبة من خطّ العرض لا تُصغَّر الصفحة لتدخل: تُمرَّر.
    static let shrinkFloor: CGFloat = 0.80

    let textSize: CGSize
    let scrolls: Bool
    /// ما فوق النصّ داخل الإطار: الرأس، أو فسحة الذيل نفسها في «القراءة الصافية»
    /// حيث لا رأس — فتتوسّط الأسطر الإطار.
    var top: CGFloat = MadinahPageMetrics.header

    /// حجم الإطار كاملًا.
    var pageSize: CGSize {
        CGSize(width: textSize.width + 2 * (Self.band + Self.pad),
               height: textSize.height + 2 * Self.band + top + Self.footer)
    }

    /// موضع النصّ داخل الإطار.
    var textOrigin: CGPoint { CGPoint(x: Self.band + Self.pad, y: Self.band + top) }

    var fontSize: CGFloat { MadinahTypesetter.fontSize(forWidth: textSize.width) }

    /// في «القراءة الصافية» يبقى مقاس النصّ نفسه (فلا يُعاد رصّ الأسطر)، ويقصر
    /// الإطار بقدر الرأس الغائب.
    static func fit(available: CGSize, pure: Bool = false) -> MadinahPageMetrics {
        let top = pure ? footer : header
        let chromeH = 2 * (outer + band + pad)
        let chromeV = 2 * band + header + footer
        let width = max(120, min(available.width - chromeH, maxTextWidth))
        let byWidth = MadinahTypesetter.fontSize(forWidth: width)
        let room = max(0, available.height - chromeV)
        let byHeight = room / 15 / MadinahTypesetter.minLeading
        if byHeight >= byWidth {
            // يسع: الخطّ بعرضه، والأسطر تتنفّس بما زاد إلى حدّ.
            let lineHeight = min(room / 15, byWidth * maxLeading)
            return MadinahPageMetrics(textSize: CGSize(width: width, height: lineHeight * 15), scrolls: false, top: top)
        }
        if byHeight >= byWidth * shrinkFloor {
            // يضيق قليلًا: تصغر الصفحة كلّها بنسبتها لتدخل بلا تمرير.
            let w = byHeight * MadinahTypesetter.emsPerLine
            return MadinahPageMetrics(textSize: CGSize(width: w, height: room), scrolls: false, top: top)
        }
        // أقصر من أن يحملها (الهاتف المائل): تبقى بعرضها وتُمرَّر.
        let lineHeight = byWidth * MadinahTypesetter.idealLeading
        return MadinahPageMetrics(textSize: CGSize(width: width, height: lineHeight * 15), scrolls: true, top: top)
    }
}
