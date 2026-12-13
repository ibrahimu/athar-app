import SwiftUI

// MARK: - كل الأقسام

/// شاشة تجمع أقسام التطبيق كلها في أربع عائلات — القرآن، الصلاة والعبادة، الذكر والعلم، الأدوات —
/// فما لا يسعه الشريط السفلي (خمسة فقط) يبقى في متناول اليد هنا، والحاضر في الشريط يُميَّز بعلامة.
///
/// فهرسٌ هادئ كفهرس المصحف: كل عائلةٍ صفوفٌ على سطحٍ مسطّح بفواصل شعرية، الأيقونة حبرٌ
/// رفيع، والحاضر في الشريط نقطة حبرٍ وكلمة خافتة — لا بلاطات ملوّنة ولا دوائر مصبوغة.
struct SectionsView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    /// تبديل التبويب الحيّ — تمرّره «اليوم» كي لا تُدفع نسخة ثانية من قسم قائم في الشريط.
    var onOpenTab: ((AppTab) -> Void)? = nil

    private var wide: Bool { sizeClass == .regular }

    /// بداية نصّ الصفّ: هامش السطح + الأيقونة + الفُرجة — منها تبدأ الفواصل.
    private static let textInset: CGFloat = Theme.Space.lg + 24 + Theme.Space.md

    var body: some View {
        ZStack {
            AtharBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // البحث في الصدر: من يعرف ما يطلب لا يُكلَّف تصفّح إحدى وعشرين بلاطة
                    // ليصل إليه — حرفان يبلغانه الآية والحديث والذكر والحكم من مكان واحد.
                    inkGroup {
                        NavigationLink { GlobalSearchView() } label: {
                            linkRow(icon: "magnifyingglass",
                                    title: loc("البحث في كل شيء"),
                                    subtitle: loc("آية أو حديث أو ذكر أو حكم أو اسم — من مكان واحد"))
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(AppTab.Group.allCases, id: \.self) { g in
                        let tabs = AppTab.sections.filter { $0.group == g }
                        if !tabs.isEmpty {
                            group(title: g.title, tabs: tabs)
                        }
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        groupTitle(loc("التخصيص"))
                        inkGroup {
                            // تُفتح على محرّر الشريط نفسه، لا على أوّل «المظهر» وهو في ثامن مجموعاته.
                            NavigationLink { AppearanceView(focus: .tabBar) } label: {
                                linkRow(icon: "square.grid.2x2",
                                        title: loc("ترتيب الشريط السفلي"),
                                        subtitle: loc("اختر الأقسام الخمسة التي تظهر أسفل الشاشة. أي قسم هنا يمكن إضافته إلى الشريط"))
                            }
                            .buttonStyle(.plain)
                            SettingsDivider(inset: Self.textInset)
                            NavigationLink { AppearanceView(focus: .homeCards) } label: {
                                linkRow(icon: "rectangle.stack",
                                        title: loc("بطاقات شاشة اليوم"),
                                        subtitle: loc("رتّب ما يظهر في «اليوم» أو أخفِ ما لا تحتاجه"))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 6)
                .padding(.bottom, 30)
                .readableWidth(wide ? 1000 : 620)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("الأقسام"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    /// الأقسام الغائبة عن الشريط تُدفع هنا؛ أما الحاضرة فيه فيُبدَّل إليها ويُغلق هذا المكدّس،
    /// وإلا صار للمصحف والصلاة نسختان بحالتين منفصلتين.
    private func group(title: String, tabs: [AppTab]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            groupTitle(title)
            inkGroup {
                // عمودان داخل السطح نفسه على الشاشة العريضة، كفهرس السور.
                if wide && tabs.count > 1 {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 0, alignment: .top),
                                        GridItem(.flexible(), spacing: 0, alignment: .top)],
                              spacing: 0) {
                        ForEach(Array(tabs.enumerated()), id: \.element) { i, tab in
                            sectionLink(tab, divider: i >= 2)
                        }
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(tabs.enumerated()), id: \.element) { i, tab in
                            sectionLink(tab, divider: i > 0)
                        }
                    }
                }
            }
            .id("\(store.effectiveTheme.rawValue)-\(store.unifyIcons)-\(store.visibleTabs.map(\.rawValue).joined())")
        }
    }

    private func sectionLink(_ tab: AppTab, divider: Bool) -> some View {
        let inBar = store.visibleTabs.contains(tab)
        let row = SectionRow(tab: tab, inBar: inBar)
        return VStack(spacing: 0) {
            if divider { SettingsDivider(inset: Self.textInset) }
            if inBar, let open = onOpenTab {
                Button { open(tab); dismiss() } label: { row }
                    .buttonStyle(.plain)
            } else {
                NavigationLink { SectionDestination(tab: tab) } label: { row }
                    .buttonStyle(.plain)
            }
        }
    }

    // MARK: لبنات الفهرس

    /// سطحٌ مسطّح واحد بحدٍّ شعري، بلا صبغة ولا ظلّ — تُرصّ فيه الصفوف.
    private func inkGroup<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing: 0) { content() }
            .background(CardSurface(radius: Theme.Radius.md, elevation: .e0))
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
    }

    private func groupTitle(_ text: String) -> some View {
        Text(text)
            .font(Theme.display(13, weight: .semibold))
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private func linkRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            IconChip(icon: icon, size: .sm)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.sm)
            Image(systemName: "chevron.forward")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Space.lg)
        .padding(.vertical, 13)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@", title, subtitle))
    }
}

// MARK: - صفّ قسم

/// صفّ قسمٍ في فهرس الأقسام: رمزه بالحبر الليّن، واسمه ووصفه، والحاضر في الشريط
/// نقطة حبرٍ صغيرة وكلمة خافتة.
private struct SectionRow: View {
    let tab: AppTab
    var inBar: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            // الصلاة والحج رمزاهما مرسومان (سجّادة وكعبة)، فيُرسمان بإطار IconChip الصغير نفسه.
            TabGlyph(tab: tab, size: 16)
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(tab.title)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(tab.blurb)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.sm)
            if inBar {
                HStack(spacing: 5) {
                    InkDot(state: .inked, size: 6)
                    Text(loc("في الشريط"))
                        .font(Theme.display(11, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
            Image(systemName: "chevron.forward")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Space.lg)
        .padding(.vertical, 13)
        .frame(minHeight: 56, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@", tab.title, tab.blurb))
        .accessibilityValue(inBar ? loc("في الشريط") : "")
    }
}

// MARK: - بطاقة قسم

/// بلاطة قسمٍ مستقلّة (تستعملها «اليوم») بلغة الحبر: رمزٌ بالحبر الليّن بلا دائرةٍ مصبوغة.
struct SectionTile: View {
    let tab: AppTab
    /// باقٍ للتوافق مع من يمرّره؛ البلاطة حبرٌ لا يُصبغ.
    var tint: Color
    /// حاضر في الشريط السفلي — يُميَّز بنقطة صغيرة وكلمة، فيعرف المستخدم أين يجده.
    var inBar: Bool = false

    var body: some View {
        AtharCard(padding: 14) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                HStack(alignment: .top) {
                    TabGlyph(tab: tab, size: 18)
                        .foregroundStyle(Theme.inkSoft)
                        .frame(width: 26, height: 26)
                        .accessibilityHidden(true)
                    Spacer(minLength: 4)
                    if inBar {
                        HStack(spacing: 4) {
                            InkDot(state: .inked, size: 5)
                            Text(loc("في الشريط"))
                        }
                        .font(Theme.display(10, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                    }
                }
                Text(tab.title)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(tab.blurb)
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
                    // يُحجز سطران دائمًا، فتشترك بلاطات الصفّ في ارتفاع واحد وإن كان وصف
                    // إحداها سطرًا واحدًا وجارتها سطرين.
                    .lineLimit(2, reservesSpace: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - وجهة القسم

/// يفتح القسم داخل مكدّس «الأقسام» نفسه — بلا مكدّس ثانٍ ولا شريط عنوان مكرّر.
struct SectionDestination: View {
    let tab: AppTab

    var body: some View {
        Group {
            switch tab {
        case .home:       HomeView(onOpenTab: { _ in }, embedded: true)
        case .mushaf:     MushafView(embedded: true)
        case .adhkar:     AdhkarIndexView(embedded: true)
        case .prayer:     PrayerViewEmbedded()
        case .live:       LiveView()
        case .radio:      RadioView()
        case .tasbih:     TasbihView(embedded: true)
        case .hajj:       HajjView(embedded: true)
        case .qibla:      QiblaView()
        case .hifz:       HifzView()
        case .recitation: RecitationView()
        case .khatmah:    KhatmahView()
        case .wird:       WirdView()
        case .hadith:     HadithView()
        case .phrases:    PhrasesView()
        case .names:      NamesView()
        case .ahkam:      AhkamView()
        case .prayerLog:  PrayerLogView()
        case .calendar:   HijriCalendarView()
        case .zakat:      ZakatView()
        case .giving:     GivingView()
        case .wallet:     WalletCardsView()
        case .sunan:      SunanView()
        case .ramadan: RamadanView()
        case .friday:     FridayView()
        case .settings:   SettingsView(embedded: true)
            }
        }
        // شاشة مدفوعة من «الأقسام» لا تحتاج شريط التبويبات فوقها — بعضها كان يبقيه
        // لأنه لا يعرف isRootTab، فيظهر الشريط على المصحف المضمَّن والقبلة وغيرهما.
        .toolbar(.hidden, for: .tabBar)
    }
}

/// الصلاة تحتاج المخزن في مُهيّئها، فتُبنى في غلافٍ صغير.
private struct PrayerViewEmbedded: View {
    @EnvironmentObject private var store: AtharStore
    var body: some View { PrayerView(embedded: true, store: store) }
}
