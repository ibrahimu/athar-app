import SwiftUI

// MARK: - خط الآيات
//
// الآية خارج صفحة المصحف — في «عبارات» والعلامات والأحكام وغيرها — كانت تُكتب بخط
// النسخ، وصفحة المصحف نفسها بخط المجمع العثماني؛ فتبدو الآية الواحدة في التطبيق
// الواحد بوجهين. الأصل الآن أن تُرسم حيثما وردت بخط المصحف ونصّ المجمع وعلامة
// رأسها، والنسخ اختيارٌ لمن أراده.
//
// ولا يُبدَّل هنا خطٌّ على نصٍّ بغير ترميزه: خط المجمع لا يُعطى إلا نصَّ المجمع
// المقروء من جدوله بمرجع الآية، ونصّ التطبيق المدقَّق يبقى للنسخ. فإن غاب الخط أو
// الجدول أو آيةٌ واحدة من المطلوب عُرض الكلّ بالنسخ — لا يُخلط خطّان في آية.

enum AyahFont: String, CaseIterable, Identifiable {
    /// خط حفص العثماني من مجمع الملك فهد، بنصّ المجمع نفسه — وهو الأصل.
    case uthmani
    /// النسخ الذي تُكتب به الأذكار والأحاديث.
    case naskh

    var id: String { rawValue }

    var title: String {
        switch self {
        case .uthmani: return loc("عثماني")
        case .naskh:   return loc("نسخ")
        }
    }

    var detail: String {
        switch self {
        case .uthmani: return loc("خط المصحف")
        case .naskh:   return loc("خط الأذكار")
        }
    }
}

extension AtharStore {
    private static let ayahFontKey = "athar.ayahFont"

    /// خط الآيات خارج صفحة المصحف. الأصل العثماني؛ لا يُخزَّن إلا اختيارُ من بدّله.
    var ayahFont: AyahFont {
        get { AyahFont(rawValue: defaults.string(forKey: Self.ayahFontKey) ?? "") ?? .uthmani }
        set { defaults.set(newValue.rawValue, forKey: Self.ayahFontKey); objectWillChange.send() }
    }
}

// MARK: - النصّ

enum AyahTypography {
    /// خط المجمع أصغر جِرمًا من النسخ عند الحجم نفسه وأطول ساقًا، فيُكبَّر قليلًا ويُضمّ سطره.
    static let uthmaniScale: CGFloat = 1.18
    static let uthmaniLineSpacing: CGFloat = 2
    static var uthmaniFontName: String { MadinahTypesetter.fontName }

    /// نصّ المجمع للآيات كما في صفحاتها، كلٌّ بعلامة رأسها إن طُلبت — أو nil إن غاب
    /// الخط أو الجدول أو آيةٌ منها.
    static func uthmani(_ refs: [AyahRef], marker: Bool = true) -> String? {
        guard !refs.isEmpty, MadinahMushaf.isAvailable, let book = MadinahMushaf.book else { return nil }
        var parts: [String] = []
        parts.reserveCapacity(refs.count)
        for ref in refs {
            guard let text = book.text(surah: ref.surah, ayah: ref.ayah, withMarker: marker) else { return nil }
            parts.append(text)
        }
        return parts.joined(separator: " ")
    }

    /// أوائل كلمات الآية بنصّ المجمع. لا يُؤمَن أن تتطابق الكلمتان عدًّا في الترميزين
    /// في كل موضع، فلا يُعاد المقطع إلا إن طابقت حروفُه حروفَ مقابله في نصّ التطبيق المدقَّق.
    static func uthmaniPrefix(_ ref: AyahRef, words: Int) -> String? {
        guard words > 0, let whole = uthmani([ref], marker: false) else { return nil }
        let parts = whole.split(separator: " ")
        guard parts.count >= words else { return nil }
        let ours = parts.prefix(words).joined(separator: " ")
        guard skeleton(ours) == skeleton(plainPrefix(ref, words: words)) else { return nil }
        return ours
    }

    /// أوائل كلمات الآية بنصّ التطبيق.
    static func plainPrefix(_ ref: AyahRef, words: Int) -> String {
        (Quran.text(ref) ?? "").split(separator: " ").prefix(max(0, words)).joined(separator: " ")
    }

    /// مقطعٌ من الآية بنصّ التطبيق، والمقاطع ما بين علامات الوقف. يُقرأ من البيانات
    /// فلا يُكتب مقطعُ آيةٍ باليد. والقسمة على المحارف المفردة لا على الحروف المركّبة:
    /// علامة الوقف في هذا الترميز تلي مسافةً فتلتحم بها حرفًا واحدًا عند Swift، فلا
    /// تراها قسمةُ النصّ العادية كلمةً مستقلّة.
    static func plainClause(_ ref: AyahRef, _ index: Int) -> String? {
        guard let text = Quran.text(ref) else { return nil }
        var clauses: [[String]] = [[]]
        for slice in text.unicodeScalars.split(separator: " ") {
            let token = String(String.UnicodeScalarView(slice))
            if skeleton(token).isEmpty { clauses.append([]) } else { clauses[clauses.count - 1].append(token) }
        }
        let filled = clauses.filter { !$0.isEmpty }
        guard filled.indices.contains(index) else { return nil }
        return filled[index].joined(separator: " ")
    }

    /// مقطعٌ ما بين الوقفين بنصّ المجمع: يُعدّ موضعُ المقطع كلماتٍ في نصّ التطبيق
    /// ثم تُقتطع الكلمات نفسها من نصّ المجمع، ولا يُعاد إلا إن طابقت حروفُه الصحيحة
    /// حروفَ المقطع في نصّ التطبيق (الرسمان يختلفان في حروف المدّ لا في سواها).
    static func uthmaniClause(_ ref: AyahRef, _ index: Int) -> String? {
        guard let plain = Quran.text(ref),
              let clause = AyahTypography.plainClause(ref, index),
              let whole = AyahTypography.uthmani([ref], marker: false) else { return nil }
        func words(_ text: String) -> [String] {
            text.unicodeScalars.split(separator: " ")
                .map { String(String.UnicodeScalarView($0)) }
                .filter { !AyahTypography.skeleton($0).isEmpty }
        }
        // كلمات المقاطع السابقة في نصّ التطبيق.
        var offset = 0
        for i in 0..<index {
            guard let c = AyahTypography.plainClause(ref, i) else { return nil }
            offset += words(c).count
        }
        let count = words(clause).count
        let ours = words(whole)
        guard count > 0, ours.count >= offset + count, words(plain).count == ours.count else { return nil }
        var slice = Array(ours[offset..<(offset + count)])
        // علامة وقفٍ ملتحمةٌ بآخر كلمة (لا مسافة قبلها) لا تُعرض في المقطع.
        if var last = slice.last?.unicodeScalars {
            while let tail = last.last, (0x06D6...0x06DC).contains(tail.value) || tail.value == 0x20 {
                last.removeLast()
            }
            slice[slice.count - 1] = String(last)
        }
        let text = slice.joined(separator: " ")
        guard AyahTypography.consonants(text) == AyahTypography.consonants(clause) else { return nil }
        return text
    }

    /// هيكل الحروف: بلا تشكيلٍ ولا علامات، والياء المقصورة ياءً — فالترميزان
    /// (التطبيق والمجمع) يختلفان في الضبط لا في الحروف، وبه يُقابَل أحدهما بالآخر.
    static func skeleton(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars
        where scalar.properties.generalCategory == .otherLetter {
            out.append(scalar.value == 0x0649 ? Unicode.Scalar(0x064A)! : scalar)
        }
        return String(out)
    }

    /// هيكلٌ أرخى من `skeleton`: الحروف الصحيحة وحدها، بلا ألفٍ ولا واوٍ ولا ياءٍ ولا
    /// همزة، والمكرَّر المتوالي حرفًا واحدًا. فالرسم الإملائي (الأذكار) والعثماني
    /// (المصحف) يختلفان في حروف المدّ وكراسي الهمز ولامِ «الّيل» لا في سواها. يُقابَل
    /// به نصُّ ذكرٍ بآياته ليُعرف أهو الآياتُ تامّةً أم مقطعٌ منها.
    static func consonants(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        var last: Unicode.Scalar?
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars
        where scalar.properties.generalCategory == .otherLetter {
            switch scalar.value {
            case 0x0621, 0x0627, 0x0671, 0x0648, 0x0649, 0x064A: continue
            default:
                if scalar != last { out.append(scalar) }
                last = scalar
            }
        }
        return String(out)
    }

    /// شاهدٌ مقتطَعٌ من آية («ٱلْمَلِكُ ٱلْقُدُّوسُ» — الحشر: ٢٣) بنصّ المجمع: يُطلب موضع
    /// كلماته في نصّ التطبيق للآية، ثم تُؤخذ الكلمات نفسها من نصّ المجمع — فلا يُكتب
    /// حرف. ولا يُعاد إلا إن طابقت حروفُه الصحيحة حروفَ الشاهد، وإن كان الشاهد الآيةَ
    /// كلَّها عاد بعلامة رأسها.
    static func uthmaniFragment(_ fragment: String, in ref: AyahRef) -> String? {
        guard let plain = Quran.text(ref),
              let whole = uthmani([ref], marker: false) else { return nil }
        func words(_ text: String) -> [String] {
            text.unicodeScalars.split(separator: " ")
                .map { String(String.UnicodeScalarView($0)) }
                .filter { !skeleton($0).isEmpty }
        }
        let ours = words(plain), theirs = words(whole), wanted = words(fragment)
        let n = wanted.count
        guard n > 0, ours.count == theirs.count, ours.count >= n else { return nil }
        let target = wanted.map { consonants($0) }
        var start: Int?
        for i in 0...(ours.count - n) where (0..<n).allSatisfy({ consonants(ours[i + $0]) == target[$0] }) {
            start = i
            break
        }
        guard let i = start else { return nil }
        if i == 0, n == ours.count { return uthmani([ref], marker: true) }
        var slice = Array(theirs[i..<(i + n)])
        if var last = slice.last?.unicodeScalars {
            while let tail = last.last, (0x06D6...0x06DC).contains(tail.value) || tail.value == 0x20 {
                last.removeLast()
            }
            slice[slice.count - 1] = String(last)
        }
        let text = slice.joined(separator: " ")
        guard consonants(text) == consonants(fragment) else { return nil }
        return text
    }

    /// مرجع الآية من سطر عزوٍ بصيغة «البقرة: 255» — باسم السورة كما في بيانات المصحف.
    static func ref(citation: String) -> AyahRef? {
        let parts = citation.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, let n = Int(Digits.apply(parts[1], style: .latn)),
              let surah = Quran.surahs.first(where: { $0.name == parts[0] || "سورة " + $0.name == parts[0] }),
              n >= 1, n <= surah.ayahCount else { return nil }
        return AyahRef(surah: surah.id, ayah: n)
    }

    /// كلمات الآية بنصّ المجمع، بلا علامة رأسها — لمن يرصّ الآية كلمةً كلمة
    /// (صفحة القارئ المتّصلة والمؤطَّرة). nil إن غاب الخط أو الجدول.
    static func uthmaniWords(_ ref: AyahRef) -> [String]? {
        guard let whole = uthmani([ref], marker: false) else { return nil }
        let words = whole.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        return words.isEmpty ? nil : words
    }

    /// خط الآية في القارئ: خط المجمع إن توفّر (بتكبيره المعتاد)، وإلا النسخ.
    static func readerFont(size: CGFloat, scale: Double = 1) -> Font {
        MadinahMushaf.isAvailable
            ? .custom(uthmaniFontName, size: size * uthmaniScale * scale, relativeTo: .body)
            : Theme.dhikrFont(size: size, scale: scale)
    }

    /// بسملة القارئ: بسملة المجمع بخطّه، وإلا بسملة التطبيق بالنسخ — لا يُخلط النصّ بغير خطّه.
    static func readerBasmala(size: CGFloat, scale: Double = 1) -> (text: String, font: Font) {
        if let b = uthmaniBasmala {
            return (b, .custom(uthmaniFontName, size: size * uthmaniScale * scale, relativeTo: .body))
        }
        return (Quran.basmalah, Theme.dhikrFont(size: size, scale: scale))
    }

    /// بسملة المجمع بخطّه — لما يُعرض من السور كاملًا خارج صفحة المصحف.
    static var uthmaniBasmala: String? {
        guard MadinahMushaf.isAvailable else { return nil }
        return MadinahMushaf.book?.basmala
    }

    /// نصّ التطبيق المدقَّق: للنسخ، وللنسخ إلى الحافظة، ولقارئ الشاشة.
    static func plain(_ refs: [AyahRef]) -> String {
        refs.compactMap { Quran.text($0) }.joined(separator: " ")
    }

    /// نصّ التطبيق بالنسخ، وبعد كل آيةٍ علامة رأسها برقمٍ بالصيغة المختارة — خطّ النسخ
    /// يجمع U+06DD مع الصيغتين. العلامة زخرفةٌ لا تمسّ كلمات الآية.
    static func plainMarked(_ refs: [AyahRef]) -> String {
        refs.compactMap { ref in Quran.text(ref).map { $0 + "\u{00A0}\u{06DD}" + ref.ayah.digits } }
            .joined(separator: " ")
    }

    /// النصّ والخطّ معًا لمن يرسم خارج `AyahText` (بطاقات المشاركة المصوَّرة):
    /// إمّا نصّ المجمع بخطّه، وإمّا نصّ التطبيق بالنسخ — ولا ثالث.
    static func resolved(_ refs: [AyahRef], font: AyahFont, marker: Bool = true)
        -> (text: String, fontName: String, isUthmani: Bool) {
        if font == .uthmani, let text = uthmani(refs, marker: marker) {
            return (text, uthmaniFontName, true)
        }
        return (plain(refs), "NotoNaskhArabic-Regular", false)
    }
}

// MARK: - ما كان من الأذكار آياتٍ تامّة

/// ذِكرٌ نصُّه آياتٌ تامّة — آية الكرسي، والمعوّذات، وخواتيم البقرة — يُرسم بخط المصحف
/// كسائر الآيات. الموضع من جدول التلاوة المستخرَج من عزو الدليل، ولا يُكتفى به: يُقابَل
/// نصُّ الذكر بآياته حرفًا بحرف، فما كان مقطعًا من آية («حسبنا الله ونعم الوكيل») بقي
/// بنصّه وخطّه كما ورد في الدليل.
struct DhikrPassage: Equatable {
    enum Lead: Equatable {
        case none
        /// بسملةُ السورة: تُرسم ببسملة المجمع.
        case basmala
        /// استعاذةٌ أو نحوها ممّا ليس قرآنًا: تبقى بنصّها ونسخها.
        case text(String)
    }

    let refs: [AyahRef]
    /// السطر الذي يسبق الآيات في نصّ الذكر.
    let lead: Lead

    static func resolve(category: String, dhikr: Dhikr) -> DhikrPassage? {
        guard let range = DhikrRecitation.range(category: category, dhikr: dhikr.id) else { return nil }
        let lines = dhikr.text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        guard let body = lines.last, lines.count <= 2 else { return nil }
        let refs = range.refs
        let ours = AyahTypography.consonants(body)
        guard !ours.isEmpty, ours == AyahTypography.consonants(AyahTypography.plain(refs)) else { return nil }
        guard lines.count == 2 else { return DhikrPassage(refs: refs, lead: .none) }
        let isBasmala = AyahTypography.consonants(lines[0]) == AyahTypography.consonants(Quran.basmalah)
        return DhikrPassage(refs: refs, lead: isBasmala ? .basmala : .text(lines[0]))
    }
}

// MARK: - العرض

/// آيةٌ أو آياتٌ متتابعة خارج صفحة المصحف.
///
/// `general` تتبع «خط الآيات» في الإعدادات. و`reader` لما يُفتح من داخل القارئ
/// (بطاقة خيارات الآية وورقة التفسير): تتبع الخطَّ الذي يقرأ به صاحبها صفحته،
/// كي لا يرى الآية التي نقرها للتوّ بخطٍّ غير الذي نقرها عليه.
struct AyahText: View {
    enum Rule { case general, reader }

    let refs: [AyahRef]
    var size: CGFloat
    var scale: Double
    var color: Color
    var alignment: TextAlignment
    var marker: Bool
    var lineLimit: Int?
    /// تباعد أسطر النسخ؛ خط المجمع له تباعده.
    var naskhSpacing: CGFloat
    var rule: Rule

    @EnvironmentObject private var store: AtharStore
    @Environment(\.dynamicTypeSize) private var dynamicType

    init(refs: [AyahRef], size: CGFloat = 19, scale: Double = 1, color: Color = Theme.ink,
         alignment: TextAlignment = .center, marker: Bool = true, lineLimit: Int? = nil,
         naskhSpacing: CGFloat = 10, rule: Rule = .general) {
        self.refs = refs
        self.size = size
        self.scale = scale
        self.color = color
        self.alignment = alignment
        self.marker = marker
        self.lineLimit = lineLimit
        self.naskhSpacing = naskhSpacing
        self.rule = rule
    }

    init(ref: AyahRef, size: CGFloat = 19, scale: Double = 1, color: Color = Theme.ink,
         alignment: TextAlignment = .center, marker: Bool = true, lineLimit: Int? = nil,
         naskhSpacing: CGFloat = 10, rule: Rule = .general) {
        self.init(refs: [ref], size: size, scale: scale, color: color, alignment: alignment,
                  marker: marker, lineLimit: lineLimit, naskhSpacing: naskhSpacing, rule: rule)
    }

    private var wantsUthmani: Bool {
        switch rule {
        case .general: return store.ayahFont == .uthmani
        // كل أوضاع القارئ ترسم الآية بخط المجمع الآن، فبطاقة الآية تتبعها.
        case .reader:  return true
        }
    }

    var body: some View {
        if wantsUthmani, let text = AyahTypography.uthmani(refs, marker: marker) {
            let pointSize = size * AyahTypography.uthmaniScale * scale
            AyahMarker.text(text, fontName: AyahTypography.uthmaniFontName,
                            size: AyahMarker.scaled(pointSize, dynamicType))
                .font(.custom(AyahTypography.uthmaniFontName, size: pointSize, relativeTo: .body))
                .foregroundStyle(color)
                .lineSpacing(AyahTypography.uthmaniLineSpacing)
                .multilineTextAlignment(alignment)
                .lineLimit(lineLimit)
                .accessibilityLabel(AyahTypography.plain(refs))
        } else {
            Text(marker ? AyahTypography.plainMarked(refs) : AyahTypography.plain(refs))
                .font(Theme.dhikrFont(size: size, scale: scale))
                .foregroundStyle(color)
                .lineSpacing(naskhSpacing)
                .multilineTextAlignment(alignment)
                .lineLimit(lineLimit)
                .accessibilityLabel(AyahTypography.plain(refs))
        }
    }
}
