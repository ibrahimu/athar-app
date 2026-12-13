import SwiftUI

// MARK: - إحصاء التسبيح
//
// صفحةٌ هادئة بلغة الحبر: «السُّبحة» — تسبيح اليوم حبّاتٌ على خيطٍ بطول الهدف ومسطرةُ
// ساعاته — ثم اختيار الهدف، ثم سبعُ سُبَحٍ معلّقة للأيام الأخيرة. الأرقام كلها من خانات
// الساعات التي تكتبها المسبحة والودجة والساعة، فما قبل هذه الميزة لا يظهر هنا.

struct TasbihStatsView: View {
    @EnvironmentObject private var store: AtharStore

    private let goals = [100, 300, 500, 1000]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                TasbihDayChart(compact: false)
                    .padding(Theme.Space.lg)
                    .background(TasbihFlatSurface())
                goalPicker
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

    // MARK: الهدف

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

    private var lastSevenDays: [TasbihWeekStrands.Day] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { back in
            guard let d = cal.date(byAdding: .day, value: -back, to: today) else { return nil }
            return TasbihWeekStrands.Day(date: d, total: store.tasbihTotal(for: d), isToday: back == 0)
        }
    }

    private var weekCard: some View {
        let days = lastSevenDays
        let sum = days.reduce(0) { $0 + $1.total }
        let average = Int((Double(sum) / 7).rounded())
        let goal = store.tasbihDailyGoal

        return VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(loc("آخر سبعة أيام"))
                .font(Theme.display(17, weight: .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            // الأقدم في البداية (يمينًا) واليوم في النهاية، على اتجاه القراءة.
            TasbihWeekStrands(days: days, goal: goal)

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
