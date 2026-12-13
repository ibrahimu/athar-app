import WidgetKit
import SwiftUI

// MARK: - خطّ الصلوات
//
// الصلوات الخمس على خطٍّ أفقيّ واحد من الحبر، وعلامة الشمس ☉ عند «الآن» تمشي عليه،
// وفوقه ما بقي للحدث القادم — الشروق أو الصلاة. ونقطة الصلاة تمتلئ حبرًا متى سُجّلت.
// الصلوات على مسافاتٍ متساوية لا بمقياس الساعة: المغرب والعشاء بينهما ساعةٌ ونصف فتتراكب أسماؤهما بالمقياس الحقّ، والشمس تمشي في كل قطعة
// بنسبة ما مضى منها. والشروق علامةٌ صغيرة في قطعة الفجر–الظهر بنسبته منها.

struct PrayerLineEntry: TimelineEntry {
    let date: Date
    /// الصلوات الخمس بترتيبها (بلا الشروق).
    let prayers: [(prayer: Prayer, date: Date)]
    let sunrise: Date?
    /// الحدث القادم: صلاةٌ أو الشروق — ومن فجر الغد إن انقضى اليوم.
    let next: (prayer: Prayer, date: Date)?
    /// الصلاة التي حان وقتها وما زالت فترة أذانها.
    let due: (prayer: Prayer, date: Date)?
    let place: String
    let zone: TimeZone
    let moment: AtharStyle.Moment
    /// حال نقطة كل صلاة على الخطّ: مُحبَّرة متى سُجّلت في سجل الصلاة.
    let dots: [Prayer: InkDot.State]
}

struct PrayerLineProvider: TimelineProvider {

    /// تقويمٌ ميلاديّ بمنطقة الموقع: بها تحسب AtharStore مواقيت اليوم، فبها يُعرف أوّل
    /// اليوم وغده — لا بمنطقة الجهاز، وإلا أعاد المخزن مواقيت يومٍ آخر حين تختلف المنطقتان.
    private static func placeCalendar(_ store: AtharStore) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = store.placeTimeZone
        return cal
    }

    /// مواقيت كل يوم تُحسب مرّةً في البناء الواحد لا مع كل مدخل.
    private final class DayCache {
        private var days: [Date: PrayerTimes?] = [:]
        func times(for date: Date, store: AtharStore) -> PrayerTimes? {
            let key = PrayerLineProvider.placeCalendar(store).startOfDay(for: date)
            if let hit = days[key] { return hit }
            let t = store.prayerTimes(for: date)
            days[key] = t
            return t
        }
    }

    private func entry(at date: Date, store: AtharStore, cache: DayCache) -> PrayerLineEntry {
        let today = cache.times(for: date, store: store)
        let ordered = today?.ordered ?? []
        var next = ordered.first { $0.date > date }
        if next == nil,
           let tomorrow = Self.placeCalendar(store).date(byAdding: .day, value: 1, to: date),
           let fajr = cache.times(for: tomorrow, store: store)?[.fajr] {
            next = (.fajr, fajr)
        }
        let prayers = ordered.filter(\.prayer.isPrayer)
        // الحاضرة: ما في فترة أذانه، وإلا آخر صلاةٍ دخل وقتها.
        let current = store.athanInProgress(at: date)?.prayer ?? prayers.last { $0.date <= date }?.prayer
        var dots: [Prayer: InkDot.State] = [:]
        for item in prayers {
            dots[item.prayer] = WidgetInkState.dot(for: item.prayer, at: item.date, now: date,
                                                   current: current, store: store)
        }
        return PrayerLineEntry(date: date,
                               prayers: prayers,
                               sunrise: today?[.sunrise],
                               next: next,
                               due: store.athanInProgress(at: date),
                               place: store.placeName,
                               zone: store.placeTimeZone,
                               moment: .resolved(at: date, times: today),
                               dots: dots)
    }

    func placeholder(in context: Context) -> PrayerLineEntry {
        entry(at: Date(), store: .shared, cache: DayCache())
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerLineEntry) -> Void) {
        completion(entry(at: Date(), store: .shared, cache: DayCache()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerLineEntry>) -> Void) {
        let store = AtharStore.shared
        let cache = DayCache()
        let now = Date()
        let horizon: TimeInterval = 12 * 3600
        // الشمس تمشي: مدخلٌ كل ربع ساعة يكفي لعينٍ تلمح الخطّ (نقطةٌ على ثلاثمئة نقطة)،
        // ومعه مدخلٌ عند كل تبدّل — دخول وقت، وانقضاء فترة أذانه، والشروق — فلا يتأخّر
        // الحدث القادم عن وقته. والعدّاد نفسه يمشي من تلقائه (Text بنمط relative).
        var dates = Set<Date>([now])
        var t = now.addingTimeInterval(15 * 60)
        while t < now.addingTimeInterval(horizon) {
            dates.insert(t)
            t.addTimeInterval(15 * 60)
        }
        for change in store.prayerTransitions(from: now, hours: horizon / 3600) {
            dates.insert(change.addingTimeInterval(1))
        }
        let entries = dates.sorted().map { entry(at: $0, store: store, cache: cache) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - View

struct PrayerLineWidgetView: View {
    let entry: PrayerLineEntry

    private var m: AtharStyle.Moment { entry.moment }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 8)
            if entry.prayers.count == 5 {
                PrayerLineTrack(entry: entry)
                    .frame(height: 16)
                    .accessibilityHidden(true)
                columns
                    .padding(.top, 6)
            } else {
                Text(loc("حدّد مدينتك في التطبيق لتظهر المواقيت"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(m.inkSoft)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, WidgetClock.locale)
        .widgetURL(URL(string: "athar://open/prayer"))
    }

    /// السطر الأعلى: المكان، وما بقي للحدث القادم.
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(loc("مواقيت اليوم"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(m.tint)
                Text(entry.place)
                    .font(.system(size: 11))
                    .foregroundStyle(m.inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            countdown
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var countdown: some View {
        if let due = entry.due {
            Text(loc("حان وقت %1$@", due.prayer.title))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(m.ink)
                .lineLimit(1)
        } else if let next = entry.next {
            HStack(spacing: 4) {
                Text(loc("%1$@ بعد:", next.prayer.title))
                    .foregroundStyle(m.inkSoft)
                Text(next.date, style: .relative)
                    .foregroundStyle(m.ink)
                    .monospacedDigit()
            }
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
    }

    /// أسماء الصلوات وأوقاتها تحت عُقدها — عمودٌ لكل صلاة بعرضٍ واحد.
    private var columns: some View {
        HStack(spacing: 0) {
            ForEach(entry.prayers, id: \.prayer) { item in
                let isNext = entry.next?.prayer == item.prayer || entry.due?.prayer == item.prayer
                VStack(spacing: 2) {
                    Text(item.prayer.title)
                        .font(.system(size: 11, weight: isNext ? .bold : .medium))
                        .foregroundStyle(isNext ? m.tint : m.inkSoft)
                    Text(WidgetClock.shortTime(item.date, zone: entry.zone))
                        .font(.system(size: 14, weight: isNext ? .bold : .semibold, design: .rounded))
                        .foregroundStyle(item.date <= entry.date && !isNext ? m.inkSoft : m.ink)
                        .monospacedDigit()
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(loc("%1$@ %2$@", item.prayer.title, WidgetClock.time(item.date, zone: entry.zone)))
            }
        }
    }
}

/// الخطّ نفسه بلغة الحبر (Shared/Ink.swift): ما مضى من اليوم مُحبَّر، ونقطة كل صلاةٍ
/// بحالها — تمتلئ متى سُجّلت — وشرطة الشروق، والشمس ☉ عند الآن.
/// بالتوزيع المتساوي: الصلوات على مراكز أعمدتها تحتها، وكل لحظةٍ في قطعتها بنسبة ما مضى
/// منها، بمنطقة الموقع لا منطقة الجهاز.
private struct PrayerLineTrack: View {
    let entry: PrayerLineEntry

    private var m: AtharStyle.Moment { entry.moment }

    private var line: DayLine? {
        var times = Dictionary(uniqueKeysWithValues: entry.prayers.map { ($0.prayer, $0.date) })
        if let sunrise = entry.sunrise { times[.sunrise] = sunrise }
        return DayLine(times: times, zone: entry.zone, spacing: .even)
    }

    var body: some View {
        if let line {
            InkDayLineView(line: line, now: entry.date, states: entry.dots,
                           ink: m.ink, paper: m.hairline, ground: m.background,
                           faint: m.inkSoft, sun: m.tint, dot: 10)
        }
    }
}

// MARK: - Widget

struct PrayerTimelineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AtharPrayerTimelineWidget", provider: PrayerLineProvider()) { entry in
            PrayerLineWidgetView(entry: entry)
                .containerBackground(for: .widget) { AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.7) }
        }
        .configurationDisplayName("خطّ الصلوات")
        .description("الصلوات الخمس على خطّ اليوم، وموضعك الآن منه، وما بقي للصلاة القادمة.")
        .supportedFamilies([.systemMedium])
    }
}
