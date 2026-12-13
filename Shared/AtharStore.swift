import Foundation
import CoreLocation

/// Shared, file-backed state so the app and its widgets read the same numbers.
/// Falls back to standard defaults if the App Group is unavailable.
/// أين يضغط المستخدم ليعدّ. الدائرة وحدها تُلزمه بمدّ إبهامه إلى أسفل الشاشة،
/// فجعلنا «الشاشة كاملة» هي الأصل بناءً على ملاحظة مستخدم.
enum CountTapArea: String, CaseIterable, Identifiable {
    case screen, circle
    var id: String { rawValue }
    var title: String { self == .screen ? "الشاشة كاملة" : "الدائرة فقط" }
    var shortTitle: String { title }
    var detail: String {
        self == .screen
            ? "اضغط في أي مكان من الشاشة ليزيد العدّ — أسهل بيد واحدة"
            : "لا يزيد العدّ إلا بالضغط على الدائرة نفسها"
    }
}

final class AtharStore: ObservableObject {

    /// هل المستخدم داخل شاشة الإعدادات الآن؟ تبديل خطّ الواجهة يعيد بناء التبويب
    /// كلّه (RootView يبدّل هويّته) فيطوي مكدّسه ويقذف المستخدم إلى جذره — فيُؤجَّل
    /// التبديل حتى يغادرها. ولا يُحفظ: حالةُ عرضٍ لا تفضيل يُستعاد.
    @Published var inSettings = false
    /// شاهدان على مغادرة الإعدادات لا يراقبهما أحد: جذرُها على الواجهة (ظهر ولم يختفِ)،
    /// ومستضيفُها ظاهرٌ أو آخذٌ في الظهور. باجتماعهما يُعرف أنها أُغلقت فعلًا — لا دُفعت
    /// فوقها صفحة (فالمستضيف غائب)، ولا بدأت سحبةُ رجوعٍ ثم أُلغيت (فهي لم تختفِ).
    var settingsOnScreen = false
    var settingsHostVisible = false

    static let appGroup = "group.com.ibrahim.athar"
    static let shared = AtharStore()

    let defaults: UserDefaults

    /// سِمة يفرضها القارئ على التطبيق كله ما دام ظاهرًا: ورقُه فاتح أو ليلي بمعزل عن
    /// مظهر النظام، وشريط الحالة لا يتبع إلا preferredColorScheme في الجذر —
    /// فلولا هذا بقيت ساعة النظام بيضاء فوق ورقٍ كريمي في الوضع الداكن.
    enum SchemeOverride { case none, light, dark }
    var readerScheme: SchemeOverride = .none { didSet { if readerScheme != oldValue { objectWillChange.send() } } }

    private enum Key {
        static let totalDhikrCount   = "athar.totalDhikrCount"
        static let tasbihCount       = "athar.tasbihCount"
        static let tasbihTarget      = "athar.tasbihTarget"
        static let tasbihPhrase      = "athar.tasbihPhrase"
        static let streak            = "athar.streak"
        static let lastActiveDay     = "athar.lastActiveDay"
        static let bestStreak        = "athar.bestStreak"
        static let completedToday    = "athar.completedToday"
        static let completedDayStamp = "athar.completedDayStamp"
        static let hapticsEnabled    = "athar.hapticsEnabled"
        static let fontScale         = "athar.fontScale"
        static let morningReminder   = "athar.morningReminder"
        static let eveningReminder   = "athar.eveningReminder"
        static let remindersEnabled  = "athar.remindersEnabled"
        static let latitude          = "athar.latitude"
        static let longitude         = "athar.longitude"
        static let placeName         = "athar.placeName"
        static let usesDeviceLocation = "athar.usesDeviceLocation"
        static let cityId            = "athar.cityId"
        static let calcMethod        = "athar.calcMethod"
        static let asrMethod         = "athar.asrMethod"
        static let athanAlerts       = "athar.athanAlerts"
        static let athanBreaksFocus = "athar.athanBreaksFocus"
        static let athanSound        = "athar.athanSound"
        static let didOnboard        = "athar.didOnboard"
        static let istighfarAlerts   = "athar.istighfarAlerts"
        static let istighfarEvery    = "athar.istighfarEveryHours"
        static let qiyamAlert        = "athar.qiyamAlert"
        static let jumuahAlert       = "athar.jumuahAlert"
        static let fastingAlert      = "athar.fastingAlert"
        static let whiteDaysAlert    = "athar.whiteDaysAlert"
        static let countTapArea      = "athar.countTapArea"
        static let placeTimeZone     = "athar.placeTimeZone"
        /// بادئة جلسات الأذكار المحفوظة لكل فئة (مفاتيح ديناميكية يكتبها
        /// DhikrSessionView)، نحتاجها هنا لأن التصفير يمسحها بالبادئة.
        static let sessionPrefix     = "athar.session."
    }

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: AtharStore.appGroup) ?? .standard
        // ترحيل المخطّط قبل أي قراءة: للمخزن الحقيقي في التطبيق وحده — لا الودجات
        // ولا مخازن الاختبار المحقونة.
        if defaults == nil, SchemaMigration.runsInThisProcess { SchemaMigration.migrate(self.defaults) }
        registerDefaults()
        // قبل أول قراءةٍ لرقم اليوم: الفرق يُثبَّت من مخزن هذا المتجر نفسه.
        Self.settleDayNumberBias(in: self.defaults)
        // قبل أول رسم: وإلا رُسمت الشاشات بالطابع الافتراضي ولم تُعد.
        // عبر `effectiveTheme` لا عن المفتاح مباشرةً: من لبس لباس الجمعة يجده
        // من أوّل رسمٍ يومَها، لا بعد أن تُرسم الشاشة بطابعه الأصل ثم تُعاد.
        Theme.current = effectiveTheme
        BackgroundPattern.current = BackgroundPattern(rawValue: self.defaults.string(forKey: "athar.bgPattern") ?? "") ?? .stars
        Theme.unifyIcons = self.defaults.bool(forKey: "athar.unifyIcons")
        // مزامنة iCloud مؤجّلة لإصدار لاحق (تحتاج دمجًا آمنًا واختبارًا على أجهزة) — CloudSync.swift جاهز.
    }

    private func registerDefaults() {
        defaults.register(defaults: [
            Key.tasbihTarget: 33,
            Key.tasbihPhrase: "سُبْحَانَ اللهِ",
            Key.hapticsEnabled: true,
            Key.fontScale: 1.0,
            Key.morningReminder: 7 * 60,   // 07:00, minutes past midnight
            Key.eveningReminder: 17 * 60,  // 17:00
            Key.remindersEnabled: false,
            Key.latitude: 21.4225,          // مكة المكرمة
            Key.longitude: 39.8262,
            Key.placeName: "مكة المكرمة",
            Key.cityId: "makkah",
            Key.placeTimeZone: "Asia/Riyadh",
            Key.usesDeviceLocation: false,
            Key.calcMethod: CalculationMethod.ummAlQura.rawValue,
            Key.asrMethod: AsrMethod.standard.rawValue,
            Key.athanAlerts: false,
            Key.athanSound: AthanSound.system.rawValue,
            Key.istighfarAlerts: false,
            Key.istighfarEvery: 3,
            Key.qiyamAlert: false,
            Key.jumuahAlert: false,
            Key.fastingAlert: false,
            Key.whiteDaysAlert: false,
            Key.countTapArea: CountTapArea.screen.rawValue
        ])
    }

    // MARK: - Counters

    var totalDhikrCount: Int {
        get { defaults.integer(forKey: Key.totalDhikrCount) }
        set { defaults.set(newValue, forKey: Key.totalDhikrCount); objectWillChange.send() }
    }

    var tasbihCount: Int {
        get { defaults.integer(forKey: Key.tasbihCount) }
        set { defaults.set(newValue, forKey: Key.tasbihCount); objectWillChange.send() }
    }

    var tasbihTarget: Int {
        get { max(1, defaults.integer(forKey: Key.tasbihTarget)) }
        set { defaults.set(max(1, newValue), forKey: Key.tasbihTarget); objectWillChange.send() }
    }

    var tasbihPhrase: String {
        get { defaults.string(forKey: Key.tasbihPhrase) ?? "سُبْحَانَ اللهِ" }
        set { defaults.set(newValue, forKey: Key.tasbihPhrase); objectWillChange.send() }
    }

    // MARK: - Streak

    var streak: Int { defaults.integer(forKey: Key.streak) }
    var bestStreak: Int { defaults.integer(forKey: Key.bestStreak) }

    /// Category ids completed today.
    var completedToday: Set<String> {
        get {
            guard Self.isDayStamp(defaults.string(forKey: Key.completedDayStamp), for: Date()) else { return [] }
            return Set(defaults.stringArray(forKey: Key.completedToday) ?? [])
        }
        set {
            defaults.set(Self.dayStamp(), forKey: Key.completedDayStamp)
            defaults.set(Array(newValue), forKey: Key.completedToday)
            objectWillChange.send()
        }
    }

    func markCompleted(categoryId: String) {
        var set = completedToday
        guard !set.contains(categoryId) else { return }
        set.insert(categoryId)
        completedToday = set
        touchStreak()
    }

    /// Records activity for today and rolls the streak forward (or resets it).
    func touchStreak() {
        let now = Date()
        let today = Self.dayStamp(for: now)
        let last = defaults.string(forKey: Key.lastActiveDay)
        guard !Self.isDayStamp(last, for: now) else {
            // ختمٌ بالصيغة القديمة ليومنا: يُعاد كتابته بالثابتة ولا تُمسّ السلسلة.
            if last != today { defaults.set(today, forKey: Key.lastActiveDay) }
            return
        }

        let newStreak = Self.isDayStamp(last, for: Self.dayBefore(now)) ? defaults.integer(forKey: Key.streak) + 1 : 1

        defaults.set(newStreak, forKey: Key.streak)
        defaults.set(today, forKey: Key.lastActiveDay)
        if newStreak > defaults.integer(forKey: Key.bestStreak) {
            defaults.set(newStreak, forKey: Key.bestStreak)
        }
        objectWillChange.send()
    }

    /// Streak is only "alive" if the user was active today or yesterday.
    var displayStreak: Int {
        guard let last = defaults.string(forKey: Key.lastActiveDay) else { return 0 }
        let now = Date()
        return (Self.isDayStamp(last, for: now) || Self.isDayStamp(last, for: Self.dayBefore(now))) ? streak : 0
    }

    // MARK: - Preferences

    var hapticsEnabled: Bool {
        get { defaults.bool(forKey: Key.hapticsEnabled) }
        set { defaults.set(newValue, forKey: Key.hapticsEnabled); objectWillChange.send() }
    }

    var fontScale: Double {
        get { max(0.85, min(1.6, defaults.double(forKey: Key.fontScale))) }
        set { defaults.set(newValue, forKey: Key.fontScale); objectWillChange.send() }
    }

    var remindersEnabled: Bool {
        get { defaults.bool(forKey: Key.remindersEnabled) }
        set { defaults.set(newValue, forKey: Key.remindersEnabled); objectWillChange.send() }
    }

    var morningReminderMinutes: Int {
        get { defaults.integer(forKey: Key.morningReminder) }
        set { defaults.set(newValue, forKey: Key.morningReminder); objectWillChange.send() }
    }

    var eveningReminderMinutes: Int {
        get { defaults.integer(forKey: Key.eveningReminder) }
        set { defaults.set(newValue, forKey: Key.eveningReminder); objectWillChange.send() }
    }

    // MARK: - Prayer times

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: defaults.double(forKey: Key.latitude),
                               longitude: defaults.double(forKey: Key.longitude))
    }

    var placeName: String {
        get { defaults.string(forKey: Key.placeName) ?? "مكة المكرمة" }
        set { defaults.set(newValue, forKey: Key.placeName); objectWillChange.send() }
    }

    var cityId: String? {
        get { defaults.string(forKey: Key.cityId) }
        set { defaults.set(newValue, forKey: Key.cityId); objectWillChange.send() }
    }

    /// The zone the chosen place actually sits in — not the device's. Prayer times computed
    /// with the device zone but a remote city's longitude come out hours wrong.
    var placeTimeZone: TimeZone {
        guard !usesDeviceLocation,
              let id = defaults.string(forKey: Key.placeTimeZone),
              let zone = TimeZone(identifier: id)
        else { return .current }
        return zone
    }

    var usesDeviceLocation: Bool {
        get { defaults.bool(forKey: Key.usesDeviceLocation) }
        set { defaults.set(newValue, forKey: Key.usesDeviceLocation); objectWillChange.send() }
    }

    var calculationMethod: CalculationMethod {
        get { CalculationMethod(rawValue: defaults.string(forKey: Key.calcMethod) ?? "") ?? .ummAlQura }
        set { defaults.set(newValue.rawValue, forKey: Key.calcMethod); objectWillChange.send() }
    }

    var asrMethod: AsrMethod {
        get { AsrMethod(rawValue: defaults.string(forKey: Key.asrMethod) ?? "") ?? .standard }
        set { defaults.set(newValue.rawValue, forKey: Key.asrMethod); objectWillChange.send() }
    }

    var countTapArea: CountTapArea {
        get { CountTapArea(rawValue: defaults.string(forKey: Key.countTapArea) ?? "") ?? .screen }
        set { defaults.set(newValue.rawValue, forKey: Key.countTapArea); objectWillChange.send() }
    }

    var athanAlerts: Bool {
        get { defaults.bool(forKey: Key.athanAlerts) }
        set { defaults.set(newValue, forKey: Key.athanAlerts); objectWillChange.send() }
    }

    /// هل يصل تنبيه الصلاة في «عدم الإزعاج» وأوضاع التركيز؟
    ///
    /// مفتوحٌ افتراضًا لأنّ الأذان وقتٌ يفوت. ومن أطفأه احترمَ التطبيقُ صمتَه: من وضع
    /// «عدم الإزعاج» فله فيه غرض — يسجّل شاشته أو يجلس مع أهله — ولا يُملى عليه ما
    /// يستحقّ أن يقطعه. المفتاح مفتوحٌ إلا أن يُطفأ صراحةً، فلا يتبدّل حالُ من رضي به.
    var athanBreaksFocus: Bool {
        get { (defaults.object(forKey: Key.athanBreaksFocus) as? Bool) ?? true }
        set { defaults.set(newValue, forKey: Key.athanBreaksFocus); objectWillChange.send() }
    }

    /// صوت تنبيه الأذان — نغمة النظام أو أحد الأذانات المضمَّنة.
    var athanSound: AthanSound {
        get { AthanSound(rawValue: defaults.string(forKey: Key.athanSound) ?? "") ?? .system }
        set { defaults.set(newValue.rawValue, forKey: Key.athanSound); objectWillChange.send() }
    }

    /// هل عُرضت شاشة الترحيب؟
    var didOnboard: Bool {
        get { defaults.bool(forKey: Key.didOnboard) }
        set { defaults.set(newValue, forKey: Key.didOnboard); objectWillChange.send() }
    }

    /// تذكير الاستغفار كل بضع ساعات.
    var istighfarAlerts: Bool {
        get { defaults.bool(forKey: Key.istighfarAlerts) }
        set { defaults.set(newValue, forKey: Key.istighfarAlerts); objectWillChange.send() }
    }

    var istighfarEveryHours: Int {
        get { max(1, defaults.integer(forKey: Key.istighfarEvery) == 0 ? 3 : defaults.integer(forKey: Key.istighfarEvery)) }
        set { defaults.set(max(1, newValue), forKey: Key.istighfarEvery); objectWillChange.send() }
    }

    /// تنبيه قيام الليل عند دخول الثلث الأخير.
    var qiyamAlert: Bool {
        get { defaults.bool(forKey: Key.qiyamAlert) }
        set { defaults.set(newValue, forKey: Key.qiyamAlert); objectWillChange.send() }
    }

    /// تذكير الجمعة: الكهف والصلاة على النبي.
    var jumuahAlert: Bool {
        get { defaults.bool(forKey: Key.jumuahAlert) }
        set { defaults.set(newValue, forKey: Key.jumuahAlert); objectWillChange.send() }
    }

    /// تذكير صيام الاثنين والخميس (ليلة الصيام).
    var fastingAlert: Bool {
        get { defaults.bool(forKey: Key.fastingAlert) }
        set { defaults.set(newValue, forKey: Key.fastingAlert); objectWillChange.send() }
    }

    /// تذكير الأيام البيض (١٣ و١٤ و١٥ من كل شهر هجري).
    var whiteDaysAlert: Bool {
        get { defaults.bool(forKey: Key.whiteDaysAlert) }
        set { defaults.set(newValue, forKey: Key.whiteDaysAlert); objectWillChange.send() }
    }

    func setCity(_ city: City) {
        defaults.set(city.latitude, forKey: Key.latitude)
        defaults.set(city.longitude, forKey: Key.longitude)
        defaults.set(city.name, forKey: Key.placeName)
        defaults.set(city.id, forKey: Key.cityId)
        defaults.set(city.tz, forKey: Key.placeTimeZone)
        defaults.set(false, forKey: Key.usesDeviceLocation)
        objectWillChange.send()
    }

    static let deviceLocationFallbackName = "موقعك الحالي"

    func setDeviceLocation(_ coordinate: CLLocationCoordinate2D, name: String?) {
        defaults.set(coordinate.latitude, forKey: Key.latitude)
        defaults.set(coordinate.longitude, forKey: Key.longitude)
        // Always overwrite: leaving the previous city's name next to new coordinates
        // would tell the user they are somewhere they are not.
        let resolved = (name?.isEmpty == false) ? name! : Self.deviceLocationFallbackName
        defaults.set(resolved, forKey: Key.placeName)
        defaults.removeObject(forKey: Key.cityId)
        defaults.removeObject(forKey: Key.placeTimeZone)
        defaults.set(true, forKey: Key.usesDeviceLocation)
        objectWillChange.send()
    }

    /// Prayer times for a given day at the stored location.
    func prayerTimes(for date: Date = Date()) -> PrayerTimes? {
        PrayerTimes(date: date,
                    coordinate: coordinate,
                    timeZone: placeTimeZone,
                    method: calculationMethod,
                    asr: asrMethod)?
            // تعديل المستخدم اليدوي بالدقائق يُطبَّق هنا مرة واحدة، فيراه كل من يقرأ
            // المواقيت: الشاشات والودجات والتنبيهات والنشاط الحيّ.
            .shifted(by: prayerOffsets)
    }

    // MARK: - Helpers

    /// ختمُ اليوم بتقويمٍ ميلاديٍّ ثابت لا بتقويم الجهاز: من بدّل تقويم جهازه إلى الهجري
    /// صار ختمُ يومه «1448-6-18» فلا يطابق المحفوظ «2026-12-8»، فيُمحى ما أتمّه اليوم
    /// وتُصفَّر سلسلته. والصيغة نفسها على الأجهزة الميلادية، فلا يتغيّر عندها شيء.
    static func dayStamp(for date: Date = Date()) -> String {
        dayStamp(for: date, calendar: stampCalendar)
    }

    /// الختم كما كتبته النسخ السابقة بتقويم الجهاز — للقراءة وحدها.
    static func legacyDayStamp(for date: Date = Date(), calendar: Calendar = .current) -> String {
        dayStamp(for: date, calendar: calendar)
    }

    private static func dayStamp(for date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    private static var stampCalendar: Calendar {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = .current
        return g
    }

    /// أهو ختمُ ذلك اليوم؟ يُقبل الختم القديم بتقويم الجهاز كذلك، فلا يضيع يومُ
    /// التحديث على من جهازُه بالهجري. ولا يلتبس التقويمان: سنةٌ في الألف والأربعمئة
    /// لا توافق سنةً في الألفين.
    static func isDayStamp(_ stored: String?, for date: Date, deviceCalendar: Calendar = .current) -> Bool {
        guard let stored else { return false }
        return stored == dayStamp(for: date) || stored == legacyDayStamp(for: date, calendar: deviceCalendar)
    }

    /// أمسِ ذلك اليوم بالتقويم الثابت نفسه.
    static func dayBefore(_ date: Date) -> Date {
        stampCalendar.date(byAdding: .day, value: -1, to: date) ?? date.addingTimeInterval(-86400)
    }

    func resetAllProgress() {
        [Key.totalDhikrCount, Key.tasbihCount, Key.streak, Key.bestStreak,
         Key.lastActiveDay, Key.completedToday, Key.completedDayStamp].forEach {
            defaults.removeObject(forKey: $0)
        }
        // جلسات الأذكار المحفوظة لكل فئة تُكتب بمفاتيح ديناميكية، فلا تُمسح
        // بالتعداد أعلاه — نكنسها بالبادئة وإلا عاد المستخدم إلى عدّاده القديم.
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(Key.sessionPrefix) {
            defaults.removeObject(forKey: key)
        }
        resetFeatureProgress()   // سجل الصلاة والفوائت — في ملحق المزايا
        objectWillChange.send()
    }
}
