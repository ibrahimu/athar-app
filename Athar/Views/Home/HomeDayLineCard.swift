import SwiftUI

// MARK: - «خطّ اليوم»
//
// يومٌ واحد خطًّا رفيعًا من الحبر: يبدأ من أوّل السطر (اليمين) عند منتصف الليل وينتهي
// عند منتصف ليل الغد، وما مضى منه مُحبَّر وما بقي باهت، وعلامةُ الشمس ☉ حيث «الآن».
// والصلوات الخمس نقاطٌ عليه بأسمائها ومواقيتها (بتوقيت المدينة). من صلّى صلاةً دخل
// وقتُها ضغط نقطتها فتشرّبت الحبر، والضغطةُ الثانية تمحوها (وما عُلِّم «بعد وقتها» في
// سجلّ الصلاة لا تمحوه ضغطةٌ عابرة: محوُه من قائمة النقطة). والنقاط المُحبَّرة على
// خطّ اليوم هي «أثر يومك». لا سؤال ولا أزرار: النقطةُ نفسها هي الفعل.
//
// والتعليم يُكتب في سجل الصلاة نفسه (`setPrayerStatus`) فيظهر هناك وفي الإحصاءات
// بلا نسخةٍ ثانية. وتحت الخطّ سبعةُ خطوطٍ صغيرة لأيام الأسبوع الأخير — همسٌ لا لوحة.

struct HomeDayLineCard: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let now: Date

    private typealias Status = AtharStore.PrayerStatus

    /// النقاط التي حُبِّرت الآن بيد صاحبها — وحدها يُرى حبرُها ينتشر؛ وما حُبِّر من قبلُ
    /// يُرسم مستقرًّا بلا حركة كلّما عادت الشاشة.
    @State private var justInked: Set<Prayer> = []

    private static let five: [Prayer] = Prayer.allCases.filter(\.isPrayer)
    /// ارتفاع سطر النقاط — الخطّ يمرّ في منتصفه.
    private static let dotRow: CGFloat = 24
    private static let dotSize: CGFloat = 14

    /// التوزيع المتساوي: خمسة أعمدة متساوية تسع الأسماء — بمقياس الساعة الحقّ يتلاصق
    /// المغرب والعشاء. والشمسُ بنسبتها بين الصلاتين اللتين هي بينهما.
    private var line: DayLine? { DayLine(store: store, date: now, spacing: .even) }

    var body: some View {
        if let line {
            AtharCard(padding: Theme.Space.lg, elevation: .e0) {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    header
                    dayRow(line)
                    week
                }
            }
            // حبرٌ ينتشر مرّةً واحدة: إذا غابت البطاقة ثمّ عادت رُسمت النقاط مستقرّة.
            .onDisappear { justInked.removeAll() }
        }
    }

    // MARK: الرأس

    private func prayed(_ p: Prayer, on day: Date) -> Bool {
        let s = store.prayerStatus(p, on: day)
        return s == .onTime || s == .late
    }

    private var tally: Int { Self.five.filter { prayed($0, on: now) }.count }

    private var header: some View {
        let n = tally
        return HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
            HStack(spacing: 7) {
                InkHeaderDot(size: 6)
                Text(loc("خط اليوم"))
                    .font(Theme.display(13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .layoutPriority(1)
            }
            Spacer(minLength: Theme.Space.sm)
            Text(n == 5 ? loc("اكتمل أثر يومك")
                 : loc("أثر يومك: %1$@ من 5", String(n)))
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.opacity)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: خطّ اليوم

    private func dayRow(_ line: DayLine) -> some View {
        let now = self.now
        let f = line.fraction(of: now)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(line.prayers) { m in column(m, line: line) }
        }
        // الخطّ والشمس خلف النقاط: النقطة تقطع الخطّ بورقها، والشمس تمرّ تحتها.
        .background(alignment: .top) {
            ZStack {
                // لا حبر قبل أن يتجاوز الخطُّ علامةَ «الآن» المحصورة عند مبدئه: كان يبرز منها
                // طرفٌ أخضر قصير قبل الفجر يُقرأ أثرًا في الرسم لا معنى.
                GeometryReader { g in
                    InkStroke(progress: g.size.width * f < 12 ? 0 : f, weight: 1.5,
                              ink: Theme.mark, paper: Theme.hairline)
                        .frame(width: g.size.width, height: g.size.height)
                }
                GeometryReader { g in
                    let s: CGFloat = 12
                    InkSunMark(size: s, ink: Theme.mark, paper: Theme.surface)
                        .padding(.leading, max(0, min(g.size.width - s, g.size.width * f - s / 2)))
                        .frame(width: g.size.width, height: g.size.height, alignment: .leading)
                        .animation(reduceMotion ? nil : Motion.smooth, value: f)
                }
            }
            .frame(height: Self.dotRow)
        }
    }

    private func state(of m: DayLine.Mark, line: DayLine) -> InkDot.State {
        switch store.prayerStatus(m.prayer, on: now) {
        case .onTime, .late: return .inked
        case .missed:        return .missed
        case .none:
            if m.date > now { return .upcoming }
            return line.current(at: now)?.prayer == m.prayer ? .current : .upcoming
        }
    }

    private func column(_ m: DayLine.Mark, line: DayLine) -> some View {
        let arrived = m.date <= now
        let st = state(of: m, line: line)
        let time = clock(m.date)
        let status = store.prayerStatus(m.prayer, on: now)
        return Button { toggle(m) } label: {
            VStack(spacing: Theme.Space.sm) {
                // ما دخل وقتُه ولم يُعلَّم حلقتُه أدكن قليلًا من القادم: تنتظر يدًا.
                InkDot(state: st, size: Self.dotSize, ink: Theme.mark, paper: Theme.surface,
                       faint: arrived ? Theme.inkSoft : Theme.inkFaint)
                    .overlay {
                        if justInked.contains(m.prayer), st == .inked {
                            InkSoak(tint: Theme.mark, mark: 0, ring: 0, spread: 44)
                        }
                    }
                    .frame(height: Self.dotRow)
                VStack(spacing: 2) {
                    Text(m.prayer.title)
                        .font(Theme.display(13, weight: st == .current ? .bold : .semibold))
                        .foregroundStyle(arrived ? Theme.ink : Theme.inkFaint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(verbatim: time)
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkSoft)
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!arrived)
        .contextMenu {
            if arrived, st == .inked {
                Button(role: .destructive) { clear(m) } label: {
                    Label(loc("إلغاء التعليم"), systemImage: "arrow.uturn.backward")
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@، %3$@", m.prayer.title, time,
                                !arrived ? loc("لم يحن وقتها")
                                : status == .late ? loc("صلّيتها بعد وقتها")
                                : st == .inked ? loc("صلّيتها")
                                : loc("لم تُعلَّم بعد")))
        .accessibilityHint(!arrived ? ""
                           : status == .late ? loc("تُلغى العلامة من الإجراءات")
                           : st == .inked ? loc("المس مرّتين لمحو العلامة")
                           : loc("المس مرّتين لتعليمها صلاةً صلّيتها"))
        .accessibilityAddTraits(.isButton)
        .accessibilityActions {
            if arrived, st == .inked {
                Button(loc("إلغاء التعليم")) { clear(m) }
            }
        }
    }

    /// النقطة تُحبَّر بضغطة وتُمحى بأخرى. التحبير «في وقتها» — فالتفصيل بين الوقت وما
    /// بعده مكانُه سجلُّ الصلاة لا هذا الخطّ — والمحوُ يُرجعها إلى لا شيء. أمّا ما عُلِّم
    /// «بعد وقتها» فلا تمحوه ضغطة (فيضيع التفصيل): نبضةٌ خفيفة فقط، ومحوُه من القائمة.
    private func toggle(_ m: DayLine.Mark) {
        guard m.date <= now else { return }
        Haptics.tap(enabled: store.hapticsEnabled)
        switch store.prayerStatus(m.prayer, on: now) {
        case .late:
            return
        case .onTime:
            write(.none, for: m.prayer)
        case .none, .missed:
            soak(m.prayer)
            write(.onTime, for: m.prayer)
        }
    }

    /// محوٌ صريح من القائمة — يمحو «في وقتها» و«بعد وقتها» معًا.
    private func clear(_ m: DayLine.Mark) {
        guard m.date <= now else { return }
        Haptics.tap(enabled: store.hapticsEnabled)
        write(.none, for: m.prayer)
    }

    private func write(_ s: Status, for p: Prayer) {
        if s == .none { justInked.remove(p) }
        withAnimation(reduceMotion ? nil : Motion.smooth) {
            store.setPrayerStatus(s, for: p, on: now)
        }
    }

    /// يُرى الحبر ينتشر مرّةً ثمّ تُنسى النقطة، فلا يُعاد الانتشار إذا أُعيد بناء البطاقة.
    /// (مع «تقليل الحركة» لا انتشار أصلًا.)
    private func soak(_ p: Prayer) {
        guard !reduceMotion else { return }
        justInked.insert(p)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.1))
            justInked.remove(p)
        }
    }

    private func clock(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Digits.locale
        f.timeZone = store.placeTimeZone
        f.dateFormat = "h:mm"
        return f.string(from: d)
    }

    // MARK: الأسبوع

    /// الأيام السبعة المنتهية باليوم، أقدمُها في أوّل السطر كما يجري خطّ اليوم.
    private var weekDays: [Date] {
        let cal = placeCalendar
        return (0..<7).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: now) }
    }

    /// تقويم المدينة: أيامُ الأسبوع وأرقامُها بتوقيتها لا بتوقيت الجهاز.
    private var placeCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = store.placeTimeZone
        return cal
    }

    private var week: some View {
        let days = weekDays
        let total = days.reduce(0) { sum, d in sum + Self.five.filter { prayed($0, on: d) }.count }
        return NavigationLink { PrayerLogView() } label: {
            HStack(spacing: Theme.Space.sm) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                    miniDay(d, isToday: i == days.count - 1)
                }
            }
            .padding(.top, Theme.Space.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("آخر سبعة أيام: %1$@ صلاة من 35", String(total)))
        .accessibilityHint(loc("يفتح سجل الصلاة"))
    }

    /// يومٌ مصغّر: خطٌّ شعريّ وخمسُ نقاطٍ صغيرة — المصلّاة مصمتةٌ بلون العلامة، والباقية حلقةٌ باهتة.
    private func miniDay(_ day: Date, isToday: Bool) -> some View {
        let dayNumber = placeCalendar.component(.day, from: day)
        return VStack(spacing: 5) {
            ZStack {
                Rectangle().fill(Theme.hairline).frame(height: 0.5)
                HStack(spacing: 0) {
                    ForEach(Self.five, id: \.self) { p in
                        let done = prayed(p, on: day)
                        Circle()
                            .fill(done ? Theme.mark : Theme.surface)
                            .overlay(Circle().strokeBorder(done ? Color.clear : Theme.inkFaint.opacity(0.6),
                                                           lineWidth: 0.5))
                            .frame(width: 4, height: 4)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: 6)
            Text(verbatim: dayNumber.digits)
                .font(Theme.display(9, weight: isToday ? .bold : .regular))
                .foregroundStyle(isToday ? Theme.inkSoft : Theme.inkFaint)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }
}
