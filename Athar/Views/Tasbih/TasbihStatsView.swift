import SwiftUI

// MARK: - إحصاء التسبيح
//
// صفحة هادئة مسطّحة: مجموع اليوم ونسبته من الهدف اليومي في حلقة مصمتة، ثم مخطّط
// الساعات، ثم ملخّص الأيام السبعة الأخيرة. الأرقام كلها من خانات الساعات التي
// تكتبها المسبحة والودجة والساعة، فما قبل هذه الميزة لا يظهر هنا.

struct TasbihStatsView: View {
    @EnvironmentObject private var store: AtharStore

    private let goals = [100, 300, 500, 1000]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                todayCard
                goalPicker
                TasbihDayChart(compact: false)
                    .padding(Theme.Space.lg)
                    .background(TasbihFlatSurface())
                weekCard
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, Theme.Space.lg)
            .readableWidth(640)
        }
        .background(Theme.canvas.ignoresSafeArea())
        .navigationTitle(loc("إحصاء التسبيح"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: اليوم والهدف

    private var todayCard: some View {
        let total = store.tasbihTotal()
        let goal = store.tasbihDailyGoal
        let ratio = Double(total) / Double(max(1, goal))
        let percent = Int((ratio * 100).rounded())

        return HStack(spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(loc("اليوم"))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                Text(total.counterText)
                    .font(.system(size: Theme.scaled(44, cap: 1.6), weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(loc("تسبيحة من هدف %1$@", goal.counterText))
                    .font(Theme.display(13, weight: .regular))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
            ZStack {
                ProgressRing(progress: ratio, color: Theme.accent, lineWidth: 9)
                Text(loc("%1$@%", percent.counterText))
                    .font(.system(size: Theme.scaled(20, cap: 1.4), weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(14)
            }
            .frame(width: 104, height: 104)
            .accessibilityHidden(true)
        }
        .padding(Theme.Space.lg)
        .background(TasbihFlatSurface())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("تسبيح اليوم"))
        .accessibilityValue(loc("%1$@ من %2$@، %3$@ بالمئة من الهدف",
                                total.counterText, goal.counterText, percent.counterText))
    }

    private var goalPicker: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(loc("الهدف اليومي"))
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                ForEach(goals, id: \.self) { g in
                    let selected = store.tasbihDailyGoal == g
                    Button {
                        store.tasbihDailyGoal = g
                        Haptics.tap(enabled: store.hapticsEnabled)
                    } label: {
                        Text(g.counterText)
                            .font(Theme.display(14, weight: .semibold))
                            .foregroundStyle(selected ? Theme.onAccent : Theme.inkSoft)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                    .fill(selected ? Theme.accent : Theme.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                    .strokeBorder(selected ? Color.clear : Theme.hairline, lineWidth: 0.5)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(loc("الهدف اليومي %1$@", g.counterText))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    // MARK: الأيام السبعة

    private struct DayTotal: Identifiable {
        let date: Date
        let total: Int
        let isToday: Bool
        var id: Date { date }
    }

    private var lastSevenDays: [DayTotal] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { back in
            guard let d = cal.date(byAdding: .day, value: -back, to: today) else { return nil }
            return DayTotal(date: d, total: store.tasbihTotal(for: d), isToday: back == 0)
        }
    }

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.dateFormat = "EEEE"
        return f
    }()

    private func dayName(_ d: DayTotal) -> String {
        d.isToday ? loc("اليوم") : Self.weekdayFormatter.string(from: d.date)
    }

    private var weekCard: some View {
        let days = lastSevenDays
        let maxTotal = max(1, days.map(\.total).max() ?? 0)
        let sum = days.reduce(0) { $0 + $1.total }
        let average = Int((Double(sum) / 7).rounded())
        let goal = store.tasbihDailyGoal

        return VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(loc("آخر سبعة أيام"))
                .font(Theme.display(17, weight: .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            // الأقدم في البداية (يمينًا) واليوم في النهاية، على اتجاه القراءة.
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(days) { d in
                    VStack(spacing: 6) {
                        Text(d.total > 0 ? d.total.counterText : " ")
                            .font(Theme.display(10, weight: .semibold))
                            .foregroundStyle(d.isToday ? Theme.ink : Theme.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        GeometryReader { geo in
                            let h = geo.size.height * CGFloat(d.total) / CGFloat(maxTotal)
                            VStack {
                                Spacer(minLength: 0)
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(d.isToday ? Theme.accent
                                          : (d.total >= goal ? Theme.accent.opacity(0.55) : Theme.accent.opacity(0.25)))
                                    .frame(height: max(d.total > 0 ? 3 : 1, h))
                            }
                        }
                        .frame(height: 64)
                        Text(dayName(d))
                            .font(Theme.display(10, weight: d.isToday ? .bold : .regular))
                            .foregroundStyle(d.isToday ? Theme.ink : Theme.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(dayName(d))
                    .accessibilityValue(loc("%1$@ تسبيحة", d.total.counterText))
                }
            }

            Rectangle().fill(Theme.hairline).frame(height: 0.5)

            HStack {
                stat(title: loc("المجموع"), value: sum.counterText)
                Spacer(minLength: 0)
                stat(title: loc("المعدّل اليومي"), value: average.counterText)
                Spacer(minLength: 0)
                stat(title: loc("أيام بلغت الهدف"),
                     value: loc("%1$@ من 7", days.filter { $0.total >= goal }.count.counterText))
            }
        }
        .padding(Theme.Space.lg)
        .background(TasbihFlatSurface())
    }

    private func stat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.display(11, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
            Text(value)
                .font(.system(size: Theme.scaled(17), weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }
}
