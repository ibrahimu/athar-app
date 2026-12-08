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

    /// بسملة المجمع بخطّه — لما يُعرض من السور كاملًا خارج صفحة المصحف.
    static var uthmaniBasmala: String? {
        guard MadinahMushaf.isAvailable else { return nil }
        return MadinahMushaf.book?.basmala
    }

    /// نصّ التطبيق المدقَّق: للنسخ، وللنسخ إلى الحافظة، ولقارئ الشاشة.
    static func plain(_ refs: [AyahRef]) -> String {
        refs.compactMap { Quran.text($0) }.joined(separator: " ")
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
        case .reader:  return store.readingMode == .madinah || store.readingMode == .comfort
        }
    }

    var body: some View {
        if wantsUthmani, let text = AyahTypography.uthmani(refs, marker: marker) {
            Text(text)
                .font(.custom(AyahTypography.uthmaniFontName,
                              size: size * AyahTypography.uthmaniScale * scale, relativeTo: .body))
                .foregroundStyle(color)
                .lineSpacing(AyahTypography.uthmaniLineSpacing)
                .multilineTextAlignment(alignment)
                .lineLimit(lineLimit)
                .accessibilityLabel(AyahTypography.plain(refs))
        } else {
            Text(AyahTypography.plain(refs))
                .font(Theme.dhikrFont(size: size, scale: scale))
                .foregroundStyle(color)
                .lineSpacing(naskhSpacing)
                .multilineTextAlignment(alignment)
                .lineLimit(lineLimit)
        }
    }
}
