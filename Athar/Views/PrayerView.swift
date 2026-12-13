import SwiftUI
import WidgetKit
import CoreLocation
import MapKit

struct PrayerView: View {
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false
    @EnvironmentObject private var store: AtharStore
    @StateObject private var location: LocationProvider
    @State private var now = Date()
    /// الصلاةُ التي نقر عليها صاحبُها بعد أذانها ليرى كم مضى — لا الوقتَ وحده.
    /// من فتح الشاشة بعد العشاء يريد أن يعرف أهو في أوّل الوقت أم في آخره،
    /// و«7:57» لا تقول له ذلك، و«مضى على الأذان 13 دقيقة» تقوله.
    @State private var elapsedFor: Prayer?
    @State private var showCityPicker = false
    /// اليوم المختار في شريط الأسبوع — `nil` هو اليوم، فيتبع منتصفَ الليل إذا انقلب.
    @State private var selectedDay: Date?
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// النبضة تُبطل الشاشة كلها — البطل والقوس وقائمة المواقيت ونافذة القيام — فكانت تُعاد
    /// رسمًا ستّين مرة في الدقيقة من أجل سطرٍ واحد. العدّ التنازلي صار نصًّا يسوقه النظام
    /// بنفسه (Text(timerInterval:))، وما بقي تكفيه دقّة الدقيقة، فصارت النبضة دقيقة.
    private let ticker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    init(embedded: Bool = false, store: AtharStore) {
        self.embedded = embedded
        _location = StateObject(wrappedValue: LocationProvider(store: store))
    }

    private var times: PrayerTimes? { store.prayerTimes(for: now) }

    /// تقويمٌ ميلاديّ بمنطقة المكان: به يختار حسابُ المواقيت يومَه، فبه تُعدّ أيامُ الشريط.
    private var placeCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = store.placeTimeZone
        c.firstWeekday = 1   // الأحد، كشبكة التقويم الهجري
        return c
    }

    private var viewingToday: Bool {
        guard let d = selectedDay else { return true }
        return placeCalendar.isDate(d, inSameDayAs: now)
    }

    /// مواقيت القائمة: اليوم، أو ما اختير من الشريط.
    private var listTimes: PrayerTimes? {
        guard !viewingToday, let d = selectedDay else { return times }
        return store.prayerTimes(for: d)
    }

    /// Next prayer today, rolling over to tomorrow's Fajr after Isha.
    /// الشروق ليس صلاة فلا يُعرض هنا.
    private var upcoming: (prayer: Prayer, date: Date)? {
        if let next = times?.nextPrayer(after: now) { return next }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now),
              let t = store.prayerTimes(for: tomorrow), let fajr = t[.fajr]
        else { return nil }
        return (.fajr, fajr)
    }

    /// الصلاةُ التي في «فترة أذانها» الآن — تتصدّر الشاشةَ بدل التي بعدها.
    private var athanNow: (prayer: Prayer, date: Date)? { store.athanInProgress(at: now) }
    /// ما يتصدّر الشاشة: ما حان لتوّه، وإلا القادمة.
    private var featured: (prayer: Prayer, date: Date)? { athanNow ?? upcoming }

    /// الشاشةُ العريضة — اللوحُ، والهاتفُ المطويّ حين يُفتح. صنفُ الحجم لا
    /// اتجاهُ الشاشة: المطويُّ المفتوح قريبٌ من المربّع فلا «طوليّ» له ولا «عرضيّ».
    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        MaybeStack(embedded: embedded) {
            ZStack {
                // ورقٌ مسطّح بنقش المستخدم كسائر الشاشات — لا غسلةَ لونٍ تتبدّل مع الصلاة.
                AtharBackground()
                ScrollView {
                    VStack(spacing: 20) {
                        PrayerWeekStrip(selected: $selectedDay, now: now, calendar: placeCalendar,
                                        hapticsEnabled: store.hapticsEnabled)
                            .appearStagger(0)
                        if store.timeZoneChangePending { travelBanner }
                        PlaceMoveBanner()
                        // الصدرُ يبقى عريضًا على كل شاشة: العدّادُ والقوسُ هما ما
                        // يُنظر إليه من بعيد، وقسمتُهما عمودين تصغّرهما بلا فائدة.
                        countdownCard.appearStagger(0)
                        if wide {
                            // اللوحُ المفتوح (والمطويُّ حين يُفتح): جدولُ اليوم في
                            // عمود، وما يتفرّع عنه في الآخر — فيُرى الجدولُ كاملًا
                            // بلا تمرير، وتُرى بقيّةُ الشاشة معه في نظرةٍ واحدة.
                            HStack(alignment: .top, spacing: 18) {
                                VStack(spacing: 20) {
                                    timesList.appearStagger(2)
                                    if store.travelMode { travelCard.appearStagger(2) }
                                }
                                .frame(maxWidth: .infinity, alignment: .top)
                                VStack(spacing: 20) {
                                    qiyamCard.appearStagger(3)
                                    secondCityCard.appearStagger(4)
                                    highLatitudeNote.appearStagger(4)
                                    qiblaLink.appearStagger(5)
                                }
                                .frame(maxWidth: .infinity, alignment: .top)
                            }
                        } else {
                            timesList.appearStagger(2)
                            if store.travelMode { travelCard.appearStagger(2) }
                            qiyamCard.appearStagger(3)
                            secondCityCard.appearStagger(4)
                            highLatitudeNote.appearStagger(4)
                            qiblaLink.appearStagger(5)
                        }
                        methodNote.appearStagger(7)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 30)
                    .readableWidth(wide ? 1000 : 680)
                }
                .modifier(PaperTopEdge())
            }
            .navigationTitle(loc("الصلاة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // وضع السفر بضغطةٍ من شاشة الصلاة نفسها — كان مدفونًا في الإعدادات.
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        withAnimation(Motion.gentle) { store.travelMode.toggle() }
                        Haptics.tap(enabled: store.hapticsEnabled)
                        Task { await Reminders.rescheduleAll(store: store) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "airplane")
                                .font(.system(size: Theme.scaled(12), weight: .semibold))
                            Text(store.travelMode ? loc("مسافر") : loc("سفر"))
                                .font(Theme.display(13, weight: .medium))
                        }
                        .foregroundStyle(store.travelMode ? Theme.mark : Theme.inkSoft)
                    }
                    .tint(Theme.mark)
                    .accessibilityLabel(loc("وضع السفر"))
                    .accessibilityValue(store.travelMode ? loc("مفعّل") : loc("متوقف"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showCityPicker = true } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "location.fill")
                                .font(.system(size: Theme.scaled(11), weight: .semibold))
                            Text(store.placeName)
                                .font(Theme.display(13, weight: .medium))
                        }
                        .foregroundStyle(Theme.mark)
                    }
                    .tint(Theme.mark)
                }
            }
            .sheet(isPresented: $showCityPicker) {
                LocationPickerView(location: location)
                    .atharSheetChrome()
            }
        }
        .onReceive(ticker) { now = $0 }
        // الدقيقة لا تكفي لحظة الأذان: ننام إلى وقت الصلاة القادمة بعينه ثم نوقظ الشاشة،
        // فتنتقل إلى الصلاة التالية في حينها لا بعد دقيقةٍ من فواتها.
        .task(id: upcoming?.date) {
            guard let due = upcoming?.date else { return }
            let wait = due.timeIntervalSinceNow + 0.5
            guard wait > 0 else { return }
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            now = Date()
        }
        // وتنقضي فترةُ الأذان في لحظتها كذلك: تعود الشاشةُ إلى عدّ الصلاة التالية.
        .task(id: athanNow?.date) {
            guard let since = athanNow?.date else { return }
            let wait = since.addingTimeInterval(PrayerTimes.athanWindow).timeIntervalSinceNow + 0.5
            guard wait > 0 else { return }
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            now = Date()
        }
    }

    // MARK: Countdown

    /// الصدر بلغة الحبر: سطحٌ مسطّح بحدٍّ شعري، واسم الصلاة كبيرًا ووقتها في الطرف الآخر،
    /// والعدّ تحتهما سطرًا هادئًا، ثم «خطّ اليوم» نفسه الذي في «اليوم»: خطٌّ رفيع ما مضى
    /// منه مُحبَّر، ونقاط الصلوات عليه، وعلامة الشمس حيث «الآن». لا صبغة ولا توهّج.
    @ViewBuilder
    private var countdownCard: some View {
        if let shown = featured {
            let due = athanNow != nil
            let time = Self.time(shown.date, in: store.placeTimeZone)
            AtharCard(padding: 22, elevation: .e0, radius: Theme.Radius.xl) {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(due ? loc("حان وقتها الآن") : loc("الصلاة القادمة"))
                            .font(Theme.display(13, weight: .medium))
                            .foregroundStyle(Theme.inkSoft)
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.md) {
                            Text(shown.prayer.title)
                                .font(Theme.display(34, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Spacer(minLength: Theme.Space.sm)
                            Text(verbatim: time)
                                .font(Theme.display(22, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .monospacedDigit()
                        }
                        countdownLine(shown, due: due)
                    }
                    .accessibilityElement(children: .combine)

                    if let line = DayLine(store: store, date: now, spacing: .even) {
                        dayLine(line)
                    }
                }
            }
        } else {
            AtharCard(padding: 22, elevation: .e0) {
                Text(loc("تعذّر حساب أوقات الصلاة لهذا الموقع"))
                    .font(Theme.display(15))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    /// سطر العدّ: «بعد ٠١:٢٣» حيًّا يسوقه النظام، أو في فترة الأذان «مضى 5 دقائق · ثمّ العصر 15:20».
    @ViewBuilder
    private func countdownLine(_ shown: (prayer: Prayer, date: Date), due: Bool) -> some View {
        if due {
            HStack(spacing: 6) {
                Text(Self.elapsedText(since: shown.date, now: now))
                    .foregroundStyle(Theme.inkSoft)
                if let next = self.upcoming {
                    Text(loc("· ثمّ %1$@ %2$@", next.prayer.title, Self.time(next.date, in: store.placeTimeZone)))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
            .font(Theme.display(14))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        } else {
            HStack(spacing: 4) {
                Text(loc("بعد"))
                // العدّ يسوقه النظام في موضعه بلا إبطال شجرة العرض — نسق النشاط الحيّ نفسه
                // في AtharWidget. وأخذ min احتياطًا: «الآن» تتأخّر عن وقت الصلاة بين
                // نبضتَي الدقيقة، ومدًى مقلوب الطرفين يُسقط التطبيق.
                Text(timerInterval: min(now, shown.date)...shown.date, countsDown: true)
                    .environment(\.locale, Digits.locale)
                    .monospacedDigit()
            }
            .font(Theme.display(14))
            .foregroundStyle(Theme.inkSoft)
        }
    }

    /// «خطّ اليوم» للقراءة لا للتعليم (التعليم مكانه «اليوم» وسجلّ الصلاة): من منتصف الليل
    /// إلى منتصف ليل الغد، الصلوات الخمس على أعمدةٍ متساوية بأسمائها تحتها.
    private func dayLine(_ line: DayLine) -> some View {
        let f = line.fraction(of: now)
        let row: CGFloat = 18, s: CGFloat = 12
        return HStack(alignment: .top, spacing: 0) {
            ForEach(line.prayers) { m in
                VStack(spacing: 6) {
                    InkDot(state: dotState(m, line: line), size: 11, ink: Theme.mark, paper: Theme.surface,
                           faint: m.date <= now ? Theme.inkSoft : Theme.inkFaint)
                        .frame(height: row)
                    Text(m.prayer.title)
                        .font(Theme.display(11, weight: .medium))
                        .foregroundStyle(m.date <= now ? Theme.inkSoft : Theme.inkFaint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            ZStack {
                // لا حبر قبل أن يتجاوز الخطُّ علامةَ «الآن» المحصورة عند مبدئه: كان يبرز منها
                // طرفٌ أخضر قصير قبل الفجر يُقرأ أثرًا في الرسم لا معنى.
                GeometryReader { g in
                    InkStroke(progress: g.size.width * f < 12 ? 0 : f, weight: 1.5,
                              ink: Theme.mark, paper: Theme.hairline)
                        .frame(width: g.size.width, height: g.size.height)
                }
                GeometryReader { g in
                    InkSunMark(size: s, ink: Theme.mark, paper: Theme.surface)
                        .padding(.leading, max(0, min(g.size.width - s, g.size.width * f - s / 2)))
                        .frame(width: g.size.width, height: g.size.height, alignment: .leading)
                        .animation(reduceMotion ? nil : Motion.smooth, value: f)
                }
            }
            .frame(height: row)
        }
        .accessibilityHidden(true)
    }

    private func dotState(_ m: DayLine.Mark, line: DayLine) -> InkDot.State {
        switch store.prayerStatus(m.prayer, on: now) {
        case .onTime, .late: return .inked
        case .missed:        return .missed
        case .none:
            if m.date > now { return .upcoming }
            return line.current(at: now)?.prayer == m.prayer ? .current : .upcoming
        }
    }

    // MARK: List

    private var timesList: some View {
        // بطاقة الإعدادات الموحّدة (سطح + حدّ + ارتفاع e1) بدل سطح يدويّ بلا ارتفاع
        // كان القائمة المسطّحة الوحيدة بين بطل e2 وبطاقات e1.
        SettingsCard {
            if let times = listTimes {
                let live = viewingToday
                let ordered = times.ordered
                let nextIdx = live ? ordered.firstIndex { upcoming?.prayer == $0.prayer && $0.date > now } : nil
                ForEach(Array(ordered.enumerated()), id: \.element.prayer) { index, entry in
                    let isNext = nextIdx == index
                    prayerRow(entry, isNext: isNext, live: live)

                    // نُخفي الفاصلين الملاصقين لرقاقة الصلاة القادمة لتبدو طليقة.
                    if index < ordered.count - 1, index != nextIdx, index + 1 != nextIdx {
                        InkDivider()
                    }
                }
            }
        }
    }

    /// صفُّ صلاةٍ واحد. مفصولٌ عن القائمة لأنّ المُترجِم يعجز عن تقدير نوع
    /// القائمة كلِّها في جسمٍ واحد بعد أن صار للصفّ حالتان.
    private func prayerRow(_ entry: (prayer: Prayer, date: Date), isNext: Bool, live: Bool) -> some View {
        // يومٌ غير اليوم يُقرأ جدولًا وحسب: لا «مضى» فيه ولا قادمة.
        let entered = live && entry.prayer.isPrayer && entry.date <= now
        let open = entered && elapsedFor == entry.prayer
        return HStack(spacing: 12) {
            // رقاقةٌ ملوّنة كسائر صفوف التطبيق: لون الطابع في الوضع الموحّد، ولون وقت
            // الصلاة نفسها في «متعدّد». والشروق ليس صلاةً فتخفت رقاقته قليلًا.
            IconChip(icon: entry.prayer.icon, tint: entry.prayer.inkTint, size: .md)
                .opacity(entry.prayer.isPrayer ? 1 : 0.7)

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.prayer.title)
                    .font(Theme.display(17, weight: isNext ? .bold : .regular))
                    .foregroundStyle(entry.prayer.isPrayer ? Theme.ink : Theme.inkSoft)
                // في السفر وحده يُكتب العدد: في الحضر يعرفه كلُّ أحد، وذكرُه
                // يزحم الصفَّ بما لا يفيد. والجمعُ يُقال هنا لا في سطرٍ آخر.
                if store.travelMode, entry.prayer.isPrayer,
                   let rakaat = store.rakaatText(entry.prayer) {
                    Text(travelJoinNote(entry.prayer) ?? rakaat)
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkFaint)
                        .lineLimit(1)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            // الوقتُ في موضعه هو الذي يتبدّل — «خلّ الشكل كذا»: لا صفٌّ يُفتح ولا
            // كبسولةٌ تُضاف، بل الرقمُ نفسُه يصير «مضى 13 دقيقة» ثمّ يعود.
            if open {
                // في موضع الوقت نصٌّ مجرّد بالحبر نفسه — لا كبسولةَ ولا صبغة — يتجدّد
                // على رأس كل دقيقةٍ بالضبط. الصفُّ لا يتحرّك.
                TimelineView(.everyMinute) { ctx in
                    Text(Self.elapsedText(since: entry.date, now: ctx.date))
                        .font(.system(size: Theme.scaled(15), weight: .medium, design: Digits.design))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .transition(.opacity)
            } else {
                Text(Self.time(entry.date, in: store.placeTimeZone))
                    .font(.system(size: Theme.scaled(17), weight: isNext ? .bold : .regular, design: Digits.design))
                    .foregroundStyle(isNext ? Theme.mark : Theme.inkSoft)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
        .background {
            if isNext { nextHighlight }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard entered else { return }
            withAnimation(Motion.snappy) {
                elapsedFor = elapsedFor == entry.prayer ? nil : entry.prayer
            }
            Haptics.tap(enabled: store.hapticsEnabled)
        }
        .accessibilityAddTraits(entered ? .isButton : [])
        .accessibilityHint(entered ? loc("اضغط لمعرفة كم مضى على الأذان") : "")
        .animation(Motion.smooth, value: isNext)
    }

    /// «مضى 13 دقيقة» / «مضى ساعة و5 دقائق» — في موضع الوقت نفسِه، واسمُ الصلاة
    /// بجانبه يُغني عن «على الأذان». والعربيةُ تُفرد وتُثنّي وتجمع: «دقيقة»
    /// و«دقيقتان» و«7 دقائق» و«13 دقيقة» — فمن كتب «2 دقيقة» كتب لحنًا.
    /// والأرقامُ غربية كسائر أرقام الواجهة.
    static func elapsedText(since start: Date, now: Date) -> String {
        let total = max(0, Int(now.timeIntervalSince(start)) / 60)
        let h = total / 60, m = total % 60
        func count(_ n: Int, one: String, two: String, few: String, many: String) -> String {
            switch n {
            case 1: return one
            case 2: return two
            case 3...10: return "\(n.digits) " + few
            default: return "\(n.digits) " + many
            }
        }
        let hours = count(h, one: loc("ساعة"), two: loc("ساعتان"), few: loc("ساعات"), many: loc("ساعة"))
        let mins = count(m, one: loc("دقيقة"), two: loc("دقيقتان"), few: loc("دقائق"), many: loc("دقيقة"))
        switch (h, m) {
        case (0, 0): return loc("الآن")
        case (0, _): return loc("مضى %1$@", mins)
        case (_, 0): return loc("مضى %1$@", hours)
        default:     return loc("مضى %1$@ و%2$@", hours, mins)
        }
    }

    /// الصلاة القادمة في الجدول: صبغةٌ خفيفة جدًّا من لون العلامة وخطٌّ رفيع بلونها على
    /// الحافة البادئة — مسطّحةٌ بلا ظلّ، فتُعرف القادمة من أوّل نظرة بلون الطابع.
    @ViewBuilder
    private var nextHighlight: some View {
        Rectangle().fill(Theme.mark.opacity(0.06))
            .overlay(alignment: .leading) {
                Capsule().fill(Theme.mark).frame(width: 2.5).padding(.vertical, 12).padding(.leading, 6)
            }
    }

    // MARK: المسافر

    /// ما يُكتب تحت اسم الصلاة في السفر: «تُصلَّى مع الظهر» للمضمومة، و«الظهر
    /// والعصر جمعًا» للجامعة، وعددُ الركعات لما سواهما.
    private func travelJoinNote(_ prayer: Prayer) -> String? {
        let join = store.travelJoin
        if join.merged(into: prayer) {
            let with: Prayer = (prayer == .asr) ? .dhuhr : (prayer == .dhuhr ? .asr
                              : (prayer == .isha ? .maghrib : .isha))
            return loc("تُصلَّى مع %1$@", with.title)
        }
        if let pair = join.pair(at: prayer) {
            return loc("%1$@ و%2$@ — %3$@", pair.first.title, pair.second.title, join.title)
        }
        return nil
    }

    /// بطاقةُ السفر: تظهر ما دام الوضع مشتغلًا، تقول منذ متى ومن أين، وتُبدّل
    /// الجمع، وتُطفئ. ودليلُ القصر آيتُه تُحلّ من المصحف لا تُكتب هنا.
    private var travelCard: some View {
        AtharCard(padding: 16, elevation: .e0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    IconChip(icon: "airplane", size: .md)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc("وضع السفر"))
                            .font(Theme.display(15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(travelSinceText)
                            .font(Theme.display(11))
                            .foregroundStyle(Theme.inkFaint)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    Button {
                        withAnimation(Motion.gentle) { store.travelMode = false }
                        Haptics.tap(enabled: store.hapticsEnabled)
                        Task { await Reminders.rescheduleAll(store: store) }
                    } label: {
                        Text(loc("انتهى سفري"))
                            .font(Theme.display(12, weight: .semibold))
                            .foregroundStyle(Theme.mark)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                // كيف تصلّي: ثلاثة أسطر، كلٌّ باسمه وما يعنيه — لا مقطعٌ ثلاثيّ مبهم.
                VStack(spacing: 0) {
                    ForEach(Array(TravelJoin.allCases.enumerated()), id: \.element) { i, join in
                        if i > 0 { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
                        travelJoinRow(join)
                    }
                }
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.chipFill(Theme.mark)))

                // الآية بمرجعها — نصّها من المصحف وعزوها من اسم سورته ورقمها.
                if Quran.text(Travel.proof) != nil, Quran.surah(Travel.proof.surah) != nil {
                    VStack(alignment: .leading, spacing: 4) {
                        // بلا قوسين مزخرفين: خطّ Noto Naskh المضمَّن لا يحوي ﴿ ﴾ فتظهر
                        // نقاطًا مشوّهة (وهي القاعدة نفسها في ورقة التفسير). اللونُ
                        // وخطُّ الآية وسطرُ العزو تحتها تكفي لتمييزها آيةً.
                        AyahText(ref: Travel.proof, size: 15, scale: store.fontScale,
                                 color: Theme.ink, alignment: .leading, naskhSpacing: 6)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(Travel.proof.citation)
                            .font(Theme.display(11))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Text(Travel.disclaimer)
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func travelJoinRow(_ join: TravelJoin) -> some View {
        let on = store.travelJoin == join
        return Button {
            guard !on else { return }
            withAnimation(Motion.gentle) { store.travelJoin = join }
            Haptics.tap(enabled: store.hapticsEnabled)
            // النداء يتبع الاختيار في لحظته — لا عند الفتح التالي.
            Task { await Reminders.rescheduleAll(store: store) }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(join.title)
                        .font(Theme.display(14, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? Theme.mark : Theme.ink)
                    Text(join.detail)
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 6)
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: Theme.scaled(18)))
                    .foregroundStyle(on ? Theme.mark : Theme.inkFaint)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    /// «منذ اليوم من الرياض» / «منذ 3 أيام من الرياض» — ومن نسيه شهرًا يراه مكتوبًا.
    private var travelSinceText: String {
        let days = store.travelDays
        let since = days == 0 ? loc("منذ اليوم") : (days == 1 ? loc("منذ أمس")
                     : loc("منذ %1$@ أيام", days.counterText))
        guard let place = store.travelPlace, !place.isEmpty else { return since }
        return loc("%1$@ · من %2$@", since, place)
    }

    /// تغيّرت منطقة الجهاز الزمنية: نسأل قبل أن نبدّل المواقيت بصمت.
    private var travelBanner: some View {
        AtharCard(padding: 14, elevation: .e0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    IconChip(icon: "airplane", size: .md)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc("يبدو أنك في بلد آخر")).font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text(loc("تغيّرت المنطقة الزمنية. هل تريد تحديث موقعك لضبط المواقيت؟")).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 8) {
                    Button {
                        // اللافتة لا تُسقَط قبل أن يُعرف الجواب: كانت تختفي فورًا فيظنّ
                        // المسافر أنّ موقعه حُدِّث، والإذنُ قد يكون مرفوضًا فلا يُطلب
                        // ولا يُقال — ويضيع الطريق الوحيد الذي عُرض عليه.
                        location.request()
                        Haptics.tap(enabled: store.hapticsEnabled)
                    } label: {
                        Text(loc("حدّث موقعي")).font(Theme.display(13, weight: .semibold)).frame(maxWidth: .infinity)
                            .softButton()
                    }
                    .pressable()
                    .disabled(location.isResolving)
                    // وبابٌ ثانٍ: من بدّل منطقته فهو مسافرٌ في الغالب، وحاجتُه إلى
                    // القصر والجمع قبل حاجته إلى ضبط دقيقتين. ولا يُشغَّل من نفسه:
                    // الضغطةُ ضغطتُه، فالتطبيق لا يحكم على أحد بأنّه مسافر.
                    Button {
                        withAnimation(Motion.gentle) {
                            store.travelMode = true
                            store.timeZoneChangePending = false
                        }
                        Haptics.tap(enabled: store.hapticsEnabled)
                        Task { await Reminders.rescheduleAll(store: store) }
                    } label: {
                        Text(loc("أنا مسافر")).font(Theme.display(13, weight: .semibold)).foregroundStyle(Theme.mark)
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        store.timeZoneChangePending = false
                    } label: {
                        Text(loc("لاحقًا")).font(Theme.display(13, weight: .semibold)).foregroundStyle(Theme.inkFaint)
                            .padding(.horizontal, 10).padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                }

                // تعذّر تحديد الموقع: يُقال ويُفتح له بابان — إعدادات الجهاز لمن رُفض
                // إذنُه، ومنتقي المدن لمن لا يريد الإذن أصلًا. وبلا هذا كان الرفض
                // يُبتلع صامتًا واللافتة تختفي كأن الموقع حُدِّث.
                if location.failed {
                    Divider().background(Theme.hairline)
                    Text(loc("تعذّر تحديد موقعك."))
                        .font(Theme.display(12)).foregroundStyle(Theme.danger)
                    HStack(spacing: 8) {
                        if location.status == .denied || location.status == .restricted {
                            Button(loc("فتح الإعدادات")) {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.mark)
                        }
                        Button(loc("اختر مدينتك")) { showCityPicker = true }
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.mark)
                    }
                }
            }
        }
        // بلغ الموقعُ مبلغَه: اللافتة تنقضي بنجاحها لا بضغطة زرّها.
        .onChange(of: store.placeName) { _, _ in store.timeZoneChangePending = false }
    }

    // MARK: مدينة ثانية

    @State private var showSecondPicker = false

    /// مواقيت مدينة أخرى للمسافر أو لأهلٍ في بلد آخر — بتوقيت تلك المدينة، كاملةً كمواقيت
    /// مدينتك: الصلاة القادمة هناك وكم بقي عليها، ثم الجدول كلّه بالشروق، والساعة هناك وفرقها.
    private var secondCityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let city = store.secondaryCity, let t = store.secondaryPrayerTimes(for: now) {
                SectionHeader(title: loc("مدينة أخرى"),
                              action: { showSecondPicker = true }, actionTitle: loc("تغيير"))
                let zone = TimeZone(identifier: city.tz) ?? .current
                let upcoming = t.nextPrayer(after: now)
                    ?? store.secondaryPrayerTimes(for: now.addingTimeInterval(86_400))?.nextPrayer(after: now)
                AtharCard(padding: 14, elevation: .e0) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            IconChip(icon: "globe.asia.australia.fill", tint: Theme.accent(for: "sea"), size: .md)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(city.name).font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                                Text(verbatim: "\(secondClock(now, tz: city.tz)) · \(zoneGap(zone))")
                                    .font(Theme.display(11)).foregroundStyle(Theme.inkFaint).monospacedDigit()
                            }
                            Spacer()
                            Button { withAnimation(Motion.snappy) { store.secondaryCity = nil } } label: {
                                Image(systemName: "xmark").font(.system(size: Theme.scaled(13), weight: .regular)).foregroundStyle(Theme.inkFaint)
                                    .frame(width: 44, height: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(loc("إزالة المدينة الثانية"))
                        }
                        if let up = upcoming {
                            HStack(alignment: .firstTextBaseline) {
                                Text(up.prayer.title)
                                    .font(Theme.display(20, weight: .bold)).foregroundStyle(Theme.ink)
                                Spacer()
                                Text(loc("بعد %1$@", untilText(up.date)))
                                    .font(Theme.display(13, weight: .medium)).foregroundStyle(Theme.mark)
                                    .monospacedDigit()
                            }
                        }
                        VStack(spacing: 0) {
                            ForEach(Prayer.allCases) { p in
                                let isNext = upcoming?.prayer == p && Calendar.current.isDate(upcoming!.date, inSameDayAs: t[p] ?? .distantPast)
                                HStack {
                                    Text(p.title)
                                        .font(Theme.display(14, weight: isNext ? .semibold : .regular))
                                        .foregroundStyle(isNext ? Theme.mark : (p.isPrayer ? Theme.ink : Theme.inkSoft))
                                    Spacer()
                                    Text(t[p].map { secondClock($0, tz: city.tz) } ?? "—")
                                        .font(.system(size: Theme.scaled(14), weight: isNext ? .bold : .medium, design: Digits.design))
                                        .foregroundStyle(isNext ? Theme.mark : Theme.ink).monospacedDigit()
                                }
                                .padding(.vertical, 8)
                                if p != Prayer.allCases.last { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
                            }
                        }
                    }
                }
            } else {
                InkGroup {
                    Button { showSecondPicker = true } label: {
                        linkRow(icon: "globe.asia.australia.fill", tint: Theme.accent(for: "sea"),
                                title: loc("مدينة أخرى"))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showSecondPicker) {
            LocationPickerView(location: location, secondary: true, onPick: { store.secondaryCity = $0 })
                .atharSheetChrome()
        }
    }

    /// «تسبقك بساعتين» / «تتأخر عنك 3 ساعات» / «بتوقيتك».
    private func zoneGap(_ zone: TimeZone) -> String {
        let diff = zone.secondsFromGMT(for: now) - TimeZone.current.secondsFromGMT(for: now)
        if diff == 0 { return loc("بتوقيتك") }
        let h = abs(diff) / 3600, m = (abs(diff) % 3600) / 60
        let amount = m == 0 ? loc("%1$@ س", String(h)) : loc("%1$@:%2$@ س", String(h), String(format: "%02d", m))
        return diff > 0 ? loc("تسبقك %1$@", amount) : loc("تتأخر عنك %1$@", amount)
    }

    /// «2:05» ساعات ودقائق حتى الموعد، أو «12 د» تحت الساعة.
    private func untilText(_ date: Date) -> String {
        let mins = max(0, Int(date.timeIntervalSince(now) / 60))
        return mins < 60 ? loc("%1$@ د", String(mins)) : Digits.string("\(mins / 60):\(String(format: "%02d", mins % 60))")
    }

    private func secondClock(_ d: Date, tz: String) -> String {
        let f = DateFormatter()
        f.locale = Digits.locale
        f.timeZone = TimeZone(identifier: tz) ?? .current
        // بعلامة الفترة كبقيّة الشاشة: بطاقةٌ وُضعت لمعرفة وقت بلدٍ آخر لا تُخفي
        // نصفَ الخبر — «9:30» لا يُدرى أصباحٌ هو أم مساء.
        f.dateFormat = "h:mm a"
        return f.string(from: d)
    }

    // MARK: Extras

    /// أبوابُ ما بعد المواقيت في مجموعةٍ مسطّحة واحدة كفهرس المصحف: القبلة، والرواتب،
    /// وأذكار ما بعد الصلاة — صفوفٌ بحبرٍ رفيع وفواصل شعرية، لا بطاقاتٌ ملوّنة متفرّقة.
    private var qiblaLink: some View {
        linkGroup {
            NavigationLink { PrayerMonthView() } label: {
                linkRow(icon: "calendar", tint: Theme.accent(for: "noon"), title: loc("الجدول الشهري"))
            }
            .buttonStyle(.plain)
            linkDivider
            NavigationLink { QiblaView() } label: {
                linkRow(icon: "location.north.line", tint: Theme.accent(for: "green"),
                        title: loc("اتجاه القبلة"), subtitle: qiblaSubtitle)
            }
            .buttonStyle(.plain)
            linkDivider
            NavigationLink { SunanView() } label: {
                linkRow(icon: AppTab.sunan.icon, tint: Theme.accent(for: "dusk"), title: loc("السنن الرواتب"))
            }
            .buttonStyle(.plain)
            afterPrayerLink
        }
    }

    /// «الرياض · 244° نحو الجنوب الغربي» — بصيغة رقاقة المسافة في شاشة القبلة نفسها،
    /// لا «من الرياض» التي تقرأ الجهة موضعًا لا اتجاهًا.
    private var qiblaSubtitle: String {
        guard let b = Qibla.bearing(from: store.coordinate) else { return loc("أنت عند الكعبة") }
        return Digits.string(String(format: "%@ · %.0f° نحو %@", store.placeName, b, Qibla.compassName(for: b)))
    }

    @ViewBuilder
    private var afterPrayerLink: some View {
        if let category = AdhkarLibrary.category(id: "prayer") {
            let done = store.completedToday.contains(category.id)
            linkDivider
            NavigationLink { DhikrSessionView(category: category) } label: {
                linkRow(icon: category.icon, tint: Theme.accent(for: category.accent),
                        title: category.title, done: done)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: لبنات المجموعة

    /// المجموعة المشتركة (InkGroup): ورقٌ بحدٍّ شعري ونصف قطر الطابع — كفهرس المصحف وصفوف «الأقسام».
    private func linkGroup<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        InkGroup { content() }
    }

    /// فاصلٌ شعري يبدأ حيث يبدأ نصّ الصفّ.
    private var linkDivider: some View { InkDivider() }

    /// الصفّ المشترك (InkRow): رقاقةٌ ملوّنة وعنوانٌ ووصفه، وعلامة صحٍّ لما أُتمّ اليوم، وسهم.
    private func linkRow(icon: String, tint: Color = Theme.mark, title: String, subtitle: String? = nil,
                         done: Bool = false) -> some View {
        InkRow(icon: icon, tint: tint, title: title, subtitle: subtitle) {
            InkRowAccessoryView(accessory: .chevron, tint: tint, done: done)
        }
        .frame(minHeight: 56)
        .accessibilityValue(done ? loc("أتممتها اليوم") : "")
    }

    /// قيام الليل — ثلث الليل الآخر، وهو وقت النزول الإلهي.
    @ViewBuilder
    private var qiyamCard: some View {
        if let q = qiyamWindow {
            let inWindow = now >= q.lastThird && now < q.end
            AtharCard(padding: 16, elevation: .e0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        IconChip(icon: "moon.fill", tint: Theme.accent(for: "night"), size: .md)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(loc("قيام الليل"))
                                .font(Theme.display(16, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            if inWindow {
                                Text(loc("أنت في ثلث الليل الآخر"))
                                    .font(Theme.display(11))
                                    .foregroundStyle(Theme.mark)
                            }
                        }
                        Spacer()
                        if inWindow {
                            // الحاضرة الآن: حلقةُ حبرٍ بقلبٍ صغير كنقطة الصلاة الحاضرة على خطّ اليوم.
                            InkDot(state: .current, size: 10, ink: Theme.iconTint(Theme.accent(for: "night")))
                        }
                    }

                    HStack(spacing: 0) {
                        qiyamSlot(loc("منتصف الليل"), q.midnight)
                        Rectangle().fill(Theme.hairline).frame(width: 1, height: 30)
                        qiyamSlot(loc("الثلث الآخر"), q.lastThird)
                        Rectangle().fill(Theme.hairline).frame(width: 1, height: 30)
                        qiyamSlot(loc("ينتهي بالفجر"), q.end)
                    }

                }
            }
        }
    }

    private func qiyamSlot(_ label: String, _ date: Date) -> some View {
        VStack(spacing: 3) {
            Text(label).font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
            Text(Self.time(date, in: store.placeTimeZone))
                .font(.system(size: Theme.scaled(14, cap: 1.35), weight: .semibold, design: Digits.design))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    /// نافذة القيام تخصّ الليلة الجارية لا الليلة القادمة: قبل فجر اليوم نحن ما زلنا
    /// في ليلةٍ بدأت من مغرب أمس، فلو أسندناها إلى مغرب اليوم لما دخلها المستخدم أبدًا.
    private var qiyamWindow: (lastThird: Date, midnight: Date, end: Date)? {
        guard let t = times else { return nil }
        if let fajr = t[.fajr], now < fajr,
           let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now),
           let ty = store.prayerTimes(for: yesterday) {
            return ty.qiyam(tomorrowFajr: fajr)
        }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now),
              let tm = store.prayerTimes(for: tomorrow), let fajr = tm[.fajr]
        else { return nil }
        return t.qiyam(tomorrowFajr: fajr)
    }

    @ViewBuilder
    private var highLatitudeNote: some View {
        if times?.usedHighLatitudeRule == true {
            noteCard(icon: "info.circle") {
                Text(loc("في هذا الوقت من السنة لا تنزل الشمس إلى الزاوية المطلوبة في %1$@، فقُدِّر الفجر والعشاء بقاعدة سُبع الليل.", store.placeName))
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }

    /// الملاحظة تسمّي طريقة الحساب، فهي أقرب باب إلى ضبطها — ولم يكن للشاشة طريقٌ
    /// إلى إعداداتها غيره. الشاشة داخل مكدّس دائمًا (MaybeStack أو مكدّس «الأقسام»).
    private var methodNote: some View {
        linkGroup {
            NavigationLink { PrayerSettingsView() } label: {
                linkRow(icon: "slider.horizontal.3", tint: Theme.accent(for: "sand"),
                        title: loc("طريقة الحساب"), subtitle: store.calculationMethod.shortTitle)
            }
            .buttonStyle(.plain)
        }
    }

    /// بطاقة ملاحظة ثانوية: ورقٌ مسطّح بحدٍّ شعري كسائر السطوح، وأيقونةٌ بالحبر الليّن
    /// على الحافة البادئة، والنصّ محاذًى للبداية.
    private func noteCard<Content: View>(icon: String,
                                         @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconChip(icon: icon, size: .md)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(CardSurface(radius: Theme.corner, elevation: .e0))
    }

    /// Renders an instant in the chosen place's own zone, so a city picked from
    /// another country reads the way a local there would read it.
    static func time(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Digits.locale
        f.dateFormat = "h:mm a"
        f.timeZone = zone
        return f.string(from: date)
    }
}

// MARK: - Location picker

struct LocationPickerView: View {
    @EnvironmentObject private var store: AtharStore
    @ObservedObject var location: LocationProvider
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    /// حين يكون الاختيار للمدينة الثانية لا لمكان المستخدم: بلا بطاقة الموقع، والتحديد يعود عبر onPick.
    var secondary: Bool = false
    var onPick: ((City) -> Void)? = nil
    /// مدن العالم من بحث الخرائط (للمدينة الثانية): أيُّ مدينةٍ لا القائمةَ المدمجة وحدها.
    @State private var worldResults: [City] = []
    @State private var searching = false
    @State private var searchFailed = false

    private var cities: [City] {
        // بمفتاح البحث الموحّد: من كتب «الاحساء» أو «الهفوف» أو «احسا» وجدها.
        let needle = query.searchKey
        guard !needle.isEmpty else { return City.all }
        return City.all.filter {
            $0.name.searchKey.contains(needle) || $0.country.searchKey.contains(needle)
        }
    }

    /// مدن بلد واحد تحت عنوانه.
    private struct CityGroup: Identifiable {
        let country: String
        let cities: [City]
        var id: String { country }
    }

    /// المدن مجمَّعة ببلدها بترتيب ورودها: يظهر اسم البلد عنوان مجموعة مرّة واحدة
    /// بدل أن يتكرّر سطرًا فرعيًا تحت سبع مدن سعودية متتالية.
    private var groups: [CityGroup] {
        var order: [String] = [], map: [String: [City]] = [:]
        for city in cities {
            if map[city.country] == nil { order.append(city.country) }
            map[city.country, default: []].append(city)
        }
        return order.map { CityGroup(country: $0, cities: map[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            // كانت الورقة الوحيدة في التطبيق على List النظام (خلفية رمادية، خلايا بيضاء،
            // عنوان قسم نظامي)؛ صارت على ورق «أثر» وبطاقات الإعدادات كورقة اختيار القارئ.
            ZStack {
                AtharBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        if !secondary { deviceLocationCard }
                        ForEach(groups) { group in
                            VStack(spacing: 8) {
                                SettingsGroupTitle(text: group.country)
                                SettingsCard {
                                    ForEach(Array(group.cities.enumerated()), id: \.element.id) { i, city in
                                        cityRow(city)
                                        // الفاصل يبدأ حيث يبدأ النص بعد دائرة التحديد (١٧ نقطة)، لا بعد رقاقة أيقونة.
                                        if i < group.cities.count - 1 { InkDivider(inset: 46) }
                                    }
                                }
                            }
                        }

                        if secondary, !query.searchKey.isEmpty { worldSection }

                        if groups.isEmpty, !query.isEmpty, worldResults.isEmpty, !searching, !searchFailed {
                            ContentUnavailableView.search(text: query)
                                .padding(.top, 30)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                    .readableWidth(560)
                }
                .scrollIndicators(.hidden)
                .modifier(PaperTopEdge())
            }
            .searchable(text: $query, prompt: loc("ابحث عن مدينة"))
            .task(id: query) {
                guard secondary else { return }
                await searchWorld(query)
            }
            .navigationTitle(loc("الموقع"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(loc("تم")) { dismiss() }
                }
            }
            .onChange(of: store.usesDeviceLocation) { _, uses in
                if uses {
                    WidgetCenter.shared.reloadAllTimelines()
                    dismiss()
                }
            }
            // من كان على موقع الجهاز أصلًا لا يتبدّل العلَم عنده، فلا يُغلَق شيء ولا
            // يظهر أثرٌ لضغطته — فيضغط ثانيةً وثالثة وهي قد عملت. فالإغلاق يتبع
            // وصولَ اسم مكانٍ جديد أيضًا.
            .onChange(of: store.placeName) { _, _ in
                if store.usesDeviceLocation {
                    WidgetCenter.shared.reloadAllTimelines()
                    dismiss()
                }
            }
        }
    }

    /// «استخدام موقعي الحالي» بصفّ الإعدادات الموحّد، وتحته سبب التعذّر ومخرجه إن وُجد.
    private var deviceLocationCard: some View {
        SettingsCard {
            Button {
                location.request()
            } label: {
                SettingsRow(icon: "location.fill", title: loc("استخدام موقعي الحالي")) {
                    if location.isResolving {
                        ProgressView()
                    } else if store.usesDeviceLocation {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: Theme.scaled(17)))
                            .foregroundStyle(Theme.mark)
                    }
                }
            }
            .buttonStyle(.plain)

            if location.failed {
                InkDivider()
                VStack(alignment: .leading, spacing: 8) {
                    Text(loc("تعذّر تحديد الموقع. تأكد من السماح للتطبيق بالوصول للموقع، أو اختر مدينتك يدويًا."))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    // الرفض الصريح لا يُرفع إلا من إعدادات النظام، فنفتحها كما في مسار
                    // الإشعارات. (المقيَّد restricted لا يملك المستخدم تغييره، فيكفيه اختيار مدينة.)
                    if location.status == .denied {
                        Button(loc("فتح الإعدادات")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(Theme.display(13, weight: .semibold))
                        .foregroundStyle(Theme.mark)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
    }

    // MARK: البحث في مدن العالم

    /// نتائج الخرائط تحت مدن القائمة المطابقة، والبلد بجانب الاسم لأنها من بلدان شتّى.
    @ViewBuilder
    private var worldSection: some View {
        if !worldResults.isEmpty {
            SettingsCard {
                ForEach(Array(worldResults.enumerated()), id: \.element.id) { i, city in
                    cityRow(city, showsCountry: true)
                    if i < worldResults.count - 1 { InkDivider(inset: 46) }
                }
            }
        } else if searching {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        } else if searchFailed {
            Text(loc("البحث يحتاج اتصالًا"))
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
    }

    /// يبحث بعد توقّف الكتابة قليلًا؛ تُلغى المهمّة مع كل حرف جديد فلا تتراكم الطلبات.
    private func searchWorld(_ text: String) async {
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2 else {
            worldResults = []; searching = false; searchFailed = false
            return
        }
        searching = true
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        do {
            let found = try await CitySearch.cities(matching: term)
            guard !Task.isCancelled else { return }
            // ما في القائمة المدمجة يظهر فوقُ بإحداثياته المرجعية، فلا يتكرّر من الخرائط.
            let builtIn = cities
            worldResults = found.filter { r in
                !builtIn.contains { abs($0.latitude - r.latitude) < 0.3 && abs($0.longitude - r.longitude) < 0.3 }
            }
            searchFailed = false
        } catch {
            guard !Task.isCancelled else { return }
            worldResults = []
            searchFailed = !CitySearch.isNoResults(error)
        }
        searching = false
    }

    /// صفّ مدينة كصفّ القارئ: دائرة تحديد بادئة والاسم وحده — البلد عنوان مجموعته.
    private func cityRow(_ city: City, showsCountry: Bool = false) -> some View {
        let on = secondary ? store.secondaryCity?.id == city.id : (!store.usesDeviceLocation && store.cityId == city.id)
        return Button {
            if secondary {
                onPick?(city)
            } else {
                store.setCity(city)
                WidgetCenter.shared.reloadAllTimelines()
            }
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: Theme.scaled(17)))
                    // hairline يكاد يختفي على الورق الفاتح (تباين ١٫٣:١)، فتبدو
                    // صفوفُ المدن نصًّا لا خيارًا — كما عولج في سائر قوائم الاختيار.
                    .foregroundStyle(on ? Theme.mark : Theme.inkFaint)
                Text(showsCountry && !city.country.isEmpty ? "\(city.name)، \(city.country)" : city.name)
                    .font(Theme.display(15, weight: on ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 6)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - البحث عن مدينة في العالم

/// مدنُ العالم من خرائط Apple بالإحداثيات والمنطقة الزمنية والاسم العربي، للمدينة الثانية.
enum CitySearch {
    static func cities(matching term: String) async throws -> [City] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = term
        request.resultTypes = .address
        var placemarks: [(CLPlacemark, TimeZone?)] = []
        do {
            let response = try await MKLocalSearch(request: request).start()
            placemarks = response.mapItems.map { ($0.placemark, $0.timeZone) }
        } catch let error as MKError where error.code == .placemarkNotFound {
            placemarks = []
        }
        // الخرائط لا تعرف كلَّ صيغة؛ الجيوكودر بالعربية مخرجٌ ثانٍ ويعيد الاسم العربي حين يعرفه.
        if placemarks.isEmpty {
            let geo = try await CLGeocoder().geocodeAddressString(term, in: nil, preferredLocale: Locale(identifier: "ar"))
            placemarks = geo.map { ($0, $0.timeZone) }
        }
        var seen = Set<String>()
        var out: [City] = []
        for (pm, zone) in placemarks {
            guard let city = city(from: pm, zone: zone), seen.insert(city.id).inserted else { continue }
            out.append(city)
        }
        return Array(out.prefix(12))
    }

    static func isNoResults(_ error: Error) -> Bool {
        if let mk = error as? MKError, mk.code == .placemarkNotFound { return true }
        if let cl = error as? CLError, cl.code == .geocodeFoundNoResult || cl.code == .geocodeFoundPartialResult { return true }
        return false
    }

    private static func city(from pm: CLPlacemark, zone: TimeZone?) -> City? {
        guard let loc = pm.location, let tz = (zone ?? pm.timeZone)?.identifier else { return nil }
        // الشوارع والعناوين ليست مدنًا: يُؤخذ ما له بلدة أو منطقة ولا شارع فيه.
        guard pm.thoroughfare == nil,
              let raw = pm.locality ?? pm.subAdministrativeArea ?? pm.administrativeArea ?? pm.name
        else { return nil }
        let name = LocationProvider.isArabic(raw) ? raw : (WorldCitiesAr.name(forEnglish: raw) ?? raw)
        let country = pm.isoCountryCode.flatMap { Locale(identifier: "ar").localizedString(forRegionCode: $0) }
            ?? pm.country ?? ""
        let lat = (loc.coordinate.latitude * 1000).rounded() / 1000
        let lon = (loc.coordinate.longitude * 1000).rounded() / 1000
        return City(id: "geo:\(lat),\(lon)", name: name, country: country,
                    latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude, tz: tz)
    }
}

// MARK: - لون الصلاة

extension Prayer {
    /// لون رقاقة الصلاة: لون الطابع في الوضع الموحّد، ولون وقتها في «متعدّد»
    /// (الفجر والشروق بلون السَّحَر، والظهر، والعصر، والمغرب، والعشاء).
    var inkTint: Color {
        Theme.accent(for: self == .sunrise ? "dawn" : rawValue)
    }
}
