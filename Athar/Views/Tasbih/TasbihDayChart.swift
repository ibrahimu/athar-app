import SwiftUI
import Charts

// MARK: - مخطّط اليوم: أربعة وعشرون عمودًا لساعات التسبيح
//
// صورتان من مصدر واحد: `compact` بطاقةٌ صغيرة بلا محاور تصلح للرئيسية لاحقًا،
// والكاملة بمحاورها وتحديد العمود باللمس أو السحب ونافذةٍ صغيرة فوقه.
// ألوانٌ مصمتة كلها: العمود المختار بلون الطابع، وسائرها بلونه الخافت،
// وساعة الذروة نقطةٌ صغيرة فوق عمودها لا أكثر.

struct TasbihDayChart: View {
    var compact: Bool = false
    var day: Date = Date()

    @EnvironmentObject private var store: AtharStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedHour: Int?

    fileprivate struct Bucket: Identifiable {
        let hour: Int
        let count: Int
        var id: Int { hour }
    }

    var body: some View {
        let hours = store.tasbihHours(for: day)
        let buckets = hours.enumerated().map { Bucket(hour: $0.offset, count: $0.element) }
        let peak = hours.max() ?? 0
        let peakHour = peak > 0 ? hours.firstIndex(of: peak) : nil
        let total = hours.reduce(0, +)

        if compact {
            compactCard(buckets: buckets, peak: peak, peakHour: peakHour, total: total)
        } else {
            fullChart(buckets: buckets, peak: peak, peakHour: peakHour, total: total)
        }
    }

    // MARK: الصورة المصغّرة

    private func compactCard(buckets: [Bucket], peak: Int, peakHour: Int?, total: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(loc("تسبيح اليوم"))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                Spacer(minLength: 0)
                Text(total.counterText)
                    .font(.system(size: Theme.scaled(20), weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
            }

            Chart(buckets) { b in
                BarMark(x: .value(loc("الساعة"), b.hour),
                        y: .value(loc("العدد"), b.count),
                        width: .ratio(0.62))
                    .foregroundStyle(b.hour == peakHour ? Theme.accent : Theme.accent.opacity(0.3))
                    .clipShape(RoundedRectangle(cornerRadius: 1.5, style: .continuous))
            }
            .chartXScale(domain: -0.5...23.5)
            .chartYScale(domain: 0...max(peak, 4))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 56)
            // خطّ القاعدة شعرةٌ واحدة يقرأ عليها العين الأعمدة القصيرة.
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.hairline).frame(height: 0.5)
            }
        }
        .padding(Theme.Space.lg)
        .background(TasbihFlatSurface())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("تسبيح اليوم"))
        .accessibilityValue(Self.summaryValue(total: total, peak: peak, peakHour: peakHour))
    }

    // MARK: الصورة الكاملة

    private func fullChart(buckets: [Bucket], peak: Int, peakHour: Int?, total: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(loc("على مدار اليوم"))
                    .font(Theme.display(17, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let peakHour {
                    HStack(spacing: 5) {
                        Circle().fill(Theme.accent).frame(width: 5, height: 5)
                        Text(loc("الذروة %1$@", Self.hourText(peakHour)))
                            .font(Theme.display(12, weight: .medium))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Chart(buckets) { b in
                let selected = b.hour == selectedHour
                BarMark(x: .value(loc("الساعة"), b.hour),
                        y: .value(loc("العدد"), b.count),
                        width: .ratio(0.66))
                    .foregroundStyle(barColor(hour: b.hour, selected: selected))
                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                    .accessibilityLabel(Self.hourText(b.hour))
                    .accessibilityValue(loc("%1$@ تسبيحة", b.count.counterText))
                    // علامة الذروة: نقطة صغيرة فوق عمودها، تُخفى حين يُختار فتعلوه النافذة.
                    .annotation(position: .top, alignment: .center, spacing: 4) {
                        if b.hour == peakHour && !selected {
                            Circle().fill(Theme.accent).frame(width: 5, height: 5)
                                .accessibilityHidden(true)
                        }
                    }

                if selected {
                    RuleMark(x: .value(loc("الساعة"), b.hour))
                        .foregroundStyle(Theme.hairline)
                        .lineStyle(StrokeStyle(lineWidth: 0.5))
                        .zIndex(-1)
                        .annotation(position: .top, spacing: 2,
                                    overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            tooltip(count: b.count, hour: b.hour)
                        }
                        .accessibilityHidden(true)
                }
            }
            .chartXScale(domain: -0.5...23.5)
            .chartYScale(domain: 0...max(peak, 4))
            .chartXSelection(value: selectionBinding)
            .chartXAxis {
                AxisMarks(values: [0, 6, 12, 18]) { value in
                    AxisTick(length: 3, stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(Theme.hairline)
                    AxisValueLabel {
                        if let h = value.as(Int.self) {
                            Text(Self.hourShort(h))
                                .font(Theme.display(11, weight: .regular))
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(Theme.hairline)
                    AxisValueLabel {
                        if let n = value.as(Int.self) {
                            Text(n.counterText)
                                .font(Theme.display(11, weight: .regular))
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                }
            }
            .frame(height: 210)
            .overlay {
                if total == 0 {
                    Text(loc("لم يُسجَّل تسبيحٌ في هذا اليوم بعد"))
                        .font(Theme.display(13, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 24)
                }
            }
            .accessibilityLabel(loc("التسبيح في كل ساعة"))
            .accessibilityValue(Self.summaryValue(total: total, peak: peak, peakHour: peakHour))
            .onChange(of: selectedHour) { _, new in
                if new != nil { Haptics.tap(enabled: store.hapticsEnabled) }
            }
        }
    }

    /// السحب على المخطّط يعطي موضعًا قد يقع بين عمودين أو خارجهما؛ يُحصر في ساعات اليوم.
    private var selectionBinding: Binding<Int?> {
        Binding(
            get: { selectedHour },
            set: { raw in
                let clamped = raw.map { min(23, max(0, $0)) }
                guard clamped != selectedHour else { return }
                if clamped == nil {
                    // تبقى النافذة على آخر عمودٍ اختير حتى يُلمس غيره أو يُلمس المخطّط خارجه.
                    return
                }
                if reduceMotion { selectedHour = clamped }
                else { withAnimation(Motion.snappy) { selectedHour = clamped } }
            }
        )
    }

    private func barColor(hour: Int, selected: Bool) -> Color {
        if selected { return Theme.accent }
        return selectedHour == nil ? Theme.accent.opacity(0.4) : Theme.accent.opacity(0.22)
    }

    private func tooltip(count: Int, hour: Int) -> some View {
        HStack(spacing: 6) {
            Text(loc("%1$@ تسبيحة", count.counterText))
                .font(Theme.display(12, weight: .bold))
                .foregroundStyle(Theme.ink)
            Rectangle().fill(Theme.hairline).frame(width: 0.5, height: 12)
            Text(Self.hourText(hour))
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        )
        .fixedSize()
    }

    // MARK: نصوص الساعات — أرقام غربية و«ص/م»

    /// «2:00 م» — بداية الساعة.
    static func hourText(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return loc("%1$@:00 %2$@", String(h12), hour < 12 ? loc("ص") : loc("م"))
    }

    /// «6 م» — لعلامات المحور.
    static func hourShort(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return loc("%1$@ %2$@", String(h12), hour < 12 ? loc("ص") : loc("م"))
    }

    static func summaryValue(total: Int, peak: Int, peakHour: Int?) -> String {
        guard let peakHour, peak > 0 else { return loc("%1$@ تسبيحة", total.counterText) }
        return loc("%1$@ تسبيحة، والذروة %2$@ بـ%3$@",
                   total.counterText, hourText(peakHour), peak.counterText)
    }
}

// MARK: - سطح مسطّح

/// بطاقة مصمتة بشعرة رفيعة — لا تدرّج ولا بريق.
struct TasbihFlatSurface: View {
    var radius: CGFloat = Theme.Radius.lg

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(Theme.surface)
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 0.5))
    }
}
