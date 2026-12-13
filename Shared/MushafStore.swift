import Foundation
import SwiftUI

// MARK: - سِمة القراءة

/// «الوضع الليلي يصير عكس: الكلام أبيض والورق داكن» — بطلب المستخدم.
enum ReadingTheme: String, CaseIterable, Identifiable {
    case paper      // ورق فاتح وحبر داكن
    case sepia      // ورق دافئ يريح في الإضاءة الخافتة
    case night      // ورق أزرق داكن وحبر أبيض

    var id: String { rawValue }
    var title: String { loc("theme_" + rawValue) }
    var shortTitle: String { title }
    var detail: String {
        switch self {
        case .paper: return "حبر داكن على ورق فاتح"
        case .sepia: return "أريح للعين في الإضاءة الخافتة"
        case .night: return "حبر أبيض على ورق أزرق داكن"
        }
    }
}

// MARK: - حالة الحفظ لآية

/// صناديق ليتنر: كلما ثبتت الآية ارتفع صندوقها وطال موعد مراجعتها،
/// وإذا تعثّر فيها رجعت إلى الصندوق الأول لتعود سريعًا.
struct MemoryCard: Codable, Hashable {
    var box: Int              // ٠ = جديدة، ثم ١..٥
    var dueDay: Int           // اليوم المطلق للمراجعة القادمة
    var lapses: Int           // كم مرة تعثّر فيها
    var reps: Int             // كم مرة راجعها بنجاح

    static let intervals = [0, 1, 3, 7, 16, 35]   // بالأيام لكل صندوق

    static func new(today: Int) -> MemoryCard {
        MemoryCard(box: 0, dueDay: today, lapses: 0, reps: 0)
    }

    /// نجح في الاسترجاع: ارفع الصندوق وباعد الموعد.
    mutating func passed(today: Int) {
        box = min(box + 1, Self.intervals.count - 1)
        reps += 1
        dueDay = today + Self.intervals[box]
    }

    /// تعثّر: أرجعها للبداية لتتكرر عليه اليوم نفسه.
    mutating func stumbled(today: Int) {
        box = 0
        lapses += 1
        dueDay = today
    }

    var isMemorized: Bool { box >= 3 }
}

// MARK: - المخزن

extension AtharStore {

    private enum MKey {
        static let lastRead      = "athar.mushaf.lastRead"
        static let bookmarks     = "athar.mushaf.bookmarks"
        static let theme         = "athar.mushaf.theme"
        static let fontScale     = "athar.mushaf.fontScale"
        static let cards         = "athar.hifz.cards"
        static let repeatCount   = "athar.hifz.repeatCount"
        static let wirdTarget    = "athar.wird.ayahsPerDay"
        static let wirdDone      = "athar.wird.doneToday"
        static let wirdDay       = "athar.wird.dayStamp"
        static let wirdEnabled   = "athar.wird.enabled"
        static let wirdMinutes   = "athar.wird.reminderMinutes"
        static let highlights    = "athar.mushaf.highlights"
        // التدبّرات مفاتيحها في NoteArchive (أرشيف نسخٍ لا معجمًا)، فلا تُكرَّر هنا.
        static let readingMode   = "athar.mushaf.readingMode"
        static let comfortSpeed  = "athar.mushaf.comfortSpeed"
        static let comfortScale  = "athar.mushaf.comfortScale"
        static let madinahOffered = "athar.mushaf.madinahOffered"
        static let spread        = "athar.mushaf.spread"
        static let khatmahDays   = "athar.khatmah.totalDays"
        static let khatmahStart  = "athar.khatmah.startDay"
        static let khatmahDone   = "athar.khatmah.pagesDone"
        static let khatmahMode   = "athar.khatmah.mode"
        static let khatmahDayBase   = "athar.khatmah.dayBaseIndex"
        static let khatmahDayBasePg = "athar.khatmah.dayBasePages"
        static let stopMark      = "athar.mushaf.stopMark"
    }

    /// عدد الأيام منذ مرجع ثابت — أساس جدولة المراجعة وأيام الختمة.
    ///
    /// يُعدّ بأيام التقويم لا بقسمة الثواني: منتصفُ الليل المحلي مقسومًا على ٨٦٤٠٠ يتبع
    /// إشارة الفرق عن غرينتش، فكان يومان يحملان رقمًا واحدًا ويُتخطّى رقمٌ عند تبدّل
    /// التوقيت في لندن والدار البيضاء، ويقفز «اليوم» يومًا لمن سافر عبر غرينتش.
    /// والفرق المحفوظ يُبقي ما خُزّن بالصيغة القديمة (بداية الختمة، موعدها، مواعيد
    /// المراجعة) على معناه: شرقَ غرينتش كان الرقم القديم ينقص واحدًا عن التقويمي.
    static func dayNumber(_ date: Date = Date()) -> Int {
        calendarDayNumber(date) + dayNumberBias
    }

    /// اليوم التقويمي المحلي معدودًا من ١٩٧٠: سنةُ اليوم وشهره ويومه كما يراها صاحب
    /// المنطقة، تُبنى عند منتصف ليل غرينتش ثم تُقسم — فالأيام متتابعة أيًّا كان الفرق.
    static func calendarDayNumber(_ date: Date, in zone: TimeZone = .current) -> Int {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = zone
        let c = local.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? zone
        guard let day = utc.date(from: DateComponents(year: c.year, month: c.month, day: c.day)) else {
            return legacyDayNumber(date, in: zone)
        }
        return Int((day.timeIntervalSince1970 / 86400).rounded())
    }

    /// الصيغة التي عدّت بها النسخ السابقة — لا تُستعمل إلا لحساب الفرق مرةً واحدة.
    static func legacyDayNumber(_ date: Date, in zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return Int(cal.startOfDay(for: date).timeIntervalSince1970 / 86400)
    }

    static let dayNumberBiasKey = "athar.dayNumber.bias"
    private static let dayNumberLock = NSLock()
    private static var settledDayNumberBias: Int?

    /// ما يُضاف إلى اليوم التقويمي ليوافق ما خُزّن قبل هذا الإصلاح.
    static var dayNumberBias: Int {
        dayNumberLock.lock()
        let settled = settledDayNumberBias
        dayNumberLock.unlock()
        return settled ?? settleDayNumberBias(in: UserDefaults(suiteName: appGroup) ?? .standard)
    }

    /// يثبّت الفرق: المحفوظُ إن وُجد (ويسافر مع النسخة الاحتياطية فتبقى أرقامها على
    /// معناها)، وإلا فرقُ الصيغتين الآن — فيقرأ الجهاز اليومَ الرقمَ الذي كان يقرؤه
    /// قبل التحديث، ثم تتتابع الأيام بعده بلا تكرارٍ ولا قفز.
    @discardableResult
    static func settleDayNumberBias(in defaults: UserDefaults, now: Date = Date(), zone: TimeZone = .current) -> Int {
        let bias: Int
        if let stored = defaults.object(forKey: dayNumberBiasKey) as? Int {
            bias = stored
        } else {
            bias = legacyDayNumber(now, in: zone) - calendarDayNumber(now, in: zone)
            defaults.set(bias, forKey: dayNumberBiasKey)
        }
        dayNumberLock.lock()
        settledDayNumberBias = bias
        dayNumberLock.unlock()
        return bias
    }

    // MARK: القراءة

    var lastRead: AyahRef? {
        get {
            guard let d = defaults.data(forKey: MKey.lastRead) else { return nil }
            return try? JSONDecoder().decode(AyahRef.self, from: d)
        }
        set {
            if let v = newValue, let d = try? JSONEncoder().encode(v) {
                defaults.set(d, forKey: MKey.lastRead)
            } else {
                defaults.removeObject(forKey: MKey.lastRead)
            }
            objectWillChange.send()
        }
    }

    var readingTheme: ReadingTheme {
        get { ReadingTheme(rawValue: defaults.string(forKey: MKey.theme) ?? "") ?? .paper }
        set { defaults.set(newValue.rawValue, forKey: MKey.theme); objectWillChange.send() }
    }

    var mushafFontScale: Double {
        get {
            let v = defaults.double(forKey: MKey.fontScale)
            return v == 0 ? 1.0 : max(0.7, min(2.2, v))
        }
        set { defaults.set(max(0.7, min(2.2, newValue)), forKey: MKey.fontScale); objectWillChange.send() }
    }

    /// «القراءة المريحة»: درجة سرعة التمرير، من ١ (الأبطأ) إلى `ComfortPace.levels`.
    var comfortSpeed: Int {
        get {
            let v = defaults.integer(forKey: MKey.comfortSpeed)
            return v == 0 ? ComfortPace.defaultLevel : max(1, min(ComfortPace.levels, v))
        }
        set { defaults.set(max(1, min(ComfortPace.levels, newValue)), forKey: MKey.comfortSpeed); objectWillChange.send() }
    }

    /// «القراءة المريحة»: مكبِّر خطّها — مستقلٌّ عن مكبِّر المصحف، فمن يكبّر هنا
    /// لا يجد صفحته المعتادة قد تغيّرت حين يعود إليها.
    var comfortScale: Double {
        get {
            let v = defaults.double(forKey: MKey.comfortScale)
            return v == 0 ? ComfortPace.defaultScale : max(ComfortPace.minScale, min(ComfortPace.maxScale, v))
        }
        set {
            defaults.set(max(ComfortPace.minScale, min(ComfortPace.maxScale, newValue)), forKey: MKey.comfortScale)
            objectWillChange.send()
        }
    }

    // MARK: العلامات

    var bookmarks: [AyahRef] {
        get {
            guard let d = defaults.data(forKey: MKey.bookmarks),
                  let v = try? JSONDecoder().decode([AyahRef].self, from: d) else { return [] }
            return v
        }
        set {
            if let d = try? JSONEncoder().encode(newValue.sorted()) {
                defaults.set(d, forKey: MKey.bookmarks)
            }
            objectWillChange.send()
        }
    }

    func isBookmarked(_ ref: AyahRef) -> Bool { bookmarks.contains(ref) }

    func toggleBookmark(_ ref: AyahRef) {
        var b = bookmarks
        if let i = b.firstIndex(of: ref) { b.remove(at: i) } else { b.append(ref) }
        bookmarks = b
    }

    /// نمط عرض المصحف: صفحة متصلة، أو صفحة داخل إطار، أو آية آية.
    /// مصحف المدينة هو الأصل: هو ما اعتادته العين في كل مصحف. ومن كان على
    /// «صفحة» أو «مؤطَّر» قبل أن يوجد يُنقل إليه مرّةً واحدة (وله أن يعود)،
    /// ومن اختار «آية آية» يبقى على اختياره.
    var readingMode: ReadingMode {
        get {
            if !defaults.bool(forKey: MKey.madinahOffered) {
                defaults.set(true, forKey: MKey.madinahOffered)
                let stored = defaults.string(forKey: MKey.readingMode)
                if stored == ReadingMode.page.rawValue || stored == ReadingMode.framed.rawValue {
                    defaults.set(ReadingMode.madinah.rawValue, forKey: MKey.readingMode)
                }
            }
            return ReadingMode(rawValue: defaults.string(forKey: MKey.readingMode) ?? "") ?? .madinah
        }
        set { defaults.set(newValue.rawValue, forKey: MKey.readingMode); objectWillChange.send() }
    }

    /// بماذا تُملأ الشاشة العريضة. الافتراضي صفحتان متقابلتان كالمصحف المفتوح
    /// (طلب صاحب التطبيق، ٨ ديسمبر ٢٠٢٦): صفحةٌ وحدها على الآيباد تترك نصف الشاشة
    /// فارغًا. ومن اختار غيرهما بقي على اختياره.
    var mushafSpread: MushafSpread {
        get { MushafSpread(rawValue: defaults.string(forKey: MKey.spread) ?? "") ?? .two }
        set { defaults.set(newValue.rawValue, forKey: MKey.spread); objectWillChange.send() }
    }

    /// «وقفتُ هنا» — علامة يضعها القارئ بيده ليعود إليها، مستقلة عن
    /// آخر موضع تلقائي؛ فالتصفح لا يضيّع موضع القراءة الحقيقي.
    var stopMark: AyahRef? {
        get {
            guard let d = defaults.data(forKey: MKey.stopMark) else { return nil }
            return try? JSONDecoder().decode(AyahRef.self, from: d)
        }
        set {
            if let v = newValue, let d = try? JSONEncoder().encode(v) {
                defaults.set(d, forKey: MKey.stopMark)
            } else {
                defaults.removeObject(forKey: MKey.stopMark)
            }
            objectWillChange.send()
        }
    }

    // MARK: التظليل

    /// آيات مظلَّلة بلون — كما يُظلّل القارئ في مصحفه الورقي.
    /// المفتاح مرجع الآية، والقيمة اسم اللون.
    var highlights: [String: String] {
        get {
            guard let d = defaults.data(forKey: MKey.highlights),
                  let v = try? JSONDecoder().decode([String: String].self, from: d) else { return [:] }
            return v
        }
        set {
            if let d = try? JSONEncoder().encode(newValue) { defaults.set(d, forKey: MKey.highlights) }
            objectWillChange.send()
        }
    }

    func highlight(_ ref: AyahRef) -> HighlightColor? {
        highlights[ref.id].flatMap(HighlightColor.init(rawValue:))
    }

    func setHighlight(_ color: HighlightColor?, for ref: AyahRef) {
        var all = highlights
        if let color { all[ref.id] = color.rawValue } else { all.removeValue(forKey: ref.id) }
        highlights = all
    }

    var highlightedRefs: [AyahRef] {
        highlights.keys.compactMap { key in
            let p = key.split(separator: ":")
            guard p.count == 2, let s = Int(p[0]), let a = Int(p[1]) else { return nil }
            return AyahRef(surah: s, ayah: a)
        }.sorted()
    }

    // MARK: تدبّراتي

    /// ما كتبه القارئ على الآية لنفسه. المفتاح مفتاح التظليل عينه («سورة:آية»)
    /// حتى يجتمع للآية الواحدة لونُها وتدبّرها على مرجعٍ واحد لا مرجعين.
    /// والقراءة إسقاطةُ رؤوس الأرشيف لا معجمٌ مخزون — انظر NoteArchive.
    var notes: [String: String] {
        get { NoteArchive.load(defaults).notes }
        set {
            var archive = NoteArchive.load(defaults)
            let current = archive.notes
            let origin = NoteArchive.origin(defaults)
            // ما لم يتبدّل لا تُكتب له نسخة: وإلا خلّفت كتابةُ تدبّرٍ واحد نسخةً
            // عن كل آيةٍ في المصحف كُتب عليها.
            for ref in Set(current.keys).union(newValue.keys) where current[ref] != newValue[ref] {
                archive.set(newValue[ref], for: ref, origin: origin)
            }
            archive.save(defaults)
            objectWillChange.send()
        }
    }

    var noteRecovery: [NoteRevision] { NoteArchive.load(defaults).recovery }

    /// الاستعادة كتابةٌ جديدة لا رجوعٌ بالزمن: تنسخ ما هو قائم ويبقى القائم في
    /// السجلّ — فلا تُفقد كلمةٌ لأجل استرجاع كلمة.
    func restoreNote(_ revision: NoteRevision) {
        var archive = NoteArchive.load(defaults)
        guard archive.set(revision.text, for: revision.reference,
                          origin: NoteArchive.origin(defaults)) else { return }
        archive.save(defaults)
        objectWillChange.send()
    }

    func note(for ref: AyahRef) -> String? {
        guard let t = notes[ref.id]?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    /// الفراغ محوٌ: «حفظٌ» على حقلٍ أُفرغ إزالةٌ لا تدبّرٌ من بياض.
    /// و`draft` للحفظ التلقائي وقت الكتابة: يُطوى بعضه في بعض فلا تُخلّف سكتاتُ
    /// الكاتب عشر نسخٍ دائمة عن تدبّرٍ واحد.
    func setNote(_ text: String?, for ref: AyahRef, draft: Bool = false) {
        var archive = NoteArchive.load(defaults)
        guard archive.set(text, for: ref.id, origin: NoteArchive.origin(defaults), draft: draft) else { return }
        archive.save(defaults)
        objectWillChange.send()
    }

    /// المكتوب عليها بترتيب المصحف — لا بترتيب القاموس المتقلّب من فتحةٍ إلى فتحة.
    var notedRefs: [AyahRef] {
        notes.keys.compactMap { key in
            let p = key.split(separator: ":")
            guard p.count == 2, let s = Int(p[0]), let a = Int(p[1]) else { return nil }
            return AyahRef(surah: s, ayah: a)
        }.sorted()
    }

    // MARK: الحفظ

    var memoryCards: [String: MemoryCard] {
        get {
            guard let d = defaults.data(forKey: MKey.cards),
                  let v = try? JSONDecoder().decode([String: MemoryCard].self, from: d) else { return [:] }
            return v
        }
        set {
            if let d = try? JSONEncoder().encode(newValue) { defaults.set(d, forKey: MKey.cards) }
            objectWillChange.send()
        }
    }

    func card(for ref: AyahRef) -> MemoryCard? { memoryCards[ref.id] }

    func recordReview(_ ref: AyahRef, passed: Bool) {
        let today = Self.dayNumber()
        var all = memoryCards
        var c = all[ref.id] ?? .new(today: today)
        if passed { c.passed(today: today) } else { c.stumbled(today: today) }
        all[ref.id] = c
        memoryCards = all
    }

    /// إضافةٌ إلى الحفظ ببطاقةٍ جديدة موعدها اليوم — لا «مراجعةً راسبة».
    /// المراجعة الراسبة تستدعي `stumbled` فتُولَد البطاقة بـ `lapses = 1`،
    /// فتزعم شاشة الحفظ «تعثّرت فيها ١ مرة» في آيةٍ لم تُعرَض عليه قط.
    /// الموجودة لا تُمَسّ حتى لا تُمحى مراجعاتها بإضافةٍ مكرّرة.
    func enroll(_ refs: [AyahRef]) {
        let today = Self.dayNumber()
        var all = memoryCards
        for r in refs where all[r.id] == nil { all[r.id] = .new(today: today) }
        memoryCards = all
    }

    func forget(_ ref: AyahRef) {
        var all = memoryCards
        all.removeValue(forKey: ref.id)
        memoryCards = all
    }

    /// الآيات المستحقة للمراجعة اليوم، الأقدم استحقاقًا أولًا.
    var dueForReview: [AyahRef] {
        let today = Self.dayNumber()
        return memoryCards
            .filter { $0.value.dueDay <= today }
            .sorted { ($0.value.dueDay, $0.key) < ($1.value.dueDay, $1.key) }
            .compactMap { key, _ in
                let p = key.split(separator: ":")
                guard p.count == 2, let s = Int(p[0]), let a = Int(p[1]) else { return nil }
                return AyahRef(surah: s, ayah: a)
            }
    }

    var memorizedCount: Int { memoryCards.values.filter(\.isMemorized).count }

    /// كم مرة تتكرر الآية أثناء التلقين قبل الاختبار.
    var hifzRepeatCount: Int {
        get { max(1, defaults.integer(forKey: MKey.repeatCount) == 0 ? 5 : defaults.integer(forKey: MKey.repeatCount)) }
        set { defaults.set(max(1, newValue), forKey: MKey.repeatCount); objectWillChange.send() }
    }

    // MARK: تحدي الختمة

    /// خطة ختمة نشطة؟ صفر أيام = لا خطة.
    var khatmahTotalDays: Int {
        get { defaults.integer(forKey: MKey.khatmahDays) }
        set { defaults.set(max(0, newValue), forKey: MKey.khatmahDays); objectWillChange.send() }
    }

    var khatmahStartDay: Int {
        get { defaults.integer(forKey: MKey.khatmahStart) }
        set { defaults.set(newValue, forKey: MKey.khatmahStart); objectWillChange.send() }
    }

    /// صفحات قُرئت من أول المصحف — الختمة تتقدّم بالترتيب.
    var khatmahPagesDone: Int {
        get { min(Quran.pageCount, defaults.integer(forKey: MKey.khatmahDone)) }
        set {
            let was = khatmahPagesDone
            let now = min(Quran.pageCount, max(0, newValue))
            defaults.set(now, forKey: MKey.khatmahDone); objectWillChange.send()
            // الختم من أيّ طريق (القارئ، زرّ الورد): الانتقال إلى الإتمام وحده يُعلَن.
            if khatmahActive, was < Quran.pageCount, now == Quran.pageCount {
                NotificationCenter.default.post(name: .atharKhatmahCompleted, object: nil)
            }
        }
    }

    var khatmahMode: KhatmahMode {
        get { KhatmahMode(rawValue: defaults.string(forKey: MKey.khatmahMode) ?? "") ?? .open }
        set { defaults.set(newValue.rawValue, forKey: MKey.khatmahMode); objectWillChange.send() }
    }

    var khatmahActive: Bool { khatmahTotalDays > 0 }

    /// القارئ بلغ صفحة: إن كانت الصفحة التي تلي «الصفحة التالية في الختمة» مباشرةً
    /// فقد أُتمَّت تلك الصفحة فتُحتسب. خطوة واحدة فقط ولا قفز، حتى لا يُحتسب
    /// فتحُ سورةٍ بعيدة قراءةً لكل ما قبلها.
    func noteReaderPage(_ page: Int) {
        guard khatmahActive else { return }
        // الخطوة المعتادة أوّلًا: بلوغُ صفحةٍ احتسابٌ لما قبلها.
        if page == khatmahPagesDone + 2 { khatmahPagesDone = page - 1 }
        // ثم آخر صفحةٍ في المصحف: لا صفحةَ بعدها تُبلَغ فتحتسبها، فكانت لا تُحتسب
        // في قراءةٍ متّصلة أبدًا — يقف العدّاد عند ٦٠٣ والنسبة تُقرَّب إلى ١٠٠٪،
        // فيُقال لمن ختم لم تختم. والترتيب هو الحلّ: من بلغ ٦٠٤ احتُسبت له ٦٠٣
        // بالخطوة ثم ٦٠٤ بهذا الشرط، ومن قفز إليها من أول المصحف لم يُحتسب له
        // شيء — فالشرط على ما قُرئ لا على الصفحة المفتوحة.
        if page == Quran.pageCount, khatmahPagesDone == Quran.pageCount - 1 {
            khatmahPagesDone = Quran.pageCount
        }
    }

    func startKhatmah(days: Int, mode: KhatmahMode) {
        khatmahTotalDays = days
        khatmahStartDay = Self.dayNumber()
        khatmahPagesDone = 0
        khatmahMode = mode
        // اليوم الأول يبدأ من الصفر: نثبّت أساسه هنا — في فعل زرّ لا في رسم واجهة.
        defaults.set(1, forKey: MKey.khatmahDayBase)
        defaults.set(0, forKey: MKey.khatmahDayBasePg)
    }

    func cancelKhatmah() {
        khatmahTotalDays = 0
        khatmahPagesDone = 0
        defaults.removeObject(forKey: MKey.khatmahDayBase)
        defaults.removeObject(forKey: MKey.khatmahDayBasePg)
    }

    /// صفحات كل يوم — تقسيم ٦٠٤ على الأيام مع رفع الكسر.
    var khatmahPagesPerDay: Int {
        guard khatmahTotalDays > 0 else { return 0 }
        return Int((Double(Quran.pageCount) / Double(khatmahTotalDays)).rounded(.up))
    }

    /// اليوم الحالي في الخطة (١ فأعلى) — مقيَّد بمدة الخطة حتى لا يُطبع
    /// «اليوم ٤٥ من ٣٠» بعد انقضاء المدة.
    var khatmahDayIndex: Int {
        let d = max(1, Self.dayNumber() - khatmahStartDay + 1)
        return khatmahTotalDays > 0 ? min(d, khatmahTotalDays) : d
    }

    /// مدى صفحات اليوم: من آخر ما قُرئ إلى هدف اليوم.
    var khatmahTodayRange: ClosedRange<Int> {
        let target = min(Quran.pageCount, khatmahDayIndex * khatmahPagesPerDay)
        let from = min(khatmahPagesDone + 1, Quran.pageCount)
        return from...max(from, target)
    }

    /// صفحات كانت مقروءة عند دخول يوم الخطة الحالي — أساس شريط «ورد اليوم».
    /// لا بدّ من أساس ثابت لا يتحرّك مع كل صفحة تُقرأ: لو قِسنا المقروء من
    /// أرضية الخطة لبقي شريط المتأخّر صفرًا مهما قرأ. والقراءة هنا بلا كتابة
    /// لأنها تُستدعى من جسم الواجهة؛ التثبيت في refreshKhatmahDayBase().
    var khatmahDayBasePages: Int {
        guard defaults.integer(forKey: MKey.khatmahDayBase) == khatmahDayIndex else {
            // لم يُثبَّت أساس هذا اليوم بعد — أساسه ما قُرئ حتى الآن، وهو عين
            // ما ستحفظه refreshKhatmahDayBase() عند أول ظهور للشاشة.
            return khatmahPagesDone
        }
        return min(khatmahPagesDone, defaults.integer(forKey: MKey.khatmahDayBasePg))
    }

    /// تثبيت أساس اليوم عند تبدّل يوم الخطة. يُستدعى من ‎.task‎ لا من جسم
    /// الواجهة، فالكتابة في التخزين أثناء الرسم أثر جانبي لا يصحّ.
    func refreshKhatmahDayBase() {
        guard khatmahActive else { return }
        let idx = khatmahDayIndex
        guard defaults.integer(forKey: MKey.khatmahDayBase) != idx else { return }
        defaults.set(idx, forKey: MKey.khatmahDayBase)
        defaults.set(khatmahPagesDone, forKey: MKey.khatmahDayBasePg)
        objectWillChange.send()
    }

    /// موجب = متقدّم على الخطة، سالب = متأخّر، صفر = ضمن نطاق اليوم.
    /// النطاق: متأخّر إن قرأ أقل من ورد الأمس، متقدّم إن تجاوز ورد اليوم.
    /// الحدّان يُقسَمان بالنسبة لا بورد مرفوع الكسر: مع الرفع تتجاوز أرضيةُ
    /// أواخر الأيام الـ٦٠٤ فتنطبق على خط النهاية، فيُقال للملتزم «متأخّر»
    /// في آخر أيام خطته كلها.
    var khatmahDelta: Int {
        guard khatmahTotalDays > 0 else { return 0 }
        let n = khatmahTotalDays
        let floor = Quran.pageCount * (khatmahDayIndex - 1) / n                          // ورد نهاية الأمس
        let ceil = min(Quran.pageCount, (Quran.pageCount * khatmahDayIndex + n - 1) / n) // ورد نهاية اليوم
        if khatmahPagesDone < floor { return khatmahPagesDone - floor }  // متأخّر
        if khatmahPagesDone > ceil { return khatmahPagesDone - ceil }    // متقدّم
        return 0                                                          // على الخطة
    }

    // MARK: الورد اليومي

    var wirdTarget: Int {
        get { max(1, defaults.integer(forKey: MKey.wirdTarget) == 0 ? 10 : defaults.integer(forKey: MKey.wirdTarget)) }
        set { defaults.set(max(1, newValue), forKey: MKey.wirdTarget); objectWillChange.send() }
    }

    var wirdDoneToday: Int {
        get {
            guard Self.isDayStamp(defaults.string(forKey: MKey.wirdDay), for: Date()) else { return 0 }
            return defaults.integer(forKey: MKey.wirdDone)
        }
        set {
            defaults.set(Self.dayStamp(), forKey: MKey.wirdDay)
            defaults.set(newValue, forKey: MKey.wirdDone)
            objectWillChange.send()
        }
    }

    func advanceWird(by n: Int = 1) { wirdDoneToday += n }

    var wirdEnabled: Bool {
        get { defaults.bool(forKey: MKey.wirdEnabled) }
        set { defaults.set(newValue, forKey: MKey.wirdEnabled); objectWillChange.send() }
    }

    var wirdReminderMinutes: Int {
        // الصفر دقيقةٌ صحيحة (منتصف الليل) لا «لا قيمة»: كان من يضبطه على ١٢ ص
        // يرى العجلة ترتدّ أمامه إلى ٨ م، ولا سبيل له إلى ضبطه بحال.
        get { (defaults.object(forKey: MKey.wirdMinutes) as? Int) ?? (20 * 60) }
        set { defaults.set(newValue, forKey: MKey.wirdMinutes); objectWillChange.send() }
    }
}

/// ألوان التظليل — هادئة تكفي لتمييز الآية دون أن تطغى على النص.
enum HighlightColor: String, CaseIterable, Identifiable {
    case amber, green, sky, rose, violet

    var id: String { rawValue }
    var title: String {
        switch self {
        case .amber:  return "كهرماني"
        case .green:  return "أخضر"
        case .sky:    return "سماوي"
        case .rose:   return "وردي"
        case .violet: return "بنفسجي"
        }
    }

    /// شفافية منخفضة عمدًا: التظليل يميّز ولا يحجب.
    func color(dark: Bool) -> Color {
        let hex: UInt32
        switch self {
        case .amber:  hex = dark ? 0xE0B06A : 0xF2C46B
        case .green:  hex = dark ? 0x6FD3A6 : 0x86D9B0
        case .sky:    hex = dark ? 0x7FB6E0 : 0x9AC9EC
        case .rose:   hex = dark ? 0xE39BB4 : 0xF0AEC4
        case .violet: hex = dark ? 0xB4A7E8 : 0xC4B8F0
        }
        return Color(hex: hex).opacity(dark ? 0.26 : 0.42)
    }
}


/// أنماط عرض المصحف.
enum ReadingMode: String, CaseIterable, Identifiable {
    case madinah // صفحة مصحف المدينة كما طُبعت: خمسة عشر سطرًا بخطّ المجمع
    case page    // نص متصل كصفحة المصحف المطبوع
    case framed  // الصفحة نفسها داخل إطار مزخرف كالمصحف المطبوع
    case ayah    // كل آية في سطرها، أوضح للقراءة والتدبّر
    case comfort // «القراءة المريحة»: خطّ كبير يصعد وحده من أسفل الشاشة — لكبار السنّ ومن يُتعبه التقليب

    var id: String { rawValue }

    /// أوضاع الصفحة الأربعة في شبكة الاختيار؛ «المريحة» بلاطةٌ وحدها تحتها.
    static let pageModes: [ReadingMode] = [.madinah, .page, .framed, .ayah]

    var title: String {
        switch self {
        case .madinah: return loc("مصحف المدينة")
        case .page:   return loc("modePage")
        case .framed: return loc("modeFramed")
        case .ayah:   return loc("modeAyah")
        case .comfort: return loc("القراءة المريحة")
        }
    }

    /// سطرٌ يشرح الوضع تحت اسمه في خانة الاختيار.
    var hint: String {
        switch self {
        case .madinah: return loc("كالمصحف المطبوع")
        case .page:    return loc("نص متصل بخط أكبر")
        case .framed:  return loc("النص داخل إطار")
        case .ayah:    return loc("كل آية في سطر")
        case .comfort: return loc("خط كبير يتحرك تلقائيًا، مناسب لكبار السن")
        }
    }

    var icon: String {
        switch self {
        case .madinah: return "book.closed.fill"
        case .page:   return "book.pages.fill"
        case .framed: return "rectangle.portrait.inset.filled"
        case .ayah:   return "list.bullet"
        case .comfort: return "textformat.size.larger"
        }
    }
}

/// سرعاتُ «القراءة المريحة» ومقاساتُ خطّها.
enum ComfortPace {
    static let levels = 7
    static let defaultLevel = 3
    static let defaultScale = 1.7
    static let minScale = 1.2
    static let maxScale = 2.8

    /// نقاطٌ في الثانية عند المقياس الافتراضي. الدرجةُ الثالثة سطرٌ في نحو ثلاث
    /// ثوانٍ — قراءةُ متمهّل — والأولى لمن يتهجّى، والسابعةُ لمن يراجع محفوظه.
    private static let base: [Double] = [9, 14, 20, 27, 35, 45, 58]

    /// السرعة تكبر مع الخطّ: السطرُ الأكبر أطولُ قامةً وأقلُّ كلمات، فلو ثبتت
    /// النقاطُ لأبطأت القراءةُ كلّما كُبّر الخطّ.
    static func pointsPerSecond(level: Int, scale: Double) -> Double {
        base[max(1, min(levels, level)) - 1] * (scale / defaultScale)
    }
}


/// ما تُملأ به الشاشة العريضة (الآيباد وما شابهه). الهاتف لا يسع إلا صفحة،
/// فلا معنى للخيار عنده ولا يُعرض.
enum MushafSpread: String, CaseIterable, Identifiable {
    case one     // صفحة وحدها، كما في الهاتف
    case two     // صفحتان متقابلتان: الوترية يمينًا وتاليتها يسارًا
    case tafsir  // صفحة والتفسير إلى جانبها

    var id: String { rawValue }

    var title: String {
        switch self {
        case .one:    return loc("صفحة واحدة")
        case .two:    return loc("صفحتان")
        case .tafsir: return loc("مع التفسير")
        }
    }
}


/// كيف يوزّع القارئ ورد يومه — عرض إرشادي داخل الشاشة.
enum KhatmahMode: String, CaseIterable, Identifiable {
    case open, prayers, morningEvening

    var id: String { rawValue }
    var title: String {
        switch self {
        case .open:           return "مفتوح"
        case .prayers:        return "مع الصلوات"
        case .morningEvening: return "صباح ومساء"
        }
    }
    var detail: String {
        switch self {
        case .open:           return "اقرأ وردك متى تيسّر لك"
        case .prayers:        return "قسّم الورد على الصلوات الخمس"
        case .morningEvening: return "نصف بعد الفجر ونصف بعد المغرب"
        }
    }
    var slotNames: [String] {
        switch self {
        case .open:           return []
        case .prayers:        return ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
        case .morningEvening: return ["الصباح", "المساء"]
        }
    }
}


/// وضع الحفظ في المصحف: إخفاء بعض الكلمات أو أواخر الآيات، ويُظهرها النقر على الآية.
enum HifzHide: String, CaseIterable, Identifiable {
    case off, words, ends
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off:   return "بلا إخفاء"
        case .words: return "كلمات متفرقة"
        case .ends:  return "أواخر الآيات"
        }
    }
    var icon: String {
        switch self {
        case .off:   return "eye"
        case .words: return "eye.slash"
        case .ends:  return "text.append"
        }
    }
}

extension AtharStore {
    private static let hifzHideKey = "athar.hifzHide"
    var hifzHide: HifzHide {
        get { HifzHide(rawValue: defaults.string(forKey: Self.hifzHideKey) ?? "") ?? .off }
        set { defaults.set(newValue.rawValue, forKey: Self.hifzHideKey); objectWillChange.send() }
    }

    /// «الصفحة كاملة على الشاشة»: يصغّر القارئ خطّ الصفحة تلقائيًّا حتى تظهر
    /// بلا تمرير كالمصحف المطبوع. مفعَّل افتراضيًّا، فيُقرأ المفتاح الغائب صراحةً
    /// لأن bool(forKey:) يعيد false لما لم يُحفَظ.
    private static let fitPageKey = "athar.fitPage"
    var fitPage: Bool {
        get { defaults.object(forKey: Self.fitPageKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Self.fitPageKey); objectWillChange.send() }
    }
}

// MARK: - رقمٌ مجرّد كما يكتبه القارئ

extension String {
    /// «٦٠٤» و«604» سواء: لوحة المفاتيح العربية تُخرج الأرقام الهندية، فلو قِيست
    /// بـ Int(_:) وحدها لسقط ما كتبه القارئ بلوحته. وما خالطه حرفٌ فليس رقمًا
    /// مجرّدًا — «آية 5» بحثٌ في النص لا انتقالٌ إلى صفحة.
    var bareNumberValue: Int? {
        let t = trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t.count <= 5 else { return nil }
        var digits = ""
        for ch in t {
            guard let v = ch.wholeNumberValue, (0...9).contains(v) else { return nil }
            digits.append(String(v))
        }
        return Int(digits)
    }
}

extension Notification.Name {
    /// ختمةٌ بلغت صفحتها الأخيرة الآن — يلتقطها الجذر لطلب التقييم.
    static let atharKhatmahCompleted = Notification.Name("athar.khatmahCompleted")
}
