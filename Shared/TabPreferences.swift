import Foundation

/// التبويبات المتاحة في الشريط السفلي. المستخدم يختار أيّها يظهر وبأي ترتيب،
/// وكل قسم في التطبيق تبويبٌ محتمل — فمن أراد «الختمة» أو «الحديث» أسفل الشاشة وضعه.
enum AppTab: String, CaseIterable, Identifiable, Codable {
    // ترتيب الحالات هو ترتيب البلاطات داخل كل عائلة في شاشة «الأقسام» (ومنه قائمة
    // المخفيّ في محرّر الشريط)، لا ترتيب إضافتها للتطبيق: الحالات مصفوفةٌ عائلةً عائلة
    // كما في `group`، وفي كل عائلة الأكثرُ طلبًا أولًا — المصحف قبل الحفظ، والصلاة قبل البثّ.
    // القيم الخام هي المحفوظة عند المستخدم، فالترتيب يتبدّل ولا يتبدّل اسمٌ منها.
    case home,
         mushaf, khatmah, wird, recitation, radio, hifz,
         prayer, qibla, prayerLog, sunan, friday, ramadan, hajj, live,
         adhkar, tasbih, names, hadith, ahkam, phrases,
         calendar, zakat, giving, wallet, settings

    var id: String { rawValue }

    /// مجموعات شاشة «الأقسام» — أربع عائلات بدل قائمة واحدة طويلة.
    enum Group: String, CaseIterable, Identifiable {
        case quran, worship, knowledge, tools
        var id: String { rawValue }
        var title: String {
            switch self {
            case .quran:     return loc("القرآن")
            case .worship:   return loc("الصلاة والعبادة")
            case .knowledge: return loc("الذكر والعلم")
            case .tools:     return loc("أدوات")
            }
        }
    }

    var group: Group {
        switch self {
        // «إذاعة القرآن» مع القرآن: هي تلاوةٌ متّصلة، لا بثٌّ من الحرمين كـ«البث المباشر».
        case .mushaf, .recitation, .khatmah, .wird, .hifz, .radio: return .quran
        case .prayer, .live, .qibla, .prayerLog, .hajj, .sunan, .friday, .ramadan: return .worship
        case .adhkar, .tasbih, .hadith, .phrases, .names, .ahkam:       return .knowledge
        case .calendar, .zakat, .giving, .wallet, .home, .settings:  return .tools
        }
    }

    var title: String {
        switch self {
        case .home:       return loc("today")
        case .mushaf:     return loc("mushaf")
        case .adhkar:     return loc("adhkar")
        case .prayer:     return loc("prayer")
        case .live:       return loc("البث المباشر")
        case .radio:      return loc("إذاعة القرآن")
        case .tasbih:     return loc("tasbih")
        case .hajj:       return loc("hajj")
        case .qibla:      return loc("qibla")
        case .hifz:       return loc("hifz")
        case .recitation: return loc("التلاوة")
        case .khatmah:    return loc("khatmah")
        case .wird:       return loc("الورد")
        case .hadith:     return loc("الحديث")
        case .phrases:    return loc("عبارات")
        case .names:      return loc("الأسماء الحسنى")
        case .ahkam:      return loc("الأحكام")
        case .prayerLog:  return loc("سجل الصلاة")
        case .calendar:   return loc("التقويم")
        case .zakat:      return loc("الزكاة")
        case .giving:     return loc("العطاء")
        case .wallet:     return loc("بطاقات المحفظة")
        case .sunan:      return loc("السنن الرواتب")
        case .friday:     return loc("يوم الجمعة")
        case .ramadan:    return loc("رمضان")
        case .settings:   return loc("settings")
        }
    }

    var icon: String {
        switch self {
        case .home:       return "sun.horizon.fill"
        case .mushaf:     return "book.closed.fill"       // مصحف
        case .adhkar:     return "text.book.closed.fill"
        case .prayer:     return "moon.stars.fill"        // بديل — الفعلي سجّادة مخصّصة
        case .live:       return "dot.radiowaves.left.and.right"
        case .radio:      return "radio.fill"
        case .tasbih:     return "circle.hexagongrid.fill"
        case .hajj:       return "cube.fill"              // احتياط فقط — الظاهر دائمًا كعبة مرسومة
        case .qibla:      return "location.north.line.fill"
        case .hifz:       return "brain.head.profile.fill"
        case .recitation: return "waveform"
        case .khatmah:    return "books.vertical.fill"
        case .wird:       return "bookmark.fill"
        case .hadith:     return "quote.opening"
        case .phrases:    return "text.quote"
        case .names:      return "sparkle"
        case .ahkam:      return "list.bullet.clipboard.fill"
        case .prayerLog:  return "checkmark.circle.fill"
        case .calendar:   return "calendar"
        case .zakat:      return "banknote.fill"
        case .giving:     return "heart.fill"
        case .wallet:     return "wallet.pass.fill"
        case .sunan:      return "repeat.circle.fill"   // تتكرّر مع كل صلاة — و«rays» كانت شمسَ الجمعة نفسها
        case .friday:     return "sun.max.fill"
        case .ramadan:    return "moon.stars.fill"
        case .settings:   return "gearshape.fill"
        }
    }

    /// لون القسم — تُصبغ به بطاقته في شاشة «الأقسام».
    var accentKey: String {
        switch self {
        case .home:       return "dawn"
        case .mushaf:     return "green"
        case .adhkar:     return "sea"
        case .prayer:     return "night"
        case .live:       return "sea"
        case .radio:      return "sea"
        case .tasbih:     return "calm"
        case .hajj:       return "gold"
        case .qibla:      return "maghrib"
        case .hifz:       return "hifz"
        case .recitation: return "dusk"
        case .khatmah:    return "gold"
        case .wird:       return "dawn"
        case .hadith:     return "sea"
        case .phrases:    return "gold"
        case .names:      return "dusk"
        case .ahkam:      return "green"
        case .prayerLog:  return "night"
        case .calendar:   return "noon"
        case .zakat:      return "calm"
        case .giving:     return "gold"
        case .wallet:     return "gold"
        case .sunan:      return "dawn"
        case .friday:     return "gold"
        case .ramadan:    return "green"
        case .settings:   return "green"
        }
    }

    /// سطر تعريفيّ قصير في شاشة «الأقسام».
    var blurb: String {
        switch self {
        case .home:       return loc("صلاتك القادمة وأذكار يومك")
        case .mushaf:     return loc("المصحف كاملًا بالرسم العثماني")
        case .adhkar:     return loc("أذكار اليوم بتخريجها")
        case .prayer:     return loc("مواقيت الصلاة وتنبيهاتها")
        case .live:       return loc("بثّ الحرمين الشريفين وإذاعة القرآن")
        case .radio:      return loc("بثّ هيئة الإذاعة والتلفزيون الرسمي")
        case .tasbih:     return loc("مسبحة إلكترونية لعدّ تسبيحك")
        case .hajj:       return loc("مناسك العمرة والحج خطوة بخطوة")
        case .qibla:      return loc("اتجاه القبلة من مكانك")
        case .hifz:       return loc("حفظ الآيات ومراجعتها في مواعيدها")
        case .recitation: return loc("استمع للقرآن أو نزّله")
        case .khatmah:    return loc("ختمة القرآن بخطّة تناسبك")
        case .wird:       return loc("وردك اليومي من الآيات")
        case .hadith:     return loc("رياض الصالحين والأربعون النووية")
        case .phrases:    return loc("آيات وأدعية وتهانٍ للنسخ والمشاركة")
        case .names:      return loc("أسماء الله الحسنى وشرحها")
        case .ahkam:      return loc("الطهارة والصلاة والصيام بدليلها")
        case .prayerLog:  return loc("تتبّع صلواتك وقضاء ما فات")
        case .calendar:   return loc("التقويم الهجري ومناسبات السنّة")
        case .zakat:      return loc("حاسبة زكاة المال بدون إنترنت")
        case .giving:     return loc("إحسان والمنصات الرسمية للتبرع")
        case .wallet:     return loc("آية الكرسي وأذكارك في بطاقات للمحفظة")
        case .sunan:      return loc("رواتب الصلاة والوتر والضحى بدليلها")
        case .friday:     return loc("سننها وسورة الكهف والصلاة على النبي ﷺ وبطاقاتها")
        case .ramadan:    return loc("إمساكية الشهر وقضاء الصيام وقراءات القيام")
        case .settings:   return loc("تفضيلاتك وتنبيهاتك")
        }
    }

    /// التبويبات ذات الأيقونة المرسومة (لا SF): سجّادة الصلاة وكعبة الحج.
    var usesCustomIcon: Bool { self == .prayer || self == .hajj }

    /// «اليوم» ثابت دائمًا — هو مدخل التطبيق.
    var isPinned: Bool { self == .home }

    /// ما يُعرض في «الأقسام» وقوائم الاختيار: كل شيء عدا «اليوم» (ثابت) و«الإعدادات» (لها ترسها).
    static let sections: [AppTab] = allCases.filter { $0 != .home && $0 != .settings }

    static let defaultOrder: [AppTab] = [.home, .mushaf, .adhkar, .prayer, .tasbih]
    static let maxVisible = 5

    /// أولويّة «أقسام أخرى» في «اليوم»: ما يُقترح على من لم يجده في الشريط — لا ترتيب
    /// الحالات، وإلا رأى الجديدُ «البث المباشر» و«الحج» قبل القبلة والختمة. الأقسام
    /// كلّها فيها مرّةً واحدة، فمن أخرج من الشريط قسمًا وجده هنا ولم يضِع عنه.
    static let suggested: [AppTab] = [.mushaf, .prayer, .adhkar, .tasbih,
                                      .qibla, .khatmah, .hadith, .prayerLog, .wird, .hifz, .names, .calendar,
                                      .recitation, .sunan, .friday, .giving, .zakat, .ahkam, .phrases, .wallet,
                                      .hajj, .ramadan, .radio, .live]

    /// بلاطات «أقسام أخرى»: أوّل ما في `suggested` ممّا ليس في الشريط ولا له بطاقةٌ
    /// ظاهرة في «اليوم» الآن — فلا تُعرض الإذاعة مرّتين، بطاقةً وبلاطةً تحتها.
    static func moreSections(visibleTabs: [AppTab], shownCards: [HomeCard], limit: Int = 4) -> [AppTab] {
        let covered = Set(shownCards.compactMap(\.section))
        return Array(suggested.filter { !visibleTabs.contains($0) && !covered.contains($0) }.prefix(limit))
    }
}

// MARK: - بطاقات شاشة «اليوم»

/// ما يظهر في شاشة «اليوم» وبأي ترتيب — «اليوم على كيفي».
enum HomeCard: String, CaseIterable, Identifiable, Codable {
    // `dailyDhikr` صار بطاقة «وقفة اليوم» (نصٌّ واحد يختاره السياق) وبقي اسمه الخام كما هو،
    // فمن رتّب «ذكر اليوم» أو أخفاه وجد «وقفة اليوم» في موضعه وعلى حاله. و«حديث اليوم»
    // دخل فيها فسقطت حالتُه، ويُهمَل اسمه حيث بقي في مخزونٍ قديم.
    // و`checkin` صار «خطّ اليوم» باسمه الخام نفسه. وبطاقة «اليوم والتاريخ» (`day`) سقطت:
    // التاريخان عادا تحت التحيّة، واسمها في مخزونٍ قديم يُهمَل كذلك (`compactMap`).
    case prayer, checkin, radio, continueReading, stats, suggestion, dailyDhikr, occasion, friday, ramadan,
         quickGrid, sections, sadaqah

    var id: String { rawValue }

    var title: String {
        switch self {
        case .prayer:      return loc("الصلاة القادمة")
        case .checkin:     return loc("خط اليوم: صلواتك")
        case .radio:       return loc("إذاعة القرآن")
        case .continueReading: return loc("تابع القراءة")
        case .stats:       return loc("إحصاءاتك")
        // في المحرّر وحده يُقرأ العنوان بلا البطاقة، فيُذكر فيه أنها أذكار.
        case .suggestion:  return loc("أذكار الوقت (وقتها الآن)")
        case .dailyDhikr:  return loc("وقفة اليوم: آية أو دعاء أو حديث")
        case .occasion:    return loc("المناسبة القادمة")
        case .friday:      return loc("الجمعة (تظهر يوم الجمعة)")
        case .ramadan:     return loc("رمضان (يظهر في الشهر)")
        case .quickGrid:   return loc("أبواب الأذكار (ابدأ الآن)")
        case .sections:    return loc("أقسام أخرى")
        case .sadaqah:     return loc("العطاء")
        }
    }

    var icon: String {
        switch self {
        case .prayer:      return "moon.stars.fill"
        case .checkin:     return "smallcircle.filled.circle"
        case .radio:       return "radio.fill"
        case .continueReading: return "book.pages.fill"
        case .stats:       return "chart.bar.fill"
        case .suggestion:  return "clock.badge.checkmark.fill"
        case .dailyDhikr:  return "text.quote"
        case .occasion:    return "calendar.badge.clock"
        case .friday:      return "sun.max.fill"
        case .ramadan:     return "moon.stars.fill"
        case .quickGrid:   return "square.grid.2x2.fill"
        case .sections:    return "rectangle.grid.2x2.fill"
        case .sadaqah:     return "heart.fill"
        }
    }

    /// القسم الذي تمثّله البطاقة — فإن ظهرت لم يُقترح قسمُها ثانيةً في «أقسام أخرى».
    var section: AppTab? {
        switch self {
        case .prayer:    return .prayer
        case .radio:     return .radio
        case .sadaqah:   return .giving
        case .friday:    return .friday
        case .ramadan:   return .ramadan
        case .quickGrid: return .adhkar
        default:         return nil
        }
    }

    // أوّلُها ما يُسأل عنه المرءُ في يومه: صلاته القادمة، ثم «خطّ اليوم» بأثر صلواته
    // بجوارها، ثم موضعُ قراءته (ولا تظهر لمن لم يقرأ بعد)، ثم «وقفة اليوم».
    // ثم الإذاعةُ وبطاقتا الموسم، ثم أذكارُ الوقت وأبوابها قبل الإحصاءات والمناسبة —
    // الأرقامُ تُطالَع، والذكرُ يُعمَل.
    static let defaultOrder: [HomeCard] = [.prayer, .checkin, .continueReading, .dailyDhikr,
                                           .radio, .ramadan, .friday, .suggestion, .quickGrid,
                                           .sadaqah, .stats, .occasion, .sections]

    /// ترتيبُ صاحبه كما خزّنه، وكلُّ بطاقةٍ لم يعرفها مخزونُه (أُضيفت بعده) ولم يُخفها
    /// صراحةً تُدرج بعد أقرب سابقاتها في الترتيب الافتراضي — لا في الذيل بعد «أقسام
    /// أخرى»، ولا تُسقط بطاقة أبدًا.
    static func merged(stored: [HomeCard], hidden: Set<String>) -> [HomeCard] {
        var result: [HomeCard] = []
        for card in stored where !result.contains(card) { result.append(card) }
        for (i, card) in defaultOrder.enumerated() where !result.contains(card) && !hidden.contains(card.rawValue) {
            let anchor = defaultOrder[..<i].last { result.contains($0) }
            let at = anchor.flatMap { result.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
            result.insert(card, at: at)
        }
        return result
    }
}

extension AtharStore {
    private enum TKey {
        static let tabs       = "athar.tabs.visible"
        static let homeCards  = "athar.home.cards"
        static let theme      = "athar.theme"
        static let appearance = "athar.appearance"
        static let language   = "athar.language"
        static let bgPattern  = "athar.bgPattern"
        static let unifyIcons = "athar.unifyIcons"
        static let uiFont     = "athar.uiFont"
        static let fridayDress = "athar.fridayDress"
        static let fridayTheme = "athar.fridayTheme"
    }

    /// التبويبات الظاهرة بترتيب المستخدم.
    var visibleTabs: [AppTab] {
        get {
            guard let raw = defaults.stringArray(forKey: TKey.tabs) else { return AppTab.defaultOrder }
            let tabs = raw.compactMap(AppTab.init(rawValue:))
            guard !tabs.isEmpty else { return AppTab.defaultOrder }
            // «اليوم» لا يُحذف أبدًا.
            return tabs.contains(.home) ? tabs : [.home] + tabs
        }
        set {
            var v = newValue
            if !v.contains(.home) { v.insert(.home, at: 0) }
            defaults.set(Array(v.prefix(AppTab.maxVisible)).map(\.rawValue), forKey: TKey.tabs)
            objectWillChange.send()
        }
    }

    var hiddenTabs: [AppTab] {
        AppTab.allCases.filter { !visibleTabs.contains($0) }
    }

    /// ما يُرسم به الشريط فعلًا: `visibleTabs` ومعها «رمضان» أيامَ وضعه. محسوبةٌ لا مخزونة —
    /// محرّرُ الشريط يبقى على `visibleTabs` فلا يُكتب تبويبُ رمضان في تفضيلات صاحبه.
    var barTabs: [AppTab] {
        RamadanMode.barTabs(visibleTabs, ramadanActive: ramadanModeActive)
    }

    /// بطاقات «اليوم» الظاهرة بترتيب المستخدم. المخزون القديم (قبل إضافة بطاقات جديدة)
    /// لا يُخفيها: كل بطاقة لم تُذكر في المخزون ولم تُخفَ صراحةً تُلحق في موضعها الافتراضي.
    var homeCards: [HomeCard] {
        get {
            guard let raw = defaults.stringArray(forKey: TKey.homeCards) else { return HomeCard.defaultOrder }
            let known = raw.compactMap(HomeCard.init(rawValue:))
            let hidden = Set(defaults.stringArray(forKey: TKey.homeCards + ".hidden") ?? [])
            return HomeCard.merged(stored: known, hidden: hidden)
        }
        set {
            defaults.set(newValue.map(\.rawValue), forKey: TKey.homeCards)
            let hidden = HomeCard.allCases.filter { !newValue.contains($0) }.map(\.rawValue)
            defaults.set(hidden, forKey: TKey.homeCards + ".hidden")
            objectWillChange.send()
        }
    }

    var hiddenHomeCards: [HomeCard] {
        HomeCard.defaultOrder.filter { !homeCards.contains($0) }
    }

    var appTheme: AppTheme {
        get { AppTheme(rawValue: defaults.string(forKey: TKey.theme) ?? "") ?? .green }
        set {
            defaults.set(newValue.rawValue, forKey: TKey.theme)
            // لا `newValue` مباشرةً: يوم الجمعة اللباسُ فوق الطابع، فمن بدّل طابعه
            // الأصل يومَها حفظناه له ولم نخلع عنه لباسَ الجمعة قبل أوانه.
            Theme.current = effectiveTheme
            objectWillChange.send()
        }
    }

    // MARK: - لباس الجمعة

    /// «الجمعة سيّد الأيام» — فله في أثر طابعٌ يُلبَس يومَه ثمّ يُخلع.
    ///
    /// اختيارٌ لا افتراض: من لم يطلبه لم يتبدّل عليه شيء. ومن طلبه فطابعُه الأصل
    /// محفوظٌ كما هو تحت اللباس — ليلةَ السبت يعود إليه بلا أن يُعيده بيده.
    var fridayDress: Bool {
        get { defaults.bool(forKey: TKey.fridayDress) }
        set {
            defaults.set(newValue, forKey: TKey.fridayDress)
            Theme.current = effectiveTheme
            objectWillChange.send()
        }
    }

    /// الطابع الذي يُلبَس يوم الجمعة. الافتراض عسليٌّ يميل إلى الذهب — أبْيَنُ
    /// ما في الاثني عشر عن الأخضر الأصل، فيُعرف اليومُ من أوّل نظرة.
    var fridayTheme: AppTheme {
        get { AppTheme(rawValue: defaults.string(forKey: TKey.fridayTheme) ?? "") ?? .amber }
        set {
            defaults.set(newValue.rawValue, forKey: TKey.fridayTheme)
            Theme.current = effectiveTheme
            objectWillChange.send()
        }
    }

    /// الطابع الذي تُرسم به الشاشة الآن: طابعُ صاحبه، إلا يومَ الجمعة إن لبس.
    /// تقرؤه الشاشاتُ والودجاتُ والساعة جميعًا — لا `appTheme` — فلا يلبس بعضُها
    /// ويبقى بعضُها على حاله.
    var effectiveTheme: AppTheme { dressedTheme(on: Date()) }

    /// ما يُلبَس في يومٍ بعينه — منفصلًا عن «الآن» حتى يُقاس ولا يُنتظر يوم الجمعة.
    func dressedTheme(on date: Date, calendar: Calendar = .current) -> AppTheme {
        (fridayDress && AtharStore.isFriday(date, calendar: calendar)) ? fridayTheme : appTheme
    }

    /// هل اليومُ جمعة؟ بحساب التقويم المدنيّ (الجمعة = ٦) كما في سائر التطبيق:
    /// بطاقةُ الجمعة، وسننُها، وتنبيهُ الكهف — كلُّها على هذا القياس، فلو خالفناه
    /// هنا لبس أثر لباسَ الجمعة في يومٍ لا يعدّه هو جمعة.
    static func isFriday(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        calendar.component(.weekday, from: date) == 6
    }

    /// خط الواجهة — «ثمانية» افتراضًا لمن لم يختر. النص الشرعي لا يتأثر به (يبقى نسخًا)، ولا تحمله الساعة والودجات
    /// فيسقط فيها إلى خط النظام تلقائيًا.
    var uiFont: AppFont {
        get { AppFont(rawValue: defaults.string(forKey: TKey.uiFont) ?? "") ?? .thmanyah }
        set {
            defaults.set(newValue.rawValue, forKey: TKey.uiFont)
            AppFont.current = newValue
            objectWillChange.send()
        }
    }

    /// صيغة الأرقام في الواجهة كلها — المفتاح نفسه الذي تقرؤه Digits في كل هدف.
    var digitStyle: DigitStyle {
        get { DigitStyle(rawValue: defaults.string(forKey: Digits.key) ?? "") ?? .latn }
        set { defaults.set(newValue.rawValue, forKey: Digits.key); objectWillChange.send() }
    }

    var appearance: AppearanceMode {
        get { AppearanceMode(rawValue: defaults.string(forKey: TKey.appearance) ?? "") ?? .system }
        set { defaults.set(newValue.rawValue, forKey: TKey.appearance); objectWillChange.send() }
    }

    /// لغة الواجهة — النص الشرعي يبقى عربيًا دائمًا.
    var appLanguage: AppLanguage {
        get { AppLanguage(rawValue: defaults.string(forKey: TKey.language) ?? "") ?? .system }
        set { defaults.set(newValue.rawValue, forKey: TKey.language); objectWillChange.send() }
    }

    /// توحيد ألوان الأيقونات على اللون المميّز (بدل ألوان الأقسام المتعدّدة).
    var unifyIcons: Bool {
        get { defaults.bool(forKey: TKey.unifyIcons) }
        set {
            defaults.set(newValue, forKey: TKey.unifyIcons)
            Theme.unifyIcons = newValue
            objectWillChange.send()
        }
    }

    /// نقش خلفية التطبيق.
    var backgroundPattern: BackgroundPattern {
        get { BackgroundPattern(rawValue: defaults.string(forKey: TKey.bgPattern) ?? "") ?? .stars }
        set {
            defaults.set(newValue.rawValue, forKey: TKey.bgPattern)
            BackgroundPattern.current = newValue
            objectWillChange.send()
        }
    }

    /// يُنادى مع كل عودةٍ إلى التطبيق: قد يدخل عليه الليلُ وهو في الخلفية فيصبح
    /// على جمعةٍ بطابع الخميس، أو تنقضي الجمعةُ وهو نائم فيبقى لابسًا. يُرجع
    /// `true` إن تبدّل اللباس فعلًا — فتُعاد الودجات حينئذ وحدها، لا مع كل عودة.
    @discardableResult
    func refreshDress() -> Bool {
        let wanted = effectiveTheme
        guard Theme.current != wanted else { return false }
        Theme.current = wanted
        objectWillChange.send()
        return true
    }

    /// تُستدعى مرة عند الإقلاع لمزامنة الطابع والنقش والخط مع الحالة العامة.
    func applyStoredTheme() {
        Theme.current = effectiveTheme
        BackgroundPattern.current = backgroundPattern
        AppFont.current = uiFont
        Theme.unifyIcons = unifyIcons
    }
}
