import SwiftUI

/// «الجدول الشهري»: مواقيت الشهر صفًّا لكلّ يوم — هجريًّا بإزاحة المطالع التي اختارها
/// صاحبُه، أو ميلاديًّا. الحساب هو حساب شاشة الصلاة نفسه (المدينة والطريقة والتعديل
/// بالدقائق، أو المدينة الثانية بتوقيتها) — لا حساب هنا، بل قراءةٌ له يومًا بعد يوم.
struct PrayerMonthView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.horizontalSizeClass) private var sizeClass

    @AppStorage("athar.prayerMonth.hijri") private var hijri = true
    @State private var monthShift = 0
    @State private var source: Source = .home
    @State private var mode: Mode = .prayers
    @State private var table = Table.empty
    @State private var now = Date()
    private let ticker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    enum Source: Hashable { case home, second }
    enum Mode: Hashable { case prayers, night }

    /// عمودٌ في الجدول: صلاةٌ (والشروق)، أو من أوقات الليل التي تحسبها نافذةُ القيام نفسها.
    enum Column: Hashable {
        case prayer(Prayer), midnight, lastThird, nightEnd

        var title: String {
            switch self {
            case .prayer(let p): return p.title
            case .midnight:      return loc("منتصف الليل")
            case .lastThird:     return loc("الثلث الآخر")
            case .nightEnd:      return Prayer.fajr.title
            }
        }
    }

    struct Row: Identifiable {
        let id: Int
        let day: Int
        let weekday: String
        let fullDate: String
        let isFriday: Bool
        let isToday: Bool
        let values: [Column: Date]
    }

    struct Table {
        var title = ""
        var span = ""
        var rows: [Row] = []
        var zone: TimeZone = .current
        static let empty = Table()
    }

    private var wide: Bool { sizeClass == .regular }

    private var columns: [Column] {
        let prayers = Prayer.allCases.map(Column.prayer)
        if wide { return prayers + [.midnight, .lastThird] }
        switch mode {
        case .prayers: return prayers
        case .night:   return [.prayer(.maghrib), .prayer(.isha), .midnight, .lastThird, .nightEnd]
        }
    }

    /// ما يُعاد الحساب عند تبدّله: الشهر والتقويم والمدينة، وكلّ ما يمسّ المواقيت.
    private var key: String {
        let second = store.secondaryCity?.id ?? "-"
        let offsets = Prayer.allCases.map { String(store.prayerOffset($0)) }.joined(separator: ",")
        return [String(monthShift), String(hijri), "\(source)", second, store.placeName,
                store.placeTimeZone.identifier, store.calculationMethod.rawValue, "\(store.asrMethod)",
                offsets, String(store.hijriOffset), "\(store.coordinate.latitude),\(store.coordinate.longitude)",
                AtharStore.dayStamp(for: now)].joined(separator: "|")
    }

    var body: some View {
        ZStack {
            AtharBackground()
            VStack(spacing: 14) {
                controls
                    .padding(.horizontal, Theme.gutter)
                GeometryReader { geo in
                    tableView(width: geo.size.width - Theme.gutter * 2)
                        .padding(.horizontal, Theme.gutter)
                }
            }
            .padding(.top, 8)
            .readableWidth(wide ? 900 : 680)
        }
        .navigationTitle(loc("الجدول الشهري"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: key) { table = buildTable() }
        .onChange(of: store.secondaryCity?.id) { _, id in if id == nil { source = .home } }
        // اليوم المظلَّل ينتقل إذا انقلب منتصف الليل والشاشة مفتوحة.
        .onReceive(ticker) { now = $0 }
    }

    // MARK: الضوابط

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                toggle([(true, loc("هجري")), (false, loc("ميلادي"))], selection: Binding(
                    get: { hijri },
                    set: { new in
                        guard new != hijri else { return }
                        hijri = new
                        monthShift = 0
                    }))
                if !wide {
                    Spacer(minLength: 0)
                    toggle([(Mode.prayers, loc("الصلوات")), (Mode.night, loc("الليل"))], selection: $mode)
                }
            }
            if let city = store.secondaryCity {
                toggle([(Source.home, store.placeName), (Source.second, city.name)], selection: $source, stretch: true)
            }
            monthHeader
        }
    }

    private var monthHeader: some View {
        HStack(spacing: 8) {
            navButton("chevron.backward", label: loc("الشهر السابق")) { monthShift -= 1 }
            Spacer(minLength: 0)
            VStack(spacing: 2) {
                Text(verbatim: table.title)
                    .font(Theme.display(18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(verbatim: table.span)
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if monthShift == 0 {
                navButton("chevron.forward", label: loc("الشهر التالي")) { monthShift += 1 }
            } else {
                Button {
                    withAnimation(Motion.snappy) { monthShift = 0 }
                    Haptics.tap(enabled: store.hapticsEnabled)
                } label: {
                    Text(loc("اليوم"))
                        .font(Theme.display(12, weight: .semibold))
                        .foregroundStyle(Theme.mark)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .overlay(Capsule().strokeBorder(Theme.mark, lineWidth: 1))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func navButton(_ icon: String, label: String, _ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(Motion.snappy) { action() }
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.mark)
                .frame(width: 34, height: 34)
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// مفتاحٌ مسطّح بخيارين أو أكثر: المختار مصمتٌ بلون العلامة، والباقي حبرٌ ليّن.
    private func toggle<T: Hashable>(_ options: [(T, String)], selection: Binding<T>,
                                     stretch: Bool = false) -> some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let value = options[i].0, title = options[i].1
                let on = selection.wrappedValue == value
                Button {
                    guard !on else { return }
                    withAnimation(Motion.snappy) { selection.wrappedValue = value }
                    Haptics.tap(enabled: store.hapticsEnabled)
                } label: {
                    Text(title)
                        .font(Theme.display(13, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? Theme.onAccent : Theme.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .frame(maxWidth: stretch ? .infinity : nil)
                        .background(Capsule().fill(on ? Theme.mark : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(3)
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
    }

    // MARK: الجدول

    private func tableView(width: CGFloat) -> some View {
        let dayWidth: CGFloat = wide ? 64 : 44
        let cols = columns
        let colWidth = max(36, (width - dayWidth) / CGFloat(max(1, cols.count)))
        let fmt = Self.timeFormatter(zone: table.zone)
        // رأسُ الجدول خارج التمرير بلا تعبئة: لا رقعةَ مسطّحة فوق تدرّج الخلفية،
        // والصفوف تُقصّ تحته بحدّ المنطقة المتمرّرة.
        return ScrollViewReader { proxy in
          VStack(spacing: 0) {
            headerRow(cols: cols, dayWidth: dayWidth, colWidth: colWidth)
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(table.rows) { row in
                        rowView(row, cols: cols, dayWidth: dayWidth, colWidth: colWidth, fmt: fmt)
                            .id(row.id)
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .clipped()
            .onChange(of: "\(table.title)|\(table.rows.count)") { _, _ in
                guard let today = table.rows.first(where: \.isToday) else {
                    proxy.scrollTo(table.rows.first?.id, anchor: .top)
                    return
                }
                proxy.scrollTo(today.id, anchor: .center)
            }
          }
        }
    }

    private func headerRow(cols: [Column], dayWidth: CGFloat, colWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            Text(loc("اليوم"))
                .frame(width: dayWidth)
            ForEach(cols, id: \.self) { c in
                Text(c.title)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .frame(width: colWidth)
            }
        }
        .font(Theme.display(11, weight: .semibold))
        .foregroundStyle(Theme.inkSoft)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 0.75) }
        .accessibilityHidden(true)
    }

    private func rowView(_ row: Row, cols: [Column], dayWidth: CGFloat, colWidth: CGFloat,
                         fmt: DateFormatter) -> some View {
        let ink: Color = row.isToday ? Theme.onAccent : Theme.ink
        return HStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(row.day.digits)
                    .font(.system(size: Theme.scaled(15, cap: 1.3), weight: .bold, design: Digits.design))
                    .monospacedDigit()
                    .foregroundStyle(ink)
                Text(row.weekday)
                    .font(Theme.display(10, weight: .medium))
                    .foregroundStyle(row.isToday ? Theme.onAccent : (row.isFriday ? Theme.mark : Theme.inkFaint))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: dayWidth)
            ForEach(cols, id: \.self) { c in
                Text(row.values[c].map { fmt.string(from: $0) } ?? "—")
                    .font(.system(size: Theme.scaled(14, cap: 1.25),
                                  weight: row.isToday ? .semibold : .regular, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(c == .prayer(.sunrise) && !row.isToday ? Theme.inkSoft : ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: colWidth)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(row.isToday ? Theme.mark : (row.isFriday ? Theme.mark.opacity(0.07) : Color.clear))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(row, cols: cols, fmt: fmt))
        .accessibilityAddTraits(row.isToday ? .isSelected : [])
    }

    private func accessibilityText(_ row: Row, cols: [Column], fmt: DateFormatter) -> String {
        let parts = cols.compactMap { c in row.values[c].map { "\(c.title) \(fmt.string(from: $0))" } }
        return ([row.fullDate] + parts).joined(separator: "، ")
    }

    // MARK: البناء

    /// يُبنى عند تبدّل المفتاح وحده، لا في كلّ رسم: ثلاثون حسابًا ونيّفٌ لكلّ شهر.
    private func buildTable() -> Table {
        let second = source == .second ? store.secondaryCity : nil
        let zone = second.flatMap { TimeZone(identifier: $0.tz) } ?? store.placeTimeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone

        // أيامُ الشهر بأرقامها في تقويمه، وكلُّ يومٍ ظهيرتُه بمنطقة المدينة.
        var days: [(day: Int, date: Date)] = []
        var title = ""
        if hijri {
            let t = Hijri.components(now)
            let (y, m) = Self.shift(year: t.year ?? 1448, month: t.month ?? 1, by: monthShift)
            for d in 1...Hijri.daysInMonth(year: y, month: m) {
                guard let g = Hijri.date(year: y, month: m, day: d) else { continue }
                let gc = Calendar.current.dateComponents([.year, .month, .day], from: g)
                if let noon = cal.date(from: DateComponents(year: gc.year, month: gc.month, day: gc.day, hour: 12)) {
                    days.append((d, noon))
                }
            }
            title = "\(Occasions.monthName(m)) \(y.digits)"
        } else {
            let start = cal.dateInterval(of: .month, for: now)?.start ?? now
            let first = cal.date(byAdding: .month, value: monthShift, to: start) ?? start
            let count = cal.range(of: .day, in: .month, for: first)?.count ?? 30
            for d in 0..<count {
                if let day = cal.date(byAdding: .day, value: d, to: first),
                   let noon = cal.date(byAdding: .hour, value: 12, to: day) {
                    days.append((d + 1, noon))
                }
            }
            title = Digits.string(Self.formatter("MMMM y", calendar: cal).string(from: first))
        }

        func times(_ d: Date) -> PrayerTimes? {
            second != nil ? store.secondaryPrayerTimes(for: d) : store.prayerTimes(for: d)
        }
        // يومٌ زائد في آخر الشهر: فجرُه نهايةُ ليلة اليوم الأخير.
        var all = days.map { times($0.date) }
        let after = days.last.flatMap { cal.date(byAdding: .day, value: 1, to: $0.date) }
        all.append(after.flatMap(times))

        let weekdayFmt = Self.formatter("EEE", calendar: cal)
        let fullFmt = Self.formatter("EEEE d MMMM", calendar: cal)
        var rows: [Row] = []
        for (i, entry) in days.enumerated() {
            var values: [Column: Date] = [:]
            if let t = all[i] {
                for p in Prayer.allCases { values[.prayer(p)] = t[p] }
                if let fajr = all[i + 1]?[.fajr], let q = t.qiyam(tomorrowFajr: fajr) {
                    values[.midnight] = q.midnight
                    values[.lastThird] = q.lastThird
                    values[.nightEnd] = q.end
                }
            }
            let weekday = cal.component(.weekday, from: entry.date)
            rows.append(Row(id: i, day: entry.day,
                            weekday: weekdayFmt.string(from: entry.date),
                            fullDate: Digits.string(fullFmt.string(from: entry.date)),
                            isFriday: weekday == 6,
                            isToday: cal.isDate(entry.date, inSameDayAs: now),
                            values: values))
        }

        // سطرٌ تحت العنوان بالتقويم الآخر: «١٢ ديسمبر – ١٠ يناير» أو «جمادى الآخرة – رجب».
        var span = ""
        if let a = days.first?.date, let b = days.last?.date {
            if hijri {
                let f = Self.formatter("d MMMM", calendar: cal)
                span = Digits.string("\(f.string(from: a)) – \(f.string(from: b))")
            } else {
                let ha = Hijri.components(a), hb = Hijri.components(b)
                let ma = Occasions.monthName(ha.month ?? 0), mb = Occasions.monthName(hb.month ?? 0)
                span = ma == mb ? ma : "\(ma) – \(mb)"
            }
        }
        return Table(title: title, span: span, rows: rows, zone: zone)
    }

    static func shift(year: Int, month: Int, by n: Int) -> (Int, Int) {
        let total = year * 12 + (month - 1) + n
        let y = Int((Double(total) / 12).rounded(.down))
        return (y, total - y * 12 + 1)
    }

    private static func formatter(_ format: String, calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Digits.locale
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = format
        return f
    }

    /// صيغة الشاشة نفسها بلا علامة الفترة: العمود يقول أصباحٌ هو أم مساء، والجدول ضيّق.
    private static func timeFormatter(zone: TimeZone) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Digits.locale
        f.dateFormat = "h:mm"
        f.timeZone = zone
        return f
    }
}
