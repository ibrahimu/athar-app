import SwiftUI

/// شريط الأسبوع أعلى شاشة الصلاة: أسبوعٌ كامل في كل صفحة، يُسحب إلى ما قبله وما بعده
/// بضعة أسابيع. اليوم المختار مصمتٌ بلون العلامة، واليوم الحاضر رقمُه بلونها.
/// `selected == nil` معناه «اليوم» — فتتبع الشاشة اليومَ إذا انقلب منتصف الليل.
struct PrayerWeekStrip: View {
    @Binding var selected: Date?
    let now: Date
    /// تقويمٌ ميلاديّ بمنطقة المكان — هو الذي يختار به حسابُ المواقيت يومَه.
    let calendar: Calendar
    var weeksAround = 4
    var hapticsEnabled = true

    @State private var week: Int?

    init(selected: Binding<Date?>, now: Date, calendar: Calendar, weeksAround: Int = 4, hapticsEnabled: Bool = true) {
        _selected = selected
        self.now = now
        self.calendar = calendar
        self.weeksAround = weeksAround
        self.hapticsEnabled = hapticsEnabled
        // يُزرع الأسبوع قبل أول تخطيط، وإلا ابتدأ الشريط الصفحيّ بأوّل أسبوع.
        let today = calendar.startOfDay(for: now)
        let day = selected.wrappedValue.map { calendar.startOfDay(for: $0) } ?? today
        let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let diff = calendar.dateComponents([.day], from: start, to: day).day ?? 0
        let w = Int((Double(diff) / 7).rounded(.down))
        _week = State(initialValue: max(-weeksAround, min(weeksAround, w)))
    }

    private var today: Date { calendar.startOfDay(for: now) }

    private var selectedDay: Date { selected.map { calendar.startOfDay(for: $0) } ?? today }

    private func days(ofWeek w: Int) -> [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        guard let first = calendar.date(byAdding: .day, value: 7 * w, to: start) else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }

    private func weekIndex(of day: Date) -> Int {
        let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let diff = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: day)).day ?? 0
        return Int((Double(diff) / 7).rounded(.down))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                // التمرير الصفحيّ من اليمين إلى اليسار لا يحترم موضعه الأول (يبتدئ بأقدم
                // أسبوع)، فيُمرَّر الشريط من اليسار إلى اليمين والأسابيع والأيام معكوسة:
                // الأحد يمينًا والأسبوع التالي يسارًا كما يُقرأ، والخانات بالعربية.
                HStack(spacing: 0) {
                    ForEach(Array((-weeksAround...weeksAround).reversed()), id: \.self) { w in
                        HStack(spacing: 4) {
                            ForEach(days(ofWeek: w).reversed(), id: \.self) { day in
                                cell(day)
                                    .environment(\.layoutDirection, .rightToLeft)
                            }
                        }
                        .containerRelativeFrame(.horizontal)
                        .id(w)
                    }
                }
                .scrollTargetLayout()
            }
            .environment(\.layoutDirection, .leftToRight)
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $week)
            .task {
                // بعد أن يستقرّ التخطيط الصفحيّ (ومنه اتجاه اليمين إلى اليسار).
                let w = weekIndex(of: selectedDay)
                await Task.yield()
                proxy.scrollTo(w, anchor: .center)
                week = w
            }
            // العودة إلى اليوم من خارج الشريط تعيد الأسبوعَ الحاضر إلى العين.
            .onChange(of: selected) { _, new in
                let w = weekIndex(of: new ?? today)
                guard week != w else { return }
                withAnimation(Motion.snappy) { proxy.scrollTo(w) }
            }
        }
    }

    private func cell(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selectedDay)
        let isToday = calendar.isDate(day, inSameDayAs: today)
        return DayStripCell(weekday: Self.weekday(day, calendar: calendar),
                            day: calendar.component(.day, from: day),
                            isSelected: isSelected, isToday: isToday,
                            label: Self.fullDate(day, calendar: calendar)) {
            withAnimation(Motion.snappy) {
                // اليوم يعود بضغطته، وضغطةُ اليوم المختار مرّةً ثانية تعيد اليوم كذلك.
                if isToday || isSelected { selected = nil }
                else { selected = calendar.date(byAdding: .hour, value: 12, to: day) }
            }
            Haptics.tap(enabled: hapticsEnabled)
        }
    }

    // MARK: الصيغ

    private static func formatter(_ format: String, calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Digits.locale
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = format
        return f
    }

    static func weekday(_ d: Date, calendar: Calendar) -> String {
        formatter("EEE", calendar: calendar).string(from: d)
    }

    static func fullDate(_ d: Date, calendar: Calendar) -> String {
        Digits.string(formatter("EEEE d MMMM", calendar: calendar).string(from: d))
    }
}

/// خانة يومٍ في شريط الأيام — واحدةٌ لشاشة الصلاة وسجلّها: اسم اليوم ورقمه، والمختار
/// مصمتٌ بلون العلامة، واليوم الحاضر رقمُه بلونها. و`logged` نقطةٌ صغيرة تحت الرقم
/// (يومٌ سُجّلت صلواته) حيث يُطلب.
struct DayStripCell: View {
    let weekday: String
    let day: Int
    let isSelected: Bool
    let isToday: Bool
    var logged: Bool? = nil
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(weekday)
                    .font(Theme.display(11, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(isSelected ? Theme.onAccent : Theme.inkFaint)
                Text(day.digits)
                    .font(.system(size: Theme.scaled(17, cap: 1.4), weight: isSelected || isToday ? .bold : .medium,
                                  design: Digits.design))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Theme.onAccent : (isToday ? Theme.mark : Theme.ink))
                if let logged {
                    Circle()
                        .fill(logged ? (isSelected ? Theme.onAccent : Theme.mark) : Color.clear)
                        .frame(width: 5, height: 5)
                }
            }
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Theme.mark : Color.clear)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
