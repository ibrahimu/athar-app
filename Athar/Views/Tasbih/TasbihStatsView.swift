import SwiftUI

// MARK: - إحصاء التسبيح
//
// صفحةٌ هادئة بلغة الحبر: «السُّبحة» — خطُّ تسبيح اليوم يصعد نحو الهدف من أوّل حبّةٍ إلى
// الآن — ثم اختيار الهدف، ثم سبعة خيوطٍ قصيرة للأيام الأخيرة. الأرقام كلها من خانات
// الساعات التي تكتبها المسبحة والودجة والساعة، فما قبل هذه الميزة لا يظهر هنا.

struct TasbihStatsView: View {
    @EnvironmentObject private var store: AtharStore

    private let goals = [100, 300, 500, 1000]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                TasbihDayChart(compact: false, palette: TasbihInk())
                    .padding(Theme.Space.lg)
                    .background(TasbihFlatSurface())
                    // اللوحة ترسم بـCanvas ألوانًا ساكنة؛ المفتاح يعيد رسمها مع الطابع.
                    .id("\(store.effectiveTheme.rawValue)-\(store.unifyIcons)")
                goalPicker
                weekCard
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, Theme.Space.lg)
            .readableWidth(640)
        }
        .atharBackground()
        .navigationTitle(loc("إحصاء التسبيح"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: الهدف

    private var goalPicker: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            InkGroupTitle(loc("الهدف اليومي"))
            HStack(spacing: 8) {
                ForEach(goals, id: \.self) { g in
                    let selected = store.tasbihDailyGoal == g
                    TasbihChoiceButton(title: g.counterText, selected: selected) {
                        store.tasbihDailyGoal = g
                        Haptics.tap(enabled: store.hapticsEnabled)
                    }
                    .accessibilityLabel(loc("الهدف اليومي %1$@", g.counterText))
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
            InkGroupTitle(loc("آخر سبعة أيام"))

            // سطرٌ لكل يوم، الأقدم أوّلًا واليوم آخرًا.
            TasbihWeekStrands(days: days, goal: goal)

            Rectangle().fill(Theme.hairline).frame(height: 0.75)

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
                .font(Theme.display(17, weight: .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - زرّ اختيارٍ مقسوم (الهدف)

/// زرّ اختيارٍ عريض لأهداف المسبحة: المختار حدٌّ ونصٌّ بلون الطابع على صبغةٍ خفيفة منه،
/// وغيره ورقٌ بحدٍّ شعري ونصٌّ بالحبر الليّن — كرقاقة InkChip لكن بعرضٍ مقسوم بالتساوي.
struct TasbihChoiceButton: View {
    let title: String
    var selected: Bool
    var action: () -> Void
    var palette = TasbihInk()

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
        Button(action: action) {
            Text(title)
                .font(Theme.display(14, weight: selected ? .bold : .medium))
                .foregroundStyle(selected ? palette.mark : palette.inkSoft)
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 44)   // هدف لمس لا يقلّ عن ٤٤ نقطة
                .background(shape.fill(selected ? palette.chip : palette.surface))
                .overlay(shape.strokeBorder(selected ? palette.mark : palette.hairline,
                                            lineWidth: selected ? 1.25 : 0.75))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
