import SwiftUI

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

enum StudioInk: String, CaseIterable, Identifiable {
    case white, cream, gold, ink
    var id: String { rawValue }
    var title: String {
        switch self {
        case .white: return loc("أبيض")
        case .cream: return loc("عاجي")
        case .gold:  return loc("ذهبي")
        case .ink:   return loc("داكن")
        }
    }
    var color: Color {
        switch self {
        case .white: return .white
        case .cream: return Color(hex: 0xF6EBD2)
        case .gold:  return Color(hex: 0xE9C877)
        case .ink:   return Color(hex: 0x1C211D)
        }
    }
    /// الحبر الداكن للخلفيات الفاتحة: ظلُّه فاتح لا داكن.
    var isDark: Bool { self == .ink }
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
}

// MARK: - الخطّ الزمني

/// متى تظهر كل كلمة — مصدرٌ واحد للمعاينة والتصدير، فما يُرى هو ما يُحفظ.
struct StudioTimeline: Equatable {
    /// لحظة بدء ظهور كل كلمة بالثواني.
    let starts: [Double]
    /// مدة ظهور الكلمة الواحدة.
    let fade: Double
    let duration: Double

    static let lead = 0.6          // صمتٌ قبل أول كلمة
    static let hold = 2.4          // بقاءٌ بعد آخر كلمة
    static let maxDuration = 75.0

    init(text: StudioText, motion: StudioMotion) {
        let n = text.words.count
        var starts = [Double](repeating: 0, count: n)
        var fade = 0.0
        var end = 0.0
        switch motion {
        case .still:
            break
        case .fade:
            fade = 1.6
            starts = [Double](repeating: Self.lead, count: n)
            end = Self.lead + fade + 3.2
        case .byWord:
            fade = 0.45
            // الوتيرة تسرع قليلًا مع طول النص حتى لا يطول المقطع.
            let step = n > 70 ? 0.34 : (n > 40 ? 0.40 : 0.48)
            for i in 0..<n { starts[i] = Self.lead + Double(i) * step }
            end = (starts.last ?? Self.lead) + fade
        case .byAyah:
            fade = 0.9
            var t = Self.lead
            var first = 0
            for last in text.ayahEnds {
                for i in first...last { starts[i] = t }
                // زمن القراءة: بحسب عدد كلمات الآية، بين ثانيتين وتسع.
                t += min(9.0, max(2.0, Double(last - first + 1) * 0.42))
                first = last + 1
            }
            end = t
        }
        // مقطعٌ يتجاوز الحدّ يُضغط زمنُه كلّه بنسبة واحدة — فلا تُقطع آخر كلماته.
        let room = Self.maxDuration - Self.hold
        if motion != .still, end > room, end > 0 {
            let scale = room / end
            starts = starts.map { $0 * scale }
            fade *= scale
            end = room
        }
        self.starts = starts
        self.fade = fade
        self.duration = motion == .still ? 0 : end + Self.hold
    }

    /// ظهور الكلمة عند لحظةٍ ما: من 0 إلى 1.
    func opacity(word i: Int, at time: Double) -> Double {
        guard duration > 0, starts.indices.contains(i), fade > 0 else { return 1 }
        let x = (time - starts[i]) / fade
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        return x * x * (3 - 2 * x)          // انسيابٌ في أوله وآخره
    }

    /// اقترابٌ بطيء من الخلفية طوال المقطع.
    func zoom(at time: Double) -> Double {
        guard duration > 0 else { return 1 }
        return 1 + 0.07 * min(1, max(0, time / duration))
    }
}
