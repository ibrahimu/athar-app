import SwiftUI
import WidgetKit

struct RamadanView: View {
    var isRootTab = false
    @EnvironmentObject private var store: AtharStore
    @Environment(\.colorScheme) private var scheme
    @State private var customizing = false
    private var preferences: RamadanPreferences { store.ramadanPreferences }
    private var tint: Color {
        guard preferences.followsAppTheme == false else { return Theme.mark }
        let p = preferences.color.palette.accent
        return Color(hex: scheme == .dark ? p.dark : p.light)
    }
    // ضبطُ اليد يخصّ رمضانَ سنتِه وحده — يحكم فيه المتجر، فلا تفترق الشاشة وورقة الضبط.
    private var start: Date { store.ramadanStart }
    private var length: Int { store.ramadanLength }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if store.showsRamadanOffer { RamadanModeOfferRow() }
                AtharCard(padding: 18, elevation: .e0) {
                    HStack(alignment: .top, spacing: 14) {
                        chip(preferences.icon, size: .lg)
                        VStack(alignment: .leading, spacing: 7) {
                            Text("رمضان مع أثر")
                                .font(Theme.display(22, weight: .bold)).foregroundStyle(Theme.ink)
                            HStack(spacing: 5) {
                                Image(systemName: "location.fill")
                                    .font(.system(size: Theme.scaled(10), weight: .semibold))
                                    .foregroundStyle(chipTint)
                                    .accessibilityHidden(true)
                                Text(store.placeName)
                            }
                            .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                InkGroupTitle("يومك في رمضان", tint: chipTint)
                    .padding(.top, 8)
                // الأبواب صفوفٌ في مجموعةٍ مسطّحة واحدة (InkGroup) بفواصل شعرية — نسقُ فهرس المصحف.
                let shown = preferences.sections.filter { !preferences.hidden.contains($0) }
                if !shown.isEmpty {
                    InkGroup {
                        ForEach(Array(shown.enumerated()), id: \.element) { i, section in
                            if i > 0 { InkDivider() }
                            content(section)
                        }
                    }
                }
                InkGroupTitle(loc("وضع رمضان"), tint: chipTint)
                    .padding(.top, 8)
                RamadanModeRows()
            }
            .padding(Theme.gutter).readableWidth(620)
        }
        .modifier(PaperTopEdge())
        .background {
            AtharBackground(tint: Theme.accent, motif: false)
                .overlay { PaperMotif(tint: Theme.accent, pattern: preferences.pattern).opacity(0.45).allowsHitTesting(false) }
        }
        .navigationTitle("رمضان")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .toolbar { ToolbarItem(placement: .primaryAction) {
            Button { customizing = true } label: { Image(systemName: "slider.horizontal.3") }
                .accessibilityLabel("تخصيص صفحة رمضان")
        } }
        .tint(tint)
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $customizing) { RamadanCustomizationView().atharSheetChrome() }
    }

    @ViewBuilder private func content(_ section: RamadanSection) -> some View {
        switch section {
        case .timetable:
            NavigationLink { RamadanTimetableView(start: start, count: length) } label: {
                tile("إمساكية رمضان", detail: "\(store.placeName) · \(length.digits) يومًا", icon: "calendar")
            }.buttonStyle(.plain)
        case .qada:
            NavigationLink { FastingQadaView() } label: {
                tile("قضاء الصيام", detail: "الأيام المتبقية: \(store.fastingDaysOwed.digits)", icon: "calendar.badge.clock")
            }.buttonStyle(.plain)
        case .readings:
            NavigationLink { ReadingPathsView() } label: {
                tile("قراءاتي", icon: "signpost.right")
            }.buttonStyle(.plain)
        case .qiyam:
            NavigationLink { QiyamReaderView() } label: {
                tile("مصحف القيام", icon: "book.pages")
            }.buttonStyle(.plain)
        case .adhkar:
            NavigationLink { AdhkarIndexView(embedded: true) } label: {
                tile("الأذكار", icon: "sparkles")
            }.buttonStyle(.plain)
        }
    }
    /// صفّ الباب بنسق InkRow: رقاقةٌ ملوّنة بلون رمضان (لون الطابع، أو اللون الذي اختاره
    /// صاحبُ الصفحة)، وعنوانٌ بالحبر ووصفٌ باهت، وسهم.
    private func tile(_ title: String, detail: String? = nil, icon: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            chip(icon, size: .md)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.display(16, weight: .medium)).foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail).font(Theme.display(12)).foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold)).foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// لون رقائق الصفحة: لونُ رمضان المختار صراحةً يغلب، وإلا فلون العلامة بحسب
    /// اختيار «موحّد/متعدّد» كسائر الأيقونات.
    private var chipTint: Color {
        preferences.followsAppTheme == false ? tint : Theme.iconTint(Theme.mark)
    }

    /// رقاقة الأيقونة بنسيج IconChip (دائرةٌ خفيفة من اللون والرمز بلونه) مع احترام لون رمضان.
    private func chip(_ icon: String, size: IconChip.Size) -> some View {
        Image(systemName: icon)
            .font(.system(size: size.rawValue * 0.44, weight: .medium))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(chipTint)
            .frame(width: size.rawValue, height: size.rawValue)
            .background(Circle().fill(Theme.chipFill(chipTint)))
            .accessibilityHidden(true)
    }
}

private struct RamadanCustomizationView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    private func binding<T>(_ key: WritableKeyPath<RamadanPreferences, T>) -> Binding<T> {
        Binding(get: { store.ramadanPreferences[keyPath: key] }, set: { value in
            var p = store.ramadanPreferences; p[keyPath: key] = value; store.ramadanPreferences = p
        })
    }
    private var date: Binding<Date> {
        Binding(get: { store.ramadanStart }, set: { store.setRamadanManual(start: $0) })
    }
    private var manualLength: Binding<Int?> {
        Binding(get: { store.ramadanManual.length }, set: { store.setRamadanManual(length: $0) })
    }
    var body: some View {
        NavigationStack {
            Form {
                // بداية الشهر أولًا: تصحيح اليوم الأول يسوق الإمساكية كلها، والهوية زينةٌ آخرًا.
                dateSection
                cardsSection
                appearanceSection
            }
            .scrollContentBackground(.hidden)
            .background { AtharBackground(tint: Theme.accent) }
            .font(Theme.display(15))
            .foregroundStyle(Theme.ink)
            .tint(Theme.mark)
            .environment(\.defaultMinListRowHeight, 50)
            .environment(\.editMode, .constant(.active))
            .environment(\.timeZone, store.placeTimeZone)
            .environment(\.locale, Digits.locale)
            .navigationTitle("رمضان على طريقتك")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
    private var appearanceSection: some View {
                Section("الهوية الرمضانية") {
                    Toggle("استخدام لون التطبيق", isOn: Binding(
                        get: { store.ramadanPreferences.followsAppTheme != false },
                        set: { value in
                            var p = store.ramadanPreferences; p.followsAppTheme = value; store.ramadanPreferences = p
                        }
                    ))
                    if store.ramadanPreferences.followsAppTheme == false {
                        Picker("لون التفاصيل", selection: binding(\.color)) { ForEach(AppTheme.allCases) { Text($0.title).tag($0) } }
                    }
                    Picker("النقش", selection: binding(\.pattern)) { ForEach(BackgroundPattern.allCases) { Text($0.title).tag($0) } }
                    Picker("أيقونة القسم", selection: binding(\.icon)) {
                        ForEach(RamadanPreferences.icons, id: \.self) { Image(systemName: $0).tag($0) }
                    }
                }.listRowBackground(Theme.surface)
    }

    private var dateSection: some View {
                Section {
                    DatePicker("أول أيام رمضان", selection: date, displayedComponents: .date)
                    Picker("عدد الأيام", selection: manualLength) {
                        Text("حسب التقويم").tag(Optional<Int>.none)
                        Text(loc("%1$@ يومًا", 29.counterText)).tag(Optional(29)); Text(loc("%1$@ يومًا", 30.counterText)).tag(Optional(30))
                    }
                    Button("العودة إلى التاريخ المحسوب") { store.clearRamadanManual() }
                } header: { Text("بداية الشهر") }
                .listRowBackground(Theme.surface)
    }

    private var cardsSection: some View {
                Section("البطاقات") {
                    ForEach(store.ramadanPreferences.sections) { section in
                        Toggle(section.title, isOn: Binding(get: { !store.ramadanPreferences.hidden.contains(section) }, set: { visible in
                            var p = store.ramadanPreferences
                            if visible { p.hidden.remove(section) } else { p.hidden.insert(section) }
                            store.ramadanPreferences = p
                        }))
                    }.onMove { from, to in
                        var p = store.ramadanPreferences; p.sections.move(fromOffsets: from, toOffset: to); store.ramadanPreferences = p
                    }.listRowBackground(Theme.surface)
                }
    }

}

struct FastingQadaView: View {
    @EnvironmentObject private var store: AtharStore
    @State private var lastValue: Int?
    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    IconChip(icon: "calendar.badge.clock", size: .md)
                    Text(loc("قضاء الصيام")).font(Theme.display(22, weight: .bold))
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                // رقمٌ غربيّ كسائر التطبيق: يُمرَّر نصًّا جاهزًا إلى loc() فلا تصوغه لغة الجهاز «١٢».
                Text(loc("الأيام المتبقية: %1$@", store.fastingDaysOwed.counterText)).font(Theme.display(20))
                    .foregroundStyle(store.fastingDaysOwed > 0 ? Theme.mark : Theme.inkSoft)
                Stepper(loc("عدد الأيام المتبقية"), value: Binding(get: { store.fastingDaysOwed }, set: { store.fastingDaysOwed = $0; lastValue = nil }), in: 0...10000)
                Button(loc("سجّل إتمام يوم قضاء")) {
                    lastValue = store.fastingDaysOwed; store.fastingDaysOwed -= 1
                }.disabled(store.fastingDaysOwed == 0)
                if let lastValue {
                    Button(loc("تراجع عن آخر تسجيل")) { store.fastingDaysOwed = lastValue; self.lastValue = nil }
                }
            }
            .listRowBackground(Theme.surface)
        }
        .scrollContentBackground(.hidden)
        .background { AtharBackground(tint: Theme.accent) }
        .font(Theme.display(15)).foregroundStyle(Theme.ink).tint(Theme.mark)
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(loc("قضاء الصيام")).environment(\.layoutDirection, .rightToLeft)
    }
}

struct RamadanTimetableView: View {
    let start: Date
    let count: Int
    @EnvironmentObject private var store: AtharStore
    private var days: [Date] { RamadanCalendar.dates(start: start, count: count, zone: store.placeTimeZone) }
    /// «8 فبراير 2027» — عربيًّا بأرقامٍ غربية كسائر تواريخ التطبيق. كان يخرج
    /// «8 Feb 2027» لأن `FormatStyle` بـ`ar_SA` وحدها تُبقي أسماء الأشهر بلسان
    /// النظام على المحاكي وتُخرج الأرقامَ هندية على جهازٍ عربيّ.
    private func gregorian(_ day: Date) -> String {
        Self.formatter("d MMMM yyyy", zone: store.placeTimeZone).string(from: day)
    }

    private func clock(_ date: Date?) -> String {
        guard let date else { return "غير متاح" }
        return Self.formatter("h:mm a", zone: store.placeTimeZone).string(from: date)
    }

    /// منسّقٌ لكل صيغةٍ ومنطقة يُبنى مرّةً: كان يُبنى لكل يومٍ ولكل وقتٍ في الإمساكية.
    @MainActor private static var formatters: [String: DateFormatter] = [:]
    @MainActor private static func formatter(_ format: String, zone: TimeZone) -> DateFormatter {
        let key = format + "|" + zone.identifier + "|" + Digits.style.rawValue
        if let f = formatters[key] { return f }
        let f = DateFormatter()
        f.locale = Digits.locale
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = zone
        f.dateFormat = format
        formatters[key] = f
        return f
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Text(store.placeName).font(Theme.display(24, weight: .bold))
                Text("الإمساك هنا عند أذان الفجر")
                    .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                NavigationLink("ضبط المدينة والمواقيت") { PrayerSettingsView() }
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.mark)
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    let times = store.prayerTimes(for: day)
                    AtharCard(padding: 16, elevation: .e0) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                InkHeaderDot(size: 7)
                                Text(verbatim: "\((index + 1).counterText) رمضان").font(Theme.display(17, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                Spacer()
                                Text(gregorian(day)).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            }
                            ForEach([Prayer.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha], id: \.self) { prayer in
                                // الإمساك والإفطار هما ما يُطلب من الإمساكية، فيُميَّزان بلون العلامة.
                                let key = prayer == .fajr || prayer == .maghrib
                                HStack {
                                    Text(prayer == .fajr ? "الفجر · الإمساك" : prayer == .maghrib ? "المغرب · الإفطار" : prayer.title)
                                        .foregroundStyle(key ? Theme.ink : Theme.inkSoft)
                                    Spacer(); Text(clock(times?[prayer])).monospacedDigit()
                                        .foregroundStyle(key ? Theme.mark : Theme.inkSoft)
                                }.font(Theme.display(14, weight: key ? .semibold : .regular))
                            }
                        }
                    }
                }
            }.padding(Theme.gutter).readableWidth(620)
        }
        .modifier(PaperTopEdge())
        .background { AtharBackground(tint: Theme.accent) }
        .navigationTitle("إمساكية رمضان").navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft).environment(\.timeZone, store.placeTimeZone)
    }
}

// MARK: - وضع رمضان

/// التفعيل من أيّ موضع: يُلبَس الطابع، ويُطلب إذنُ التنبيهات، وتُعاد الجدولة والودجات.
@MainActor
enum RamadanModeActions {
    static func activate(_ store: AtharStore) {
        store.activateRamadanMode()
        WidgetCenter.shared.reloadAllTimelines()
        Task {
            _ = await Reminders.requestAuthorization()
            await Reminders.rescheduleAll(store: store)
        }
    }
    static func deactivate(_ store: AtharStore) {
        store.deactivateRamadanMode()
        WidgetCenter.shared.reloadAllTimelines()
        Task { await Reminders.rescheduleAll(store: store) }
    }
}

/// عرضُ «فعّل وضع رمضان» المختصر: زرٌّ بعنوانه وزرُّ ردٍّ — في «اليوم» وأعلى صفحة رمضان.
struct RamadanModeOfferRow: View {
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(Motion.smooth) { RamadanModeActions.activate(store) }
            } label: {
                HStack(spacing: 10) {
                    IconChip(icon: "moon.stars.fill", tint: Theme.accent(for: "dusk"), size: .sm)
                    Text(loc("فعّل وضع رمضان"))
                        .font(Theme.display(14, weight: .semibold)).foregroundStyle(Theme.mark)
                    Spacer(minLength: 6)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                withAnimation(Motion.smooth) { store.dismissRamadanOffer() }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: Theme.scaled(12), weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(loc("إغلاق"))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.75))
    }
}

/// صفوف الوضع في صفحة رمضان: المفتاح، والعودة إلى الطابع السابق ما دام النيليّ ملبوسًا.
private struct RamadanModeRows: View {
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        InkGroup {
            InkRow(icon: "moon.stars.fill", tint: Theme.accent(for: "dusk"), title: loc("وضع رمضان")) {
                Toggle("", isOn: Binding(
                    get: { store.ramadanMode },
                    set: { on in
                        if on { RamadanModeActions.activate(store) } else { RamadanModeActions.deactivate(store) }
                    }))
                .labelsHidden()
                .accessibilityLabel(loc("وضع رمضان"))
            }
            if store.ramadanMode, store.ramadanPreviousTheme != nil, store.appTheme == RamadanMode.theme {
                InkDivider()
                Button {
                    withAnimation(Motion.smooth) {
                        store.revertRamadanTheme()
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                } label: {
                    InkRow(icon: "paintpalette.fill", tint: Theme.accent(for: "gold"), title: loc("استعادة طابعك")) {
                        EmptyView()
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .animation(Motion.smooth, value: store.ramadanMode)
    }
}
