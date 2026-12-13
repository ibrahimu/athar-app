import Foundation

// MARK: - النماذج

struct Surah: Codable, Identifiable, Hashable {
    let id: Int
    /// اسمها في الملفّ المضمَّن كما رُسم في المصحف («النبإ»، «سبإ») — لا يُعرض.
    let dataName: String
    let nameSimple: String      // "Al-Fatihah"
    let ayahCount: Int
    let revelation: String      // "مكية" أو "مدنية"
    let hasBasmalah: Bool
    let verses: [String]

    private enum CodingKeys: String, CodingKey {
        case id, dataName = "name", nameSimple, ayahCount, revelation, hasBasmalah, verses
    }

    /// الاسم العربي في الواجهة كلّها (القوائم والعناوين والبحث والعزو والتنبيهات)
    /// بإملائه الحديث: «النبأ» لا «النبإ». خطّ اسم السورة في رأس صفحة المدينة من حزمتها.
    var name: String { SurahNames.display(id) ?? dataName }

    /// آية بترقيمها المألوف (١ فأعلى).
    func verse(_ number: Int) -> String? {
        guard number >= 1, number <= verses.count else { return nil }
        return verses[number - 1]
    }

    var isMakki: Bool { revelation == "مكية" }
}

/// أسماء السور بإملائها الحديث المتداول في فهارس المصاحف وكتب التفسير — بترتيب المصحف.
/// للعرض وحده: ملفّ المصحف المضمَّن يبقى كما هو، والآيات تُقرأ منه.
enum SurahNames {
    static func display(_ id: Int) -> String? {
        guard id >= 1, id <= all.count else { return nil }
        return all[id - 1]
    }

    static let all: [String] = [
        "الفاتحة", "البقرة", "آل عمران", "النساء", "المائدة", "الأنعام",
        "الأعراف", "الأنفال", "التوبة", "يونس", "هود", "يوسف",
        "الرعد", "إبراهيم", "الحجر", "النحل", "الإسراء", "الكهف",
        "مريم", "طه", "الأنبياء", "الحج", "المؤمنون", "النور",
        "الفرقان", "الشعراء", "النمل", "القصص", "العنكبوت", "الروم",
        "لقمان", "السجدة", "الأحزاب", "سبأ", "فاطر", "يس",
        "الصافات", "ص", "الزمر", "غافر", "فصلت", "الشورى",
        "الزخرف", "الدخان", "الجاثية", "الأحقاف", "محمد", "الفتح",
        "الحجرات", "ق", "الذاريات", "الطور", "النجم", "القمر",
        "الرحمن", "الواقعة", "الحديد", "المجادلة", "الحشر", "الممتحنة",
        "الصف", "الجمعة", "المنافقون", "التغابن", "الطلاق", "التحريم",
        "الملك", "القلم", "الحاقة", "المعارج", "نوح", "الجن",
        "المزمل", "المدثر", "القيامة", "الإنسان", "المرسلات", "النبأ",
        "النازعات", "عبس", "التكوير", "الانفطار", "المطففين", "الانشقاق",
        "البروج", "الطارق", "الأعلى", "الغاشية", "الفجر", "البلد",
        "الشمس", "الليل", "الضحى", "الشرح", "التين", "العلق",
        "القدر", "البينة", "الزلزلة", "العاديات", "القارعة", "التكاثر",
        "العصر", "الهمزة", "الفيل", "قريش", "الماعون", "الكوثر",
        "الكافرون", "النصر", "المسد", "الإخلاص", "الفلق", "الناس",
    ]
}

/// مرجع آية: سورة ورقم.
struct AyahRef: Codable, Hashable, Identifiable, Comparable {
    let surah: Int
    let ayah: Int

    var id: String { "\(surah):\(ayah)" }
    var display: String { "\(surah.counterText):\(ayah.counterText)" }

    /// صيغة العزو الواحدة للآية في كل الشاشات: «سورة البقرة: ٢٥٥» — بلا قوسين.
    var citation: String {
        guard let name = Quran.surah(surah)?.name else { return "" }
        return loc("سورة %1$@: %2$@", name, ayah.counterText)
    }

    static func < (a: AyahRef, b: AyahRef) -> Bool {
        a.surah != b.surah ? a.surah < b.surah : a.ayah < b.ayah
    }
}

private struct QuranFile: Codable {
    struct Meta: Codable {
        let script: String
        let source: String
        let basmalah: String
    }
    let meta: Meta
    let sajdahPositions: [[Int]]?
    let surahs: [Surah]
}

// MARK: - المكتبة

enum Quran {
    static let surahs: [Surah] = file?.surahs ?? []
    static let basmalah: String = file?.meta.basmalah ?? "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"
    static let source: String = file?.meta.source ?? ""

    static let totalAyahs = 6236

    /// مواضع سجود التلاوة الخمسة عشر.
    static let sajdahPositions: Set<AyahRef> = {
        Set((file?.sajdahPositions ?? []).compactMap {
            $0.count == 2 ? AyahRef(surah: $0[0], ayah: $0[1]) : nil
        })
    }()

    static func isSajdah(_ ref: AyahRef) -> Bool { sajdahPositions.contains(ref) }

    // MARK: صفحات مصحف المدينة وأجزاؤه

    /// بيانات مواضع بدايات الصفحات (٦٠٤) والأجزاء (٣٠) — من تنزيل، متحقَّق منها
    /// على مراسٍ معلومة (آل عمران تبدأ ص٥٠، الجزء ٣٠ يبدأ بالنبأ...).
    private struct MetaFile: Codable { let pageStarts: [[Int]]; let juzStarts: [[Int]] }
    private static let metaFile: MetaFile? = {
        for b in [Bundle.main] + Bundle.allBundles {
            if let u = b.url(forResource: "quran_meta", withExtension: "json"),
               let d = try? Data(contentsOf: u),
               let f = try? JSONDecoder().decode(MetaFile.self, from: d) { return f }
        }
        return nil
    }()

    static let pageCount = 604

    /// رقم صفحة الآية في مصحف المدينة (١ إلى ٦٠٤).
    static func page(of ref: AyahRef) -> Int {
        position(of: ref, in: metaFile?.pageStarts ?? [[1, 1]])
    }

    /// رقم جزء الآية (١ إلى ٣٠).
    static func juz(of ref: AyahRef) -> Int {
        position(of: ref, in: metaFile?.juzStarts ?? [[1, 1]])
    }

    /// أول آية في صفحة معيّنة — للانتقال إلى موضع ورد الختمة.
    static func firstAyah(ofPage page: Int) -> AyahRef {
        let starts = metaFile?.pageStarts ?? [[1, 1]]
        let i = min(max(page, 1), starts.count) - 1
        guard starts.indices.contains(i), starts[i].count >= 2 else { return AyahRef(surah: 1, ayah: 1) }
        return AyahRef(surah: starts[i][0], ayah: starts[i][1])
    }

    static let juzCount = 30

    /// أول آية في جزء معيّن (١ إلى ٣٠) — للانتقال بالجزء كما يُنتقل بالصفحة، فكثيرٌ
    /// يحفظ موضعه بالجزء لا بالرقم.
    static func firstAyah(ofJuz juz: Int) -> AyahRef {
        let starts = metaFile?.juzStarts ?? [[1, 1]]
        let i = min(max(juz, 1), starts.count) - 1
        guard starts.indices.contains(i), starts[i].count >= 2 else { return AyahRef(surah: 1, ayah: 1) }
        return AyahRef(surah: starts[i][0], ayah: starts[i][1])
    }

    // MARK: الأحزاب والأرباع

    /// صفحة بدء كل ربعٍ من الأرباع الـ٢٤٠ (كل أربعة حزب، وكل ثمانية جزء).
    /// `quran_hizb.json` مولَّدٌ ببرنامجٍ من علامات الأرباع في جدول مصحف المدينة
    /// المضمَّن (`mushaf_madinah.bin`، الحقل m لكل صفحة): لكل ربعٍ أولُ صفحةٍ
    /// تحمل علامته — لا رقمَ كُتب باليد. والتحقّق: ربع ٩ (أول الجزء ٢) ص٢٢،
    /// وربع ٥ (أول الحزب ٢) ص١١.
    private struct HizbFile: Codable { let rubStartPages: [Int] }
    private static let rubStartPages: [Int] = {
        for b in [Bundle.main] + Bundle.allBundles {
            if let u = b.url(forResource: "quran_hizb", withExtension: "json"),
               let d = try? Data(contentsOf: u),
               let f = try? JSONDecoder().decode(HizbFile.self, from: d),
               f.rubStartPages.count == rubCount { return f.rubStartPages }
        }
        return []
    }()

    static let hizbCount = 60
    static let rubCount = 240

    /// هل بيانات الأحزاب محمَّلة؟ إن غابت لا يُعرض الحزب أصلًا بدل رقمٍ خاطئ.
    static var hasHizbData: Bool { !rubStartPages.isEmpty }

    /// رقم الربع (١–٢٤٠) الجاري في الصفحة: آخر ربعٍ بدأ فيها أو قبلها — فالصفحة
    /// التي تحمل علامة ربعٍ تُنسب إليه كما تفعل حواشي المصحف.
    static func rub(ofPage page: Int) -> Int {
        guard hasHizbData else { return 1 }
        var result = 1
        for (i, p) in rubStartPages.enumerated() {
            if p <= page { result = i + 1 } else { break }
        }
        return result
    }

    /// رقم الحزب (١–٦٠) وموضع الربع فيه (٠ أوّله، ١ ربعه، ٢ نصفه، ٣ ثلاثة أرباعه).
    static func hizb(ofPage page: Int) -> (hizb: Int, quarter: Int) {
        let r = rub(ofPage: page) - 1
        return (r / 4 + 1, r % 4)
    }

    /// صفحة بدء حزبٍ (١–٦٠) — للانتقال بالحزب.
    static func firstPage(ofHizb hizb: Int) -> Int {
        let i = (min(max(hizb, 1), hizbCount) - 1) * 4
        return rubStartPages.indices.contains(i) ? rubStartPages[i] : 1
    }

    /// كل آيات صفحة معيّنة من مصحف المدينة.
    static func ayahs(inPage page: Int) -> [AyahRef] {
        let from = firstAyah(ofPage: page)
        let to: AyahRef
        if page < pageCount {
            guard let prev = previous(before: firstAyah(ofPage: page + 1)) else { return [from] }
            to = prev
        } else {
            to = AyahRef(surah: 114, ayah: 6)
        }
        return range(from: from, to: to)
    }

    private static func position(of ref: AyahRef, in starts: [[Int]]) -> Int {
        var result = 1
        for (i, st) in starts.enumerated() {
            guard st.count >= 2 else { continue }   // حراسة: مدخلة سليمة [سورة، آية]
            let s = AyahRef(surah: st[0], ayah: st[1])
            if s <= ref { result = i + 1 } else { break }
        }
        return result
    }

    static func surah(_ id: Int) -> Surah? {
        guard id >= 1, id <= surahs.count else { return nil }
        return surahs[id - 1]
    }

    static func text(_ ref: AyahRef) -> String? {
        surah(ref.surah)?.verse(ref.ayah)
    }

    /// الآية التالية عبر حدود السور، أو nil عند خاتمة الناس.
    static func next(after ref: AyahRef) -> AyahRef? {
        guard let s = surah(ref.surah) else { return nil }
        if ref.ayah < s.ayahCount { return AyahRef(surah: ref.surah, ayah: ref.ayah + 1) }
        guard ref.surah < surahs.count else { return nil }
        return AyahRef(surah: ref.surah + 1, ayah: 1)
    }

    static func previous(before ref: AyahRef) -> AyahRef? {
        if ref.ayah > 1 { return AyahRef(surah: ref.surah, ayah: ref.ayah - 1) }
        guard ref.surah > 1, let prev = surah(ref.surah - 1) else { return nil }
        return AyahRef(surah: ref.surah - 1, ayah: prev.ayahCount)
    }

    /// كل الآيات بين مرجعين، شاملةً الطرفين.
    static func range(from: AyahRef, to: AyahRef) -> [AyahRef] {
        guard from <= to else { return [] }
        var out: [AyahRef] = []
        var cur: AyahRef? = from
        while let c = cur, c <= to {
            out.append(c)
            cur = next(after: c)
        }
        return out
    }

    /// فهرس البحث: مفتاحُ كل آية يُحسب مرّةً واحدة عند أوّل بحث، لا ستّةَ آلافِ
    /// مرّةٍ مع كل حرفٍ يُكتب. (يُبنى كسولًا فلا يكلّف من لم يبحث شيئًا.)
    private static let searchIndex: [(ref: AyahRef, key: String, slim: String,
                                      collapsed: String, loose: String)] = {
        var out: [(AyahRef, String, String, String, String)] = []
        out.reserveCapacity(6236)
        for s in surahs {
            for (i, v) in s.verses.enumerated() {
                out.append((AyahRef(surah: s.id, ayah: i + 1),
                            ArabicSearch.key(v), ArabicSearch.slim(v),
                            ArabicSearch.collapsed(v), ArabicSearch.loose(v)))
            }
        }
        return out
    }()

    /// بحث في النص بمفتاح البحث الموحّد — بلا تشكيلٍ ولا مسافات، فيجد المستخدم
    /// آيته كما يكتبها: «الحمدلله» تجد «الْحَمْدُ لِلَّهِ».
    static func search(_ query: String, limit: Int = 60) -> [AyahRef] {
        let needle = ArabicSearch.key(query)
        guard needle.count >= 2 else { return [] }

        // أربع طبقاتٍ من الدقّة إلى التساهل، كلٌّ تُكمّل ما قبلها ولا تحلّ محلّه،
        // والترتيب محفوظ فالأدقّ في الصدر. وكانت طبقتان تقفزان من المفتاح إلى
        // المتساهل، فكان أحدُهما يحجب الآخر: مصادفةٌ دقيقةٌ واحدة تعبر حدَّ الكلمة
        // تُلغي المتساهل كلَّه — «ذلك» تُخرج «وَإِن يَخْذُلْكُمْ» وحدها وتحجب
        // أربعمئةٍ وثمانيًا وستّين آية، و«أولئك» تُخرج «إِنَّمَا وَلِيُّكُمُ» وتحجب
        // مئتين واثنتي عشرة. ولو أُطلق المتساهل تذييلًا لأغرق الصوابَ بضجيجه —
        // «الليل» تصير ستّمئةً وسبع عشرة آية، صوابُها تسعٌ وستّون.
        // فالحلّ طبقتان بينهما: النحيلة تُسقط الألف الخنجرية، والمطويّة تطوي
        // الحرف المكرَّر — كلتاهما دقيقة، فتُذيَّل بهما القائمةُ بلا ضجيج.
        var hits: [AyahRef] = []
        var seen = Set<AyahRef>()

        func gather(_ q: String, _ column: KeyPath<(ref: AyahRef, key: String, slim: String,
                                                    collapsed: String, loose: String), String>) -> Bool {
            guard q.count >= 2 else { return false }
            for entry in searchIndex where entry[keyPath: column].contains(q) {
                guard seen.insert(entry.ref).inserted else { continue }
                hits.append(entry.ref)
                if hits.count >= limit { return true }
            }
            return false
        }

        let slimNeedle = ArabicSearch.slim(query)
        if gather(needle, \.key) { return hits }
        if gather(slimNeedle, \.slim) { return hits }
        if gather(ArabicSearch.collapsed(query), \.collapsed) { return hits }
        // ثمّ الاسمُ مجرورًا بلام: «الناس» تجد «لِلنَّاسِ» — سبعًا وثلاثين آية.
        if let lam = ArabicSearch.lamPrefixed(needle), gather(lam, \.key) { return hits }
        if let lam = ArabicSearch.lamPrefixed(slimNeedle), gather(lam, \.slim) { return hits }
        // المتساهل آخرُ ما يُلجأ إليه، ولا يُذيَّل به بحثٌ أصاب: ضجيجُه أوسع من
        // أن يُخلط بصواب. فإن وجدت الطبقاتُ الثلاث شيئًا فهو الجواب.
        guard hits.isEmpty else { return hits }
        _ = gather(ArabicSearch.loose(query), \.loose)
        return hits
    }

    private static let file: QuranFile? = {
        let candidates: [Bundle] = [.main] + Bundle.allBundles + Bundle.allFrameworks
        for b in candidates {
            guard let url = b.url(forResource: "quran", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let f = try? JSONDecoder().decode(QuranFile.self, from: data)
            else { continue }
            return f
        }
        assertionFailure("quran.json missing from bundle")
        return nil
    }()
}

// MARK: - تجريد النص للبحث والمقارنة

extension String {
    /// يجرّد التشكيل والتطويل وعلامات الوقف ويوحّد صور الألف والياء،
    /// ليطابق ما يكتبه المستخدم بلوحة مفاتيح عادية.
    var strippedForSearch: String {
        var out = String.UnicodeScalarView()
        for u in unicodeScalars {
            let v = u.value
            if (0x064B...0x065F).contains(v) || v == 0x0670 || v == 0x0640 { continue } // تشكيل + ألف خنجرية + تطويل
            if (0x06D6...0x06ED).contains(v) { continue }                                // علامات وقف وتجويد
            // الأرقام الهندية والفارسية تُردّ إلى الغربية: من كتب «٥٥» بلوحته العربية
            // كان بحثُه يخيب وإن كان البحث بالرقم مدعومًا.
            if (0x0660...0x0669).contains(v) { out.append(Unicode.Scalar(v - 0x0660 + 48)!); continue }
            if (0x06F0...0x06F9).contains(v) { out.append(Unicode.Scalar(v - 0x06F0 + 48)!); continue }
            out.append(u)
        }
        return String(out)
            .replacingOccurrences(of: "ءا", with: "ا")
            .replacingOccurrences(of: "ٱ", with: "ا")
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ؤ", with: "و")
            .replacingOccurrences(of: "ئ", with: "ي")
            .split(separator: " ").joined(separator: " ")
    }

    /// كلمات الآية، لاستخدامها في الحجب التدريجي أثناء الحفظ.
    var ayahWords: [String] {
        split(separator: " ").map(String.init)
    }
}

// MARK: - تمييز العدد

extension Int {
    /// «٣ آيات» لا «٣ آية»: تمييز العدد من ٣ إلى ١٠ جمعٌ مجرور، وما عداه مفرد.
    var ayahCountText: String {
        (3...10).contains(self) ? "\(counterText) آيات" : "\(counterText) آية"
    }
}
