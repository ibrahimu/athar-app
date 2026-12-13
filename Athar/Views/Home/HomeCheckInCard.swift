import SwiftUI

// MARK: - «هل صلّيت؟» وشريط القبلة
//
// متى دخل وقتُ صلاةٍ ولم تُسجَّل اليوم سُئل صاحبها سؤالًا واحدًا بزرّين: في وقتها
// أم بعده. والجواب يُكتب في سجل الصلاة نفسه (`setPrayerStatus`) فيظهر هناك وفي
// الإحصاءات بلا نسخةٍ ثانية. وتحت السؤال شريطُ بوصلةٍ رفيع يدلّ على القبلة من
// الشمال — ثابتٌ بحساب الموقع، ولا يشغّل البوصلة الحيّة من أجل بطاقة.

struct HomeCheckInCard: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let now: Date
    var tint: Color

    private typealias Status = AtharStore.PrayerStatus

    /// الصلوات الخمس دون الشروق.
    private static let five: [Prayer] = Prayer.allCases.filter(\.isPrayer)

    /// آخر صلاةٍ دخل وقتُها اليوم — أو nil قبل الفجر وحيث لا تُحسب المواقيت.
    private var current: Prayer? {
        guard let times = store.prayerTimes(for: now) else { return nil }
        return Self.five.last { p in times[p].map { $0 <= now } ?? false }
    }

    /// كم صلاةً سُجّلت اليوم مصلّاةً (في وقتها أو بعده).
    private var tally: Int {
        Self.five.filter {
            let s = store.prayerStatus($0, on: now)
            return s == .onTime || s == .late
        }.count
    }

    private var qibla: Double? {
        let c = store.coordinate
        guard !Qibla.isAtKaaba(c) else { return nil }
        return Qibla.bearing(from: c)
    }

    var body: some View {
        if current != nil || qibla != nil {
            AtharCard(padding: Theme.Space.lg, elevation: .e1) {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    if let p = current {
                        let status = store.prayerStatus(p, on: now)
                        Group {
                            if status == .none { question(p) } else { answered(p, status) }
                        }
                        .transition(.opacity)
                    }
                    if current != nil, qibla != nil {
                        Rectangle().fill(Theme.hairline).frame(height: 0.5)
                    }
                    if let q = qibla {
                        NavigationLink { QiblaView() } label: { QiblaStrip(bearing: q, tint: tint) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: السؤال

    private func question(_ p: Prayer) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(loc("هل صليت %1$@ في وقتها؟", p.title))
                .font(Theme.display(19, weight: .bold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Space.sm) {
                answerButton(icon: "checkmark", title: loc("نعم"), filled: true,
                             a11y: loc("نعم، صلّيتها في وقتها")) { answer(.onTime, for: p) }
                answerButton(icon: "xmark", title: loc("بعد وقتها"), filled: false,
                             a11y: loc("لا، صلّيتها بعد وقتها")) { answer(.late, for: p) }
            }
        }
    }

    private func answerButton(icon: String, title: String, filled: Bool, a11y: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13, weight: .bold))
                Text(title).font(Theme.display(14, weight: .semibold))
            }
            .foregroundStyle(filled ? Theme.onAccent : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .fill(filled ? tint : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .strokeBorder(filled ? Color.clear : Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .pressable()
        .accessibilityLabel(a11y)
    }

    private func answer(_ status: Status, for p: Prayer) {
        Haptics.tap(enabled: store.hapticsEnabled)
        withAnimation(reduceMotion ? nil : Motion.smooth) {
            store.setPrayerStatus(status, for: p, on: now)
        }
    }

    // MARK: بعد الجواب

    private func answered(_ p: Prayer, _ status: Status) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text(status == .onTime ? loc("سُجّلت %1$@ في وقتها", p.title)
                                       : loc("سُجّلت %1$@", p.title))
                    .font(Theme.display(16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(status == .onTime ? loc("أُضيفت إلى سجل صلاتك")
                                       : loc("والقادمة في وقتها بإذن الله"))
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkSoft)
                Button(loc("تراجع")) {
                    withAnimation(reduceMotion ? nil : Motion.smooth) {
                        store.setPrayerStatus(.none, for: p, on: now)
                    }
                }
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(tint)
                .buttonStyle(.plain)
                .padding(.top, 2)
                .accessibilityLabel(loc("تراجع عن تسجيل %1$@", p.title))
            }
            Spacer(minLength: Theme.Space.sm)
            NavigationLink { PrayerLogView() } label: { tallyView }
                .buttonStyle(.plain)
        }
    }

    /// حصيلة اليوم: رقمٌ كبير وخمسُ شرطاتٍ رفيعة تحته — لا حلقة ولا توهّج.
    private var tallyView: some View {
        let n = tally
        return VStack(alignment: .trailing, spacing: 6) {
            Text(verbatim: "\(n)/5")
                .font(Theme.display(26, weight: .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
                .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule()
                        .fill(i < n ? tint : Theme.hairline)
                        .frame(width: 9, height: 3)
                }
            }
            Text(loc("صلوات اليوم"))
                .font(Theme.display(11))
                .foregroundStyle(Theme.inkFaint)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("صلوات اليوم: %1$@ من 5", String(n)))
    }
}

// MARK: - شريط القبلة

/// مسطرةُ بوصلةٍ من الشمال إلى الشمال (٠–٣٦٠ درجة) وعليها علامةُ القبلة. تُرسم من
/// اليسار إلى اليمين كما تُقرأ البوصلة في كل لغة — الدرجاتُ لا تنقلب مع الواجهة.
struct QiblaStrip: View {
    let bearing: Double
    var tint: Color

    private var degrees: Int { Int(bearing.rounded()) % 360 }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: 6) {
                Text(loc("القبلة"))
                    .font(Theme.display(13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(loc("%1$@° من الشمال · جهة %2$@", String(degrees), Qibla.compassName(for: bearing)))
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
            ruler
                .frame(height: 34)
                .environment(\.layoutDirection, .leftToRight)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("القبلة %1$@ درجة من الشمال، جهة %2$@", String(degrees),
                                Qibla.compassName(for: bearing)))
        .accessibilityHint(loc("يفتح بوصلة القبلة"))
    }

    private var ruler: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let x = { (deg: Double) -> CGFloat in CGFloat(deg / 360) * w }
            ZStack(alignment: .topLeading) {
                // الخطّ الأساس والشرطات كل ١٥ درجة، وأطولُها عند الجهات الأربع.
                Rectangle().fill(Theme.hairline).frame(width: w, height: 0.5).offset(y: 12)
                ForEach(0...24, id: \.self) { i in
                    let major = i % 6 == 0
                    Rectangle()
                        .fill(major ? Theme.inkFaint : Theme.hairline)
                        .frame(width: major ? 1 : 0.5, height: major ? 10 : 6)
                        .offset(x: x(Double(i) * 15) - (major ? 0.5 : 0.25), y: major ? 2 : 6)
                }
                ForEach(Array(zip([0.0, 90, 180, 270, 360], [loc("ش"), loc("ق"), loc("ج"), loc("غ"), loc("ش")])),
                        id: \.0) { deg, label in
                    Text(label)
                        .font(Theme.display(10, weight: .medium, cap: 1.2))
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize()
                        .frame(width: 20)
                        .offset(x: min(max(x(deg) - 10, 0), w - 20), y: 18)
                }
                // علامة القبلة: خطٌّ قائم بلون الطابع ورأسٌ صغير مملوء.
                Rectangle()
                    .fill(tint)
                    .frame(width: 2, height: 16)
                    .offset(x: x(bearing) - 1, y: 0)
                Circle()
                    .fill(tint)
                    .frame(width: 7, height: 7)
                    .offset(x: x(bearing) - 3.5, y: -4)
            }
        }
    }
}
