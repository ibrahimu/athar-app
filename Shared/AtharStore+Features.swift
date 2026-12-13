import Foundation
import CoreLocation

// MARK: - مفضّلة الحديث وتذكيره، تنبيه ما قبل الأذان، سجل الصلاة، الزكاة

extension AtharStore {
    private enum FKey {
        static let hadithFavorites       = "athar.hadith.favorites"
        static let hadithReminder        = "athar.hadith.reminder"
        static let hadithReminderMinutes = "athar.hadith.reminderMinutes"
        static let preAthanMinutes       = "athar.preAthanMinutes"
        static let prayerLogPrefix       = "athar.prayerLog."
        static let qadaPrefix            = "athar.qada."
        static let zakatGoldPrice        = "athar.zakat.goldPrice"
        static let zakatSilverPrice      = "athar.zakat.silverPrice"
        static let offsetPrefix          = "athar.prayerOffset."
        static let iqamahMinutes         = "athar.iqamahMinutes"
        static let whatsNewVersion       = "athar.whatsNewVersion"
        static let secondaryCity         = "athar.secondaryCityId"
        static let secondaryCityData     = "athar.secondaryCityData"
        static let ayahSoundMode         = "athar.ayahSoundMode"
        static let adhkarByPrayer        = "athar.adhkarReminderByPrayer"
        static let prayerPrefsPrefix     = "athar.prayerPref."
        static let readingThemeAuto      = "athar.readingThemeAuto"
    }

    // MARK: تذكير الأذكار بوقت الصلاة

    /// حين يكون مفعّلًا: تذكير الصباح بعد الفجر بعشرين دقيقة، والمساء بعد العصر بعشرين دقيقة — بدل ساعة ثابتة.
    var adhkarReminderByPrayer: Bool {
        get { defaults.bool(forKey: FKey.adhkarByPrayer) }
        set { defaults.set(newValue, forKey: FKey.adhkarByPrayer); objectWillChange.send() }
    }

    // MARK: تخصيص كل صلاة

    enum PrayerSoundMode: String, CaseIterable, Identifiable {
        case athan, system, silent
        var id: String { rawValue }
        var title: String {
            switch self { case .athan: return "الأذان"; case .system: return "نغمة النظام"; case .silent: return "صامت" }
        }
    }

    struct PrayerAlertPrefs: Codable, Equatable {
        var enabled: Bool = true
        var sound: String = "athan"          // PrayerSoundMode.rawValue
        /// nil = اتّبع الإعداد العام؛ 0 = بلا تنبيه قبلي لهذه الصلاة.
        var preMinutes: Int? = nil
        var soundMode: PrayerSoundMode { PrayerSoundMode(rawValue: sound) ?? .athan }
    }

    func prayerPrefs(_ p: Prayer) -> PrayerAlertPrefs {
        guard let data = defaults.data(forKey: FKey.prayerPrefsPrefix + p.rawValue),
              let v = try? JSONDecoder().decode(PrayerAlertPrefs.self, from: data) else { return PrayerAlertPrefs() }
        return v
    }

    func setPrayerPrefs(_ v: PrayerAlertPrefs, for p: Prayer) {
        if let data = try? JSONEncoder().encode(v) { defaults.set(data, forKey: FKey.prayerPrefsPrefix + p.rawValue) }
        objectWillChange.send()
    }

    var hasCustomPrayerPrefs: Bool {
        Prayer.allCases.filter(\.isPrayer).contains { prayerPrefs($0) != PrayerAlertPrefs() }
    }

    // MARK: الوضع الليلي التلقائي للمصحف

    /// بين العشاء والفجر يُقرأ على ورق الليل تلقائيًّا مهما كانت سِمة الصفحة المختارة.
    var readingThemeAuto: Bool {
        get { defaults.bool(forKey: FKey.readingThemeAuto) }
        set { defaults.set(newValue, forKey: FKey.readingThemeAuto); objectWillChange.send() }
    }

    /// هل الآن ليلٌ بحساب المواقيت (بعد العشاء وقبل الفجر)؟
    func isNightNow(_ date: Date = Date()) -> Bool {
        guard let t = prayerTimes(for: date), let fajr = t[.fajr], let isha = t[.isha] else {
            let h = Calendar.current.component(.hour, from: date); return h >= 21 || h < 5
        }
        return date >= isha || date < fajr
    }

    /// ما يحدث صوتيًّا عند فتح آية في ورقة التفسير: تلاوتها، أو قراءة تفسيرها بصوت الجهاز، أو لا شيء.
    var ayahSoundMode: AyahSoundMode {
        get { AyahSoundMode(rawValue: defaults.string(forKey: FKey.ayahSoundMode) ?? "") ?? .none }
        set { defaults.set(newValue.rawValue, forKey: FKey.ayahSoundMode); objectWillChange.send() }
    }

    // MARK: مدينة ثانية (للمسافر أو لأهلٍ في بلد آخر)

    /// المدينة الثانية قيمةٌ كاملة (الاسم والإحداثيات والمنطقة الزمنية) لأنها قد تكون أيَّ
    /// مدينةٍ في العالم من البحث لا من القائمة المدمجة. من حفظها قبلُ بمعرّفها وحده تُقرأ
    /// من المفتاح القديم وتُنقل إلى الجديد.
    var secondaryCity: City? {
        get {
            if let data = defaults.data(forKey: FKey.secondaryCityData),
               let city = try? JSONDecoder().decode(City.self, from: data) {
                return city
            }
            guard let id = defaults.string(forKey: FKey.secondaryCity),
                  let city = City.all.first(where: { $0.id == id }) else { return nil }
            if let data = try? JSONEncoder().encode(city) {
                defaults.set(data, forKey: FKey.secondaryCityData)
            }
            return city
        }
        set {
            if let c = newValue, let data = try? JSONEncoder().encode(c) {
                defaults.set(data, forKey: FKey.secondaryCityData)
                // المفتاح القديم يبقى للمدن المدمجة (يُزامَن ويُصدَّر)، ويُمحى لغيرها كي لا يُرجِعَ قديمًا.
                if City.all.contains(where: { $0.id == c.id }) {
                    defaults.set(c.id, forKey: FKey.secondaryCity)
                } else {
                    defaults.removeObject(forKey: FKey.secondaryCity)
                }
            } else {
                defaults.removeObject(forKey: FKey.secondaryCityData)
                defaults.removeObject(forKey: FKey.secondaryCity)
            }
            objectWillChange.send()
        }
    }

    /// مواقيت المدينة الثانية بتوقيتها هي — بلا تعديل يدوي (التعديل خاص بمسجد المستخدم).
    func secondaryPrayerTimes(for date: Date = Date()) -> PrayerTimes? {
        guard let c = secondaryCity else { return nil }
        return PrayerTimes(date: date,
                           coordinate: CLLocationCoordinate2D(latitude: c.latitude, longitude: c.longitude),
                           timeZone: TimeZone(identifier: c.tz) ?? .current,
                           method: calculationMethod, asr: asrMethod)
    }

    /// آخر إصدار عُرضت له ورقة «ما الجديد».
    var whatsNewShownVersion: String {
        get { defaults.string(forKey: FKey.whatsNewVersion) ?? "" }
        set { defaults.set(newValue, forKey: FKey.whatsNewVersion); objectWillChange.send() }
    }

    // MARK: ضبط المواقيت يدويًّا وتنبيه الإقامة

    /// تعديل بالدقائق لصلاة بعينها (−30 … +30) ليطابق تقويم مسجد الحيّ.
    func prayerOffset(_ prayer: Prayer) -> Int {
        defaults.integer(forKey: FKey.offsetPrefix + prayer.rawValue)
    }

    func setPrayerOffset(_ minutes: Int, for prayer: Prayer) {
        let clamped = max(-30, min(30, minutes))
        if clamped == 0 { defaults.removeObject(forKey: FKey.offsetPrefix + prayer.rawValue) }
        else { defaults.set(clamped, forKey: FKey.offsetPrefix + prayer.rawValue) }
        objectWillChange.send()
    }

    var prayerOffsets: [Prayer: Int] {
        var d: [Prayer: Int] = [:]
        for p in Prayer.allCases where p.isPrayer {
            let v = prayerOffset(p)
            if v != 0 { d[p] = v }
        }
        return d
    }

    var hasPrayerOffsets: Bool { !prayerOffsets.isEmpty }

    func resetPrayerOffsets() {
        for p in Prayer.allCases { defaults.removeObject(forKey: FKey.offsetPrefix + p.rawValue) }
        objectWillChange.send()
    }

    /// تنبيه الإقامة بعد الأذان بهذه الدقائق — صفر يعني لا تنبيه.
    var iqamahMinutes: Int {
        get { defaults.integer(forKey: FKey.iqamahMinutes) }
        set { defaults.set(max(0, newValue), forKey: FKey.iqamahMinutes); objectWillChange.send() }
    }

    // MARK: الحديث

    /// معرّفات الأحاديث المحفوظة (r123 / n7) بترتيب الحفظ.
    var hadithFavorites: [String] {
        get { defaults.stringArray(forKey: FKey.hadithFavorites) ?? [] }
        set { defaults.set(newValue, forKey: FKey.hadithFavorites); objectWillChange.send() }
    }

    func isHadithFavorite(_ id: String) -> Bool { hadithFavorites.contains(id) }

    func toggleHadithFavorite(_ id: String) {
        var v = hadithFavorites
        if let i = v.firstIndex(of: id) { v.remove(at: i) } else { v.insert(id, at: 0) }
        hadithFavorites = v
    }

    /// تذكير يومي بحديث اليوم.
    var hadithReminder: Bool {
        get { defaults.bool(forKey: FKey.hadithReminder) }
        set { defaults.set(newValue, forKey: FKey.hadithReminder); objectWillChange.send() }
    }

    /// وقت تذكير الحديث بالدقائق من منتصف الليل (الافتراضي 8:30 صباحًا).
    var hadithReminderMinutes: Int {
        get { defaults.object(forKey: FKey.hadithReminderMinutes) as? Int ?? (8 * 60 + 30) }
        set { defaults.set(newValue, forKey: FKey.hadithReminderMinutes); objectWillChange.send() }
    }

    // MARK: قبل الأذان

    /// تنبيه قبل الأذان بهذه الدقائق — صفر يعني لا تنبيه.
    var preAthanMinutes: Int {
        get { defaults.integer(forKey: FKey.preAthanMinutes) }
        set { defaults.set(max(0, newValue), forKey: FKey.preAthanMinutes); objectWillChange.send() }
    }

    // MARK: سجل الصلاة

    enum PrayerStatus: String, CaseIterable {
        case none, onTime, late, missed

        var title: String {
            switch self {
            case .none:   return loc("لم تُسجَّل")
            case .onTime: return loc("في وقتها")
            case .late:   return loc("متأخّرة")
            case .missed: return loc("فائتة")
            }
        }
    }

    /// مفتاح اليوم الميلادي yyyy-MM-dd بتقويم غريغوري ثابت — لا يتأثر بلغة الجهاز.
    /// المنطقة منطقةُ الجهاز ما لم تُمرَّر غيرها؛ وسجل الصلاة يمرّر منطقة المكان (`prayerDayKey`).
    static func dayKey(_ date: Date, in zone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// تقويمٌ غريغوري بمنطقة المكان المختار — به تُعدّ أيام سجل الصلاة كما يُعدّ بها خطّ اليوم
    /// ومواقيت الصلاة. فبين منتصفَي الليل (منتصف ليل الجهاز ومنتصف ليل المدينة) لا يُكتب
    /// تعليمُ صلاةٍ في يومٍ غير يومها.
    var placeCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = placeTimeZone
        return cal
    }

    /// مفتاح يوم سجل الصلاة: اليوم الميلادي الذي تقع فيه اللحظة بتوقيت المكان. الصيغة نفسها
    /// yyyy-MM-dd، فما خُزِّن من قبلُ يبقى مقروءًا (وهو هو حين يتّفق المكان والجهاز).
    func prayerDayKey(_ date: Date) -> String {
        Self.dayKey(date, in: placeTimeZone)
    }

    /// ظهرُ اليوم نفسه (بتوقيت المكان) — لحظةٌ آمنة تمثّل يوم السجل عند من يبني أيامه بعدّ
    /// الأيام، فلا يُزلقها منتصف ليل الجهاز إلى أمسها أو غدها.
    func placeNoon(of date: Date) -> Date {
        let cal = placeCalendar
        return cal.date(byAdding: .hour, value: 12, to: cal.startOfDay(for: date)) ?? date
    }

    /// لحظةٌ تقع، بتوقيت الجهاز، في اليوم الميلادي نفسه الذي يقع فيه `date` بتوقيت المكان —
    /// كي يُقيَّد «في وقتها» في دفتر اليوم (المبنيّ بتوقيت الجهاز) تحت تاريخ يوم الصلاة نفسه.
    private func deviceDate(sameDayAsPlace date: Date) -> Date {
        let c = placeCalendar.dateComponents([.year, .month, .day], from: date)
        var device = Calendar(identifier: .gregorian)
        device.timeZone = .current
        return device.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12)) ?? date
    }

    func prayerStatus(_ prayer: Prayer, on day: Date) -> PrayerStatus {
        let dict = defaults.dictionary(forKey: FKey.prayerLogPrefix + prayerDayKey(day)) as? [String: String] ?? [:]
        return PrayerStatus(rawValue: dict[prayer.rawValue] ?? "") ?? .none
    }

    func setPrayerStatus(_ status: PrayerStatus, for prayer: Prayer, on day: Date) {
        let key = FKey.prayerLogPrefix + prayerDayKey(day)
        var dict = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        let was = PrayerStatus(rawValue: dict[prayer.rawValue] ?? "") ?? .none
        if status == .none { dict.removeValue(forKey: prayer.rawValue) } else { dict[prayer.rawValue] = status.rawValue }
        if dict.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(dict, forKey: key) }
        let ledgerDay = deviceDate(sameDayAsPlace: day)
        if status == .onTime, was != .onTime { updateLedger(for: ledgerDay) { $0.prayersOnTime += 1 } }
        else if was == .onTime, status != .onTime { updateLedger(for: ledgerDay) { $0.prayersOnTime = max(0, $0.prayersOnTime - 1) } }
        objectWillChange.send()
    }

    /// كل الأيام المسجَّلة (مفاتيح yyyy-MM-dd) — للإحصاء.
    var loggedDayKeys: [String] {
        defaults.dictionaryRepresentation().keys
            .filter { $0.hasPrefix(FKey.prayerLogPrefix) }
            .map { String($0.dropFirst(FKey.prayerLogPrefix.count)) }
            .sorted()
    }

    /// الفوائت المتراكمة لكل صلاة (يزيدها المستخدم أو يقضيها).
    func qadaCount(_ prayer: Prayer) -> Int {
        defaults.integer(forKey: FKey.qadaPrefix + prayer.rawValue)
    }

    func setQadaCount(_ n: Int, for prayer: Prayer) {
        defaults.set(max(0, n), forKey: FKey.qadaPrefix + prayer.rawValue)
        objectWillChange.send()
    }

    // MARK: الزكاة

    var zakatGoldPrice: Double {
        get { defaults.double(forKey: FKey.zakatGoldPrice) }
        set { defaults.set(max(0, newValue), forKey: FKey.zakatGoldPrice); objectWillChange.send() }
    }

    var zakatSilverPrice: Double {
        get { defaults.double(forKey: FKey.zakatSilverPrice) }
        set { defaults.set(max(0, newValue), forKey: FKey.zakatSilverPrice); objectWillChange.send() }
    }

    /// يُستدعى من تصفير الإحصائيات: يمسح سجل الصلاة والفوائت (لا المفضّلة ولا الإعدادات).
    func resetFeatureProgress() {
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix(FKey.prayerLogPrefix) || key.hasPrefix(FKey.qadaPrefix) {
            defaults.removeObject(forKey: key)
        }
        resetLedger()
    }
}


/// خيار الصوت عند فتح الآية — «بلا صوت» هو الأصل حتى لا يفاجأ القارئ بصوت.
enum AyahSoundMode: String, CaseIterable, Identifiable {
    case none, recite, tafsir
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none:   return "بدون صوت"
        case .recite: return "تلاوة الآية"
        case .tafsir: return "قراءة التفسير"
        }
    }
    var shortTitle: String { title }
    var detail: String {
        switch self {
        case .none:   return "يُفتح التفسير بدون صوت، وتشغّل ما تريده بنفسك"
        case .recite: return "تُتلى الآية بصوت القارئ المختار عند فتحها (من الإنترنت)"
        case .tafsir: return "يُقرأ التفسير بصوت الجهاز العربي — بدون إنترنت"
        }
    }
    var icon: String {
        switch self {
        case .none:   return "speaker.slash.fill"
        case .recite: return "waveform.and.mic"
        case .tafsir: return "text.bubble.fill"
        }
    }
}

// MARK: - وضع رمضان

extension AtharStore {
    enum RamadanModeKey {
        static let mode           = "athar.ramadanMode"
        static let suhoorMinutes  = "athar.ramadan.suhoorMinutes"
        static let iftar          = "athar.ramadan.iftar"
        /// محليٌّ للجهاز: طابعُ هذا الجهاز قبل رمضان لا يُزامَن إلى غيره.
        static let previousTheme  = "athar.ramadan.previousTheme"
        static let offeredYear    = "athar.ramadan.offeredYear"
    }

    /// وضع رمضان مفعّل (لا يعمل إلا أيامَ الشهر — انظر `ramadanModeActive`).
    var ramadanMode: Bool {
        get { defaults.bool(forKey: RamadanModeKey.mode) }
        set { defaults.set(newValue, forKey: RamadanModeKey.mode); objectWillChange.send() }
    }

    /// تنبيه السحور قبل الفجر بكم دقيقة — ٣٠ أو ٤٥ أو ٦٠ أو ٩٠، والافتراض ٤٥.
    var ramadanSuhoorMinutes: Int {
        get {
            guard let v = defaults.object(forKey: RamadanModeKey.suhoorMinutes) as? Int else {
                return RamadanMode.defaultSuhoorMinutes
            }
            return RamadanMode.nearestSuhoorChoice(v)
        }
        set {
            defaults.set(RamadanMode.nearestSuhoorChoice(newValue), forKey: RamadanModeKey.suhoorMinutes)
            objectWillChange.send()
        }
    }

    /// تنبيه الإفطار عند المغرب — مفعّلٌ افتراضًا مع الوضع.
    var ramadanIftar: Bool {
        get { defaults.object(forKey: RamadanModeKey.iftar) as? Bool ?? true }
        set { defaults.set(newValue, forKey: RamadanModeKey.iftar); objectWillChange.send() }
    }

    /// الطابع الذي كان قبل أن يُلبَس طابعُ رمضان — يُعاد إليه بانقضاء الشهر.
    var ramadanPreviousTheme: AppTheme? {
        get { defaults.string(forKey: RamadanModeKey.previousTheme).flatMap(AppTheme.init(rawValue:)) }
        set {
            if let newValue { defaults.set(newValue.rawValue, forKey: RamadanModeKey.previousTheme) }
            else { defaults.removeObject(forKey: RamadanModeKey.previousTheme) }
            objectWillChange.send()
        }
    }

    /// السنة الهجرية التي عُرض فيها «فعّل وضع رمضان» (فقُبل أو رُدّ) — وهي سنةُ رمضان
    /// الذي فُعّل له الوضع، فبها يُعرف انقضاؤه.
    var ramadanOfferedYear: Int {
        get { defaults.integer(forKey: RamadanModeKey.offeredYear) }
        set { defaults.set(newValue, forKey: RamadanModeKey.offeredYear); objectWillChange.send() }
    }
}
