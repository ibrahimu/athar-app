import Foundation

// MARK: - تكامل النظام: النشاط الحيّ، وطلبات «سيري»، والروابط العميقة

/// التبويب المعلَّق لكل مخزن — حالة عابرة في الذاكرة لا تُحفظ في UserDefaults،
/// لأن الامتداد لا يضيف خصائص مخزَّنة، ولأن طلب «سيري» يجب أن يُستهلك مرة واحدة
/// ثم يزول (لو حُفظ لفتح القسم نفسه في كل إقلاع لاحق).
private var pendingTabs: [ObjectIdentifier: AppTab] = [:]

extension AtharStore {
    private enum IKey {
        static let liveActivity = "athar.liveActivity"
        static let widgetPalette = "athar.widgetPalette"
    }

    // MARK: لون الويدجت

    /// لون الويدجتات والنشاط الحيّ: مع وقت الصلاة (الافتراضي)، أو طابع التطبيق، أو لوحة ثابتة.
    /// يقرؤه الامتداد من مجموعة التطبيق عبر AtharStyle.Moment.resolved.
    var widgetPalette: AtharStyle.WidgetPalette {
        get { AtharStyle.WidgetPalette(rawValue: defaults.string(forKey: IKey.widgetPalette) ?? "") ?? .auto }
        set { defaults.set(newValue.rawValue, forKey: IKey.widgetPalette); objectWillChange.send() }
    }

    // MARK: النشاط الحيّ

    /// عرض الصلاة القادمة في Dynamic Island وشاشة القفل. **مطفأ افتراضيًا**:
    /// الجزيرة وشاشة القفل ملكُ صاحب الجهاز، فلا يضع فيهما التطبيق شيئًا حتى يُؤذن له.
    /// وكان مفعَّلًا فيظهر «حان الوقت» على الجزيرة ولو كان الجهاز على «عدم الإزعاج» —
    /// والنشاط الحيّ لا يُسكته وضعُ التركيز، فالسكوتُ يكون بألّا يُطلب أصلًا.
    /// نقرأ الكائن لا `bool(forKey:)` ليبقى مَن شغّله صراحةً على اختياره.
    var liveActivityEnabled: Bool {
        get { defaults.object(forKey: IKey.liveActivity) as? Bool ?? false }
        set { defaults.set(newValue, forKey: IKey.liveActivity); objectWillChange.send() }
    }

    // MARK: الروابط العميقة

    /// التبويب الذي طلبه المستخدم من «سيري» أو اختصار قبل أن يرسم الجذر —
    /// يقرؤه RootView ويصفّره بعد الاستهلاك.
    var pendingTab: AppTab? {
        get { pendingTabs[ObjectIdentifier(self)] }
        set { pendingTabs[ObjectIdentifier(self)] = newValue; objectWillChange.send() }
    }

    // MARK: الصلاة القادمة

    /// الصلاة القادمة فعليًا (الشروق ليس صلاة)، وإن انقضت صلوات اليوم فَفجرُ الغد —
    /// المنطق نفسه في «اليوم» والويدجت، جُمع هنا ليشترك فيه النشاط الحيّ و«سيري».
    func upcomingPrayer(after now: Date = Date()) -> (prayer: Prayer, date: Date)? {
        if let next = prayerTimes(for: now)?.nextPrayer(after: now) { return next }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now),
              let times = prayerTimes(for: tomorrow), let fajr = times[.fajr]
        else { return nil }
        return (.fajr, fajr)
    }

    /// الصلاةُ التي في «فترة أذانها» الآن (PrayerTimes.athanWindow) — وإن عبرت الفترةُ
    /// منتصفَ الليل (عشاءُ العروض العالية) فمن جدول الأمس.
    func athanInProgress(at now: Date = Date()) -> (prayer: Prayer, date: Date)? {
        if let cur = prayerTimes(for: now)?.athanInProgress(at: now) { return cur }
        guard let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) else { return nil }
        return prayerTimes(for: yesterday)?.athanInProgress(at: now)
    }

    /// كلُّ لحظةٍ يتبدّل فيها ما تعرضه شاشةُ «الصلاة القادمة» من now إلى أفقٍ بالساعات:
    /// دخولُ كل وقت، وانقضاءُ فترة أذانه، والشروق. للودجات: مدخلٌ في الخطّ الزمنيّ
    /// لكل لحظة، فتبقى صحيحةً ولو أخّر النظامُ تحديثها يومًا.
    func prayerTransitions(from now: Date = Date(), hours: Double = 36) -> [Date] {
        let end = now.addingTimeInterval(hours * 3600)
        var out: [Date] = []
        var day = Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now
        while day <= end {
            if let times = prayerTimes(for: day) {
                for item in times.ordered {
                    out.append(item.date)
                    if item.prayer.isPrayer { out.append(item.date.addingTimeInterval(PrayerTimes.athanWindow)) }
                }
            }
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return out.filter { $0 > now && $0 <= end }.sorted()
    }

    /// جملة «سيري»: «العصر بعد 3 ساعات و12 دقيقة» — بأرقام غربية (counterText) ومعدود
    /// عربي صحيح: واحد بلا رقم، واثنان بالمثنّى، ومن ثلاثة إلى عشرة بالجمع، وما فوق بالمفرد.
    func nextPrayerPhrase(now: Date = Date()) -> String? {
        // في فترة الأذان يُقال ما حان لا ما سيأتي بعد ساعات.
        if let cur = athanInProgress(at: now) { return loc("حان وقت %1$@ الآن", cur.prayer.title) }
        guard let up = upcomingPrayer(after: now) else { return nil }
        let totalMinutes = Int(up.date.timeIntervalSince(now) / 60)
        guard totalMinutes >= 1 else { return loc("حان وقت %1$@ الآن", up.prayer.title) }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60

        let parts: [String] = [
            hours > 0 ? Self.hoursText(hours) : nil,
            minutes > 0 ? Self.minutesText(minutes) : nil
        ].compactMap { $0 }
        return loc("%1$@ بعد %2$@", up.prayer.title, parts.joined(separator: " و"))
    }

    private static func hoursText(_ n: Int) -> String {
        switch n {
        case 1:      return loc("ساعة")
        case 2:      return loc("ساعتين")
        case 3...10: return loc("%1$@ ساعات", n.counterText)
        default:     return loc("%1$@ ساعة", n.counterText)
        }
    }

    private static func minutesText(_ n: Int) -> String {
        switch n {
        case 1:      return loc("دقيقة")
        case 2:      return loc("دقيقتين")
        case 3...10: return loc("%1$@ دقائق", n.counterText)
        default:     return loc("%1$@ دقيقة", n.counterText)
        }
    }
}
