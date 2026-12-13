import WidgetKit
import SwiftUI

// MARK: - Timeline

struct PrayerEntry: TimelineEntry {
    let date: Date
    let place: String
    let zone: TimeZone
    let upcoming: (prayer: Prayer, date: Date)?
    /// الصلاةُ التي دخل وقتُها وما زالت «فترة أذانها» (PrayerTimes.athanWindow) — تُعرض هي.
    let due: (prayer: Prayer, date: Date)?
    let today: [(prayer: Prayer, date: Date)]

    /// ما يتصدّر الودجة: ما حان لتوّه، وإلا القادمة.
    var shown: (prayer: Prayer, date: Date)? { due ?? upcoming }
    var isDue: Bool { due != nil }
    let moment: AtharStyle.Moment
    /// حال نقطة كل صلاة على خطّ اليوم (WidgetInkState): مُحبَّرة متى سُجّلت صلاةً وحدها،
    /// وحلقةٌ بقلبٍ لما حان وقته، وما مضى بلا تسجيل حلقةٌ فارغة لا «فائتة».
    let dots: [Prayer: InkDot.State]
    /// سطر التاريخ تحت الصلوات في الوسطى: الهجريّ في البداية والميلاديّ في الطرف المقابل.
    let hijri: String
    let gregorian: String

    /// خطّ اليوم بمنطقة المكان — بالتوزيع المتساوي تحت أعمدة الصلوات، أو بمقياس الساعة
    /// لقوس الشمس في وجه اللمحة.
    func line(_ spacing: DayLine.Spacing) -> DayLine? {
        DayLine(times: Dictionary(today.map { ($0.prayer, $0.date) }, uniquingKeysWith: { a, _ in a }),
                zone: zone, spacing: spacing)
    }
}

struct PrayerProvider: TimelineProvider {

    private func entry(at date: Date, store: AtharStore) -> PrayerEntry {
        let today = store.prayerTimes(for: date)
        var upcoming = today?.nextPrayer(after: date)
        if upcoming == nil,
           let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: date),
           let t = store.prayerTimes(for: tomorrow), let fajr = t[.fajr] {
            upcoming = (.fajr, fajr)
        }
        let due = store.athanInProgress(at: date)
        let ordered = today?.ordered ?? []
        let prayers = ordered.filter(\.prayer.isPrayer)
        // الحاضرة: ما في فترة أذانه، وإلا آخر صلاةٍ دخل وقتها.
        let current = due?.prayer ?? prayers.last { $0.date <= date }?.prayer
        var dots: [Prayer: InkDot.State] = [:]
        for item in prayers {
            dots[item.prayer] = WidgetInkState.dot(for: item.prayer, at: item.date, now: date,
                                                   current: current, store: store)
        }
        return PrayerEntry(date: date,
                           place: store.placeName,
                           zone: store.placeTimeZone,
                           upcoming: upcoming,
                           due: due,
                           today: ordered,
                           moment: .resolved(at: date, times: today),
                           dots: dots,
                           hijri: WidgetDates.hijri(date, zone: store.placeTimeZone),
                           gregorian: WidgetDates.gregorian(date, zone: store.placeTimeZone))
    }

    func placeholder(in context: Context) -> PrayerEntry {
        entry(at: Date(), store: AtharStore.shared)
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(entry(at: Date(), store: AtharStore.shared))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        let store = AtharStore.shared
        let now = Date()
        let first = entry(at: now, store: store)

        // مدخلٌ لكل لحظةٍ تتبدّل فيها الودجة في يومٍ ونصف: دخولُ كل وقت، وانقضاءُ فترة
        // أذانه، والشروق (يبدّل لحظةَ اليوم ونقطةَ «الآن» على القوس). كان الخطُّ مدخلين
        // فقط ويُعوَّل على أن يعيد النظامُ التحميلَ عند كل صلاة — فإن أخّره (وهو يؤخّره
        // حين تُستنفد حصّةُ الودجة) بقيت على صلاةٍ فاتت وعدّادٍ يصعد بدل أن ينزل.
        // ومنتصف الليل بمنطقة المكان: عنده يتبدّل سطر التاريخ وخطّ اليوم كلّه.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = store.placeTimeZone
        var moments = Set(store.prayerTransitions(from: now, hours: 36).map { $0.addingTimeInterval(1) })
        if let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) {
            moments.insert(midnight.addingTimeInterval(1))
        }
        var entries = [first]
        for moment in moments.sorted() where moment > now {
            entries.append(entry(at: moment, store: store))
        }
        // ويُعاد البناءُ كل ستّ ساعاتٍ على الأكثر، فيبقى في الخطّ يومٌ كاملٌ دائمًا.
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
    }
}

// MARK: - Views

struct PrayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerEntry

    private func time(_ date: Date) -> String { WidgetClock.time(date, zone: entry.zone) }

    var body: some View {
        switch family {
        case .accessoryInline:
            if let due = entry.due {
                Text(verbatim: "حان وقت \(due.prayer.title)")
            } else if let up = entry.upcoming {
                Text(verbatim: "\(up.prayer.title) \(time(up.date))")
            } else {
                Text("أوقات الصلاة")
            }

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: entry.shown?.prayer.icon ?? "moon.stars.fill")
                        .font(.system(size: 12, weight: .semibold))
                    if entry.isDue {
                        Text("الآن").font(.system(size: 11, weight: .semibold))
                    } else if let up = entry.upcoming {
                        Text(up.date, style: .timer)
                            .font(.system(size: 10, weight: .medium))
                            .multilineTextAlignment(.center)
                            .monospacedDigit()
                    }
                }
                .padding(2)
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                if let up = entry.shown {
                    HStack(spacing: 4) {
                        Image(systemName: up.prayer.icon).font(.system(size: 11))
                        Text(up.prayer.title).font(.system(size: 13, weight: .semibold))
                        Spacer()
                    }
                    .widgetAccentable()
                    Text(time(up.date)).font(.system(size: 15, weight: .bold))
                    if entry.isDue {
                        Text("حان وقتها الآن")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    } else {
                        Text(up.date, style: .relative)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("أوقات الصلاة").font(.system(size: 13, weight: .semibold))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))   // عدّادات الوقت بأرقام لاتينية

        case .systemSmall:
            BareAware(moment: entry.moment) { smallCard } bare: { ink in glance(ink) }

        default: // systemMedium
            mediumCard
        }
    }

    /// وجه اللمحة في CarPlay وStandBy: قوس اليوم وعليه الشمس حيث اليوم الآن، ثم اسم
    /// الصلاة كبيرًا ووقتها — يُقرأ بنظرةٍ من مقعد السائق. بلا خلفية، بألوانه كاملةً،
    /// والقوس بلا ورقٍ تحت الشمس فيصلح على أي لوحة، فاتحةً كانت أو داكنة.
    @ViewBuilder
    private func glance(_ ink: GlanceInk) -> some View {
        if let up = entry.shown {
            VStack(alignment: .leading, spacing: 0) {
                if let line = entry.line(.clock) {
                    InkDayArc(line: line, now: entry.date, states: entry.dots,
                              focus: entry.shown?.prayer,
                              ink: ink.tint, paper: ink.hairline, sun: ink.ink,
                              weight: 2.5, sunSize: 15)
                        .frame(height: 36)
                }
                Spacer(minLength: 4)
                HStack(spacing: 8) {
                    if entry.isDue {
                        // دخل الوقت: حلقةٌ بقلبٍ قبل الاسم — المُحبَّرة للمسجَّلة وحدها.
                        InkDot(state: .current, size: 11, ink: ink.tint, paper: .clear)
                            .widgetAccentable()
                    }
                    Text(up.prayer.title)
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(ink.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                Text(entry.isDue ? loc("حان الآن · %1$@", time(up.date)) : time(up.date))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(ink.soft)
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, WidgetClock.locale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.isDue
                ? loc("حان الآن وقت %1$@، %2$@", up.prayer.title, time(up.date))
                : loc("الصلاة القادمة %1$@، الساعة %2$@", up.prayer.title, time(up.date)))
        } else {
            GlanceCard(ink: ink, icon: "moon.stars.fill", label: loc("أوقات الصلاة")) {
                glanceHeadline(entry.place, size: 22)
            }
        }
    }

    /// خطّ اليوم تحت الصلاة القادمة أو فوق أعمدة الصلوات: ما مضى منه ونقاطُ ما سُجّل
    /// بلون التمييز (لون الطابع حين يلبس الويدجت لون التطبيق) كما في التطبيق، والشمس بيضاء.
    @ViewBuilder
    private func dayLine(dot: CGFloat) -> some View {
        if let line = entry.line(.even) {
            InkDayLineView(line: line, now: entry.date, states: entry.dots,
                           ink: entry.moment.tint, paper: entry.moment.hairline,
                           ground: entry.moment.background, faint: entry.moment.inkSoft,
                           sun: entry.moment.ink, dot: dot)
        }
    }

    private var smallCard: some View {
            ZStack {
                if let up = entry.shown {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) {
                            if entry.isDue {
                                InkDot(state: .current, size: 8, ink: entry.moment.tint,
                                       paper: entry.moment.background)
                            }
                            Text(up.prayer.title)
                                .font(.system(size: 17, weight: .bold))
                        }
                        .foregroundStyle(entry.moment.ink)

                        Text(time(up.date))
                            .font(.system(size: 27, weight: .bold, design: .rounded))
                            .foregroundStyle(entry.moment.tint)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                            .padding(.top, 1)

                        if entry.isDue {
                            Text("حان وقتها الآن")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(entry.moment.inkSoft)
                        } else {
                            Text(up.date, style: .timer)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(entry.moment.inkSoft)
                                .monospacedDigit()
                        }

                        Spacer(minLength: 0)

                        dayLine(dot: 8)
                            .frame(height: 14)

                        Text(entry.place)
                            .font(.system(size: 10))
                            .foregroundStyle(entry.moment.inkSoft)
                            .lineLimit(1)
                            .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))   // عدّادات الوقت بأرقام لاتينية
    }

    /// الوسطى: الصلاة القادمة، فخطّ اليوم بنقاطه، فأعمدة الصلوات الخمس تحت نقاطها تمامًا
    /// (التوزيع المتساوي: مركز العمود i عند (i+½)/5)، فسطر التاريخ — الهجريّ في البداية
    /// والميلاديّ في الطرف المقابل. والشروق شرطةٌ على الخطّ، ووقته في ودجته.
    private var mediumCard: some View {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    if let up = entry.shown {
                        if entry.isDue {
                            InkDot(state: .current, size: 8, ink: entry.moment.tint,
                                   paper: entry.moment.background)
                        }
                        // الصفّ أعرض من الودجة على الشاشات الصغيرة، فيُضغط ما فيه: و«المغرب»
                        // كلمةٌ لا فرصةَ كسرٍ فيها فتنكسر حرفًا حرفًا، و«م»/«ص» تهبط سطرًا.
                        // فحدُّ السطر على كلٍّ منها، والأولويةُ لاسم الصلاة ووقتها.
                        Text(up.prayer.title)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(entry.moment.ink)
                            .lineLimit(1).minimumScaleFactor(0.85)
                            .layoutPriority(1)
                        Text(time(up.date))
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                            .foregroundStyle(entry.moment.tint)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .layoutPriority(1)
                        if entry.isDue {
                            Text("حان الآن")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(entry.moment.inkSoft)
                                .lineLimit(1)
                        } else {
                            Text(up.date, style: .timer)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(entry.moment.inkSoft)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Text(entry.place)
                        .font(.system(size: 11))
                        .foregroundStyle(entry.moment.inkSoft)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                dayLine(dot: 9)
                    .frame(height: 14)

                HStack(spacing: 0) {
                    ForEach(entry.today.filter(\.prayer.isPrayer), id: \.prayer) { item in
                        let isNext = entry.shown?.prayer == item.prayer
                        VStack(spacing: 2) {
                            Text(item.prayer.title)
                                .font(.system(size: 10, weight: isNext ? .bold : .regular))
                                .foregroundStyle(isNext ? entry.moment.tint : entry.moment.inkSoft)
                            Text(time(item.date))
                                .font(.system(size: 11, weight: isNext ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isNext ? entry.moment.ink : entry.moment.inkSoft)
                                .monospacedDigit()
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(loc("%1$@ %2$@", item.prayer.title, time(item.date)))
                    }
                }
                .padding(.top, 5)

                Spacer(minLength: 6)

                Rectangle().fill(entry.moment.hairline).frame(height: 1)
                HStack(spacing: 8) {
                    Text(entry.hijri)
                    Spacer(minLength: 4)
                    Text(entry.gregorian)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(entry.moment.inkSoft)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.top, 6)
                .accessibilityElement(children: .combine)
            }
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))   // عدّادات الوقت بأرقام لاتينية
    }
}

// MARK: - Widget

struct PrayerWidget: Widget {
    private let kind = "AtharPrayerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerProvider()) { entry in
            PrayerWidgetView(entry: entry)
                .containerBackground(for: .widget) { AtharStyle.Backdrop(moment: entry.moment) }
                // نقرةٌ على الودجة تُنزل صاحبها على المواقيت، لا على آخر شاشة فارقها.
                .widgetURL(URL(string: "athar://open/prayer"))
        }
        .configurationDisplayName("أوقات الصلاة")
        .description("الصلاة القادمة والوقت المتبقي لها — على الشاشة الرئيسية أو شاشة القفل.")
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryInline, .accessoryCircular, .accessoryRectangular
        ])
    }
}
