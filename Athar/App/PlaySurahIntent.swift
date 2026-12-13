import AppIntents
import Foundation

// MARK: - «شغّل سورة»

/// سورةٌ من المئة والأربع عشرة كما يعرفها «سيري» والاختصارات. الاسم من بيانات
/// المصحف المضمّنة بالرقم وحده — لا يُكتب هنا اسمٌ بيد.
struct SurahEntity: AppEntity, Identifiable, Hashable {
    let id: Int

    var name: String { Quran.surah(id)?.name ?? "\(id)" }

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "السورة" }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(stringLiteral: name)
    }

    static var defaultQuery = SurahQuery()
}

struct SurahQuery: EntityStringQuery {
    func entities(for identifiers: [Int]) async throws -> [SurahEntity] {
        identifiers.filter { (1...114).contains($0) }.map(SurahEntity.init)
    }

    func suggestedEntities() async throws -> [SurahEntity] {
        (1...114).map(SurahEntity.init)
    }

    func entities(matching string: String) async throws -> [SurahEntity] {
        SurahMatcher.match(string).map(SurahEntity.init)
    }
}

/// مطابقة ما يُنطق بأسماء السور: بـ«سورة» وبدونها، وبالرقم، وبالأسماء الأخرى
/// المشهورة على الألسنة (براءة، تبارك، عمّ…) وبصيغ الكتابة الشائعة (ياسين، طاها).
enum SurahMatcher {
    /// أسماءٌ أخرى تُعرف بها السور، وصيغُ نطقٍ لا يجمعها التطبيع. بالرقم.
    private static let aliases: [Int: [String]] = [
        1:   ["الحمد", "أم الكتاب", "ام القرآن", "السبع المثاني"],
        9:   ["براءة"],
        17:  ["بني إسرائيل", "الاسرا"],
        20:  ["طاها", "طه"],
        36:  ["ياسين", "يا سين"],
        38:  ["صاد"],
        40:  ["المؤمن"],
        41:  ["حم السجدة", "السجدة فصلت"],
        42:  ["حم عسق"],
        47:  ["القتال"],
        50:  ["قاف"],
        55:  ["الرحمان"],
        67:  ["تبارك"],
        68:  ["نون"],
        76:  ["الدهر"],
        78:  ["عم", "عم يتساءلون"],
        94:  ["الانشراح", "ألم نشرح"],
        111: ["تبت", "اللهب"],
        112: ["التوحيد"]
    ]

    private static let digits: [Character: Character] = [
        "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
        "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9"
    ]

    /// يُسقط «سورة» المتصدّرة.
    private static func strip(_ s: String) -> String {
        var k = ArabicSearch.key(s)
        let p = ArabicSearch.key("سورة")
        if k.hasPrefix(p), k.count > p.count { k.removeFirst(p.count) }
        return k
    }

    static func match(_ raw: String) -> [Int] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // بالرقم: «18» أو «سورة ١٨».
        let latin = String(trimmed.map { digits[$0] ?? $0 }.filter(\.isNumber))
        if !latin.isEmpty, let n = Int(latin), (1...114).contains(n),
           strip(trimmed).allSatisfy({ $0.isNumber }) {
            return [n]
        }

        let q = strip(trimmed)
        guard !q.isEmpty else { return [] }

        // تطابقٌ تامّ أولًا (الاسم أو اسم آخر له)، حتى لا تغلب «النساء» على «الناس»
        // ولا «الفجر» على «الفتح» بمجرّد الاحتواء.
        var exact: [Int] = []
        var partial: [Int] = []
        for n in 1...114 {
            guard let name = Quran.surah(n)?.name else { continue }
            let names = [name] + (aliases[n] ?? [])
            let keys = names.map(ArabicSearch.key)
            let looseKeys = names.map(ArabicSearch.loose)
            let lq = ArabicSearch.loose(q)
            // «كهف» تُنطق بلا «ال» فتُردّ إليها.
            if keys.contains(q) || keys.contains("ال" + q)
                || (!lq.isEmpty && looseKeys.contains(lq)) {
                exact.append(n)
            } else if names.contains(where: { ArabicSearch.matchesSurahName($0, trimmed) }) {
                partial.append(n)
            }
        }
        return exact.isEmpty ? partial : exact
    }
}

// MARK: - القارئ

/// القارئ اختيارًا — إن لم يُذكر فالقارئ الذي اختاره المستخدم في التطبيق.
struct ReciterEntity: AppEntity, Identifiable, Hashable {
    let id: String

    var reciter: Reciter? { RecitationLibrary.reciter(id: id) }

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "القارئ" }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(stringLiteral: reciter?.name ?? id)
    }

    static var defaultQuery = ReciterQuery()
}

struct ReciterQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ReciterEntity] {
        identifiers.filter { RecitationLibrary.reciter(id: $0) != nil }.map(ReciterEntity.init)
    }

    func suggestedEntities() async throws -> [ReciterEntity] {
        RecitationLibrary.reciters.map { ReciterEntity(id: $0.id) }
    }

    func entities(matching string: String) async throws -> [ReciterEntity] {
        RecitationLibrary.reciters
            .filter { ArabicSearch.matches($0.name, string) }
            .map { ReciterEntity(id: $0.id) }
    }
}

// MARK: - الطلب

/// «شغّل سورة الكهف في أثر»: يبدأ التلاوة بمشغّل السور نفسه الذي تستعمله «كاربلاي»
/// وشاشة التلاوة، بلا فتح التطبيق — التطبيق يملك وضع الصوت في الخلفية،
/// و`AudioPlaybackIntent` يُعلم النظام أن الطلب يبدأ صوتًا فيبقيه حيًّا.
struct PlaySurahIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource { "شغّل سورة" }
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "السورة")
    var surah: SurahEntity

    @Parameter(title: "القارئ")
    var reciter: ReciterEntity?

    init() {}

    init(surah: SurahEntity, reciter: ReciterEntity? = nil) {
        self.surah = surah
        self.reciter = reciter
    }

    static var parameterSummary: some ParameterSummary {
        Summary("شغّل \(\.$surah)") {
            \.$reciter
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let player = Recitation.shared
        // القارئ المذكور يصير المختار، كما لو اختاره من شاشة التلاوة — فتتبعه «كاربلاي»
        // وشاشة القفل ومتابعة الاستماع بلا قارئٍ ثانٍ مؤقّت يفترق عنه.
        if let r = reciter?.reciter, r.id != player.reciterId {
            player.select(r)
        }
        // بعد select قد تكون السورة نفسها قد بدأت بالصوت الجديد؛ وإلا فنبدأها.
        if player.surah == surah.id, !player.failed {
            if !player.isPlaying { player.resume() }
        } else {
            player.play(surah: surah.id)
        }
        return .result()
    }
}
