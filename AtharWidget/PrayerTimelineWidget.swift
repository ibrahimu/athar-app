import WidgetKit
import SwiftUI

// MARK: - خطّ الصلوات
//
// الصلوات الخمس على خطٍّ أفقيّ واحد، وإبرةٌ قائمة عند «الآن» تمشي عليه، وفوقه ما بقي
// للحدث القادم — الشروق أو الصلاة. الصلوات على مسافاتٍ متساوية لا بمقياس الساعة: المغرب
// والعشاء بينهما ساعةٌ ونصف فتتراكب أسماؤهما بالمقياس الحقّ، والإبرة تمشي في كل قطعة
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
        return PrayerLineEntry(date: date,
                               prayers: ordered.filter(\.prayer.isPrayer),
                               sunrise: today?[.sunrise],
                               next: next,
                               due: store.athanInProgress(at: date),
                               place: store.placeName,
                               zone: store.placeTimeZone,
                               moment: .resolved(at: date, times: today))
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
        // الإبرة تمشي: مدخلٌ كل ربع ساعة يكفي لعينٍ تلمح الخطّ (نقطةٌ على ثلاثمئة نقطة)،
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
                    .frame(height: 30)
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

/// الخطّ نفسه: مسارٌ رفيع، وعُقد الصلوات، وعلامة الشروق، والإبرة عند الآن.
/// والإحداثيّ السينيّ من البداية (اليمين في العربية): SwiftUI يعكس المواضع مع الاتجاه.
private struct PrayerLineTrack: View {
    let entry: PrayerLineEntry

    private var m: AtharStyle.Moment { entry.moment }

    /// موضع عمود الصلاة i (مركزه) من عرض الخطّ.
    private func column(_ i: Double) -> Double { (i + 0.5) / 5 }

    /// موضع لحظةٍ على الخطّ من صفرٍ إلى واحد: قبل الفجر في الهامش الأوّل بنسبة ما مضى من
    /// الليل، وبعد العشاء في الهامش الأخير، وما بينهما في قطعته بنسبته منها.
    private func position(of date: Date) -> Double {
        let p = entry.prayers.map(\.date)
        guard p.count == 5 else { return 0 }
        // منتصف الليل بمنطقة الموقع التي حُسبت بها المواقيت، لا بمنطقة الجهاز.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = entry.zone
        if date < p[0] {
            let start = cal.startOfDay(for: p[0])
            let span = p[0].timeIntervalSince(start)
            let t = span > 0 ? date.timeIntervalSince(start) / span : 0
            return column(0) * min(1, max(0, t))
        }
        for i in 0..<4 where date < p[i + 1] {
            let t = date.timeIntervalSince(p[i]) / max(1, p[i + 1].timeIntervalSince(p[i]))
            return column(Double(i) + t)
        }
        let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: p[4])) ?? p[4].addingTimeInterval(4 * 3600)
        let t = date.timeIntervalSince(p[4]) / max(1, end.timeIntervalSince(p[4]))
        return column(4) + (1 - column(4)) * min(1, max(0, t))
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, mid = h / 2
            let now = position(of: entry.date)
            ZStack {
                // المسار: ما مضى بلون التمييز، وما بقي خطٌّ رفيع.
                Rectangle().fill(m.hairline)
                    .frame(width: w, height: 1.5)
                    .position(x: w / 2, y: mid)
                Rectangle().fill(m.tint.opacity(0.7))
                    .frame(width: max(0, w * now), height: 1.5)
                    .position(x: w * now / 2, y: mid)

                // الشروق: شرطةٌ قصيرة بلا اسم — العدّاد فوقه يسمّيه حين يقرب.
                if let sunrise = entry.sunrise {
                    Rectangle().fill(m.inkSoft)
                        .frame(width: 1.5, height: 8)
                        .position(x: w * position(of: sunrise), y: mid)
                }

                // عُقد الصلوات: ما مضى ممتلئ، والقادمة حلقة.
                ForEach(0..<entry.prayers.count, id: \.self) { i in
                    let passed = entry.prayers[i].date <= entry.date
                    Circle()
                        .fill(passed ? m.tint : m.background)
                        .overlay(Circle().strokeBorder(passed ? m.tint : m.ink.opacity(0.45), lineWidth: 1.5))
                        .frame(width: 9, height: 9)
                        .position(x: w * column(Double(i)), y: mid)
                }

                // الإبرة: خطٌّ قائم بطول الخطّ كلّه، ورأسٌ صغير فوقه.
                Rectangle().fill(m.ink)
                    .frame(width: 2, height: h)
                    .position(x: w * now, y: mid)
                Circle().fill(m.ink)
                    .frame(width: 6, height: 6)
                    .position(x: w * now, y: 3)
            }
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
