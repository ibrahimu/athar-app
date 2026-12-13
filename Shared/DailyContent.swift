import Foundation

// MARK: - «يومك»: آية اليوم وحديثه ودعاؤه
//
// اختيارٌ لا كتابة: هنا مراجعُ آياتٍ ومعرّفاتُ أدعيةٍ فحسب، والنصّ كلّه يُقرأ من
// البيانات المدقّقة — الآية من quran.json بمرجعها، والحديث من hadith.json، والدعاء
// من adhkar.json بتخريجه. فلا حرفَ من نصٍّ شرعيٍّ مكتوبٌ في هذا الملف.
//
// والاختيار برقم اليوم في التقويم، فيبقى ثابتًا طوال اليوم ويتبدّل مع الغد، ويرى
// التطبيقُ والودجةُ (إن قرأتاه لاحقًا) الشيءَ نفسه في اليوم نفسه.

enum DailyContent {

    /// رقم اليوم منذ بدء التقويم — هو نفسه ما يختار به `HadithLibrary.daily` حديثَه.
    static func dayIndex(_ date: Date, calendar: Calendar = .current) -> Int {
        calendar.ordinality(of: .day, in: .era, for: date) ?? 0
    }

    // MARK: آية اليوم

    /// آياتٌ قصيرة مشهورة تقوم بنفسها خارج سياقها. مراجع فقط — والنصّ من `Quran.text`.
    static let ayahRefs: [AyahRef] = [
        (1, 2), (2, 45), (2, 152), (2, 153), (2, 156), (2, 186), (2, 201), (2, 115),
        (3, 8), (3, 31), (3, 92), (3, 134), (3, 139), (3, 173), (3, 200),
        (4, 28), (6, 162), (7, 23), (7, 56), (9, 51), (9, 129), (10, 62), (11, 115),
        (12, 87), (13, 28), (14, 7), (14, 41), (15, 99), (16, 97), (16, 128),
        (17, 24), (17, 82), (18, 10), (20, 25), (20, 46), (21, 87), (23, 118),
        (25, 74), (26, 80), (28, 24), (29, 69), (33, 41), (39, 53), (40, 60),
        (42, 19), (47, 7), (50, 16), (51, 56), (55, 13), (55, 60), (64, 16),
        (65, 3), (89, 27), (93, 5), (94, 5), (94, 6), (94, 8), (96, 1), (112, 1),
    ].map { AyahRef(surah: $0.0, ayah: $0.1) }

    /// آية اليوم — أو nil حيث لا نصّ قرآنٍ في الحزمة (الساعة والودجة لا تحملانه).
    static func ayah(for date: Date, calendar: Calendar = .current) -> AyahRef? {
        let pool = ayahRefs.filter { Quran.text($0) != nil }
        guard !pool.isEmpty else { return nil }
        return pool[dayIndex(date, calendar: calendar) % pool.count]
    }

    /// «سورة البقرة: 152» — بأرقامٍ لاتينية كسائر التطبيق.
    static func ayahSource(_ ref: AyahRef) -> String {
        let name = Quran.surah(ref.surah)?.name ?? ""
        return loc("سورة %1$@: %2$@", name, String(ref.ayah))
    }

    // MARK: حديث اليوم

    /// من الصحيحين وقصيرٌ يناسب بطاقة — الاختيار نفسه الذي في قسم الحديث.
    static func hadith(for date: Date) -> Hadith? { HadithLibrary.daily(for: date) }

    // MARK: دعاء اليوم

    /// أدعيةٌ عامّة لا يقيّدها وقتٌ ولا حال (فليس فيها دعاء النوم ولا ما بعد الفجر ولا دبر الصلاة)،
    /// بمعرّفاتها في adhkar.json، وكلّها تُقال مرّةً واحدة — فالبطاقة لا تعرض عددًا، ولو دخلها
    /// ما يُكرَّر ثلاثًا أو مئةً لبدا كأنه يُقال مرّة. ولا يُعرض منها إلا ما له تخريجٌ غيرُ فارغ.
    static let duaIds: [String] = [
        "d01", "d02", "d03", "d04", "d05", "d06", "d07", "i04", "m11",
    ]

    private static let duaPool: [Dhikr] = {
        let byId = Dictionary(AdhkarLibrary.allItems.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return duaIds.compactMap { byId[$0] }.filter { $0.hasReference && $0.count == 1 }
    }()

    /// دعاء اليوم بتخريجه. يُزاح عن رقم اليوم قليلًا كي لا يتبدّل مع الآية في الخطوة نفسها.
    static func dua(for date: Date, calendar: Calendar = .current) -> Dhikr? {
        let pool = duaPool
        guard !pool.isEmpty else { return nil }
        return pool[(dayIndex(date, calendar: calendar) + 7) % pool.count]
    }
}
