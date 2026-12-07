import SwiftUI
import UIKit

// MARK: - استوديو الآيات
//
// آيةٌ أو آياتٌ متتابعة فوق صورة: ثابتةً تُحفظ صورة، أو متحركةً تُحفظ مقطعًا.
// النصّ من المصحف المضمَّن بمعرّفه كاملًا غير مقصوص — لا يُكتب هنا حرفٌ من القرآن،
// ولا يُحرَّر في الشاشة.

/// آياتٌ متتابعة من سورة واحدة.
struct StudioPassage: Equatable, Hashable {
    var surah: Int
    var from: Int
    var to: Int

    init(surah: Int, from: Int, to: Int) {
        let count = Quran.surah(surah)?.ayahCount ?? 1
        self.surah = surah
        self.from = max(1, min(from, count))
        self.to = max(self.from, min(to, count))
    }

    var refs: [AyahRef] { (from...to).map { AyahRef(surah: surah, ayah: $0) } }
    var surahName: String { Quran.surah(surah)?.name ?? "" }

    /// «سورة البقرة · الآية 255» أو «سورة البقرة · الآيات 285 – 286»، والسورة
    /// الكاملة باسمها وحده.
    var reference: String {
        let count = Quran.surah(surah)?.ayahCount ?? 0
        if from == 1, to == count { return loc("سورة %1$@", surahName) }
        if from == to { return loc("سورة %1$@ · الآية %2$@", surahName, from.counterText) }
        return loc("سورة %1$@ · الآيات %2$@ – %3$@", surahName, from.counterText, to.counterText)
    }

    /// عدد الكلمات بنصّ المصحف المضمَّن — به يُعرف أيتّسع النصّ لصورة واحدة.
    var wordCount: Int {
        refs.reduce(0) { $0 + (Quran.text($1)?.split(separator: " ").count ?? 0) }
    }

    /// أكثر ما تحمله صورةٌ واحدة بخطٍّ يُقرأ.
    static let maxWords = 130
    var fits: Bool { wordCount <= Self.maxWords }
}

/// مختاراتٌ جاهزة: مواضع مشهورة بمعرّفاتها، والعنوان اسمُ الموضع لا نصُّه.
struct StudioPreset: Identifiable, Equatable {
    let id: String
    let title: String
    let passage: StudioPassage

    private static func make(_ id: String, _ title: String, _ s: Int, _ a: Int, _ b: Int) -> StudioPreset {
        StudioPreset(id: id, title: title, passage: StudioPassage(surah: s, from: a, to: b))
    }

    static let all: [StudioPreset] = [
        make("kursi", loc("آية الكرسي"), 2, 255, 255),
        make("baqarah-end", loc("خواتيم البقرة"), 2, 285, 286),
        make("fatihah", loc("الفاتحة"), 1, 1, 7),
        make("ikhlas", loc("الإخلاص"), 112, 1, 4),
        make("falaq", loc("الفلق"), 113, 1, 5),
        make("nas", loc("الناس"), 114, 1, 6),
        make("nur", loc("آية النور"), 24, 35, 35),
        make("hashr-end", loc("خواتيم الحشر"), 59, 22, 24),
        make("yusr", loc("اليسر بعد العسر"), 94, 5, 6),
        make("tawakkul", loc("التوكل"), 65, 3, 3),
        make("rahmah", loc("سعة الرحمة"), 39, 53, 53),
        make("tumaninah", loc("طمأنينة القلب"), 13, 28, 28),
        make("dhikr", loc("الذكر والشكر"), 2, 152, 152),
        make("shukr", loc("زيادة الشاكرين"), 14, 7, 7),
        make("qurb", loc("قرب الله وإجابته"), 2, 186, 186),
        make("dhunnun", loc("دعاء ذي النون"), 21, 87, 88),
        make("hasanah", loc("دعاء الحسنتين"), 2, 201, 201),
        make("thabat", loc("دعاء الثبات"), 3, 8, 8),
        make("ahl", loc("دعاء الأهل والذرية"), 25, 74, 74),
        make("musa", loc("دعاء موسى عليه السلام"), 20, 25, 28),
        make("salat", loc("الصلاة على النبي ﷺ"), 33, 56, 56),
        make("asr", loc("العصر"), 103, 1, 3),
        make("duha", loc("الضحى"), 93, 1, 11),
        make("sharh", loc("الشرح"), 94, 1, 8),
        make("kawthar", loc("الكوثر"), 108, 1, 3),
    ]
}

// MARK: - الخيارات

enum StudioFont: String, CaseIterable, Identifiable {
    case mushaf, naskh
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mushaf: return loc("خط المصحف")
        case .naskh:  return loc("النسخ")
        }
    }
    /// خط المصحف (حفص، مجمع الملك فهد) لا يُعرض إلا إن حُمّل مع نصّه.
    static var available: [StudioFont] { MadinahMushaf.isAvailable ? [.mushaf, .naskh] : [.naskh] }
    static var preferred: StudioFont { MadinahMushaf.isAvailable ? .mushaf : .naskh }
}

enum StudioMotion: String, CaseIterable, Identifiable {
    case still, fade, byAyah, byWord
    var id: String { rawValue }
    var title: String {
        switch self {
        case .still:  return loc("ثابتة")
        case .fade:   return loc("ظهور هادئ")
        case .byAyah: return loc("آية آية")
        case .byWord: return loc("كلمة كلمة")
        }
    }
    var icon: String {
        switch self {
        case .still:  return "photo"
        case .fade:   return "circle.lefthalf.filled"
        case .byAyah: return "text.line.first.and.arrowtriangle.forward"
        case .byWord: return "text.cursor"
        }
    }
    var isAnimated: Bool { self != .still }

    /// ما يُعرض من الحركات لهذا النص. «آية آية» تعرض كل آيةٍ وحدها ثم التي تليها،
    /// فلا معنى لها في آيةٍ واحدة — كانت فيها هي «ظهور هادئ» نفسها باسمٍ آخر.
    static func available(ayahCount: Int) -> [StudioMotion] {
        ayahCount > 1 ? allCases : allCases.filter { $0 != .byAyah }
    }
}

enum StudioAspect: String, CaseIterable, Identifiable {
    case story, portrait, square
    var id: String { rawValue }
    var title: String {
        switch self {
        case .story:    return loc("قصة 9:16")
        case .portrait: return loc("منشور 4:5")
        case .square:   return loc("مربع 1:1")
        }
    }
    /// مقاس التصدير بالبكسل.
    var pixels: CGSize {
        switch self {
        case .story:    return CGSize(width: 1080, height: 1920)
        case .portrait: return CGSize(width: 1080, height: 1350)
        case .square:   return CGSize(width: 1080, height: 1080)
        }
    }
    var ratio: CGFloat { pixels.width / pixels.height }
}

/// لون النص: أيُّ لون. المقترحة أولًا (تتبع الخلفية)، ثم الجدول كاملًا، ثم منتقي النظام.
struct StudioInk: Equatable, Hashable, Identifiable {
    /// 0xRRGGBB.
    let hex: UInt32
    var id: UInt32 { hex }

    init(hex: UInt32) { self.hex = hex & 0xFFFFFF }

    /// من لونٍ اختاره صاحبه في منتقي النظام.
    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> UInt32 { UInt32((min(1, max(0, v)) * 255).rounded()) }
        self.init(hex: byte(r) << 16 | byte(g) << 8 | byte(b))
    }

    /// من صبغةٍ (بالدرجات) وتشبّعٍ وسطوع — به يُبنى الجدول.
    init(hue: Double, saturation: Double, brightness: Double) {
        let h = (hue.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 60
        let c = brightness * saturation
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
        let m = brightness - c
        let (r, g, b): (Double, Double, Double)
        switch Int(h) {
        case 0:  (r, g, b) = (c, x, 0)
        case 1:  (r, g, b) = (x, c, 0)
        case 2:  (r, g, b) = (0, c, x)
        case 3:  (r, g, b) = (0, x, c)
        case 4:  (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        func byte(_ v: Double) -> UInt32 { UInt32(((v + m) * 255).rounded()) }
        self.init(hex: byte(r) << 16 | byte(g) << 8 | byte(b))
    }

    static let white = StudioInk(hex: 0xFFFFFF)
    static let cream = StudioInk(hex: 0xF6EBD2)
    static let gold  = StudioInk(hex: 0xE9C877)
    static let ink   = StudioInk(hex: 0x1C211D)

    var color: Color { Color(hex: hex) }

    /// اسمُ اللون إن كان من المسمَّيات؛ وما سواها يُرى ولا يُسمّى.
    var title: String? {
        switch self {
        case .white: return loc("أبيض")
        case .cream: return loc("عاجي")
        case .gold:  return loc("ذهبي")
        case .ink:   return loc("داكن")
        default:     return nil
        }
    }

    /// الإضاءة النسبية (0 أسود، 1 أبيض) بمعادلة WCAG.
    var luminance: Double {
        func linear(_ shift: UInt32) -> Double {
            let v = Double((hex >> shift) & 0xFF) / 255
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }

    /// الحبر الداكن للخلفيات الفاتحة: ظلُّه فاتح لا داكن.
    var isDark: Bool { luminance < 0.30 }

    // MARK: المقترحة

    /// ألوانٌ تليق بهذه الخلفية: الأبيض والعاجي والذهبي ولمسةٌ من لون الخلفية نفسها
    /// للداكنة، وأحبارٌ عميقة للفاتحة. وفوق صورة المستخدم الطرفان معًا.
    static func suggested(for backdrop: StudioBackdrop, photo: Bool) -> [StudioInk] {
        let lights: [StudioInk] = [.white, .cream, .gold]
        let darks: [StudioInk] = [.ink, StudioInk(hex: 0x0F4A38), StudioInk(hex: 0x1B2748),
                                  StudioInk(hex: 0x4A3320), StudioInk(hex: 0x5A1F2B), StudioInk(hex: 0x8A6A2B)]
        if photo { return lights + [StudioInk(hex: 0xDDE2E8), .ink, StudioInk(hex: 0x1B2748)] }
        if backdrop.isLight { return darks }
        return lights + [backdrop.tint, StudioInk(hex: 0xDDE2E8), StudioInk(hex: 0xCDEBDD)]
            .filter { !lights.contains($0) }
    }

    // MARK: الجدول

    /// أعمدة الجدول: صبغاتٌ من الأحمر إلى الوردي.
    static let paletteHues: [Double] = [4, 26, 44, 90, 145, 174, 200, 222, 262, 320]
    /// صفوفه: من الأفتح إلى الأعمق (تشبّع، سطوع).
    private static let paletteTones: [(Double, Double)] = [
        (0.14, 1.00), (0.30, 0.98), (0.52, 0.94), (0.72, 0.82), (0.80, 0.60), (0.78, 0.36),
    ]

    /// الجدول كاملًا صفًّا صفًّا: صفُّ الرماديات من الأبيض إلى الأسود، ثم الصبغات
    /// بدرجاتها. كل الصفوف بطول واحد.
    static let palette: [[StudioInk]] = {
        let n = paletteHues.count
        let greys = (0..<n).map { i -> StudioInk in
            let v = UInt32((255 * (1 - Double(i) / Double(n - 1))).rounded())
            return StudioInk(hex: v << 16 | v << 8 | v)
        }
        return [greys] + paletteTones.map { tone in
            paletteHues.map { StudioInk(hue: $0, saturation: tone.0, brightness: tone.1) }
        }
    }()
}

/// خلفياتٌ مرسومة بالشيفرة — لا صورَ مضمَّنة لها حقوق. وصورةُ المستخدم خيارٌ بجانبها.
enum StudioBackdrop: String, CaseIterable, Identifiable {
    case night, minarets, dunes, mountains, dawn, emerald, sea, sand, plum, charcoal, pearl
    var id: String { rawValue }

    /// مشهدٌ يُرسم أسفل اللوحة فوق التدرّج.
    enum Scene { case minarets, dunes, mountains }
    var scene: Scene? {
        switch self {
        case .minarets:  return .minarets
        case .dunes:     return .dunes
        case .mountains: return .mountains
        default:         return nil
        }
    }

    var title: String {
        switch self {
        case .night:    return loc("ليل")
        case .minarets: return loc("مآذن")
        case .dunes:    return loc("كثبان")
        case .mountains: return loc("جبال")
        case .dawn:     return loc("فجر")
        case .emerald:  return loc("زمرد")
        case .sea:      return loc("بحر")
        case .sand:     return loc("رمل")
        case .plum:     return loc("بنفسج")
        case .charcoal: return loc("فحم")
        case .pearl:    return loc("لؤلؤ")
        }
    }
    var colors: [Color] {
        switch self {
        case .night:    return [Color(hex: 0x0B1026), Color(hex: 0x16244F), Color(hex: 0x05070F)]
        case .minarets: return [Color(hex: 0x070C24), Color(hex: 0x16245C), Color(hex: 0x4B3A6E)]
        case .dunes:    return [Color(hex: 0x2A2147), Color(hex: 0xA4583F), Color(hex: 0xF0BE78)]
        case .mountains: return [Color(hex: 0x1B2748), Color(hex: 0x596A9A), Color(hex: 0xF2B48A)]
        case .dawn:     return [Color(hex: 0x1F2A5C), Color(hex: 0x8A4B72), Color(hex: 0xE2A25C)]
        case .emerald:  return [Color(hex: 0x0C3B2E), Color(hex: 0x14573F), Color(hex: 0x06201A)]
        case .sea:      return [Color(hex: 0x0E4A5C), Color(hex: 0x12617A), Color(hex: 0x082733)]
        case .sand:     return [Color(hex: 0x6B4A2B), Color(hex: 0x9A7343), Color(hex: 0x3B2816)]
        case .plum:     return [Color(hex: 0x3A1D45), Color(hex: 0x6A2E5C), Color(hex: 0x1C0E24)]
        case .charcoal: return [Color(hex: 0x23262B), Color(hex: 0x34383F), Color(hex: 0x101214)]
        case .pearl:    return [Color(hex: 0xF7F2E6), Color(hex: 0xECE3CF), Color(hex: 0xDDD0B4)]
        }
    }
    /// الخلفية الفاتحة يليق بها الحبر الداكن.
    var isLight: Bool { self == .pearl }
    /// لونُ نصٍّ فاتح من عائلة الخلفية نفسها — بين المقترحات.
    var tint: StudioInk {
        switch self {
        case .night:     return StudioInk(hex: 0xBFD0FF)
        case .minarets:  return StudioInk(hex: 0xD9CCFF)
        case .dunes:     return StudioInk(hex: 0xFFE3AC)
        case .mountains: return StudioInk(hex: 0xFFD9C2)
        case .dawn:      return StudioInk(hex: 0xFFD6A8)
        case .emerald:   return StudioInk(hex: 0xBFEBD3)
        case .sea:       return StudioInk(hex: 0xBDE8F2)
        case .sand:      return StudioInk(hex: 0xF5DFB8)
        case .plum:      return StudioInk(hex: 0xF0C9E6)
        case .charcoal:  return StudioInk(hex: 0xD9DDE3)
        case .pearl:     return .ink
        }
    }
    /// نجومٌ خافتة فوق خلفيات الليل.
    var hasStars: Bool { self == .night || self == .dawn || self == .minarets }
}

/// تصميمٌ كامل — ما يكفي لرسم الصورة نفسها مرّتين.
struct StudioDesign: Equatable {
    var passage = StudioPreset.all[0].passage
    var font = StudioFont.preferred
    var motion = StudioMotion.still
    var aspect = StudioAspect.story
    var ink = StudioInk.white
    var backdrop = StudioBackdrop.night
    /// صورةُ المستخدم تحلّ محلّ الخلفية المرسومة حين تُختار.
    var usesPhoto = false
    /// تعتيمٌ فوق الصورة ليُقرأ النص: من 0 إلى 0.8.
    var dim: Double = 0.45
    var pattern = true
    var signature = true
}

// MARK: - النص ووحداته

/// نصّ المقطع كاملًا ومواضع كلماته — به تُكشف الكلمات واحدةً واحدة والتخطيطُ ثابت.
struct StudioText: Equatable {
    let string: String
    /// نطاق كل كلمة في `string` (علامة رأس الآية مع آخر كلمة في آيتها).
    let words: [Range<String.Index>]
    /// فهرس آخر كلمة في كل آية.
    let ayahEnds: [Int]

    static func == (a: StudioText, b: StudioText) -> Bool { a.string == b.string }

    init(passage: StudioPassage, font: StudioFont) {
        var pieces: [[String]] = []
        for ref in passage.refs {
            let raw: String
            if font == .mushaf, let t = MadinahMushaf.book?.text(surah: ref.surah, ayah: ref.ayah, withMarker: true) {
                raw = t
            } else {
                // خطّ النسخ: علامة رأس الآية برقمها الهندي كما في المصاحف، ملتصقةً
                // بآخر كلمة بمسافةٍ لا تنكسر.
                let digits = String(ref.ayah).map { ch -> Character in
                    guard let v = ch.wholeNumberValue, let s = Unicode.Scalar(0x0660 + v) else { return ch }
                    return Character(s)
                }
                raw = (Quran.text(ref) ?? "") + "\u{00A0}\u{06DD}" + String(digits)
            }
            pieces.append(raw.split(separator: " ").map(String.init))
        }
        var string = ""
        var words: [Range<String.Index>] = []
        var ends: [Int] = []
        for ayah in pieces {
            for word in ayah {
                if !string.isEmpty { string += " " }
                let start = string.endIndex
                string += word
                words.append(start..<string.endIndex)
            }
            if !words.isEmpty { ends.append(words.count - 1) }
        }
        self.string = string
        self.words = words
        self.ayahEnds = ends
    }

    var ayahCount: Int { ayahEnds.count }

    /// فهارس كلمات الآية ذات الترتيب `k` في المقطع.
    func wordRange(ofAyah k: Int) -> ClosedRange<Int>? {
        guard ayahEnds.indices.contains(k) else { return nil }
        let first = k == 0 ? 0 : ayahEnds[k - 1] + 1
        return first <= ayahEnds[k] ? first...ayahEnds[k] : nil
    }

    /// نصّ الآية `k` وحدها كما هو في `string` — مقتطعٌ منه لا مكتوبٌ من جديد.
    func ayahString(_ k: Int) -> String {
        guard let range = wordRange(ofAyah: k) else { return "" }
        return String(string[words[range.lowerBound].lowerBound..<words[range.upperBound].upperBound])
    }

    /// ترتيب الآية التي فيها الكلمة `i`.
    func ayah(ofWord i: Int) -> Int { ayahEnds.firstIndex { i <= $0 } ?? max(0, ayahEnds.count - 1) }
}

// MARK: - الخطّ الزمني

/// متى تظهر كل كلمة — مصدرٌ واحد للمعاينة والتصدير، فما يُرى هو ما يُحفظ.
///
/// ثلاث حركات لا تتشابه: «ظهور هادئ» يُظهر المقطع كلَّه معًا؛ «آية آية» تعرض كل آيةٍ
/// وحدها ثم تنسحب للتي تليها؛ «كلمة كلمة» تبني المقطع كلمةً بعد كلمة. ومع التلاوة
/// (`voice`: مدة تسجيل كل آية) تتبع اللحظاتُ الصوتَ: تبدأ كل آيةٍ حين يبدأ قارئُها.
struct StudioTimeline: Equatable {
    /// لحظة بدء ظهور كل كلمة بالثواني.
    let starts: [Double]
    /// مدة ظهور الكلمة الواحدة.
    let fade: Double
    let duration: Double
    /// لحظة بدء كل آية (ظهورها، وتلاوتها إن وُجدت).
    let ayahStarts: [Double]
    /// الآيات تُعرض واحدةً واحدة لا مجتمعة («آية آية»).
    let solo: Bool
    /// الخطّ مبنيٌّ على تسجيل التلاوة.
    let voiced: Bool
    /// ترتيب آية كل كلمة.
    private let wordAyah: [Int]

    static let lead = 0.6          // صمتٌ قبل أول كلمة
    static let hold = 2.4          // بقاءٌ بعد آخر كلمة
    static let voiceHold = 1.6     // وبعد آخر التلاوة
    static let swap = 0.45         // انسحابُ الآية قبل التي تليها
    static let maxDuration = 75.0
    /// أطول تلاوةٍ يحملها مقطع: فوقها يُدَلّ على آياتٍ أقل.
    static let maxVoiceDuration = 150.0

    init(text: StudioText, motion: StudioMotion, voice: [Double]? = nil) {
        let n = text.words.count
        let ayahs = text.ayahCount
        // التلاوة لا تُعتمد إلا إن طابقت آياتِ النص عددًا وكانت مددُها صحيحة.
        let voice = voice.flatMap { $0.count == ayahs && !$0.isEmpty && $0.allSatisfy { $0 > 0 } ? $0 : nil }
        var starts = [Double](repeating: 0, count: n)
        var ayahStarts = [Double](repeating: 0, count: ayahs)
        var fade = 0.0
        var end = 0.0
        let wordAyah = (0..<n).map { text.ayah(ofWord: $0) }

        if motion != .still, let voice {
            var t = Self.lead
            for k in 0..<ayahs { ayahStarts[k] = t; t += voice[k] }
            end = t
            switch motion {
            case .still:
                break
            case .fade:
                fade = 1.6
                starts = [Double](repeating: Self.lead, count: n)
            case .byAyah:
                fade = 0.7
                for i in 0..<n { starts[i] = ayahStarts[wordAyah[i]] }
            case .byWord:
                fade = 0.4
                // لا توقيتَ لكل كلمةٍ في التسجيل، فتُوزَّع كلماتُ الآية على مدتها بحسب
                // حروفها، وتسبق الصوتَ قليلًا: الكلمة تُرى قبيل أن تُسمع لا بعدها.
                for k in 0..<ayahs {
                    guard let range = text.wordRange(ofAyah: k) else { continue }
                    let weights = range.map { Self.weight(String(text.string[text.words[$0]])) }
                    let total = max(1, weights.reduce(0, +))
                    var before = 0.0
                    for (offset, i) in range.enumerated() {
                        starts[i] = ayahStarts[k] + before / total * voice[k] * 0.86
                        before += weights[offset]
                    }
                }
            }
            self.duration = end + Self.voiceHold
            self.voiced = true
        } else {
            switch motion {
            case .still:
                break
            case .fade:
                fade = 1.6
                starts = [Double](repeating: Self.lead, count: n)
                ayahStarts = [Double](repeating: Self.lead, count: ayahs)
                end = Self.lead + fade + 3.2
            case .byWord:
                fade = 0.45
                // الوتيرة تسرع قليلًا مع طول النص حتى لا يطول المقطع.
                let step = n > 70 ? 0.34 : (n > 40 ? 0.40 : 0.48)
                for i in 0..<n { starts[i] = Self.lead + Double(i) * step }
                for k in 0..<ayahs { ayahStarts[k] = text.wordRange(ofAyah: k).map { starts[$0.lowerBound] } ?? Self.lead }
                end = (starts.last ?? Self.lead) + fade
            case .byAyah:
                fade = 0.9
                var t = Self.lead
                for k in 0..<ayahs {
                    guard let range = text.wordRange(ofAyah: k) else { continue }
                    ayahStarts[k] = t
                    for i in range { starts[i] = t }
                    // زمن القراءة: بحسب عدد كلمات الآية، بين ثانيتين وتسع.
                    t += min(9.0, max(2.0, Double(range.count) * 0.42))
                }
                end = t
            }
            // مقطعٌ يتجاوز الحدّ يُضغط زمنُه كلّه بنسبة واحدة — فلا تُقطع آخر كلماته.
            let room = Self.maxDuration - Self.hold
            if motion != .still, end > room, end > 0 {
                let scale = room / end
                starts = starts.map { $0 * scale }
                ayahStarts = ayahStarts.map { $0 * scale }
                fade *= scale
                end = room
            }
            self.duration = motion == .still ? 0 : end + Self.hold
            self.voiced = false
        }
        self.starts = starts
        self.ayahStarts = ayahStarts
        self.fade = fade
        self.solo = motion == .byAyah && ayahs > 1
        self.wordAyah = wordAyah
    }

    /// وزنُ الكلمة في زمن آيتها: عددُ حروفها (بلا تشكيلٍ ولا علامات).
    private static func weight(_ word: String) -> Double {
        Double(max(1, word.unicodeScalars.filter { $0.properties.generalCategory == .otherLetter }.count))
    }

    /// انسيابٌ في أوله وآخره.
    private static func ease(_ x: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        return x * x * (3 - 2 * x)
    }

    /// ظهور الآية `k` عند لحظةٍ ما: تظهر عند بدئها، وفي «آية آية» تنسحب قبيل التي تليها.
    func ayahOpacity(_ k: Int, at time: Double) -> Double {
        guard duration > 0, ayahStarts.indices.contains(k), fade > 0 else { return 1 }
        let shown = Self.ease((time - ayahStarts[k]) / fade)
        guard solo, k + 1 < ayahStarts.count else { return shown }
        // الانسحاب لا يسبق تمام الظهور في آيةٍ قصيرة جدًّا.
        let out = min(Self.swap, max(0.05, (ayahStarts[k + 1] - ayahStarts[k]) / 3))
        let gone = Self.ease((time - (ayahStarts[k + 1] - out)) / out)
        return shown * (1 - gone)
    }

    /// الآية المعروضة عند لحظةٍ ما (آخرُ آيةٍ بدأت).
    func currentAyah(at time: Double) -> Int {
        max(0, (ayahStarts.lastIndex { $0 <= time } ?? 0))
    }

    /// ظهور الكلمة عند لحظةٍ ما: من 0 إلى 1.
    func opacity(word i: Int, at time: Double) -> Double {
        guard duration > 0, starts.indices.contains(i), fade > 0 else { return 1 }
        if solo { return ayahOpacity(wordAyah[i], at: time) }
        return Self.ease((time - starts[i]) / fade)
    }

    /// اقترابٌ بطيء من الخلفية طوال المقطع.
    func zoom(at time: Double) -> Double {
        guard duration > 0 else { return 1 }
        return 1 + 0.07 * min(1, max(0, time / duration))
    }

    static func == (a: StudioTimeline, b: StudioTimeline) -> Bool {
        a.starts == b.starts && a.fade == b.fade && a.duration == b.duration
            && a.ayahStarts == b.ayahStarts && a.solo == b.solo && a.voiced == b.voiced
    }
}
