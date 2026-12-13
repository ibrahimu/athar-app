import SwiftUI

// MARK: - بطاقة اليوم
//
// اسمُ اليوم كبيرًا بخط الواجهة، وتحته التاريخان متجاورين يفصلهما خطٌّ شعريّ:
// الهجريّ (بضبط المطالع عبر `Occasions.hijriComponents`) والميلاديّ. تُفتح إلى التقويم.

struct HomeDayCard: View {
    let now: Date
    var tint: Color

    /// اسم اليوم من التقويم الميلادي بلا إزاحة: ضبط المطالع يزيح اليومَ الهجريّ وحده،
    /// ولو أُزيح الاسمُ معه لسُمّي اليومُ باسم يومٍ لم يأتِ بعد.
    private var weekday: String { Self.format(now, "EEEE") }

    private var gregorian: (day: Int, month: String, year: Int) {
        let cal = Calendar(identifier: .gregorian)
        let c = cal.dateComponents([.day, .year], from: now)
        return (c.day ?? 1, Self.format(now, "MMMM"), c.year ?? 2026)
    }

    private static func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    var body: some View {
        let h = Occasions.hijriComponents(now)
        let g = gregorian
        NavigationLink { HijriCalendarView() } label: {
            AtharCard(padding: Theme.Space.lg, elevation: .e1) {
                VStack(alignment: .leading, spacing: Theme.Space.md) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(weekday)
                            .font(Theme.display(34, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: Theme.Space.sm)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    Rectangle().fill(Theme.hairline).frame(height: 0.5)
                    HStack(alignment: .top, spacing: 0) {
                        dateColumn(label: loc("هجري"), day: h.day, month: Occasions.monthName(h.month),
                                   year: loc("%1$@ هـ", String(h.year)), accent: tint)
                        Rectangle().fill(Theme.hairline).frame(width: 0.5)
                            .padding(.horizontal, Theme.Space.md)
                        dateColumn(label: loc("ميلادي"), day: g.day, month: g.month,
                                   year: loc("%1$@ م", String(g.year)), accent: Theme.ink)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .pressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@ %3$@ %4$@ هـ، الموافق %5$@ %6$@ %7$@ م",
                                weekday, String(h.day), Occasions.monthName(h.month), String(h.year),
                                String(g.day), g.month, String(g.year)))
        .accessibilityHint(loc("يفتح التقويم الهجري"))
    }

    private func dateColumn(label: String, day: Int, month: String, year: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(Theme.display(11, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: String(day))
                    .font(Theme.display(28, weight: .bold))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                Text(month)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Text(year)
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
