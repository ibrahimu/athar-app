import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// النشاط الحيّ للصلاة (Dynamic Island وشاشة القفل وCarPlay).
/// نوعان من الأنشطة يمرّان من هنا:
/// - **العدّ التنازلي** (قبل iOS 26، أو إن رُفضت جدولة «حان الآن»): يُطلب عند تنشيط التطبيق
///   إن كان الأذان القادم خلال نصف ساعة، ويعدّ إليه.
/// - **«حان الآن»** (iOS 26 فما فوق): يُجدوَل بالبدء المجدول ليبدأ عند الأذان نفسه — للأذان
///   القادم والذي بعده — فيظهر «حان الآن أذان المغرب · 5:12» ولو كان التطبيق مغلقًا.
/// يُزامَن عند كل عودة إلى التطبيق ومن كل موضعٍ يتبدّل فيه المكان أو الطابع. لا يرمي خطأً
/// أبدًا — تعطيل المستخدم للأنشطة أو رفض النظام (حدّ الأنشطة، أو إيقافها) يُسكَتان بصمت.
/// هدف النشر iOS 17، فلا حاجة لحراسة #available(iOS 16.2) على واجهات ActivityKit؛
/// والبدء المجدول وحده يُحرس بـ#available(iOS 26.0).
@MainActor
enum LiveActivityManager {

    /// لا يُطلب العدّ التنازلي إلا إذا كان الأذان القادم خلال هذه المهلة أو أقل: طلبه لصلاةٍ بعد
    /// خمس ساعات يُبقي عدًّا على شاشة القفل والجزيرة طوال اليوم، فيبدو للمستخدم أن
    /// التطبيق لا يهدأ. خارج النافذة تُنهى أنشطة العدّ القائمة ويُنتظر تنشيطٌ لاحق.
    /// نصف ساعة لا أكثر: النشاط لا يُنهى آليًّا بعد الأذان (انظر staleDate أدناه)، فكلّما
    /// ضاقت النافذة قلّت المدة التي قد يبقى فيها يتيمًا على شاشة القفل.
    static let requestWindow: TimeInterval = 30 * 60

    /// عمر نشاط «حان الآن» بعد الأذان: عنده يُعلَّم قديمًا فيهدأ عرضه، وعند التنشيط التالي
    /// للتطبيق يُنهى. لا واجهة في ActivityKit لإنهاءٍ مجدول بلا تطبيقٍ يعمل أو دفعٍ من خادم.
    static let arrivalLifetime: TimeInterval = 20 * 60

    /// تاريخ القِدَم (staleDate) للعدّ هو الأذان نفسه. لا يُنهي النظامُ النشاطَ عنده ولا يطويه:
    /// يعلّمه قديمًا (activityState = .stale، وisStale في الامتداد) فيعرض الامتداد
    /// «حان وقت …» بدل عدٍّ صفري وشريطٍ ممتلئ. ولا مؤقّتات خلفية عندنا، فلا يُنهى إلا عند
    /// التنشيط التالي للتطبيق (refresh يُنهي ما ليس .active) أو ببلوغ حدّ النظام.

    /// يُستدعى عند تنشيط المشهد ما دام المستخدم مفعّلًا للميزة.
    static func sync(store: AtharStore) {
        #if canImport(ActivityKit)
        observeStarts()
        Task { await refresh(store: store) }
        #endif
    }

    /// يُنهي كل الأنشطة القائمة والمجدولة — عند تعطيل الميزة من الإعدادات.
    static func endAll() {
        #if canImport(ActivityKit)
        Task { await end(Activity<NextPrayerAttributes>.activities) }
        #endif
    }

    #if canImport(ActivityKit)
    private typealias PrayerActivity = Activity<NextPrayerAttributes>

    private static func refresh(store: AtharStore) async {
        let running = PrayerActivity.activities
        let now = Date()
        guard store.liveActivityEnabled,
              ActivityAuthorizationInfo().areActivitiesEnabled,
              let up = store.upcomingPrayer(after: now)
        else {
            await end(running)
            return
        }

        let countdowns = running.filter { !$0.content.state.isArrival }
        let arrivals = running.filter { $0.content.state.isArrival }

        // «حان الآن» أوّلًا: إن جُدوِل للأذان القادم فهو يغني عن العدّ التنازلي إليه. العدّ لا يُنهى
        // إلا بتنشيط التطبيق، فلو طُلب معه لبقي قديمًا بجوار «حان الآن» للصلاة نفسها ما دام
        // التطبيق مغلقًا. ولا يُطلب العدّ إلا حيث لا بدء مجدول، أو رُفضت جدولة «حان الآن».
        var arrivalCoversUp = false
        if #available(iOS 26.0, *) {
            arrivalCoversUp = await syncArrivals(store: store, up: up, now: now, running: arrivals)
        } else {
            // لا بدء مجدول قبل iOS 26؛ وما وُجد من «حان الآن» (ترقيةٌ ثم رجوع؟) يُنهى.
            await end(arrivals)
        }

        if arrivalCoversUp {
            await end(countdowns)
        } else {
            await syncCountdown(store: store, up: up, now: now, running: countdowns)
        }
    }

    // MARK: العدّ التنازلي

    private static func syncCountdown(store: AtharStore, up: (prayer: Prayer, date: Date),
                                      now: Date, running: [PrayerActivity]) async {
        guard up.date.timeIntervalSince(now) <= requestWindow else {
            await end(running)
            return
        }

        // لحظة اليوم الآن — الاشتقاق نفسه الذي تلوّن به ويدجتات الشاشة الرئيسية خلفياتها،
        // فتتطابق شاشة القفل معها. تُحمل في الحالة لأن الامتداد لا يُعيد الرسم من تلقاء نفسه.
        let moment = AtharStyle.Moment.resolved(at: now, times: store.prayerTimes(for: now))
        let state = NextPrayerAttributes.ContentState(prayerTitle: up.prayer.title,
                                                       prayerKey: up.prayer.rawValue,
                                                       time: up.date,
                                                       place: store.placeName,
                                                       momentKey: moment.activityKey)

        // نشاطٌ قائم بالحالة نفسها يبقى كما هو (لا نعيد طلبه فيومض)، وما سواه —
        // انقضى موعده، أو تبدّل المكان أو طريقة الحساب — يُنهى فورًا.
        var kept = false
        var stale: [PrayerActivity] = []
        for activity in running {
            if !kept, activity.activityState == .active, activity.content.state == state {
                kept = true
            } else {
                stale.append(activity)
            }
        }
        await end(stale)
        guard !kept else { return }

        let content = ActivityContent(state: state, staleDate: up.date)
        do {
            _ = try Activity.request(attributes: NextPrayerAttributes(startedAt: Date()),
                                     content: content,
                                     pushType: nil)
        } catch {
            // الرفض ليس خطأً يُزعَج به المستخدم: يكفي أن يبقى التطبيق يعمل بلا نشاط.
        }
    }

    // MARK: «حان الآن» بالبدء المجدول (iOS 26)

    /// يُجدوِل الأذان القادم والذي بعده، ويُبقي ما بدأ منها حتى انقضاء عمره، ويُنهي ما سوى ذلك:
    /// كل إعادة جدولة تستبدل المجدول القديم فلا يتراكم، وتكرارُ الصلاة الواحدة يُطوى إلى نشاطٍ واحد.
    /// يُرجع هل للأذان القادم «حان الآن» قائمٌ في الخطة (أُبقي أو جُدوِل الآن).
    @available(iOS 26.0, *)
    @discardableResult
    private static func syncArrivals(store: AtharStore, up: (prayer: Prayer, date: Date),
                                     now: Date, running: [PrayerActivity]) async -> Bool {
        var wanted = [up]
        if let after = store.upcomingPrayer(after: up.date.addingTimeInterval(1)) { wanted.append(after) }
        let states = wanted.map { arrivalState(store: store, prayer: $0.prayer, date: $0.date) }

        // الصوت يُثبَّت في التنبيه وقت الجدولة ولا يظهر في الحالة، فبصمته المحفوظة جزءٌ من
        // مطابقة الخطة: إن تبدّل تنبيه الأذان أو صوته أو تخصيص صلاةٍ منذ آخر جدولة، أُنهي
        // المجدول القديم كلّه وأُعيد بالصوت الجديد، فلا يصدح «حان الآن» بصوتٍ عدل عنه المستخدم.
        let fingerprint = soundFingerprint(store: store)
        let soundUnchanged = UserDefaults.standard.string(forKey: soundFingerprintKey) == fingerprint

        // ما بدأ من «حان الآن» يبقى حتى انقضاء عمره، إلا إن بدأ بعده أذانٌ أحدث: لا يجتمع
        // في الجزيرة «حان الآن» لصلاتين.
        let newestStarted = running
            .filter { $0.activityState == .active || $0.activityState == .stale }
            .map(\.content.state.time)
            .filter { $0 <= now }
            .max()

        var keep: Set<String> = []          // مفتاح الصلاة واللحظة — واحدٌ لكلٍّ منهما
        var finished: [PrayerActivity] = []
        // ما بدأ أولًا يُقدَّم: النشاط الظاهر أولى بالبقاء من مجدولٍ مكرَّر لم يبدأ بعد.
        let ordered = running.sorted { (rank($0), $0.id) < (rank($1), $1.id) }
        for activity in ordered {
            let s = activity.content.state
            let key = arrivalKey(s)
            let started = activity.activityState == .active || activity.activityState == .stale
            let alive = s.time.addingTimeInterval(arrivalLifetime) > now
            let newest = newestStarted.map { s.time >= $0 } ?? true
            let matchesPlan = soundUnchanged && states.contains(s) && activity.activityState == .pending
            // بدأ ولم ينقضِ عمره (أذانٌ دخل قبل دقائق) أو مجدولٌ مطابقٌ للخطة يبقى — مرّةً واحدة.
            if !keep.contains(key), (started && alive && newest && s.time <= now) || matchesPlan {
                keep.insert(key)
            } else {
                finished.append(activity)
            }
        }
        await end(finished)

        var covered = keep.contains(arrivalKey(states[0]))
        for (i, state) in states.enumerated() where !keep.contains(arrivalKey(state)) {
            let ok = schedule(store: store, state: state)
            if i == 0 { covered = ok }
        }
        UserDefaults.standard.set(fingerprint, forKey: soundFingerprintKey)
        return covered
    }

    /// مفتاح بصمة الصوت التي جُدوِل بها «حان الآن» آخر مرة — في defaults التطبيق وحده،
    /// فلا شأن للامتدادات ولا للمزامنة السحابية بها.
    private static let soundFingerprintKey = "athar.liveActivity.arrivalSound"

    /// صوت كل صلاة كما سيُثبَّت في تنبيه البدء، مجموعًا في نصٍّ واحد يُقارَن.
    private static func soundFingerprint(store: AtharStore) -> String {
        Prayer.allCases.map { "\($0.rawValue)=\(soundName(store: store, prayer: $0) ?? "-")" }
            .joined(separator: ",")
    }

    @available(iOS 26.0, *)
    private static func rank(_ activity: PrayerActivity) -> Int {
        switch activity.activityState {
        case .active:  return 0
        case .stale:   return 1
        case .pending: return 2
        default:       return 3
        }
    }

    private static func arrivalKey(_ s: NextPrayerAttributes.ContentState) -> String {
        "\(s.prayerKey)@\(Int(s.time.timeIntervalSince1970))"
    }

    private static func arrivalState(store: AtharStore, prayer: Prayer, date: Date) -> NextPrayerAttributes.ContentState {
        // لوحة اللحظة عند الأذان لا الآن: نشاط المغرب المجدول ظهرًا يلبس لون الغروب.
        let moment = AtharStyle.Moment.resolved(at: date, times: store.prayerTimes(for: date))
        return NextPrayerAttributes.ContentState(prayerTitle: prayer.title,
                                                 prayerKey: prayer.rawValue,
                                                 time: date,
                                                 place: store.placeName,
                                                 momentKey: moment.activityKey,
                                                 arrival: true)
    }

    /// يُرجع هل قبل النظامُ الجدولة.
    @available(iOS 26.0, *)
    @discardableResult
    private static func schedule(store: AtharStore, state: NextPrayerAttributes.ContentState) -> Bool {
        let title = loc("حان الآن أذان %1$@", state.prayerTitle)
        let body = loc("%1$@ · %2$@", clock(state.time, store: store), state.place)
        let alert = AlertConfiguration(title: LocalizedStringResource(stringLiteral: title),
                                       body: LocalizedStringResource(stringLiteral: body),
                                       sound: alertSound(store: store, prayer: Prayer(rawValue: state.prayerKey)))
        let content = ActivityContent(state: state, staleDate: state.time.addingTimeInterval(arrivalLifetime))
        do {
            _ = try Activity.request(attributes: NextPrayerAttributes(startedAt: state.time),
                                     content: content,
                                     pushType: nil,
                                     style: .standard,
                                     alertConfiguration: alert,
                                     start: state.time)
            return true
        } catch {
            // كالعدّ: الرفض يُسكت، ويُعاد المحاولة عند التنشيط التالي.
            return false
        }
    }

    /// صوت تنبيه البدء. من أطفأ تنبيه هذه الصلاة في «تخصيص كل صلاة» لا يُنبَّه لها بصوت.
    /// وتنبيه الأذان المعتاد يحمل صوته، فإن كان مفعّلًا صمت النشاط كي لا يُسمع الأذان مرّتين.
    /// وإلا تبع اختيار المستخدم: صوت الأذان المختار، أو نغمة النظام، أو الصمت لمن جعل الصلاة
    /// صامتة. ولا «صامت» في AlertSound، فالصمت مقطعٌ فارغ مضمَّن.
    @available(iOS 26.0, *)
    private static func alertSound(store: AtharStore, prayer: Prayer?) -> AlertConfiguration.AlertSound {
        guard let name = soundName(store: store, prayer: prayer) else { return .default }
        return .named(name)
    }

    /// اسم ملف الصوت لتنبيه بدء الصلاة، أو nil لنغمة النظام. منه يُبنى التنبيه وبصمة الخطة معًا.
    private static func soundName(store: AtharStore, prayer: Prayer?) -> String? {
        let silent = "athar-silent.caf"
        guard let prayer else { return silent }
        let prefs = store.prayerPrefs(prayer)
        if !prefs.enabled { return silent }
        if store.athanAlerts { return silent }
        switch prefs.soundMode {
        case .silent: return silent
        case .system: return nil
        case .athan:
            guard let name = store.athanSound.fileName else { return nil }
            return name + ".caf"
        }
    }

    private static func clock(_ date: Date, store: AtharStore) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.dateFormat = "h:mm"
        f.timeZone = store.placeTimeZone
        return f.string(from: date)
    }

    // MARK: طيّ التكرار عند البدء

    private static var observing = false
    /// معرّفات الأنشطة المراقَبة — كي لا يُراقب نشاطٌ مرّتين إن جاء من القائمة ومن activityUpdates معًا.
    private static var watched: Set<String> = []

    /// يراقب الأنشطة ما دام التطبيق يعمل: إذا بدأ «حان الآن» طُوي ما يكرّره — نسخةٌ ثانية
    /// للصلاة نفسها (علّةٌ معروفة في البدء المجدول تُنشئ نشاطين) وما سبقه من عدٍّ أو «حان الآن»
    /// لصلاةٍ أقدم، فلا يبقى في الجزيرة وشاشة القفل إلا «حان الآن». وفي الخلفية يتولّى ذلك
    /// التنشيطُ التالي. activityUpdates لا تُبلغ إلا بما أُنشئ في هذه العملية، فالمجدول من
    /// تشغيلٍ سابق يُلتقط من القائمة القائمة أولًا.
    private static func observeStarts() {
        guard !observing else { return }
        observing = true
        guard #available(iOS 26.0, *) else { return }
        for activity in PrayerActivity.activities { watch(activity) }
        Task {
            for await activity in PrayerActivity.activityUpdates { watch(activity) }
        }
    }

    @available(iOS 26.0, *)
    private static func watch(_ activity: PrayerActivity) {
        guard watched.insert(activity.id).inserted else { return }
        Task {
            // ما بدأ قبل المراقبة لا يُبلغ عن بدئه، فيُطوى حوله الآن.
            if activity.activityState == .active, activity.content.state.isArrival {
                await collapse(around: activity)
            }
            for await state in activity.activityStateUpdates {
                if state == .active, activity.content.state.isArrival {
                    await collapse(around: activity)
                }
                if state == .ended || state == .dismissed { break }
            }
            watched.remove(activity.id)
        }
    }

    /// يُبقي نشاطًا واحدًا لصلاته: يُنهي كل نشاطٍ آخر بالصلاة واللحظة نفسيهما، عدًّا كان أو
    /// «حان الآن» مكرَّرًا، وكلَّ ما بدأ لأذانٍ أقدم (عدٌّ قديم أو «حان الآن» لصلاةٍ مضت).
    /// الباقي يُختار اختيارًا ثابتًا (أصغر معرّف بين ما بدأ) لا «الذي نادى»: إذا بدأ التوأمان
    /// معًا نادى كلٌّ منهما، ولو أبقى كلٌّ نفسه لأنهى كلٌّ منهما الآخر.
    @available(iOS 26.0, *)
    private static func collapse(around started: PrayerActivity) async {
        let key = arrivalKey(started.content.state)
        let all = PrayerActivity.activities
        let same = all.filter { arrivalKey($0.content.state) == key }
        guard let survivor = same
            .filter({ $0.content.state.isArrival && $0.activityState == .active })
            .min(by: { $0.id < $1.id })
        else { return }
        let older = all.filter { $0.content.state.time < started.content.state.time }
        await end((same + older).filter { $0.id != survivor.id })
    }
    #endif

    #if canImport(ActivityKit)
    private static func end(_ activities: [Activity<NextPrayerAttributes>]) async {
        for activity in activities {
            await activity.end(ActivityContent(state: activity.content.state, staleDate: nil),
                               dismissalPolicy: .immediate)
        }
    }
    #endif
}
