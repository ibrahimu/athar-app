import WidgetKit
import SwiftUI

// MARK: - ودجة «اليوم»
//
// اسمُ اليوم كبيرًا، وتحته التاريخان بلغة الحبر: الهجريّ بتقويم أم القرى (بتعديل المستخدم
// نفسه الذي في «التقويم») في البداية — اليمين — ثم خطٌّ رفيع من الحبر، ما مضى من اليوم
// منه مُحبَّر وما بقي باهت، ثم الميلاديّ في الطرف المقابل — اليسار. مسطّحةٌ بلا تدرّج.
// والتاريخان واسم اليوم كلّها بمنطقة المكان، فيتبدّلون معًا عند منتصف ليله.

struct DayEntry: TimelineEntry {
    let date: Date
    let weekday: String
    /// «23 جمادى الآخرة 1448 هـ» — بأرقام لاتينية.
    let hijri: String
    /// «13 ديسمبر 2026 م» — بأرقام لاتينية.
    let gregorian: String
    /// ما مضى من يوم المكان، من صفرٍ إلى واحد — مقدار الحبر على الخطّ.
    let progress: Double
    let moment: AtharStyle.Moment
}

struct DayProvider: TimelineProvider {
    private func entry(at date: Date, store: AtharStore = .shared) -> DayEntry {
        let zone = store.placeTimeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let start = cal.startOfDay(for: date)
        let end = WidgetDates.nextMidnight(after: date, zone: zone)
        let span = end.timeIntervalSince(start)
        return DayEntry(date: date,
                        weekday: WidgetDates.weekday(date, zone: zone),
                        hijri: WidgetDates.hijri(date, zone: zone),
                        gregorian: WidgetDates.gregorian(date, zone: zone),
                        progress: span > 0 ? min(1, max(0, date.timeIntervalSince(start) / span)) : 0,
                        moment: .resolved(at: date, times: store.prayerTimes(for: date)))
    }

    func placeholder(in context: Context) -> DayEntry { entry(at: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) { completion(entry(at: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        // التاريخ يتبدّل عند منتصف ليل المكان، واللوحة عند مطالع الصلوات (PaletteTimeline)،
        // والحبر على الخطّ يمشي — فمدخلٌ عند كل حدٍّ منها، وكل ساعةٍ ليومٍ كامل.
        let now = Date()
        let zone = AtharStore.shared.placeTimeZone
        let midnight = WidgetDates.nextMidnight(after: now, zone: zone)
        var dates = Set(PaletteTimeline.moments(from: now))
        dates.insert(midnight.addingTimeInterval(1))
        dates.insert(WidgetDates.nextMidnight(after: midnight.addingTimeInterval(1), zone: zone)
                        .addingTimeInterval(1))
        var hour = now.addingTimeInterval(3600)
        while hour < now.addingTimeInterval(24 * 3600) {
            dates.insert(hour)
            hour.addTimeInterval(3600)
        }
        let entries = dates.filter { $0 >= now }.sorted().map { entry(at: $0) }
        completion(Timeline(entries: entries.isEmpty ? [entry(at: now)] : entries, policy: .atEnd))
    }
}

struct DayWidgetView: View {
    let entry: DayEntry

    private var summary: String {
        loc("%1$@، %2$@، %3$@", entry.weekday, entry.hijri, entry.gregorian)
    }

    var body: some View {
        BareAware(moment: entry.moment) { card } bare: { ink in
            // وجه اللمحة في CarPlay وStandBy: كما كان — العنوان، فاسم اليوم، فالتاريخان.
            GlanceCard(ink: ink, icon: "calendar", label: loc("اليوم")) {
                glanceHeadline(entry.weekday, size: 36)
            } detail: {
                VStack(alignment: .leading, spacing: 2) {
                    glanceDetail(entry.hijri)
                    glanceDetail(entry.gregorian)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary)
        }
        .widgetURL(URL(string: "athar://open/calendar"))
    }

    private var card: some View {
        let m = entry.moment
        return VStack(alignment: .leading, spacing: 0) {
            Text(loc("اليوم"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(m.tint)
            Text(entry.weekday)
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(m.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.top, 2)

            Spacer(minLength: 6)

            // الهجريّ في البداية (اليمين).
            Text(entry.hijri)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(m.ink)
                .frame(maxWidth: .infinity, alignment: .leading)

            // خطّ اليوم رفيعًا بين التاريخين: ما مضى منه بلون التمييز، يبدأ من اليمين.
            InkStroke(progress: entry.progress, weight: 1, ink: m.tint, paper: m.hairline)
                .padding(.vertical, 7)

            // الميلاديّ في الطرف المقابل (اليسار).
            Text(entry.gregorian)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(m.inkSoft)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, WidgetClock.locale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }
}

struct DayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AtharDayWidget", provider: DayProvider()) { entry in
            DayWidgetView(entry: entry)
                .atharDigits()   // صيغة الأرقام المختارة في التطبيق
                .containerBackground(for: .widget) { AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.7) }
        }
        .configurationDisplayName("اليوم")
        .description("اسم اليوم وتاريخه بالهجري والميلادي.")
        .supportedFamilies([.systemSmall])
    }
}
