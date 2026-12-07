import Foundation

/// A local planner; dates can be matched to the user's announced Ramadan start.
enum RamadanSection: String, Codable, CaseIterable, Identifiable {
    // ترتيبُ الحالات هو الترتيب الافتراضي للصفحة وحده: المحفوظ يُخزَّن بقيمه النصّية
    // فيبقى كما رتّبه صاحبه. اليومُ أولًا (الإمساكية والقيام والورد)، والقضاءُ آخرًا.
    case timetable, qiyam, readings, adhkar, qada
    var id: String { rawValue }
    var title: String {
        switch self {
        case .timetable: return "إمساكية رمضان"
        case .qada: return "قضاء الصيام"
        case .readings: return "قراءاتي"
        case .qiyam: return "مصحف القيام"
        case .adhkar: return "الأذكار"
        }
    }
}

struct RamadanPreferences: Codable {
    var followsAppTheme: Bool? = nil // Missing in earlier preferences also follows the app.
    var color = AppTheme.indigo
    var pattern = BackgroundPattern.stars
    var icon = "moon.stars.fill"
    var sections = RamadanSection.allCases
    var hidden: Set<RamadanSection> = []
    var start: Date?
    var length: Int? // nil follows the selected calendar; an announcement can override it.
    /// السنة الهجرية التي ضُبطت لها البداية والعدّة باليد. بلا سنةٍ كان ضبطُ رمضانَ مضى
    /// يحكم كلَّ رمضانَ بعده: إمساكيةُ السنة الماضية بتواريخها تحت «١ رمضان».
    var hijriYear: Int?
    static let icons = ["moon.stars.fill", "moon.fill", "sparkles", "sun.horizon.fill"]
}

extension RamadanPreferences {
    /// ما ضبطه صاحبه بيده لرمضانَ الجاري أو القادم — ولا شيء إن كان الضبط لرمضانَ مضى.
    ///
    /// - `year`: سنة رمضان الذي يعرضه التطبيق الآن، و`computedStart` بدايتُه المحسوبة.
    /// - ضبطٌ من نسخةٍ سابقة لا يحمل سنته يُقبل إن جاور البداية المحسوبة: الإعلان
    ///   يسبق الحساب أو يتأخر عنه يومًا أو يومين، وما بَعُد فمن رمضانَ مضى.
    /// - ذيلُ الشهر المضبوط باليد: إعلانٌ تأخّر يومًا يجعل آخرَ صيامه أولَ شوّال
    ///   الحسابي وقد انتقل الحساب إلى السنة التالية؛ فيبقى ضبطُه حتى ينقضي شهرُه.
    /// - `previousStart`: بداية رمضانَ السنة السابقة محسوبةً — مرساةُ من ضبط العدّة وحدها
    ///   (حُسب تسعةً وعشرين وأُعلن ثلاثين، وهي أشيع صور الاختلاف): بلا مرساةٍ كان ضبطُه
    ///   يسقط صبيحةَ يومه الثلاثين فتقفز الإمساكية إلى رمضان السنة التالية وهو صائم.
    func manual(year: Int, computedStart: Date, previousStart: Date? = nil,
                now: Date = Date()) -> (start: Date?, length: Int?) {
        if let hijriYear {
            if hijriYear == year { return (start, length) }
            if hijriYear == year - 1, start != nil || length != nil,
               let anchor = start ?? previousStart,
               now < anchor.addingTimeInterval(Double(length ?? 30) * 86400) { return (anchor, length) }
            return (nil, nil)
        }
        guard let start, abs(start.timeIntervalSince(computedStart)) <= 3 * 86400 else { return (nil, nil) }
        return (start, length)
    }

    /// قبل كل ضبطٍ جديد: ما بقي من سنةٍ مضت يُمحى فلا يُنسب إلى هذه، والقائمُ يُوسَم بسنته.
    mutating func claim(year: Int, computedStart: Date, previousStart: Date? = nil, now: Date = Date()) {
        let valid = manual(year: year, computedStart: computedStart, previousStart: previousStart, now: now)
        if valid.start == nil, valid.length == nil {
            start = nil; length = nil; hijriYear = year
        } else if hijriYear == nil {
            hijriYear = year
        }
    }

    mutating func clearManual() { start = nil; length = nil; hijriYear = nil }
}

enum RamadanCalendar {
    /// سنة رمضان الجاري أو القادم: بعد انقضائه يُنتقل إلى رمضان السنة التالية.
    static func year(now: Date, zone: TimeZone, offset: Int) -> Int {
        var c = Calendar(identifier: .islamicUmmAlQura)
        c.timeZone = zone
        let shifted = c.date(byAdding: .day, value: offset, to: now) ?? now
        let parts = c.dateComponents([.year, .month], from: shifted)
        return (parts.year ?? 1448) + ((parts.month ?? 1) > 9 ? 1 : 0)
    }
    static func start(now: Date, zone: TimeZone, offset: Int) -> Date {
        start(year: year(now: now, zone: zone, offset: offset), zone: zone, offset: offset) ?? now
    }
    /// بداية رمضانَ سنةٍ بعينها (ظهرَ يومه الأول بساعة المكان، مُزاحًا بتعديل صاحبه).
    static func start(year: Int, zone: TimeZone, offset: Int) -> Date? {
        var c = Calendar(identifier: .islamicUmmAlQura)
        c.timeZone = zone
        guard let first = c.date(from: DateComponents(year: year, month: 9, day: 1, hour: 12)) else { return nil }
        return c.date(byAdding: .day, value: -offset, to: first) ?? first
    }
    static func dates(start: Date, count: Int, zone: TimeZone) -> [Date] {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone
        return (0..<max(29, min(30, count))).compactMap { c.date(byAdding: .day, value: $0, to: start) }
    }
    static func length(start: Date, zone: TimeZone, offset: Int) -> Int {
        var c = Calendar(identifier: .islamicUmmAlQura); c.timeZone = zone
        let shifted = c.date(byAdding: .day, value: offset, to: start) ?? start
        return c.range(of: .day, in: .month, for: shifted)?.count ?? 30
    }
}

#if !os(tvOS)
extension AtharStore {
    var ramadanPreferences: RamadanPreferences {
        get {
            guard let d = defaults.data(forKey: "athar.ramadan.preferences"),
                  let p = try? JSONDecoder().decode(RamadanPreferences.self, from: d) else { return .init() }
            return p
        }
        set {
            if let d = try? JSONEncoder().encode(newValue) { defaults.set(d, forKey: "athar.ramadan.preferences") }
            objectWillChange.send()
        }
    }
    // MARK: بداية رمضان وعدّته كما تُعرضان

    private var ramadanYear: Int { RamadanCalendar.year(now: Date(), zone: placeTimeZone, offset: hijriOffset) }
    private var ramadanComputedStart: Date { RamadanCalendar.start(now: Date(), zone: placeTimeZone, offset: hijriOffset) }
    private var ramadanPreviousStart: Date? {
        RamadanCalendar.start(year: ramadanYear - 1, zone: placeTimeZone, offset: hijriOffset)
    }

    /// ضبطُ صاحبه لرمضانَ هذه السنة إن وُجد — مصدرٌ واحد للشاشة ولورقة الضبط.
    var ramadanManual: (start: Date?, length: Int?) {
        ramadanPreferences.manual(year: ramadanYear, computedStart: ramadanComputedStart,
                                  previousStart: ramadanPreviousStart)
    }
    var ramadanStart: Date { ramadanManual.start ?? ramadanComputedStart }
    /// عدّة الشهر «حسب التقويم» تُقاس من يومٍ في وسطه لا من أوله: بدايةٌ أُعلنت قبل
    /// الحساب بيومٍ تقع في آخر شعبان، فكانت العدّة عدّةَ شعبان لا رمضان.
    var ramadanLength: Int {
        ramadanManual.length ?? RamadanCalendar.length(start: ramadanStart.addingTimeInterval(15 * 86400),
                                                       zone: placeTimeZone, offset: hijriOffset)
    }

    /// أهذا اليوم من أيام صيام رمضانَ كما ضبطه صاحبه (أو كما حُسب)؟ مصدرٌ واحد لبطاقة
    /// «اليوم» وللإمساكية: من أُعلن له الشهر ثلاثين لا يسقط عنه عدُّ إمساك يومه الثلاثين،
    /// ومن أُعلن له تسعةً وعشرين لا يُعدّ له إمساكٌ ليلةَ عيده.
    func isRamadanDay(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = placeTimeZone
        guard let day = cal.dateComponents([.day], from: cal.startOfDay(for: ramadanStart),
                                           to: cal.startOfDay(for: date)).day else { return false }
        return (0..<ramadanLength).contains(day)
    }

    func setRamadanManual(start: Date) {
        var p = ramadanPreferences
        p.claim(year: ramadanYear, computedStart: ramadanComputedStart, previousStart: ramadanPreviousStart)
        p.start = start
        ramadanPreferences = p
    }
    func setRamadanManual(length: Int?) {
        var p = ramadanPreferences
        p.claim(year: ramadanYear, computedStart: ramadanComputedStart, previousStart: ramadanPreviousStart)
        p.length = length
        ramadanPreferences = p
    }
    func clearRamadanManual() {
        var p = ramadanPreferences
        p.clearManual()
        ramadanPreferences = p
    }

    var fastingDaysOwed: Int {
        get { max(0, min(10000, defaults.integer(forKey: "athar.ramadan.qada"))) }
        set { defaults.set(max(0, min(10000, newValue)), forKey: "athar.ramadan.qada"); objectWillChange.send() }
    }
}
#endif
