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
        return PrayerEntry(date: date,
                           place: store.placeName,
                           zone: store.placeTimeZone,
                           upcoming: upcoming,
                           due: store.athanInProgress(at: date),
                           today: today?.ordered ?? [],
                           moment: .resolved(at: date, times: today))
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
        var entries = [first]
        for moment in store.prayerTransitions(from: now, hours: 36) {
            entries.append(entry(at: moment.addingTimeInterval(1), store: store))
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

    /// وجه اللمحة في CarPlay وStandBy: اسم الصلاة، ووقتها كبيرًا، وما بقي لها.
    @ViewBuilder
    private func glance(_ ink: GlanceInk) -> some View {
        if let up = entry.shown {
            GlanceCard(ink: ink, icon: up.prayer.icon, label: up.prayer.title) {
                glanceHeadline(time(up.date), size: 36)
            } detail: {
                if entry.isDue {
                    glanceDetail(loc("حان وقتها الآن"))
                } else {
                    Text(up.date, style: .timer)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
        } else {
            GlanceCard(ink: ink, icon: "moon.stars.fill", label: loc("أوقات الصلاة")) {
                glanceHeadline(entry.place, size: 22)
            }
        }
    }

    private var smallCard: some View {
            ZStack {
                if let up = entry.shown {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 5) {
                            Image(systemName: up.prayer.icon)
                                .font(.system(size: 12, weight: .medium))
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

                        DayArc(entry: entry).frame(height: 22)

                        Text(entry.place)
                            .font(.system(size: 10))
                            .foregroundStyle(entry.moment.inkSoft)
                            .lineLimit(1)
                            .padding(.top, 5)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))   // عدّادات الوقت بأرقام لاتينية
    }

    private var mediumCard: some View {
            VStack(spacing: 9) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    if let up = entry.shown {
                        Image(systemName: up.prayer.icon)
                            .font(.system(size: 13))
                            .foregroundStyle(entry.moment.tint)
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

                DayArc(entry: entry).frame(height: 26)

                HStack(spacing: 5) {
                    ForEach(entry.today, id: \.prayer) { item in
                        let isNext = entry.shown?.prayer == item.prayer
                        VStack(spacing: 3) {
                            Text(item.prayer.title)
                                .font(.system(size: 10, weight: isNext ? .bold : .regular))
                                .foregroundStyle(isNext ? entry.moment.tint : entry.moment.inkSoft)
                                .lineLimit(1).minimumScaleFactor(0.75)
                            Text(time(item.date))
                                .font(.system(size: 11, weight: isNext ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isNext ? entry.moment.ink : entry.moment.inkSoft)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isNext ? entry.moment.tint.opacity(0.16) : .clear)
                        )
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))   // عدّادات الوقت بأرقام لاتينية
    }
}

/// قوس اليوم: خط الأوقات من الفجر إلى العشاء مع موضعك الآن عليه.
private struct DayArc: View {
    let entry: PrayerEntry

    private var fraction: Double {
        let pts = entry.today.filter(\.prayer.isPrayer)
        guard let first = pts.first?.date, let last = pts.last?.date, last > first else { return 0 }
        return min(1, max(0, entry.date.timeIntervalSince(first) / last.timeIntervalSince(first)))
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .leading) {
                Capsule().fill(entry.moment.ink.opacity(0.13)).frame(height: 3)
                Capsule().fill(entry.moment.tint.opacity(0.85))
                    .frame(width: max(3, w * fraction), height: 3)

                // نقاط الصلوات على الخط
                ForEach(Array(entry.today.filter(\.prayer.isPrayer).enumerated()), id: \.element.prayer) { i, item in
                    let pts = entry.today.filter(\.prayer.isPrayer)
                    let f = pts.count > 1 ? Double(i) / Double(pts.count - 1) : 0
                    let passed = item.date <= entry.date
                    Circle()
                        .fill(passed ? entry.moment.tint : entry.moment.ink.opacity(0.28))
                        .frame(width: 5, height: 5)
                        .position(x: w * f, y: h / 2)
                }

                // موضع الآن
                Circle()
                    .fill(entry.moment.ink)
                    .frame(width: 8, height: 8)
                    .overlay(Circle().stroke(entry.moment.tint, lineWidth: 2))
                    .position(x: w * fraction, y: h / 2)
            }
            .frame(height: h)
        }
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
