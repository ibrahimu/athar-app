import Foundation

/// بابٌ من أبواب العطاء: مجالٌ يُتبرَّع فيه عبر منصةٍ رسمية.
///
/// أثر لا يجمع مالًا ولا يعرض حالاتٍ بأعيانها: الحالاتُ ومبالغُها عند المنصة نفسها
/// تتبدّل كل ساعة، ولا واجهةَ برمجيةً معلنةً لها — فندلّ على الباب ويرى صاحبُه
/// الحالات هناك. والروابط كلّها صفحاتٌ عامّة فُتحت وقُرئ عنوانُها قبل أن تُكتب هنا.
struct GivingDoor: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let accent: String
    /// آيةٌ من المصحف المضمَّن بمعرّفها — لا تُكتب باليد.
    let ayah: AyahRef
    /// اسم الخدمة داخل المنصة إن كان لها اسم («تيسّرت»، «فُرجت»).
    let service: String?
    let url: URL

    /// «البقرة: 280» — اسم السورة من المصحف نفسه.
    var ayahReference: String {
        guard let name = Quran.surah(ayah.surah)?.name else { return "" }
        return "\(name): \(ayah.ayah.counterText)"
    }
}

/// منصةٌ رسمية للتبرع، غير إحسان.
struct GivingPlatform: Identifiable, Equatable {
    let id: String
    let name: String
    /// الجهة التي تتبعها المنصة.
    let owner: String
    let detail: String
    let icon: String
    let accent: String
    let url: URL
}

enum Giving {
    static let ehsanURL = URL(string: "https://ehsan.sa")!

    private static func door(_ id: String, _ title: String, _ detail: String, icon: String, accent: String,
                             ayah: (Int, Int), service: String? = nil, path: String) -> GivingDoor {
        GivingDoor(id: id, title: title, detail: detail, icon: icon, accent: accent,
                   ayah: AyahRef(surah: ayah.0, ayah: ayah.1), service: service,
                   url: URL(string: "https://ehsan.sa/\(path)")!)
    }

    // الوصف بكلامنا مختصرًا من وصف المنصة لكل قسم، والآية بمعرّفها من المصحف.
    static let debt = door("debt", loc("سداد دين معسر"),
                           loc("مواطنون أثقلتهم الديون وصدر بحقهم أمر تنفيذ قضائي. تسدّد عنهم المبلغ كله أو بعضه."),
                           icon: "scalemass.fill", accent: "sea", ayah: (2, 280),
                           service: loc("تيسّرت"), path: "tyassarat/judicialbills")
    static let prisoners = door("prisoners", loc("تفريج كربة سجين"),
                                loc("موقوفون بسبب ديون مالية عليهم، وسدادها يعيدهم إلى أهلهم."),
                                icon: "lock.open.fill", accent: "dusk", ayah: (2, 245),
                                service: loc("فُرجت"), path: "forijat")
    static let orphans = door("orphans", loc("كفالة يتيم"),
                              loc("كفالة أيتام ترعاهم جمعيات معتمدة."),
                              icon: "figure.and.child.holdinghands", accent: "dawn", ayah: (76, 8),
                              path: "Orphans")
    static let housing = door("housing", loc("إسكان أسرة محتاجة"),
                              loc("مشاريع توفّر مسكنًا لأسر محتاجة."),
                              icon: "house.fill", accent: "green", ayah: (2, 274),
                              path: "housing")
    static let waqf = door("waqf", loc("وقف يبقى أجره"),
                           loc("صندوق إحسان الوقفي: يُستثمر المبلغ وتُصرف عوائده في أوجه البر."),
                           icon: "leaf.fill", accent: "calm", ayah: (3, 92),
                           path: "waqf")
    static let mosques = door("mosques", loc("العناية بالمساجد"),
                              loc("مشاريع المساجد المعروضة في المنصة."),
                              icon: "building.columns.fill", accent: "night", ayah: (9, 18),
                              path: "mosques")
    static let relief = door("relief", loc("إغاثة المحتاجين"),
                             loc("حالات ومشاريع إغاثية وإنسانية في دول مختلفة."),
                             icon: "cross.case.fill", accent: "maghrib", ayah: (34, 39),
                             path: "rescue")
    static let general = door("general", loc("صدقة عامة"),
                              loc("مشاريع متنوعة للحالات الأشد حاجة، تختار منها ما تشاء."),
                              icon: "heart.fill", accent: "gold", ayah: (2, 261),
                              path: "projects")

    /// الأبواب كلّها بترتيب عرضها في الصفحة.
    static let doors: [GivingDoor] = [debt, prisoners, orphans, housing, general, waqf, mosques, relief]

    /// ما يدور عليه «اختيار أثر» في غير الجمعة: سبعةُ أبوابٍ على ستة أيام، فلا يثبت
    /// بابٌ على يومٍ بعينه — من فتح التطبيق كل اثنين رأى في كل مرةٍ بابًا غير سابقه.
    static let rotation: [GivingDoor] = [debt, orphans, housing, prisoners, waqf, relief, mosques]

    /// اختيار اليوم. الجمعةُ للصدقة العامة («صدقة الجمعة»)، وما سواها يدور بعدد
    /// الأيام غير الجمعة منذ سبتٍ مرجعيّ — فالاختيار واحدٌ على كل الأجهزة في اليوم
    /// الواحد، ويُحسب بلا شبكة.
    static func pick(on date: Date = Date(), calendar: Calendar = .current) -> GivingDoor {
        if isFriday(date, calendar: calendar) { return general }
        // 3 يناير 2026 سبت: أول أسبوعٍ يبدأ منه العدّ. والعدّ ميلاديٌّ صراحةً: تقويم الجهاز
        // قد يكون هجريًّا، فتُقرأ «2026/1/3» فيه يومًا آخر ليس سبتًا ويختلّ الدوران.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        guard let reference = gregorian.date(from: DateComponents(year: 2026, month: 1, day: 3)),
              let days = gregorian.dateComponents([.day], from: gregorian.startOfDay(for: reference),
                                                  to: gregorian.startOfDay(for: date)).day
        else { return debt }
        let weeks = Int((Double(days) / 7).rounded(.down))
        let inWeek = days - weeks * 7            // 0 السبت … 5 الخميس، و6 الجمعة خرجت قبل
        let turn = weeks * 6 + min(inWeek, 5)
        return rotation[((turn % rotation.count) + rotation.count) % rotation.count]
    }

    /// هل اليوم جمعة؟ يُسمّى الاختيار عندها «صدقة الجمعة».
    static func isFriday(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        calendar.component(.weekday, from: date) == 6
    }

    // منصاتٌ رسمية أخرى. «تبرّع» ليست بينها: نُقلت خدماتها إلى إحسان.
    static let platforms: [GivingPlatform] = [
        GivingPlatform(id: "zakaty", name: loc("زكاتي"),
                       owner: loc("هيئة الزكاة والضريبة والجمارك"),
                       detail: loc("لإخراج زكاة مالك، وتصل إلى مستفيدي الضمان الاجتماعي."),
                       icon: "banknote.fill", accent: "calm",
                       url: URL(string: "https://zakaty.zatca.gov.sa")!),
        GivingPlatform(id: "jood", name: loc("جود الإسكان"),
                       owner: loc("مؤسسة الإسكان التنموي الأهلية"),
                       detail: loc("مسكن أو إيجار لأسرة محتاجة."),
                       icon: "house.fill", accent: "green",
                       url: URL(string: "https://joodeskan.sa")!),
        GivingPlatform(id: "waqfy", name: loc("وقفي"),
                       owner: loc("الهيئة العامة للأوقاف"),
                       detail: loc("مشاريع وقفية وتنموية تساهم فيها بما تستطيع."),
                       icon: "leaf.fill", accent: "gold",
                       url: URL(string: "https://waqfy.sa")!),
        GivingPlatform(id: "shefa", name: loc("شفاء"),
                       owner: loc("صندوق الوقف الصحي"),
                       detail: loc("علاج وأدوية وأجهزة طبية لمرضى محتاجين."),
                       icon: "cross.case.fill", accent: "sea",
                       url: URL(string: "https://shefa.sa")!),
        GivingPlatform(id: "sahem", name: loc("ساهم"),
                       owner: loc("مركز الملك سلمان للإغاثة والأعمال الإنسانية"),
                       detail: loc("إغاثة خارج المملكة: غذاء وصحة وإيواء ومياه."),
                       icon: "globe.europe.africa.fill", accent: "maghrib",
                       url: URL(string: "https://sahem.ksrelief.org")!),
    ]
}

// MARK: - تذكير العطاء

/// تذكيرٌ اختياريّ وهادئ: لا يصل إلا لمن طلبه، وبلا صوتٍ ولا إضاءة شاشة.
enum GivingReminder: String, CaseIterable, Identifiable {
    case off, friday, daily
    var id: String { rawValue }

    /// ما يبدأ به من لم يختر. «بدون» قصدًا: تنبيهٌ لم يطلبه صاحبه قد يحمله على إطفاء
    /// تنبيهات التطبيق كلّها، فيضيع معها الأذان.
    static let defaultMode: GivingReminder = .off

    /// ساعة التذكير: التاسعة صباحًا — بين تذكير أول النهار وتذكير ما قبل الجمعة.
    static let hour = 9

    var title: String {
        switch self {
        case .off:    return loc("بدون")
        case .friday: return loc("كل جمعة")
        case .daily:  return loc("كل يوم")
        }
    }
    var shortTitle: String { title }
    var detail: String {
        switch self {
        case .off:    return loc("لا يصلك تذكير، وتجد اختيار اليوم داخل التطبيق.")
        case .friday: return loc("تنبيه واحد صباح الجمعة، بدون صوت.")
        case .daily:  return loc("تنبيه واحد كل صباح باختيار اليوم، بدون صوت.")
        }
    }
}

extension AtharStore {
    private static let givingReminderKey = "athar.giving.reminder"

    var givingReminder: GivingReminder {
        get { GivingReminder(rawValue: defaults.string(forKey: Self.givingReminderKey) ?? "") ?? GivingReminder.defaultMode }
        set { defaults.set(newValue.rawValue, forKey: Self.givingReminderKey); objectWillChange.send() }
    }
}
