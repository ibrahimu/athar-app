import SwiftUI

// MARK: - كل الأقسام

/// شاشة تجمع أقسام التطبيق كلها في أربع عائلات — القرآن، الصلاة والعبادة، الذكر والعلم، الأدوات —
/// فما لا يسعه الشريط السفلي (خمسة فقط) يبقى في متناول اليد هنا، والحاضر في الشريط يُميَّز بعلامة.
///
/// «الحبر الملوّن»: بلاطاتٌ على الورق بحدٍّ شعري (عمودان، وثلاثة على الشاشة العريضة)، في كلّ
/// بلاطة رقاقةُ أيقونةٍ مصبوغة بلون القسم أو بلون الطابع (اختيار «موحّد/متعدّد»)، ورؤوس العائلات
/// نقطةٌ ملوّنة وعنوانٌ بالحبر — حياةُ الألوان في العلامات، لا في أسطح البطاقات.
struct SectionsView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    /// تبديل التبويب الحيّ — تمرّره «اليوم» كي لا تُدفع نسخة ثانية من قسم قائم في الشريط.
    var onOpenTab: ((AppTab) -> Void)? = nil

    private var wide: Bool { sizeClass == .regular }

    /// يتبدّل مع الطابع والتوحيد والشريط — لإعادة بناء الشبكات الكسولة التي تخبّئ بلاطاتها.
    private var gridKey: String {
        "\(store.effectiveTheme.rawValue)-\(store.unifyIcons)-\(store.visibleTabs.map(\.rawValue).joined())"
    }

    var body: some View {
        ZStack {
            AtharBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    // البحث في الصدر: من يعرف ما يطلب لا يُكلَّف تصفّح إحدى وعشرين بلاطة
                    // ليصل إليه — حرفان يبلغانه الآية والحديث والذكر والحكم من مكان واحد.
                    InkGroup {
                        NavigationLink { GlobalSearchView() } label: {
                            InkRow(icon: "magnifyingglass",
                                   tint: Theme.accent(for: "sea"),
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

                    VStack(alignment: .leading, spacing: 10) {
                        InkGroupTitle(loc("التخصيص"))
                        InkGroup {
                            // تُفتح على محرّر الشريط نفسه، لا على أوّل «المظهر» وهو في ثامن مجموعاته.
                            NavigationLink { AppearanceView(focus: .tabBar) } label: {
                                InkRow(icon: "square.grid.2x2",
                                       tint: Theme.accent(for: "dusk"),
                                       title: loc("ترتيب الشريط السفلي"),
                                       subtitle: loc("اختر الأقسام الخمسة التي تظهر أسفل الشاشة. أي قسم هنا يمكن إضافته إلى الشريط"))
                            }
                            .buttonStyle(.plain)
                            InkDivider()
                            NavigationLink { AppearanceView(focus: .homeCards) } label: {
                                InkRow(icon: "rectangle.stack",
                                       tint: Theme.accent(for: "dawn"),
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

    /// عائلةٌ: رأسها نقطةٌ ملوّنة وعنوان، وتحته بلاطاتها — عمودان على الهاتف وثلاثة على العريضة.
    private func group(title: String, tabs: [AppTab]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            InkGroupTitle(title)
            // محاذاة علوية: البلاطات متساوية الارتفاع بحجز سطرَي الوصف.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                                     count: wide ? 3 : 2),
                      spacing: 12) {
                ForEach(tabs) { tab in sectionLink(tab) }
            }
            .id(gridKey)
        }
    }

    /// الأقسام الغائبة عن الشريط تُدفع هنا؛ أما الحاضرة فيه فيُبدَّل إليها ويُغلق هذا المكدّس،
    /// وإلا صار للمصحف والصلاة نسختان بحالتين منفصلتين.
    @ViewBuilder
    private func sectionLink(_ tab: AppTab) -> some View {
        let inBar = store.visibleTabs.contains(tab)
        let tile = SectionTile(tab: tab, tint: Theme.accent(for: tab.accentKey), inBar: inBar)
        if inBar, let open = onOpenTab {
            Button { open(tab); dismiss() } label: { tile }
                .pressable()
        } else {
            NavigationLink { SectionDestination(tab: tab) } label: { tile }
                .pressable()
        }
    }
}

// MARK: - رقاقة القسم

/// رقاقة أيقونة القسم: كـ`IconChip` تمامًا (دائرةٌ مصمتة خفيفة بلون القسم والرمز بلونه)،
/// غير أنها ترسم رمز التبويب نفسه — فالصلاة سجّادة والحج كعبة كما في الشريط السفلي.
struct TabChip: View {
    let tab: AppTab
    var tint: Color = Theme.mark
    var size: IconChip.Size = .lg

    var body: some View {
        let c = Theme.iconTint(tint)
        TabGlyph(tab: tab, size: size.rawValue * 0.42)
            .foregroundStyle(c)
            .frame(width: size.rawValue, height: size.rawValue)
            .background(Circle().fill(Theme.chipFill(c)))
            .accessibilityHidden(true)
    }
}

/// شارة «في الشريط»: كلمةٌ صغيرة بلون العلامة على صبغةٍ خفيفة جدًّا منه — بلا حدّ ولا ظلّ.
/// الصبغة أخفّ من صبغة الرقاقات (٨٪) والخط ١١ كي يبلغ النصّ تباين ٤٫٥:١ في الوضعين.
struct InBarBadge: View {
    var body: some View {
        Text(loc("في الشريط"))
            .font(Theme.display(11, weight: .semibold))
            .foregroundStyle(Theme.mark)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(Theme.mark.opacity(0.08)))
            .accessibilityHidden(true)
    }
}

// MARK: - بطاقة قسم

/// بلاطة قسم (في «الأقسام» و«أقسام أخرى» في «اليوم»): ورقٌ بحدٍّ شعري، ورقاقةُ أيقونةٍ
/// مصبوغة بلون القسم، والاسم بالحبر ووصفه باهت، وشارة «في الشريط» الصغيرة إن كان فيه.
struct SectionTile: View {
    let tab: AppTab
    /// لون القسم — يُمرَّر قيمةً من الأب ليُعاد الرسم فور تبديل الطابع أو «موحّد/متعدّد».
    var tint: Color
    /// حاضر في الشريط السفلي — يُميَّز بشارة صغيرة، فيعرف المستخدم أين يجده.
    var inBar: Bool = false

    var body: some View {
        AtharCard(padding: 14, elevation: .e0) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                HStack(alignment: .top, spacing: 4) {
                    TabChip(tab: tab, tint: tint, size: .lg)
                    Spacer(minLength: 4)
                    if inBar { InBarBadge() }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(tab.title)
                        .font(Theme.display(15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(tab.blurb)
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkFaint)
                        // يُحجز سطران دائمًا، فتشترك بلاطات الصفّ في ارتفاع واحد وإن كان وصف
                        // إحداها سطرًا واحدًا وجارتها سطرين.
                        .lineLimit(2, reservesSpace: true)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@", tab.title, tab.blurb))
        .accessibilityValue(inBar ? loc("في الشريط") : "")
        .accessibilityHint(inBar ? loc("ينتقل إلى تبويبه") : "")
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
