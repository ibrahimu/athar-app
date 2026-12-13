import WidgetKit
import SwiftUI

// MARK: - ودجة «اليوم»
//
// اسمُ اليوم كبيرًا، وتحته التاريخان: الهجريّ بتقويم أم القرى (بتعديل المستخدم نفسه
// الذي في «التقويم») والميلاديّ. ترتيبٌ مطبعيّ لا زخرف: عنوانٌ، وخطٌّ رفيع، وسطران.

struct DayEntry: TimelineEntry {
    let date: Date
    let weekday: String
    let hijriDay: Int
    let hijriMonth: Int
    let hijriYear: Int
    /// «13 ديسمبر 2026» — بأرقام لاتينية.
    let gregorian: String
    let moment: AtharStyle.Moment
}

struct DayProvider: TimelineProvider {
    private func entry(at date: Date) -> DayEntry {
        let c = Occasions.hijriComponents(date)
        return DayEntry(date: date,
                        weekday: WidgetClock.formatter("EEEE", zone: .current).string(from: date),
                        hijriDay: c.day, hijriMonth: c.month, hijriYear: c.year,
                        gregorian: WidgetClock.formatter("d MMMM yyyy", zone: .current).string(from: date),
                        moment: .resolved(at: date, times: AtharStore.shared.prayerTimes(for: date)))
    }

    func placeholder(in context: Context) -> DayEntry { entry(at: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) { completion(entry(at: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        // التاريخ يتبدّل عند منتصف الليل، واللوحة عند مطالع الصلوات — وحدود PaletteTimeline
        // تجمعهما (منتصف الليل فيها)، فمدخلٌ عند كل حدٍّ يكفي يومًا ونصفًا.
        completion(Timeline(entries: PaletteTimeline.moments(from: Date()).map { entry(at: $0) },
                            policy: .atEnd))
    }
}

struct DayWidgetView: View {
    let entry: DayEntry

    private var hijri: String {
        loc("%1$@ %2$@ %3$@ هـ", entry.hijriDay.counterText, Occasions.monthName(entry.hijriMonth), String(entry.hijriYear))
    }
    private var gregorian: String { loc("%1$@ م", entry.gregorian) }

    var body: some View {
        BareAware(moment: entry.moment) { card } bare: { ink in
            GlanceCard(ink: ink, icon: "calendar", label: loc("اليوم")) {
                glanceHeadline(entry.weekday, size: 36)
            } detail: {
                VStack(alignment: .leading, spacing: 2) {
                    glanceDetail(hijri)
                    glanceDetail(gregorian)
                }
            }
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
            Rectangle().fill(m.hairline).frame(height: 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(hijri)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(m.ink)
                Text(gregorian)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(m.inkSoft)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
    }
}

struct DayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AtharDayWidget", provider: DayProvider()) { entry in
            DayWidgetView(entry: entry)
                .containerBackground(for: .widget) { AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.7) }
        }
        .configurationDisplayName("اليوم")
        .description("اسم اليوم وتاريخه بالهجري والميلادي.")
        .supportedFamilies([.systemSmall])
    }
}
