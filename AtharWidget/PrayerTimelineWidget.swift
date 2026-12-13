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
    @Environment(\.widgetFamily) private var family

    private var m: AtharStyle.Moment { entry.moment }

    var body: some View {
        if family == .systemSmall {
            BareAware(moment: m) {
                PrayerLineSmallView(entry: entry, ink: nil)
            } bare: { ink in
                PrayerLineSmallView(entry: entry, ink: ink)
            }
            .widgetURL(URL(string: "athar://open/prayer"))
        } else {
            mediumBody
        }
    }

    private var mediumBody: some View {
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

/// المربّع الصغير: الحدث القادم كبيرًا ووقته، وتحته الخطّ بنقاط الصلوات الخمس.
/// وجهٌ واحد بلونين: فوق الخلفية بألوان اللحظة، وفي CarPlay وStandBy بلا خلفية
/// بحبر النظام (GlanceInk) ليُقرأ على أي لوحة بنظرةٍ من مقعد السائق.
private struct PrayerLineSmallView: View {
    let entry: PrayerLineEntry
    /// nil = فوق الخلفية.
    let ink: GlanceInk?

    private var m: AtharStyle.Moment { entry.moment }
    private var bare: Bool { ink != nil }
    private var main: Color { ink?.ink ?? m.ink }
    private var soft: Color { ink?.soft ?? m.inkSoft }
    private var tint: Color { ink?.tint ?? m.tint }

    /// الحاضرة في فترة أذانها أولى بالذكر من القادمة.
    private var shown: (prayer: Prayer, date: Date)? { entry.due ?? entry.next }

    private func time(_ d: Date) -> String { WidgetClock.time(d, zone: entry.zone) }

    var body: some View {
        Group {
            if let up = shown {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        if entry.due != nil {
                            InkDot(state: .current, size: bare ? 11 : 8, ink: tint,
                                   paper: bare ? .clear : m.background)
                                .widgetAccentable()
                        }
                        Text(up.prayer.title)
                            .font(.system(size: bare ? 34 : 24, weight: .bold))
                            .foregroundStyle(bare ? main : tint)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Text(entry.due != nil ? loc("حان الآن · %1$@", time(up.date)) : time(up.date))
                        .font(.system(size: bare ? 22 : 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(bare ? soft : main)
                        .monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if !bare, entry.due == nil {
                        Text(up.date, style: .relative)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(soft)
                            .monospacedDigit()
                            .lineLimit(1)
                            .padding(.top, 2)
                    }
                    Spacer(minLength: 6)
                    if let line {
                        InkDayLineView(line: line, now: entry.date, states: entry.dots,
                                       ink: tint, paper: ink?.hairline ?? m.hairline,
                                       ground: bare ? .clear : m.background,
                                       faint: soft, sun: main,
                                       dot: bare ? 9 : 8, weight: bare ? 2 : 1.5)
                            .frame(height: 14)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.due != nil
                    ? loc("حان الآن وقت %1$@، %2$@", up.prayer.title, time(up.date))
                    : loc("الصلاة القادمة %1$@، الساعة %2$@", up.prayer.title, time(up.date)))
            } else if let ink {
                GlanceCard(ink: ink, icon: "moon.stars.fill", label: loc("أوقات الصلاة")) {
                    glanceHeadline(entry.place, size: 22)
                }
            } else {
                Text(loc("حدّد مدينتك في التطبيق لتظهر المواقيت"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(soft)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, WidgetClock.locale)
    }

    private var line: DayLine? {
        guard entry.prayers.count == 5 else { return nil }
        var times = Dictionary(uniqueKeysWithValues: entry.prayers.map { ($0.prayer, $0.date) })
        if let sunrise = entry.sunrise { times[.sunrise] = sunrise }
        return DayLine(times: times, zone: entry.zone, spacing: .even)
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
                           ink: m.tint, paper: m.hairline, ground: m.background,
                           faint: m.inkSoft, sun: m.ink, dot: 10)
        }
    }
}

// MARK: - Widget

struct PrayerTimelineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AtharPrayerTimelineWidget", provider: PrayerLineProvider()) { entry in
            PrayerLineWidgetView(entry: entry)
                .atharDigits()   // صيغة الأرقام المختارة في التطبيق
                .containerBackground(for: .widget) { AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.7) }
        }
        .configurationDisplayName("خطّ الصلوات")
        .description("الصلوات الخمس على خطّ اليوم، وموضعك الآن منه، وما بقي للصلاة القادمة.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
