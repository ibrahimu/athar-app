import SwiftUI

/// سجل الصلاة: يسجّل المستخدم كل فريضة (في وقتها / متأخّرة / فائتة) ليوم من آخر سبعة،
/// ويرى حصيلة أسبوعه، ويتابع الفوائت التي عليه قضاؤها.
/// عونٌ شخصي على المحاسبة لا أكثر — لا يحكم ولا يذكّر.
struct PrayerLogView: View {
    @EnvironmentObject private var store: AtharStore
    var isRootTab = false

    /// اليوم المختار لحظةً من نهاره بتوقيت المكان (ظهره) — أيام السجل أيامُ المدينة لا الجهاز،
    /// كخطّ اليوم والمواقيت. يبدأ بـ«الآن» وهو في يوم المكان الحاضر يقينًا.
    @State private var selectedDay = Date()
    /// المواقيت تُحلّ فلكيًّا مرة عند تغيّر اليوم لا في كل رسمة (كانت تُحلّ ~١٥ مرة لكل رسمة).
    @State private var times: PrayerTimes?
    /// الأيام المسجَّلة تُقرأ من التفضيلات مرة، وتُجدَّد بعد كل تسجيل — لا مسحًا لكل المفاتيح في كل رسمة.
    @State private var loggedKeys: Set<String> = []
    /// «الآن» يتقدّم كل دقيقة حتى تنفتح رقاقة الصلاة حين يدخل وقتها والشاشة مفتوحة.
    @State private var now = Date()
    private let ticker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private var tint: Color { Theme.accent(for: "night") }
    private var prayers: [Prayer] { Prayer.allCases.filter(\.isPrayer) }
    private var isToday: Bool { store.placeCalendar.isDate(selectedDay, inSameDayAs: Date()) }

    /// آخر سبعة أيام بتوقيت المكان، اليوم أولها — كلٌّ ظهرُ يومه كي لا يزلقه منتصف ليل الجهاز.
    private var lastSevenDays: [Date] {
        let cal = store.placeCalendar
        let today = store.placeNoon(of: Date())
        return (0..<7).compactMap { cal.date(byAdding: .day, value: -$0, to: today) }
    }

    private func reload() {
        // ظهرُ اليوم المختار بتوقيت المدينة لا منتصف ليله: المواقيت تأخذ التاريخ بتوقيت
        // المدينة، ومنتصف الليل عند جهازٍ يسبقها يقع في أمسها فتُحلّ مواقيت الأمس.
        times = store.prayerTimes(for: store.placeNoon(of: selectedDay))
        loggedKeys = Set(store.loggedDayKeys)
    }

    var body: some View {
        ZStack {
            AtharBackground(tint: tint, secondary: Theme.gold)
            ScrollView {
                VStack(spacing: 18) {
                    dayStrip.appearStagger(0)
                    dayCard.appearStagger(1)
                    statsCard.appearStagger(2)
                    qadaCard.appearStagger(3)
                    note.appearStagger(4)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 34)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .onAppear(perform: reload)
        .onChange(of: selectedDay) { _, _ in reload() }
        .onReceive(ticker) { now = $0 }
        .navigationTitle(loc("سجل الصلاة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
    }

    // MARK: شريط الأيام

    /// آخر سبعة أيام، اليوم أولها (يمينًا في الاتجاه العربي).
    private var dayStrip: some View {
        HStack(spacing: 6) {
            ForEach(Array(lastSevenDays.enumerated()), id: \.offset) { _, day in
                dayPill(day)
            }
        }
    }

    private func dayPill(_ day: Date) -> some View {
        let cal = store.placeCalendar
        let on = cal.isDate(day, inSameDayAs: selectedDay)
        let today = cal.isDate(day, inSameDayAs: Date())
        let logged = loggedKeys.contains(store.prayerDayKey(day))
        return Button {
            withAnimation(Motion.snappy) { selectedDay = day }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            VStack(spacing: 4) {
                Text(today ? loc("اليوم") : weekdayName(day))
                    .font(Theme.display(10, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(gregorianDay(day).counterText)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Circle()
                    .fill(logged ? Theme.mark : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .foregroundStyle(on ? Theme.mark : Theme.inkSoft)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            // المختار كالرقاقة المختارة (InkChip): حدٌّ بلون العلامة على صبغةٍ خفيفة منه.
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .fill(on ? Theme.chipFill(Theme.mark) : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .strokeBorder(on ? Theme.mark : Theme.hairline, lineWidth: on ? 1.25 : 0.75)
            )
        }
        .pressable()
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: بطاقة اليوم

    private var dayCard: some View {
        AtharCard(padding: 0, elevation: .e0) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    IconChip(icon: "checkmark.circle.fill", tint: tint, size: .md)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isToday ? loc("صلوات اليوم") : loc("صلوات %1$@", weekdayName(selectedDay)))
                            .font(Theme.display(16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(fullDate(selectedDay))
                            .font(Theme.display(11))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    Spacer(minLength: 6)
                    if prayers.contains(where: { isDue($0) && store.prayerStatus($0, on: selectedDay) != .onTime }) {
                        Button {
                            markAllOnTime()
                        } label: {
                            Text(loc("الكل في وقتها"))
                                .font(Theme.display(12, weight: .semibold))
                                .foregroundStyle(Theme.mark)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.75))
                                .contentShape(Capsule())
                        }
                        .pressable()
                    }
                }
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)

                SettingsDivider(inset: 16)

                ForEach(Array(prayers.enumerated()), id: \.element.id) { i, p in
                    prayerRow(p)
                    if i < prayers.count - 1 { InkDivider() }
                }
            }
        }
    }

    private func prayerRow(_ p: Prayer) -> some View {
        let status = store.prayerStatus(p, on: selectedDay)
        let due = isDue(p)
        return HStack(spacing: 12) {
            IconChip(icon: p.icon, tint: p.inkTint, size: .md)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.title)
                    .font(Theme.display(16))
                    .foregroundStyle(Theme.ink)
                Text(times?[p].map(timeText) ?? "—")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.inkFaint)
                    .monospacedDigit()
            }
            Spacer(minLength: 8)
            statusChip(status, enabled: due) { cycle(p) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .opacity(due ? 1 : 0.55)
    }

    /// رقاقة الحالة: نقرة تدوّرها (لم تُسجَّل ← في وقتها ← متأخّرة ← فائتة).
    /// بلغة الحبر: نقطةُ الحال (InkDot) وكلمتها في حدٍّ شعري — لا ألوانُ إشارة.
    private func statusChip(_ s: AtharStore.PrayerStatus, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                InkDot(state: s.logDot, size: 9, ink: Theme.mark)
                Text(enabled ? s.title : loc("لم يحن وقتها"))
                    .font(Theme.display(12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(s == .none ? Theme.inkFaint : Theme.ink)
            .padding(.horizontal, 11).padding(.vertical, 7)
            // المُسجَّلة في وقتها كالرقاقة المختارة: حدٌّ بلون العلامة على صبغةٍ خفيفة منه.
            .background(Capsule().fill(s == .onTime ? Theme.chipFill(Theme.mark) : Color.clear))
            .overlay(Capsule().strokeBorder(s == .none ? Theme.hairline : Theme.mark.opacity(s == .onTime ? 1 : 0.55),
                                            lineWidth: s == .onTime ? 1 : 0.75))
            .contentShape(Capsule())
            .contentTransition(.opacity)
            .animation(Motion.snappy, value: s)
        }
        .pressable()
        .disabled(!enabled)
        .accessibilityLabel(enabled ? s.title : loc("لم يحن وقتها"))
        .accessibilityHint(enabled ? loc("اضغط لتغيير الحالة") : "")
    }

    /// اليوم لا تُسجَّل صلاة لم يدخل وقتها بعد؛ والأيام الماضية كلها مفتوحة.
    private func isDue(_ p: Prayer) -> Bool {
        guard isToday, let t = times?[p] else { return true }
        return t <= now
    }

    private func cycle(_ p: Prayer) {
        let old = store.prayerStatus(p, on: selectedDay)
        apply(old.nextStatus, to: p, from: old)
        if old.nextStatus == .onTime {
            Haptics.done(enabled: store.hapticsEnabled)
        } else {
            Haptics.tap(enabled: store.hapticsEnabled)
        }
    }

    private func markAllOnTime() {
        for p in prayers where isDue(p) {
            let old = store.prayerStatus(p, on: selectedDay)
            if old != .onTime { apply(.onTime, to: p, from: old) }
        }
        Haptics.done(enabled: store.hapticsEnabled)
    }

    /// تسجيل «فائتة» يضيفها إلى الفوائت تلقائيًا، والعدول عنها يُنقصها — حتى لا يُعدّ الشيء مرّتين.
    private func apply(_ new: AtharStore.PrayerStatus, to p: Prayer, from old: AtharStore.PrayerStatus) {
        withAnimation(Motion.snappy) {
            store.setPrayerStatus(new, for: p, on: selectedDay)
            loggedKeys = Set(store.loggedDayKeys)
            if new == .missed, old != .missed {
                store.setQadaCount(store.qadaCount(p) + 1, for: p)
            } else if old == .missed, new != .missed {
                store.setQadaCount(store.qadaCount(p) - 1, for: p)
            }
        }
    }

    // MARK: الإحصاء

    private struct WeekStats {
        var onTime = 0, late = 0, missed = 0
        var logged: Int { onTime + late + missed }
    }

    /// آخر سبعة أيام بما فيها اليوم.
    private var weekStats: WeekStats {
        var s = WeekStats()
        for day in lastSevenDays {
            for p in prayers {
                switch store.prayerStatus(p, on: day) {
                case .onTime: s.onTime += 1
                case .late:   s.late += 1
                case .missed: s.missed += 1
                case .none:   break
                }
            }
        }
        return s
    }

    private var statsCard: some View {
        let s = weekStats
        let ratio = s.logged > 0 ? Double(s.onTime) / Double(s.logged) : 0
        // النسبة رقمًا بلون العلامة وتحته خطٌّ بقدرها بلونها — يتبعان الطابع.
        return AtharCard(padding: 16, elevation: .e0) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(loc("هذا الأسبوع"))
                            .font(Theme.display(15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        Text(s.logged > 0 ? "\(Int((ratio * 100).rounded()).counterText)٪" : "—")
                            .font(Theme.display(20, weight: .bold))
                            .foregroundStyle(s.logged > 0 ? Theme.mark : Theme.inkFaint)
                            .monospacedDigit()
                    }
                    InkStroke(progress: ratio, weight: 2, ink: Theme.mark)
                    Text(s.logged > 0
                         ? loc("%1$@ من %2$@ في وقتها", s.onTime.counterText, s.logged.counterText)
                         : loc("لم تسجّل شيئًا بعد — ابدأ بصلاة اليوم."))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        statTag(s.onTime, dot: .inked, title: loc("في وقتها"))
                        statTag(s.late, dot: .current, title: loc("متأخّرة"))
                        statTag(s.missed, dot: .missed, title: loc("فائتة"))
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func statTag(_ n: Int, dot: InkDot.State, title: String) -> some View {
        HStack(spacing: 4) {
            InkDot(state: dot, size: 7, ink: Theme.mark)
            Text(n.counterText)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
            Text(title)
                .font(Theme.display(10, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(.trailing, 4)
        .accessibilityElement(children: .combine)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    // MARK: الفوائت

    private var qadaTotal: Int { prayers.reduce(0) { $0 + store.qadaCount($1) } }

    private var qadaCard: some View {
        VStack(spacing: 10) {
            SectionHeader(title: loc("الفوائت"))
            SettingsCard {
                ForEach(Array(prayers.enumerated()), id: \.element.id) { i, p in
                    qadaRow(p)
                    if i < prayers.count - 1 { InkDivider() }
                }
                SettingsDivider(inset: 0)
                qadaFooter
            }
        }
    }

    private func qadaRow(_ p: Prayer) -> some View {
        let n = store.qadaCount(p)
        return HStack(spacing: 12) {
            IconChip(icon: p.icon, tint: p.inkTint, size: .md)
            Text(p.title)
                .font(Theme.display(16))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                stepButton("minus", enabled: n > 0) { setQada(p, n - 1) }
                    .accessibilityLabel(loc("إنقاص فوائت %1$@", p.title))
                Text(n.counterText)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(n > 0 ? Theme.ink : Theme.inkFaint)
                    .monospacedDigit()
                    .frame(minWidth: 34)
                    .contentTransition(.numericText())
                    .animation(Motion.snappy, value: n)
                stepButton("plus", enabled: true) { setQada(p, n + 1) }
                    .accessibilityLabel(loc("زيادة فوائت %1$@", p.title))
            }
            .accessibilityElement(children: .contain)
            .accessibilityValue(loc("%1$@ فائتة", n.counterText))
            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.75))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    /// هدف اللمس ٤٤ نقطة كسائر أزرار التطبيق، والرسم على صغره كما هو. وكان ٣٤×٣٢
    /// والزرّان متلاصقان بلا فجوة، فمن أخطأ العرض زاد فائتةً وهو يريد إنقاصها —
    /// وعدّ الفوائت أمانةٌ لا يُحتمل فيها خطأ الإصبع.
    private func stepButton(_ icon: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(enabled ? Theme.mark : Theme.inkFaint.opacity(0.5))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    /// «قضيت واحدة»: قائمة بالصلوات التي عليها فوائت — اختيار واحدة يُنقصها.
    @ViewBuilder
    private var qadaFooter: some View {
        if qadaTotal > 0 {
            Menu {
                ForEach(prayers.filter { store.qadaCount($0) > 0 }) { p in
                    Button {
                        setQada(p, store.qadaCount(p) - 1, done: true)
                    } label: {
                        Label(loc("%1$@ (%2$@)", p.title, store.qadaCount(p).counterText), systemImage: p.icon)
                    }
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(Theme.mark)
                    Text(loc("قضيت واحدة"))
                        .font(Theme.display(15, weight: .semibold))
                    Spacer(minLength: 0)
                    Text(loc("الباقي %1$@", qadaTotal.counterText))
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .monospacedDigit()
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 16).padding(.vertical, 13)
                .contentShape(Rectangle())
            }
        } else {
            HStack(spacing: 7) {
                InkDot(state: .inked, size: 8, ink: Theme.mark)
                Text(loc("لا فوائت عليك — الحمد لله"))
                    .font(Theme.display(13, weight: .medium))
            }
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    private func setQada(_ p: Prayer, _ n: Int, done: Bool = false) {
        withAnimation(Motion.snappy) { store.setQadaCount(n, for: p) }
        if done {
            Haptics.done(enabled: store.hapticsEnabled)
        } else {
            Haptics.tap(enabled: store.hapticsEnabled)
        }
    }

    // MARK: ملاحظة

    private var note: some View {
        VStack(alignment: .leading, spacing: 6) {
            noteLine(loc("السجل وسيلة شخصية لمتابعة صلاتك، وما تسجّله يبقى على جهازك."))
            noteLine(loc("تُعدّ الفجر والعشاء كسائر الصلوات، وتسجيل «فائتة» يضيفها إلى الفوائت تلقائيًا."))
        }
        .padding(.horizontal, 6)
    }

    private func noteLine(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Circle().fill(Theme.inkFaint.opacity(0.6)).frame(width: 4, height: 4).padding(.top, 7)
            Text(text)
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: تنسيق

    /// وقت الصلاة بمنطقة المكان المختار لا بمنطقة الجهاز — كما في شاشة الصلاة.
    private func timeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.timeZone = store.placeTimeZone
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    private func weekdayName(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.calendar = store.placeCalendar
        f.timeZone = store.placeTimeZone
        f.dateFormat = "EEEE"
        return f.string(from: date)
    }

    private func fullDate(_ date: Date) -> String {
        let h = Occasions.hijriComponents(store.placeNoon(of: date))
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.calendar = store.placeCalendar
        f.timeZone = store.placeTimeZone
        f.dateFormat = "d MMMM"
        return "\(h.day.counterText) \(Occasions.monthName(h.month)) · \(f.string(from: date))"
    }

    /// رقم اليوم بالتقويم الميلادي الثابت بتوقيت المكان — نفسه الذي يُبنى عليه مفتاح السجل.
    private func gregorianDay(_ date: Date) -> Int {
        store.placeCalendar.component(.day, from: date)
    }
}

// MARK: - مظهر الحالة

private extension AtharStore.PrayerStatus {
    /// الحال نقطةَ حبر: حلقةٌ فارغة لما لم يُسجَّل، ومُصمتةٌ في وقتها، وحلقةٌ بقلبٍ
    /// للمتأخّرة (أُدّيت بعد حين)، ونقطةٌ باهتة للفائتة — كنقاط «خطّ اليوم».
    var logDot: InkDot.State {
        switch self {
        case .none:   return .upcoming
        case .onTime: return .inked
        case .late:   return .current
        case .missed: return .missed
        }
    }

    var nextStatus: AtharStore.PrayerStatus {
        switch self {
        case .none:   return .onTime
        case .onTime: return .late
        case .late:   return .missed
        case .missed: return .none
        }
    }
}
