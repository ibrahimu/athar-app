import Foundation

/// «وضع رمضان»: اختيارٌ لا افتراض. من فعّله أيامَ الشهر ظهر له قسمُ رمضان في الشريط،
/// ووصله تنبيهُ السحور قبل الفجر وتنبيهُ الإفطار عند المغرب، ولبس التطبيقُ الطابعَ النيليّ
/// إن شاء — ثم ينقضي ذلك كلُّه بانقضاء الشهر من غير أن يُطفئه بيده.
///
/// الحساب هنا دوالّ خالصة (لا تقرأ «الآن» ولا المتجر) حتى تُقاس في الاختبار بلا انتظار رمضان.
enum RamadanMode {
    /// خيارات «السحور قبل الفجر» بالدقائق.
    static let suhoorChoices = [30, 45, 60, 90]
    static let defaultSuhoorMinutes = 45

    /// طابع رمضان: النيليّ — «نيليّ عميق للمساء»، وهو لونُ ليالي الشهر ولونُ صفحة رمضان
    /// الافتراضيّ (`RamadanPreferences.color`). لا طابعَ آخر في الاثني عشر أقربُ إلى الليل.
    static let theme: AppTheme = .indigo

    /// أقرب خيارٍ من خيارات السحور إلى قيمةٍ مخزونة (قد تأتي من مزامنةٍ أو نسخةٍ أخرى).
    static func nearestSuhoorChoice(_ minutes: Int) -> Int {
        suhoorChoices.min { abs($0 - minutes) < abs($1 - minutes) } ?? defaultSuhoorMinutes
    }

    /// موعد تنبيه السحور: قبل أذان الفجر بالدقائق المختارة.
    static func suhoorTime(fajr: Date, minutes: Int) -> Date {
        fajr.addingTimeInterval(-Double(minutes) * 60)
    }

    /// موعد تنبيه «رمضان مبارك» يومَ الأول من رمضان: التاسعة صباحًا بساعة المكان،
    /// أو بعد الفجر بنصف ساعة إن تأخّر الفجر عن التاسعة (بلادُ الليل الطويل).
    static func offerTime(firstDay: Date, fajr: Date?, calendar: Calendar) -> Date? {
        guard let nine = calendar.date(bySettingHour: 9, minute: 0, second: 0,
                                       of: calendar.startOfDay(for: firstDay)) else { return nil }
        guard let fajr else { return nine }
        return max(nine, fajr.addingTimeInterval(30 * 60))
    }

    /// التبويبات التي يُرسم بها الشريط: تبويبات صاحبه كما رتّبها، ومعها «رمضان» بعد
    /// «الصلاة» أيامَ الوضع. لا يُكتب شيءٌ في تفضيلاته — ينقضي الشهر فيعود شريطه كما كان.
    /// ولا يتجاوز الشريط سقفه: إن امتلأ نزل آخرُ تبويبٍ (غير «اليوم» و«الصلاة» و«الإعدادات») أيامَ الشهر.
    static func barTabs(_ tabs: [AppTab], ramadanActive: Bool) -> [AppTab] {
        guard ramadanActive, !tabs.contains(.ramadan) else { return tabs }
        let kept: [AppTab] = [.home, .prayer, .ramadan, .settings]
        var result = tabs
        let at = result.firstIndex(of: .prayer).map { $0 + 1 } ?? result.count
        result.insert(.ramadan, at: at)
        while result.count > AppTab.maxVisible,
              let drop = result.lastIndex(where: { !kept.contains($0) }) {
            result.remove(at: drop)
        }
        return result
    }

    /// أانقضى رمضانُ الذي فُعّل له الوضع؟ ليس اليومُ من أيامه، ورمضانُ المعروض الآن
    /// (الجاري أو القادم) سنتُه بعد سنة التفعيل. من فعّله في شعبان فرمضانُه هو القادم
    /// نفسه، فلا ينقضي وضعُه قبل أن يبدأ.
    static func hasEnded(isRamadanToday: Bool, shownYear: Int, activatedYear: Int) -> Bool {
        !isRamadanToday && shownYear > activatedYear
    }

    /// الطابع الذي يُعاد إليه عند انقضاء الوضع: الطابع المحفوظ، ما دام صاحبه لم يبدّل
    /// طابعَ رمضان بيده. من اختار غيره أثناء الشهر فاختيارُه أولى.
    static func themeToRestore(current: AppTheme, previous: AppTheme?) -> AppTheme? {
        guard let previous, current == theme else { return nil }
        return previous
    }
}

#if !os(tvOS)
extension AtharStore {
    /// السنة الهجرية لرمضان المعروض (الجاري أو القادم) — من يومه الأول لا من «الآن»:
    /// يومُ الثلاثين المُعلَن بعد تسعةٍ وعشرين محسوبة يقع في شوّال الحسابي، وسنتُه سنةُ شهره.
    var ramadanModeYear: Int {
        RamadanCalendar.year(now: ramadanStart, zone: placeTimeZone, offset: hijriOffset)
    }

    /// الوضع قائمٌ فعلًا: مفعّلٌ واليومُ من أيام رمضان.
    var ramadanModeActive: Bool { ramadanMode && isRamadanDay(Date()) }

    /// عرضُ «فعّل وضع رمضان» في «اليوم» وأعلى صفحة رمضان: أيامَ الشهر، والوضعُ مطفأ،
    /// ولم يُعرض هذه السنة فرُدّ أو قُبل.
    var showsRamadanOffer: Bool {
        !ramadanMode && isRamadanDay(Date()) && ramadanOfferedYear != ramadanModeYear
    }

    /// التفعيل: يُوسم بسنة رمضانه (فبها يُعرف انقضاؤه)، ويُلبَس الطابع النيليّ إن طُلب
    /// ويُحفظ ما كان تحته. الجدولة على المستدعي (`Reminders` في التطبيق وحده).
    func activateRamadanMode(dressTheme: Bool = true) {
        ramadanOfferedYear = ramadanModeYear
        if dressTheme, appTheme != RamadanMode.theme {
            ramadanPreviousTheme = appTheme
            appTheme = RamadanMode.theme
        }
        ramadanMode = true
    }

    /// الإطفاء باليد أو بانقضاء الشهر: يعود الطابع المحفوظ إن بقي النيليّ قائمًا.
    func deactivateRamadanMode() {
        revertRamadanTheme()
        ramadanMode = false
    }

    /// يُرَدّ العرض لهذه السنة فلا يعود.
    func dismissRamadanOffer() { ramadanOfferedYear = ramadanModeYear }

    /// العودة إلى الطابع الذي كان قبل رمضان (ويُنسى المحفوظ في الحالين).
    func revertRamadanTheme() {
        if let back = RamadanMode.themeToRestore(current: appTheme, previous: ramadanPreviousTheme) {
            appTheme = back
        }
        ramadanPreviousTheme = nil
    }

    /// يُنادى مع كل عودة إلى التطبيق: إن انقضى رمضانُ الوضع أُطفئ وأُعيد الطابع.
    /// يُرجع `true` إن أُطفئ فعلًا — فتُعاد الجدولة والودجات حينئذ وحدها.
    @discardableResult
    func endRamadanModeIfOver(now: Date = Date()) -> Bool {
        guard ramadanMode,
              RamadanMode.hasEnded(isRamadanToday: isRamadanDay(now), shownYear: ramadanModeYear,
                                   activatedYear: ramadanOfferedYear)
        else { return false }
        deactivateRamadanMode()
        return true
    }
}
#endif
