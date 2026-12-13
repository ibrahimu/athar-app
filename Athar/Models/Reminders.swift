import Foundation
import CoreLocation
import UserNotifications
import WidgetKit

/// التذكير كله محليّ: لا خادم ولا رمز ولا شيء يغادر الجهاز — أوقاتُ صاحبه تبقى عنده.
@MainActor
enum Reminders {
    private static var planningDate = Date()
    private static var planned: [UNNotificationRequest] = []
    private static var scheduling = false
    private static var scheduleAgain = false

    // MARK: - سقف النظام وميزانيته

    /// ما يقبله iOS من تنبيهات معلّقة لكل تطبيق. ما زاد عليه يسقط صامتًا: لا خطأ
    /// يُرفع ولا سجلّ يُكتب — يظنّ التطبيق أنه جدول سبعة أيام وقد ضاع آخرها.
    static let systemLimit = 64

    /// مقاعد لا تملؤها الخطة أبدًا: تأجيلٌ لكل فريضة (معرّف التأجيل يحمل اسم صلاته
    /// فلا يتجاوز عددُها عدد الفرائض) وتنبيه تجربةٍ واحد. تُحجز ولو كانت خاليةً الآن،
    /// لأن المستخدم يؤجّل بعد أن نفرغ من الجدولة لا قبلها — وحجزُ المقعد بعد جلوس
    /// صاحبه لا يفيد.
    static let reservedSlots = Prayer.allCases.filter(\.isPrayer).count + 1

    /// ما تخطّطه الجدولة حين لا يُطرح شيء آخر: السقف ناقص المقاعد المحجوزة.
    static let plannerBudget = systemLimit - reservedSlots

    // MARK: - ما تقرؤه صفحة الجاهزية

    /// آخر أذانٍ مجدول — به تُعرف نهاية التغطية. يُكتب مما ثبت في النظام بعد
    /// الجدولة لا مما نويناه قبلها.
    static let coverageKey = "athar.notifications.coverage"
    /// لحظة آخر إعادة جدولة ناجحة.
    static let lastRefreshKey = "athar.notifications.lastRefresh"
    /// كم طلبًا ردّه النظام في آخر جدولة — صفرٌ في العادة، وما فوقه يُعرض كما هو.
    static let failuresKey = "athar.notifications.failures"
    /// كم تنبيهًا سقط من الخطّة لضيق سقف النظام — يُقرأ في «جاهزية التنبيهات».
    static let droppedKey = "athar.notifications.dropped"

    // البادئات ليست خاصّة: مندوب الإشعارات يوجّه النقرة بها نفسها، فلا تُبنى في مكانين.
    static let morningId = "athar.reminder.morning"
    static let eveningId = "athar.reminder.evening"
    static let athanPrefix = "athar.athan."
    static let wirdId = "athar.reminder.wird"
    static let khatmahPrefix = "athar.khatmah."
    static let istighfarPrefix = "athar.istighfar."
    static let qiyamPrefix = "athar.qiyam."
    static let jumuahId = "athar.jumuah"
    static let fastingPrefix = "athar.fasting."
    static let whitePrefix = "athar.white."
    static let hadithPrefix = "athar.hadith."
    static let givingPrefix = "athar.giving."
    /// وضع رمضان: السحور والإفطار، وتنبيه «رمضان مبارك» أولَ الشهر — كلّها تفتح قسم رمضان.
    static let ramadanPrefix = "athar.ramadan."
    static let coverageId = "athar.coverage"
    /// تنبيه التجربة: يصل بعد ثوانٍ ويُستثنى من الكنس، فلا تمحوه إعادة جدولةٍ تسبقه.
    static let testId = "athar.test"

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// تقويم المكان المختار لا تقويم الجهاز: المواقيت تُحسب بمنطقة المدينة، فبناء
    /// مكوّنات المشغّل بمنطقة الجهاز يفتح فجوةً بين ما يُعرض وما يُطلق.
    private static func placeCalendar(_ store: AtharStore) -> Calendar {
        var calendar = Calendar.current
        calendar.timeZone = store.placeTimeZone
        return calendar
    }

    /// مكوّنات مشغّل مثبّتة على منطقة المكان. `UNCalendarNotificationTrigger` بلا منطقة
    /// يحلّ «الخامسة والنصف» بمنطقة الجهاز لحظة الإطلاق لا لحظة الجدولة: مسافرٌ
    /// جُدولت تنبيهاته في الرياض ثم هبط في القاهرة كان يسمع الأذان بفارق ساعة،
    /// والتطبيق مغلق فلا يبلغه إشعار تبدّل المنطقة الذي يلتقطه الجذر.
    /// (في وضع «موقعي الحالي» المنطقة هي منطقة الجهاز نفسها، والتثبيت يحفظ الموعد
    /// المحسوب لإحداثيات ذلك المكان حتى تصل قراءة موقع جديدة فتُعاد الجدولة.)
    private static func pinned(_ date: Date, _ calendar: Calendar) -> DateComponents {
        var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.timeZone = calendar.timeZone
        // التقويم يُحمل مع المكوّنات: جهازٌ إقليمه هجريّ يستخرج «١٤ ربيعًا» ثم يطابقها
        // النظام على تقويمه هو، فيقع الأذان في يومٍ آخر. بذكر التقويم يُطابَق ما استُخرج به.
        comps.calendar = calendar
        return comps
    }

    private static func scheduleAdhkar(store: AtharStore) {
        guard store.remindersEnabled else { return }

        // بوقت الصلاة: الصباح بعد الفجر بعشرين دقيقة والمساء بعد العصر بعشرين — لأربعة أيام،
        // وتتجدّد مع كل فتح. (تُحتسب من سقف iOS الـ٦٤.)
        if store.adhkarReminderByPrayer {
            // موعدها مشتقّ من الفجر والعصر، فهي تتبع منطقة المكان لا منطقة الجهاز.
            let cal = placeCalendar(store)
            for dayOffset in 0..<4 {
                guard let day = cal.date(byAdding: .day, value: dayOffset, to: planningDate), let t = store.prayerTimes(for: day) else { continue }
                for (prayer, id, title, body) in [(Prayer.fajr, morningId, loc("أذكار الصباح"), loc("﴿ فَٱذْكُرُونِىٓ أَذْكُرْكُمْ ﴾ (%1$@) · بعد الفجر أطيبُ وقتٍ لها.", reference(surah: 2, ayah: 152))),
                                                   (Prayer.asr, eveningId, loc("أذكار المساء"), loc("حصّن يومك قبل أن يغيب — أذكار المساء بانتظارك."))] {
                    guard let base = t[prayer] else { continue }
                    let fire = base.addingTimeInterval(20 * 60)
                    guard fire > planningDate else { continue }
                    let c = UNMutableNotificationContent(); c.title = title; c.body = body; c.sound = .default
                    collect(UNNotificationRequest(identifier: "\(id).\(dayOffset)", content: c,
                        trigger: UNCalendarNotificationTrigger(dateMatching: pinned(fire, cal), repeats: false)))
                }
            }
            return
        }

        add(id: morningId,
                  title: loc("أذكار الصباح"),
                  body: loc("﴿ فَٱذْكُرُونِىٓ أَذْكُرْكُمْ ﴾ (%1$@) · دقيقتان تكفيك اليوم كله.", reference(surah: 2, ayah: 152)),
                  minutes: store.morningReminderMinutes)

        add(id: eveningId,
                  title: loc("أذكار المساء"),
                  body: loc("حصّن يومك قبل أن يغيب — أذكار المساء بانتظارك."),
                  minutes: store.eveningReminderMinutes)
    }

    /// كم يومًا من الأذان يُخطَّط. اثنا عشر لا سبعة: من لم يُفعّل غير الأذان تسع
    /// ميزانيتُه أحد عشر يومًا، وكانت تقف عند السابع وباقي المقاعد خالية — فمن غاب
    /// عن التطبيق ثمانية أيام انقطع نداؤه بلا سبب.
    static let athanHorizonDays = 12

    /// أذان الأفق كلّه يُخطَّط ولا يُجدوَل كلّه: المخطّط يقصّه على ما تسعه الميزانية،
    /// ويتجدّد مع كل فتح — فالسعة أهون من انقطاع النداء في اليوم الثالث.
    private static func scheduleAthan(store: AtharStore) {
        guard store.athanAlerts else { return }

        let calendar = placeCalendar(store)
        let now = planningDate
        let preMinutes = store.preAthanMinutes
        let iqamah = store.iqamahMinutes
        let days = athanHorizonDays

        for dayOffset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now),
                  let times = store.prayerTimes(for: day) else { continue }

            // وضع السفر بجمعٍ: الصلاةُ المضمومة إلى أختها لا يُؤذَّن لها وحدها —
            // وإلّا نُودي لعصرٍ قد صُلّي مع الظهر. والمسافرُ يعرف من النداء الواحد
            // أنّهما معًا. (وبلا جمعٍ لا تُطوى صلاة: القصرُ عرضٌ لا جدولة.)
            let join = store.travelMode ? store.travelJoin : .none

            for entry in times.ordered where entry.prayer.isPrayer {
                guard entry.date > now else { continue }
                guard !join.merged(into: entry.prayer) else { continue }
                // تخصيص كل صلاة: قد تُعطَّل، أو تُنبَّه بنغمة النظام، أو صامتة، أو بتنبيه قبلي خاص.
                let prefs = store.prayerPrefs(entry.prayer)
                guard prefs.enabled else { continue }

                let content = UNMutableNotificationContent()
                // العنوان اسم الصلاة وحده، والسطر الثاني نداؤها ومكانها ووقتها، والمتن آية
                // أو حديث ثابت يتبدّل مع الأيام — بدل «الرياض — حان وقت الظهر» الجافّة.
                // ومع الجمع يحمل العنوانُ الصلاتين معًا، والسطرُ الثاني نوعَ الجمع —
                // فيُعرف من التنبيه نفسه أنّ العصر يُصلَّى الآن مع الظهر.
                if let pair = join.pair(at: entry.prayer) {
                    content.title = loc("%1$@ و%2$@", pair.first.title, pair.second.title)
                    content.subtitle = loc("%1$@ · %2$@ · %3$@", join.title, store.placeName,
                                           clockText(entry.date, store: store))
                } else {
                    content.title = entry.prayer.title
                    content.subtitle = loc("حيّ على الصلاة · %1$@ · %2$@", store.placeName, clockText(entry.date, store: store))
                }
                content.body = athanBody(for: entry.prayer, dayOffset: dayOffset)
                switch prefs.soundMode {
                case .athan:  content.sound = athanSound(store)
                case .system: content.sound = .default
                case .silent: content.sound = nil
                }
                // حسّاس للوقت: يخترق «عدم الإزعاج» وأوضاع التركيز. تنبيهات الوقت وحدها
                // الأذان والإقامة والاستعداد وحدها تُرفع إلى «الحسّاس للوقت»: وقتُها يفوت
                // فلا تُغني بعده. أمّا الأذكار والحديث والاستغفار والورد والختمة فتبقى على
                // المستوى العادي: نداءٌ لا يفوت، ورفعُه يُفسد المعنى ويعرّض الاستحقاق للسحب.
                //
                // ويبقى القرارُ لصاحبه: من أطفأ «يصلك في وضع التركيز» نزلت إلى المستوى
                // العادي فاحترمت صمتَه — من وضع «عدم الإزعاج» فله فيه غرض.
                content.interruptionLevel = store.athanBreaksFocus ? .timeSensitive : .active
                content.relevanceScore = 1.0
                // بطاقة الأذان تحمل زرّيها، ومعها الصلاة ولحظتها: «صلّيتها في وقتها»
                // يسجّل في سجل الصلاة، والمعرّف وحده يحمل إزاحة يوم نسبية لا تاريخًا.
                content.categoryIdentifier = NotificationDelegate.athanCategory
                content.userInfo = [
                    NotificationDelegate.prayerKey: entry.prayer.rawValue,
                    NotificationDelegate.dateKey: entry.date.timeIntervalSinceReferenceDate,
                ]
                // النداء الجامع يحمل أختها: «صلّيتها في وقتها» تسجّل الصلاتين، والمضمومة
                // لا نداء لها وحدها تُسجَّل منه.
                if let pair = join.pair(at: entry.prayer) {
                    let other = pair.first == entry.prayer ? pair.second : pair.first
                    content.userInfo[NotificationDelegate.pairedPrayerKey] = other.rawValue
                }

                let request = UNNotificationRequest(
                    identifier: "\(athanPrefix)\(dayOffset).\(entry.prayer.rawValue)",
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: pinned(entry.date, calendar), repeats: false)
                )
                collect(request)

                // تنبيه الإقامة: بعد الأذان بدقائق يختارها المستخدم — نغمة النظام، وبادئة الأذان نفسها.
                if iqamah > 0 {
                    let iqDate = entry.date.addingTimeInterval(Double(iqamah) * 60)
                    if iqDate > now {
                        let iq = UNMutableNotificationContent()
                        iq.title = loc("إقامة %1$@", entry.prayer.title)
                        iq.subtitle = loc("%1$@ · %2$@", store.placeName, clockText(iqDate, store: store))
                        iq.body = loc("قد قامت الصلاة — دع ما بيدك وقم إليها.")
                        iq.sound = .default
                        iq.interruptionLevel = store.athanBreaksFocus ? .timeSensitive : .active
                        collect(UNNotificationRequest(
                            identifier: "\(athanPrefix)iq.\(dayOffset).\(entry.prayer.rawValue)",
                            content: iq,
                            trigger: UNCalendarNotificationTrigger(dateMatching: pinned(iqDate, calendar), repeats: false)))
                    }
                }

                // تنبيه الاستعداد قبل الأذان: بنغمة النظام لا بالأذان، حتى لا يظنّه
                // المستخدم دخولَ الوقت. يحمل بادئة الأذان نفسها فيُمحى معه.
                let effectivePre = prefs.preMinutes ?? preMinutes
                guard effectivePre > 0 else { continue }
                let preDate = entry.date.addingTimeInterval(-Double(effectivePre) * 60)
                guard preDate > now else { continue }

                let pre = UNMutableNotificationContent()
                pre.title = loc("%1$@ %2$@", entry.prayer.title, minutesPhrase(effectivePre))
                pre.subtitle = loc("%1$@ · %2$@", store.placeName, clockText(entry.date, store: store))
                // «الصلاة على وقتها» متنٌ منقول، فيصل بتخريجه — ويسبقه كلامُنا بفاصلةٍ
                // لا بشرطة، كي تبقى الشرطة علامةَ العزو وحدها في كل متن.
                pre.body = loc("توضّأ على مهلٍ واستعدّ · «الصلاة على وقتها» أحبّ الأعمال إلى الله (%1$@)", takhrij("r312"))
                pre.sound = .default
                pre.interruptionLevel = store.athanBreaksFocus ? .timeSensitive : .active
                let preRequest = UNNotificationRequest(
                    identifier: "\(athanPrefix)pre.\(dayOffset).\(entry.prayer.rawValue)",
                    content: pre,
                    trigger: UNCalendarNotificationTrigger(dateMatching: pinned(preDate, calendar), repeats: false)
                )
                collect(preRequest)
            }
        }
    }

    /// «بعد 5 دقائق» / «بعد 15 دقيقة»: تمييز العدد يتبدّل بعد العشرة.
    private static func minutesPhrase(_ n: Int) -> String {
        switch n {
        case 1:       return loc("بعد دقيقة")
        case 2:       return loc("بعد دقيقتين")
        case 3...10:  return loc("بعد %1$@ دقائق", n.counterText)
        default:      return loc("بعد %1$@ دقيقة", n.counterText)
        }
    }

    /// تذكير حديث اليوم: يُجدوَل كل يوم على حدة (لا تكرارًا) لأن نصّ الحديث
    /// يتغيّر مع اليوم، فيصل مع التنبيه الحديثُ نفسه الذي تعرضه البطاقة.
    private static func scheduleHadith(store: AtharStore) {
        guard store.hadithReminder else { return }

        let calendar = Calendar.current
        let now = planningDate
        let minutes = store.hadithReminderMinutes

        // أربعة أيام تكفي: الجدولة تتجدّد مع كل فتح، والسقف 64 مشترك مع الأذان.
        for dayOffset in 0..<4 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now),
                  let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60,
                                           second: 0, of: day),
                  fire > now,
                  let hadith = HadithLibrary.daily(for: day) else { continue }

            let content = UNMutableNotificationContent()
            content.title = loc("حديث اليوم")
            content.subtitle = hadith.citation
            // المتن كاملًا: كان يُقصّ عند 180 حرفًا ويُختم بنقاط، فيصل الحديث مبتورًا
            // وتخريجه فوقه كأنه له كلّه. والنظام يطوي الطويل في الشريط ويبسطه عند فتحه.
            content.body = hadith.text
            content.sound = .default

            var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            comps.calendar = calendar   // كما في pinned: المكوّنات تُطابَق بتقويم استخراجها
            let request = UNNotificationRequest(
                identifier: "\(hadithPrefix)\(dayOffset)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            )
            collect(request)
        }
    }

    /// تذكير الورد اليومي من القرآن.
    private static func scheduleWird(store: AtharStore) {
        guard store.wirdEnabled else { return }
        add(id: wirdId,
                  title: loc("وردك من القرآن"),
                  // «10 آيات تكفيك» لا «10 آية»: تمييز العدد في Int.ayahCountText.
                  // ولفظُه ليس في `hadith.json` (رياض الصالحين والأربعين)، لكنّ عزوه
                  // لا يُكتب من الذاكرة: رُوجع في الموسوعة الحديثية (الدرر السنية)
                  // وموسوعة الأحاديث النبوية — متّفقٌ عليه من حديث عائشة رضي الله
                  // عنها (البخاري ٦٤٦٥، مسلم ٧٨٣). فيُعزى كما يُعزى في شاشة الورد.
                  body: loc("%1$@ تكفيك اليوم · «أحبُّ الأعمال إلى الله أدومها» (متفق عليه)", store.wirdTarget.ayahCountText),
                  minutes: store.wirdReminderMinutes)
    }

    /// تذكير ورد الختمة. بلا موعدٍ للختم يكفي نداءٌ واحد متكرر كتذكير الورد، فعددُ
    /// صفحات اليوم ثابت. ومع الموعد يُجدوَل كل يوم على حدة — نصيب اليوم يتبدّل مع
    /// الخطة، فيصل مع النداء عددُه هو لا عبارةٌ عامّة. سبعة أيام سقفًا كالأذان،
    /// وتتجدّد مع كل فتح، فلا تزاحم الأذان على سقف النظام.
    private static func scheduleKhatmah(store: AtharStore) {
        guard store.khatmahReminder, store.khatmahActive,
              store.khatmahPagesDone < Quran.pageCount else { return }
        let minutes = store.khatmahReminderMinutes

        // خطةٌ مضى موعدها لا تعطي نصيبًا ليومٍ من أيامها، فلو تُرك الأمر إليها لصمت التذكير
        // أبدًا والمفتاح مرفوع — ولا يدري صاحبه لِمَ انقطع النداء. فيُرجَع إلى النداء اليوميّ
        // حتى يمدّ موعده أو يُتمّ ما بقي.
        let hasShare = (0..<7).contains { store.khatmahPlanShare(daysFromNow: $0) > 0 }
        guard store.khatmahPlanActive, hasShare else {
            let overdue = store.khatmahPlanActive
            add(id: khatmahPrefix + "daily",
                title: loc("ورد الختمة"),
                body: overdue
                    ? loc("مضى موعد ختمتك وبقي منها شيء — تابع وردك أو مدّد الموعد.")
                    : loc("%1$@ اليوم تُبقيك على خطتك.", AtharStore.pagesText(store.khatmahPagesPerDay)),
                minutes: minutes)
            return
        }

        // موعدٌ يوميّ لا تعلّق له بشمس المكان، فتقويم الجهاز لا تقويم المدينة —
        // كما في حديث اليوم والورد.
        let calendar = Calendar.current
        let now = planningDate
        for dayOffset in 0..<7 {
            let share = store.khatmahPlanShare(daysFromNow: dayOffset)
            guard share > 0,
                  let day = calendar.date(byAdding: .day, value: dayOffset, to: now),
                  let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60,
                                           second: 0, of: day),
                  fire > now else { continue }

            let content = UNMutableNotificationContent()
            content.title = loc("ورد الختمة")
            if let target = store.khatmahTargetDate {
                content.subtitle = loc("الختم يوم %1$@", AtharStore.khatmahDateText(target))
            }
            content.body = loc("%1$@ اليوم وتختم في موعدك.", AtharStore.pagesText(share))
            content.sound = .default

            var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            comps.calendar = calendar   // كما في pinned: المكوّنات تُطابَق بتقويم استخراجها
            collect(UNNotificationRequest(identifier: "\(khatmahPrefix)\(dayOffset)", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
    }

    /// تذكير الاستغفار على مدار اليوم — من الفجر إلى العشاء، بلا إزعاج ليلي.
    private static func scheduleIstighfar(store: AtharStore) {
        guard store.istighfarAlerts else { return }

        // متونٌ منقولة كلُّها، فلكلٍّ عزوه: فضائل الأذكار تُعزى بمعرّف ذكرها في
        // `adhkar.json`، والآية بموضعها من المصحف — ولا يُكتب في هذا الملف تخريجٌ
        // من الذاكرة. (والآية بين ﴿ ﴾ لا بين «» — علامة القرآن غير علامة الحديث.)
        // الفضائلُ الثلاث تُقرأ بمعرّفها من `adhkar.json` لا تُكتب هنا: كانت
        // مكتوبةً باليد ثمّ يُلحق بها تخريجُ المخزَّن — فوُجد أحدُها ينقص كلمةَ
        // «واحدة» عن متنه المخزَّن، أي تخريجٌ لمتنٍ ليس متنَه. والمتنُ والعزوُ
        // يخرجان من موضعٍ واحد فلا يفترقان.
        let phrases = [
            (loc("أستغفر الله"),
             cited(loc("﴿ وَٱسْتَغْفِرُوا۟ رَبَّكُمْ ثُمَّ تُوبُوٓا۟ إِلَيْهِ ﴾"), reference(surah: 11, ayah: 90))),
            (loc("سبحان الله وبحمده"), virtueCited(dhikr: "m17")),
            (loc("لا حول ولا قوة إلا بالله"), virtueCited(dhikr: "i05")),
            (loc("اللهم صلِّ على محمد"), virtueCited(dhikr: "sl02")),
        ]
        let step = store.istighfarEveryHours
        var hour = 8
        var i = 0
        while hour <= 21 {
            let (title, body) = phrases[i % phrases.count]
            add(id: "\(istighfarPrefix)\(hour)", title: title, body: body, minutes: hour * 60)
            hour += step; i += 1
        }
    }

    /// تنبيه قيام الليل عند دخول الثلث الأخير.
    private static func scheduleQiyam(store: AtharStore) {
        guard store.qiyamAlert else { return }

        // الثلث الأخير محسوب من مغرب المكان وفجره، فيتبع منطقته لا منطقة الجهاز.
        let cal = placeCalendar(store)
        // من ليلة أمس: من أعاد الجدولة بعد منتصف الليل فليلتُه القائمة بدأت بمغرب أمس،
        // وكانت تسقط من الخطة فلا يُوقَظ لثلثها. وما فات ثلثُه يُسقطه شرط الموعد.
        for day in -1..<7 {
            guard let d = cal.date(byAdding: .day, value: day, to: planningDate),
                  let t = store.prayerTimes(for: d),
                  let next = cal.date(byAdding: .day, value: 1, to: d),
                  let tm = store.prayerTimes(for: next), let fajr = tm[.fajr],
                  let q = t.qiyam(tomorrowFajr: fajr), q.lastThird > planningDate
            else { continue }

            let content = UNMutableNotificationContent()
            content.title = loc("ثلث الليل الآخر")
            // حديث النزول ليس في `hadith.json` (رياض الصالحين والأربعين) بلفظه، فلا
            // معرّف يُقرأ منه تخريجه. وعزوٌ يُكتب من الذاكرة أسوأ من لا عزو — فرُوجع
            // في الموسوعة الحديثية (الدرر السنية) وموسوعة الأحاديث النبوية: متّفقٌ
            // عليه من حديث أبي هريرة رضي الله عنه. وهو العزو نفسه الذي تعرضه شاشة
            // الصلاة لهذا المتن، فاستوى ما يُقرأ في الشاشة وما يصل في التنبيه.
            content.body = loc("«ينزل ربنا إلى السماء الدنيا حين يبقى ثلث الليل الآخر فيقول: من يدعوني فأستجيب له» (متفق عليه)")
            content.sound = .default
            let r = UNNotificationRequest(identifier: "\(qiyamPrefix)\(day + 1)", content: content,
                                          trigger: UNCalendarNotificationTrigger(dateMatching: pinned(q.lastThird, cal), repeats: false))
            collect(r)
        }
    }

    /// تذكيرات السنن الأسبوعية والشهرية.
    private static func scheduleSunan(store: AtharStore) {
        // الجمعة ثلاثةُ مواقيت لا واحد، فالسننُ موزّعةٌ على اليوم كلِّه: ما يُصنع في
        // أوّله (الكهف والصلاة على النبي ﷺ) يُذكَّر به بعد الفجر لا قبل الظهر بساعة
        // وقد ضاق الوقت؛ وما يُصنع قبل الرواح (الغسل والتطيّب والتبكير) موضعُه
        // قبل الظهر؛ وساعةُ الإجابة آخرَ النهار لا تُدرك إن قيلت ضحًى. ولأنّ
        // المواقيت الثلاثة تُثقل سقفَ النظام، تُجدول لجمعتين لا لأربع — والخطّة
        // تتجدّد مع كل فتحٍ ومع تجديد الخلفية، فلا تنقطع.
        if store.jumuahAlert {
            // أيامُ المكان ومواقيتُه — فالتقويم تقويمه.
            let cal = placeCalendar(store)
            var weeks = 0
            for offset in 0..<21 {
                guard weeks < 2, let day = cal.date(byAdding: .day, value: offset, to: planningDate) else { break }
                guard cal.component(.weekday, from: day) == 6, let times = store.prayerTimes(for: day) else { continue }

                var moments: [(id: String, at: Date, subtitle: String, body: String)] = []
                if let fajr = times[.fajr] {
                    // بعد الفجر بنصف ساعة: أوّل النهار، وسورةُ الكهف تحتاج مهلةً.
                    moments.append((id: "dawn", at: fajr.addingTimeInterval(1800),
                                    subtitle: loc("صباح الجمعة"),
                                    body: loc("اقرأ سورة الكهف، وأكثِر من الصلاة على النبي ﷺ.")))
                }
                if let dhuhr = times[.dhuhr] {
                    moments.append((id: "before", at: dhuhr.addingTimeInterval(-3600),
                                    subtitle: loc("بعد ساعة تُقام الجمعة"),
                                    body: loc("اغتسل وتطيّب، وبكّر إلى المسجد.")))
                }
                if let maghrib = times[.maghrib] {
                    // آخرُ ساعةٍ من النهار — وهي أرجى ساعات الجمعة للدعاء.
                    moments.append((id: "saah", at: maghrib.addingTimeInterval(-3600),
                                    subtitle: loc("آخر ساعة من النهار"),
                                    body: loc("اغتنم ساعة الإجابة، وادعُ بما تحب.")))
                }

                var any = false
                for moment in moments where moment.at > planningDate {
                    let c = UNMutableNotificationContent()
                    c.title = loc("جمعة مباركة")
                    c.subtitle = moment.subtitle
                    c.body = moment.body
                    c.sound = .default
                    collect(UNNotificationRequest(identifier: "\(jumuahId).\(weeks).\(moment.id)", content: c,
                        trigger: UNCalendarNotificationTrigger(dateMatching: pinned(moment.at, cal), repeats: false)))
                    any = true
                }
                if any { weeks += 1 }
            }
        }

        // ليلة الاثنين والخميس 9 مساءً (الأحد 1 والأربعاء 4)
        if store.fastingAlert {
            for (wd, day) in [(1, loc("الاثنين")), (4, loc("الخميس"))] {
                let c = UNMutableNotificationContent()
                c.title = loc("غدًا %1$@", day)
                // «انوِ الصيام» تنزل إلى السطر الثاني: تخريج هذا الحديث طويل — فيه أنّ
                // مسلمًا رواه بغير ذكر الصوم — ولو زاحمه كلامُنا في المتن لكان العزو
                // أوّل ما يقصّه النظام، فيصل الحديث بلا نسبة وهو عين ما نتوقّاه.
                c.subtitle = loc("انوِ الصيام")
                c.body = cited(loc("«تُعرض الأعمال يوم الاثنين والخميس، فأحب أن يُعرض عملي وأنا صائم»"), takhrij("r1256"))
                c.sound = .default
                var dc = DateComponents(); dc.weekday = wd; dc.hour = 21
                collect(UNNotificationRequest(identifier: "\(fastingPrefix)\(wd)",
                    content: c, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
            }
        }

        // الأيام البيض: مساء 12 هجري للأشهر الثلاثة القادمة
        if store.whiteDaysAlert {
            let cal = Calendar.current
            for (i, eve) in whiteDayEves(after: planningDate).enumerated() {
                let c = UNMutableNotificationContent()
                c.title = loc("الأيام البيض")
                // خبر فضلٍ بكلامنا لا لفظُ حديثٍ بعينه، وحديثُ «صوم ثلاثة أيام من كل شهر»
                // في البيانات ليس فيه تعيين الثالث عشر وأخويه — فلا يُعلَّق تخريجه على
                // عبارةٍ تزيد عليه. يبقى الأمر لصاحب البيانات: متنٌ بمعرّفه أو لا عزو.
                c.body = loc("غدًا 13 من الشهر الهجري — صيام 13 و14 و15 كصيام الدهر.")
                c.sound = .default
                var dc = cal.dateComponents([.year, .month, .day, .hour], from: eve)
                dc.calendar = cal   // كما في pinned: المكوّنات تُطابَق بتقويم استخراجها
                collect(UNNotificationRequest(identifier: "\(whitePrefix)\(i)",
                    content: c, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)))
            }
        }
    }

    /// أمسياتُ الثاني عشر الهجري القادمة (الثامنة مساءً) كما يراها صاحبُ الإزاحة —
    /// مواعيد تذكير الأيام البيض.
    ///
    /// - البحث في الإطار المُزاح: من كان تقويمه متأخّرًا يومًا فثاني عشرِه هو الثالث عشر
    ///   الفلكي، وبحثٌ يبدأ من «الآن» بلا إزاحة كان يقفز إلى الشهر القادم في اليوم
    ///   الذي قبل موعده فيضيع تذكير الشهر.
    /// - ذو الحجة يُتخطّى ولا يُحسب من العدد: ثالث عشره من أيام التشريق ولا يُصام،
    ///   كما تستثنيه `Occasions` من الأيام البيض.
    nonisolated static func whiteDayEves(after now: Date, count: Int = 3) -> [Date] {
        let hijri = Hijri.calendar
        var cursor = Hijri.shifted(now)
        var eves: [Date] = []
        var attempts = 0
        while eves.count < count, attempts < count + 3 {
            attempts += 1
            guard let raw = hijri.nextDate(after: cursor,
                    matching: DateComponents(day: 12, hour: 20), matchingPolicy: .nextTime)
            else { break }
            cursor = raw.addingTimeInterval(86400 * 3)
            if hijri.component(.month, from: raw) == 12 { continue }
            // بعكس إزاحة المطالع يقع التذكير في اليوم الذي يراه صاحبه ثاني عشرَ لا
            // في يوم الحساب الفلكيّ: من عدّل تقويمه يومًا فشبكتُه ومناسباتُه وتذكيرُه سواء.
            let eve = Hijri.unshifted(raw)
            if eve > now { eves.append(eve) }
        }
        return eves
    }

    /// تذكير العطاء: اختياريّ وصامت (بلا صوت ولا إضاءة شاشة). الجمعةُ تكرارٌ أسبوعيّ
    /// بمقعدٍ واحد لأن اختيارها ثابت؛ وسائر الأيام تُجدول يومًا يومًا لأن الباب يتبدّل،
    /// ولأربعة أيامٍ لا أكثر — فالسقف مشتركٌ مع الأذان، والخطة تتجدّد مع كل فتح.
    private static func scheduleGiving(store: AtharStore) {
        let mode = store.givingReminder
        guard mode != .off else { return }

        func quiet(title: String, body: String) -> UNMutableNotificationContent {
            let c = UNMutableNotificationContent()
            c.title = title
            c.body = body
            c.sound = nil
            c.interruptionLevel = .passive
            return c
        }

        var friday = DateComponents()
        friday.weekday = 6
        friday.hour = GivingReminder.hour
        friday.minute = 0
        collect(UNNotificationRequest(
            identifier: "\(givingPrefix)friday",
            content: quiet(title: loc("صدقة الجمعة"), body: loc("تصدّق اليوم ولو بالقليل عبر منصة إحسان.")),
            trigger: UNCalendarNotificationTrigger(dateMatching: friday, repeats: true)))

        guard mode == .daily else { return }
        let cal = Calendar.current
        var scheduled = 0
        for offset in 0..<7 where scheduled < 4 {
            guard let day = cal.date(byAdding: .day, value: offset, to: planningDate),
                  !Giving.isFriday(day, calendar: cal),
                  let at = cal.date(bySettingHour: GivingReminder.hour, minute: 0, second: 0, of: day),
                  at > planningDate
            else { continue }
            let door = Giving.pick(on: day, calendar: cal)
            let body = door.service.map { loc("اليوم: %1$@، عبر «%2$@» في منصة إحسان.", door.title, $0) }
                ?? loc("اليوم: %1$@، عبر منصة إحسان.", door.title)
            var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: at)
            comps.calendar = cal   // كما في pinned: المكوّنات تُطابَق بتقويم استخراجها
            collect(UNNotificationRequest(
                identifier: "\(givingPrefix)day.\(offset)",
                content: quiet(title: loc("اختيار أثر للعطاء"), body: body),
                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            scheduled += 1
        }
    }

    /// وضع رمضان. ثلاثة أصناف، والمتون كلامُنا لا أدعية:
    /// - «رمضان مبارك» مرّةً واحدة صباحَ الأول من رمضان القادم إن وقع في أفق الجدولة —
    ///   ولو كان الوضع مطفأً (هو دعوةٌ إليه)، صامتًا بلا صوت. لا يُجدوَل لمن فعّل الوضع
    ///   أو ردّ العرض لسنته.
    /// - السحور قبل الفجر بما اختاره صاحبه، والإفطار عند المغرب — أيامَ رمضان وحدها
    ///   وما دام الوضع مفعّلًا.
    private static func scheduleRamadan(store: AtharStore) {
        let cal = placeCalendar(store)
        let horizon = planningDate.addingTimeInterval(Double(athanHorizonDays) * 86400)
        let year = store.ramadanModeYear

        if !store.ramadanMode, store.ramadanOfferedYear != year {
            let first = store.ramadanStart
            if let at = RamadanMode.offerTime(firstDay: first, fajr: store.prayerTimes(for: first)?[.fajr], calendar: cal),
               at > planningDate, at <= horizon {
                let c = UNMutableNotificationContent()
                c.title = loc("رمضان مبارك")
                c.body = loc("فعّل وضع رمضان")
                c.sound = nil
                c.interruptionLevel = .passive
                collect(UNNotificationRequest(identifier: "\(ramadanPrefix)offer.\(year)", content: c,
                    trigger: UNCalendarNotificationTrigger(dateMatching: pinned(at, cal), repeats: false)))
            }
        }

        guard store.ramadanMode else { return }
        let minutes = store.ramadanSuhoorMinutes
        for offset in 0..<athanHorizonDays {
            guard let day = cal.date(byAdding: .day, value: offset, to: planningDate),
                  store.isRamadanDay(day), let times = store.prayerTimes(for: day) else { continue }
            if let fajr = times[.fajr] {
                let at = RamadanMode.suhoorTime(fajr: fajr, minutes: minutes)
                if at > planningDate {
                    let c = UNMutableNotificationContent()
                    c.title = loc("السحور")
                    c.body = loc("يؤذّن الفجر بعد %1$@ دقيقة", minutes.counterText)
                    c.sound = .default
                    collect(UNNotificationRequest(identifier: "\(ramadanPrefix)suhoor.\(offset)", content: c,
                        trigger: UNCalendarNotificationTrigger(dateMatching: pinned(at, cal), repeats: false)))
                }
            }
            if store.ramadanIftar, let maghrib = times[.maghrib], maghrib > planningDate {
                let c = UNMutableNotificationContent()
                c.title = loc("الإفطار")
                c.body = loc("حان وقت الإفطار")
                c.sound = .default
                collect(UNNotificationRequest(identifier: "\(ramadanPrefix)iftar.\(offset)", content: c,
                    trigger: UNCalendarNotificationTrigger(dateMatching: pinned(maghrib, cal), repeats: false)))
            }
        }
    }

    /// جميع نقاط التغيير تمر بخطة واحدة حتى لا تتنافس مجموعات التنبيهات على سقف النظام.
    static func rescheduleAll(store: AtharStore) async {
        if scheduling { scheduleAgain = true; return }
        scheduling = true
        defer { scheduling = false }
        repeat {
            scheduleAgain = false
            let center = UNUserNotificationCenter.current()
            let previous = await center.pendingNotificationRequests()
            // ما لا نكنسه يبقى شاغلًا مقعده من السقف، فيُطرح من الميزانية قبل التخطيط
            // لا بعده. ولا ينزل المطروح عن المقاعد المحجوزة مهما كان الباقي قليلًا.
            //
            // البرهان: بعد الكنس لا يبقى إلا `retained`، ونضيف `budget` على الأكثر،
            // فالمجموع = retained.count + 64 − max(reservedSlots, retained.count) ≤ 64.
            // ولو أجّل المستخدم فرائضه الخمس وجرّب تنبيهًا بعد فراغنا، لم يُنشئ أكثر
            // من ستّة، وهي المقاعد المحجوزة نفسها — فلا يتجاوز المجموع السقف أبدًا.
            let retained = previous.filter { !isSweptOnReschedule($0.identifier) }
            let requests = makePlan(store: store, budget: systemLimit - max(reservedSlots, retained.count))
            // تأجيل المستخدم يُستثنى من الكنس: عمره عشر دقائق ويسقط بنفسه، ومحوُه
            // لمجرّد أن التطبيق فُتح يُضيع ما طلبه بيده قبل أن يبلغه.
            //
            // ولا يُمحى إلا ما خرج من الخطة. كان يُمحى كلُّ شيء ثم يُضاف من جديد، فلو
            // أُغلق التطبيق أو انقضت مهلة الخلفية بين المحو والإضافة بقي صاحبه بلا
            // أذان حتى يفتحه — وهذا عين «يختفي الأذان أحيانًا». الآن ما بقي معرّفُه
            // في الخطة يُستبدل في مكانه (الإضافة بالمعرّف نفسه استبدال)، فلا تمرّ
            // لحظةٌ والنظامُ خالٍ من النداء.
            center.removePendingNotificationRequests(
                withIdentifiers: staleIdentifiers(pending: previous.map(\.identifier),
                                                  planned: requests.map(\.identifier)))
            var failures = 0
            for request in requests {
                do { try await center.add(request) }
                catch { failures += 1 }
            }
            // التغطية تُقرأ مما ثبت في النظام لا مما أرسلناه: الفرق بينهما هو
            // بعينه ما تبحث عنه صفحة الجاهزية.
            let saved = await center.pendingNotificationRequests()
            let lastPrayer = saved.filter { isPrayerAlert($0) }.compactMap { fireDate($0) }.max()
            if let lastPrayer { store.defaults.set(lastPrayer, forKey: coverageKey) }
            else { store.defaults.removeObject(forKey: coverageKey) }
            store.defaults.set(Date(), forKey: lastRefreshKey)
            store.defaults.set(failures, forKey: failuresKey)
            store.objectWillChange.send()
        } while scheduleAgain
    }

    /// ما يُمحى قبل الإضافة: ما كان لنا وخرج من الخطة الجديدة — لا ما سيُستبدل.
    static func staleIdentifiers(pending: [String], planned: [String]) -> [String] {
        let fresh = Set(planned)
        return pending.filter { isSweptOnReschedule($0) && !fresh.contains($0) }
    }

    /// ما تمحوه إعادة الجدولة: خطّتنا وحدها. يبقى خارجها تأجيلُ المستخدم وتنبيهُ
    /// التجربة وما ليس لنا أصلًا — مصدرٌ واحد للقاعدة كي لا يفترق الكنسُ عن الحساب.
    private static func isSweptOnReschedule(_ identifier: String) -> Bool {
        identifier.hasPrefix("athar.")
            && !identifier.hasPrefix(NotificationDelegate.snoozePrefix)
            && identifier != testId
            && identifier != UpdateCheck.notificationID
    }

    /// خطة واحدة لكل العائلات، مقصوصة على `budget` — وهو عدد ما سيُضاف فعلًا،
    /// تذكيرُ التغطية داخله لا فوقه. وبلا ميزانيةٍ مذكورة تُؤخذ ميزانية المخطّط.
    static func makePlan(store: AtharStore, now: Date = Date(), budget: Int? = nil) -> [UNNotificationRequest] {
        planningDate = now
        planned = []
        scheduleAdhkar(store: store)
        scheduleAthan(store: store)
        scheduleWird(store: store)
        scheduleKhatmah(store: store)
        scheduleIstighfar(store: store)
        scheduleQiyam(store: store)
        scheduleSunan(store: store)
        scheduleGiving(store: store)
        scheduleHadith(store: store)
        scheduleRamadan(store: store)
        let chronological = planned.sorted {
            (fireDate($0) ?? .distantFuture) < (fireDate($1) ?? .distantFuture)
        }
        planned = []

        let allowed = max(0, min(plannerBudget, budget ?? plannerBudget))
        let athans = chronological.filter(isPrayerAlert)
        // مقعدٌ يُقتطع أوّلًا لتذكير التغطية: بلا نداءٍ يسبق انقطاع الأذان لا يدري
        // صاحبه أن التنبيهات سكتت. ولا يُقتطع حين لا أذان أصلًا فلا تذكير حينها.
        let coverageSlot = athans.isEmpty ? 0 : 2
        let room = max(0, allowed - coverageSlot)
        // الأذان أوّلًا: أقرب خمسة وعشرين نداءً (خمسة أيام) تُحجز قبل أن تأخذ الأذكارُ
        // والورد والختمة والاستغفار نصيبها — فعائلةٌ تتكاثر لا تُجوّع الفريضة.
        let prayers = athans.prefix(min(25, room))
        // ثمّ رمضان: سحورُ أسبوعٍ وإفطارُه (أربعة عشر مقعدًا على الأكثر) قبل الأذكار والعطاء —
        // من فعّل الوضع لا يفوته سحورٌ لأنّ تذكيرًا آخر سبقه إلى المقعد. وما بعد الأسبوع ينافس الباقي.
        let ramadan = chronological.filter { $0.identifier.hasPrefix(ramadanPrefix) }
            .prefix(min(14, room - prayers.count))
        let taken = Set(prayers.map(\.identifier) + ramadan.map(\.identifier))
        // والبقية بالأقرب موعدًا: ما يصل اليوم أولى بالمقعد ممّا يصل بعد أسبوع.
        let others = chronological.filter { !taken.contains($0.identifier) }
            .prefix(room - prayers.count - ramadan.count)
        var result = Array(prayers) + Array(ramadan) + Array(others)
        // ما ضاق عنه السقف كان يُرمى صامتًا، فيظنّ صاحبُه أنّ تذكيراته كلّها قائمة —
        // والأبعدُ موعدًا أوّلُ من يسقط دائمًا (الأيام البيض، ثم الجمعة والصيام).
        // فيُعدّ ويُكتب ليُقرأ في «جاهزية التنبيهات».
        //
        // والعدّ لما كان سيصل في أسبوعه وحده: أذانُ اليوم العاشر الذي لم يسعه السقف
        // ليس «ساقطًا» — هو أفقٌ يُمدّ حين يتّسع، ويُجدوَل حين يقترب.
        let kept = Set(result.map(\.identifier))
        let weekEnd = planningDate.addingTimeInterval(7 * 86400)
        let droppedThisWeek = chronological.filter {
            !kept.contains($0.identifier) && (fireDate($0) ?? .distantFuture) <= weekEnd
        }.count
        store.defaults.set(droppedThisWeek, forKey: droppedKey)
        // تذكير واضح قبل نهاية التغطية: التجديد الخلفي يسدّ الثغرة غالبًا، لكن النظام
        // لا يعد به — فيبقى النداء اليدويّ آخر ضمانة قبل أن ينقطع الأذان.
        // آخرُ أذانٍ في الخطة كلّها لا آخرُ المحجوز: ما اتّسع له السقف بعد الخمسة
        // الأيام أذانٌ قائم، والتذكير قبله بيومين يوهم بانقطاعٍ لم يقع.
        if let last = result.filter(isPrayerAlert).compactMap(fireDate).max() {
            let fire = max(planningDate.addingTimeInterval(60), last.addingTimeInterval(-6 * 3600))
            let content = UNMutableNotificationContent()
            content.title = loc("جدّد تنبيهات الصلاة")
            content.body = loc("افتح أثر لتحديث مواقيت الأيام القادمة واستمرار التنبيهات.")
            content.sound = .default
            result.append(UNNotificationRequest(identifier: coverageId, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: pinned(fire, placeCalendar(store)), repeats: false)))
            // ونداءٌ ثانٍ بعد أن يسكت الأذان فعلًا: من فاته الأول لا يعلم أنّ النداء
            // توقّف — يظنّه عطلًا في التطبيق. مرّةٌ واحدة لا تتكرّر.
            let after = UNMutableNotificationContent()
            after.title = loc("توقّفت تنبيهات الصلاة")
            after.body = loc("لم يُفتح أثر منذ أيام فتوقّف الأذان. افتحه مرة واحدة ليعود.")
            after.sound = .default
            result.append(UNNotificationRequest(identifier: coverageId + ".after", content: after,
                trigger: UNCalendarNotificationTrigger(
                    dateMatching: pinned(last.addingTimeInterval(18 * 3600), placeCalendar(store)), repeats: false)))
        }
        // العدد لا يتجاوز الميزانية: (prayers + others) ≤ room، والتغطية مقعدها محجوز.
        return result
    }

    // MARK: - تنبيه التجربة

    /// تنبيه واحد بعد ثوانٍ ليطمئنّ صاحبه بأذنه لا بوعدٍ مكتوب. يحمل صوت الأذان
    /// المختار حين يكون الأذان مفعّلًا — فتجربةٌ تمرّ في غير طريق الأذان لا تثبت شيئًا.
    /// ويُعلن أنه تجربة في متنه كي لا يُحسب نداءَ وقتٍ لم يدخل.
    @discardableResult
    static func sendTestNotification(store: AtharStore) async -> Bool {
        let content = UNMutableNotificationContent()
        content.title = loc("تنبيه تجربة")
        content.body = loc("هذا تنبيه تجريبي من أثر وليس وقت صلاة. وصوله يعني أن التنبيهات تعمل.")
        content.sound = store.athanAlerts ? athanSound(store) : .default
        // التجربة تصل كما يصل الأذان نفسه، فيرى صاحبها ما سيراه فعلًا لا نموذجًا منه.
        content.interruptionLevel = store.athanBreaksFocus ? .timeSensitive : .active
        let request = UNNotificationRequest(
            identifier: testId,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
        do { try await UNUserNotificationCenter.current().add(request); return true }
        catch { return false }
    }

    /// عدد ما هو معلّق الآن في النظام — تقرؤه صفحة الجاهزية لتقيسه بالسقف.
    static func pendingCount() async -> Int {
        await UNUserNotificationCenter.current().pendingNotificationRequests().count
    }

    private static func fireDate(_ request: UNNotificationRequest) -> Date? {
        (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
    }

    private static func isPrayerAlert(_ request: UNNotificationRequest) -> Bool {
        request.identifier.hasPrefix(athanPrefix) && !request.identifier.hasPrefix(athanPrefix + "pre.") && !request.identifier.hasPrefix(athanPrefix + "iq.")
    }

    private static func collect(_ request: UNNotificationRequest) { planned.append(request) }

    // MARK: - مراقبة تبدّل المكان

    /// بصمة المكان: ما تتغيّر به المواقيت وحده — لا اسم المدينة ولا شيء من الزينة.
    private struct Place: Equatable {
        let lat: Double, lon: Double
        let zone: String
        let device: Bool
    }

    private static var placeWatcher: NSObjectProtocol?
    private static var placeWatchTask: Task<Void, Never>?
    private static var lastPlace: Place?

    private static func placeFingerprint(_ store: AtharStore) -> Place {
        let c = store.coordinate
        return Place(lat: c.latitude, lon: c.longitude,
                     zone: store.placeTimeZone.identifier, device: store.usesDeviceLocation)
    }

    /// نقطة اختناق واحدة لتبدّل المكان. `setCity` و`setDeviceLocation` وشريط المسافر
    /// وقائمة المدن كلّها تكتب في التفضيلات المشتركة ولا يُعيد أكثرها الجدولة، فكان
    /// الأذان يظلّ ينادي بتوقيت المدينة السابقة حتى يفتح المستخدم شاشةً تُجدول من نفسها.
    /// و`AtharStore` في Shared تُبنى للودجة والساعة أيضًا فلا تعرف المُجدوِل ولا تستدعيه —
    /// فنُنصت هنا لكتابتها بدل نثر النداءات في كل شاشة تلمس الموقع.
    static func startWatchingPlace(store: AtharStore) {
        guard placeWatcher == nil else { return }
        lastPlace = placeFingerprint(store)
        placeWatcher = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: store.defaults, queue: .main
        ) { _ in
            Task { @MainActor in placeDidChange(store: store) }
        }
    }

    private static func placeDidChange(store: AtharStore) {
        let now = placeFingerprint(store)
        // الإشعار يصل مع كل كتابة (وعدّاد المسبحة يكتب مع كل ضغطة)، فالمقارنة أوّلًا.
        guard now != lastPlace else { return }
        lastPlace = now
        placeWatchTask?.cancel()
        placeWatchTask = Task { @MainActor in
            // `setCity` تكتب ستّ قيم متتابعة؛ ننتظر لحظةً كي تستقرّ فتُبنى خطة واحدة.
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await rescheduleAll(store: store)
            // والنشاط الحيّ يتبع المكان كما تتبعه التنبيهات: كان العدّاد على شاشة القفل
            // والجزيرة يبقى على مواقيت المدينة السابقة — الرياض ومالكها في عسير —
            // حتى يُغلق التطبيق ويُفتح، لأنّ المزامنة لم تكن إلا عند تنشيط المشهد.
            if store.liveActivityEnabled { LiveActivityManager.sync(store: store) } else { LiveActivityManager.endAll() }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func reschedule(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleAthan(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleHadith(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleWird(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleKhatmah(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleIstighfar(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleQiyam(store: AtharStore) async { await rescheduleAll(store: store) }
    static func rescheduleSunan(store: AtharStore) async { await rescheduleAll(store: store) }


    /// موعدٌ كاملًا: يومه وساعته بأرقام لاتينية. تقرؤه صفحة الجاهزية وصفُّها في
    /// الإعدادات. المنطقة تُمرَّر ولا تُفترض: نهاية التغطية موقّتة بمنطقة المكان
    /// المحسوبة به المواقيت، وآخرُ تجديدٍ حدثٌ وقع بساعة الجهاز — وخلطهما يكذب على
    /// المسافر مرّتين. والتقويم ميلاديّ صراحةً وإلا حلّه إقليم «ar_SA» هجريًّا.
    static func momentText(_ date: Date, timeZone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = timeZone
        f.dateFormat = "EEEE d MMMM · h:mm a"
        return f.string(from: date)
    }

    /// وقت الأذان بأرقام لاتينية في منطقة المكان المختار.
    private static func clockText(_ date: Date, store: AtharStore) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.timeZone = store.placeTimeZone
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    // MARK: - العزو

    // كل متنٍ منقول يخرج من هذا الملف يخرج بعزوه: التنبيه ورقةٌ تُقرأ في يد صاحبها
    // كبطاقة الحديث سواء، وحديثٌ بلا نسبة ليس مما نرسله. والعزو لا يُكتب هنا بحال —
    // يُقرأ بمعرّفه من الملف الذي فيه المتن، فإن صُحّح فيه صُحّح في التنبيه معه.
    // وما لا معرّف له في البيانات يبقى كما هو: عزوٌ من الذاكرة أسوأ من لا عزو.

    /// تخريج حديثٍ بمعرّفه في `hadith.json`. وحين يخلو عزو المؤلف يُعزى إلى كتابه
    /// ورقمه — وهو أضعف العزو لا عدمُه.
    private static func takhrij(_ id: String) -> String {
        guard let hadith = HadithLibrary.hadith(id: id) else { return "" }
        return hadith.source.isEmpty ? hadith.citation : hadith.source
    }

    /// مرجع ذكرٍ بمعرّفه في `adhkar.json` — تخريجه المخزون لا غير.
    private static func reference(dhikr id: String) -> String {
        AdhkarLibrary.allItems.first { $0.id == id }?.reference ?? ""
    }

    /// فضيلةُ الذكر بلفظها المخزَّن وعزوِها معًا. وإن غاب الذكرُ عن الحزمة خرج
    /// نصٌّ فارغ — فيسقط التنبيهُ إلى عنوانه وحده ولا يُخترع له متن.
    private static func virtueCited(dhikr id: String) -> String {
        guard let item = AdhkarLibrary.allItems.first(where: { $0.id == id }),
              item.hasVirtue else { return "" }
        return cited(item.virtue, item.reference)
    }

    /// موضع الآية: «البقرة: 152» — اسم السورة من المصحف المضمَّن، ورقمها بأرقام
    /// غربية كسائر أرقام الواجهة.
    private static func reference(surah: Int, ayah: Int) -> String {
        guard let name = Quran.surah(surah)?.name else { return "" }
        return "\(name): \(ayah.counterText)"
    }

    /// متنٌ منقول تتلوه نسبتُه بين قوسين (Attribution)، كما يجري عليه متن الأذان. والنسبة
    /// تلي المتن مباشرةً لا ذيلَ الجملة: سطر التنبيه يُقصّ من آخره، فلو تأخّرت
    /// لكانت أوّل ما يسقط. وإن غاب المصدر عن الحزمة خرج المتن وحده — ولا يُخترع له عزو.
    private static func cited(_ text: String, _ attribution: String) -> String {
        Attribution.cited(text, attribution)
    }

    /// متن تنبيه الأذان: آيات وأحاديث ثابتة بلفظها من المصحف المضمَّن والصحيحين
    /// (نُسخت من مصادرها لا من الذاكرة)، تتبدّل مع الأيام كي لا يُملّ التنبيه.
    /// الفجر والعصر لهما نصّاهما الخاصّان.
    static func athanBody(for prayer: Prayer, dayOffset: Int) -> String {
        let day = (Calendar.current.ordinality(of: .day, in: .era, for: planningDate) ?? 0) + dayOffset
        switch prayer {
        case .fajr:
            return day.isMultiple(of: 2)
                ? loc("«رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا» (رواه مسلم)")
                : loc("«مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ» (رواه البخاري)")
        case .asr:
            return day.isMultiple(of: 2)
                ? loc("«مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ» (رواه البخاري)")
                : loc("﴿حَٰفِظُوا۟ عَلَى ٱلصَّلَوَٰتِ وَٱلصَّلَوٰةِ ٱلْوُسْطَىٰ﴾ — البقرة: 238")
        default:
            // ﴿وَٱلصَّلَوٰةِ ٱلْوُسْطَىٰ﴾ لا تُدرج هنا: كانت في هذه الدورة فتظهر للمغرب
            // والعشاء كلَّ رابع يوم — والوسطى هي العصر عند الجمهور وبالنصّ: «شغلونا
            // عن الصلاة الوسطى صلاةِ العصر» (متفق عليه)، فهي للعصر وحده أعلاه.
            let lines = [
                loc("﴿وَأَقِمِ ٱلصَّلَوٰةَ لِذِكْرِىٓ﴾ — طه: 14"),
                loc("﴿إِنَّ ٱلصَّلَوٰةَ تَنْهَىٰ عَنِ ٱلْفَحْشَآءِ وَٱلْمُنكَرِ﴾ — العنكبوت: 45"),
                loc("«مَثَلُ الصَّلَوَاتِ الْخَمْسِ كَمَثَلِ نَهَرٍ جَارٍ غَمْرٍ عَلَى بَابِ أَحَدِكُمْ يَغْتَسِلُ مِنْهُ كُلَّ يَوْمٍ خَمْسَ مَرَّاتٍ» (رواه مسلم)"),
            ]
            return lines[day % lines.count]
        }
    }

    /// صوت تنبيه الأذان الذي اختاره المستخدم — مقطع مضمَّن ≤ 30 ث، أو نغمة النظام.
    private static func athanSound(_ store: AtharStore) -> UNNotificationSound {
        // «نغمة النظام» = النغمة الافتراضية؛ الصوت الحرج يحتاج استحقاقًا من Apple لا نملكه،
        // ومن دونه لا يفعل شيئًا سوى إيهام القارئ بأنه يخترق الصامت.
        guard let name = store.athanSound.fileName else { return .default }
        return UNNotificationSound(named: UNNotificationSoundName(name + ".caf"))
    }

    /// تذكير بساعةٍ يختارها المستخدم (الأذكار والورد والاستغفار). لا يُثبَّت على منطقة
    /// المكان قصدًا: من ضبط ورده على السابعة أرادها سابعةَ يومه أينما حلّ، لا سابعةَ
    /// المدينة التي يحسب بها المواقيت. وكذلك حديث اليوم وصيام الاثنين والخميس والأيام
    /// البيض — مواعيد يوميّة لا تعلّق لها بشمس المكان.
    private static func add(id: String, title: String, body: String, minutes: Int) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60

        let request = UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        )
        collect(request)
    }
}

// MARK: - خيارات التنبيه قبل الأذان

/// كم دقيقة تفصل الإقامةَ عن الأذان — صفر يعني لا تنبيه للإقامة. القيمة الخام
/// هي الدقائق نفسها فتُخزَّن في المتجر مباشرةً بلا جدول تحويل.
enum IqamahChoice: Int, CaseIterable, Identifiable, SettingsChoice {
    case off = 0, m5 = 5, m10 = 10, m15 = 15, m20 = 20, m25 = 25, m30 = 30
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .off: return loc("بدون")
        case .m5:  return loc("بعد 5 دقائق")
        case .m10: return loc("بعد 10 دقائق")
        case .m15: return loc("بعد 15 دقيقة")
        case .m20: return loc("بعد 20 دقيقة")
        case .m25: return loc("بعد 25 دقيقة")
        case .m30: return loc("بعد 30 دقيقة")
        }
    }
    var shortTitle: String { title }
    var detail: String { self == .off ? loc("لا تنبيه للإقامة") : loc("تنبيه بنغمة النظام بعد الأذان بهذه المدة. اضبطه حسب مسجدك.") }
    static func from(minutes: Int) -> IqamahChoice { allCases.min { abs($0.rawValue - minutes) < abs($1.rawValue - minutes) } ?? .off }
}

/// كم دقيقة يسبق تنبيهُ الاستعداد الأذانَ — صفر يعني لا تنبيه. القيمة الخام
/// هي الدقائق نفسها كذلك.
enum PreAthanChoice: Int, CaseIterable, SettingsChoice {
    case off = 0
    case m5 = 5
    case m10 = 10
    case m15 = 15
    case m20 = 20
    case m30 = 30

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .off: return loc("بدون")
        case .m5:  return loc("قبل 5 دقائق")
        case .m10: return loc("قبل 10 دقائق")
        case .m15: return loc("قبل 15 دقيقة")
        case .m20: return loc("قبل 20 دقيقة")
        case .m30: return loc("قبل 30 دقيقة")
        }
    }

    var shortTitle: String { title }

    var detail: String {
        self == .off
            ? loc("تنبيه دخول الوقت فقط")
            : loc("تنبيه هادئ بنغمة النظام قبل الأذان، لتتوضأ وتستعد")
    }

    /// يطابق الدقائق المخزَّنة بأقرب خيار، فلا تنكسر القائمة لو تغيّرت القيمة من خارجها.
    static func from(minutes: Int) -> PreAthanChoice {
        allCases.first { $0.rawValue == minutes } ?? .off
    }
}
