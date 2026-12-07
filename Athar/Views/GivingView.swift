import SwiftUI

/// «العطاء»: اختيار أثر لليوم، ثم أبواب منصة إحسان، ثم المنصات الرسمية الأخرى.
///
/// الصفحة دليلٌ لا وسيط: لا مال يمرّ بأثر ولا حساب يُفتح فيه — كل زرٍّ يفتح صفحة
/// الجهة الرسمية نفسها في المتصفح، والتبرع يتمّ هناك.
struct GivingView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.openURL) private var openURL
    var isRootTab = false

    @State private var permissionDenied = false

    private var gold: Color { Theme.accent(for: "gold") }

    var body: some View {
        ZStack {
            AtharBackground(tint: gold, secondary: Theme.accent)
            ScrollView {
                VStack(spacing: 20) {
                    GivingPickCard(detailed: true).appearStagger(0)
                    ehsanSection.appearStagger(1)
                    platformsSection.appearStagger(2)
                    reminderSection.appearStagger(3)
                    footnote.appearStagger(4)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 34)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("العطاء"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .alert(loc("الإشعارات متوقفة"), isPresented: $permissionDenied) {
            Button(loc("فتح الإعدادات")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button(loc("later"), role: .cancel) {}
        } message: {
            Text(loc("لتفعيل التذكير، اسمح للتطبيق بالإشعارات من إعدادات الجهاز."))
        }
    }

    // MARK: إحسان

    private var ehsanSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: loc("منصة إحسان"), tint: gold)
            AtharCard(padding: 16, tint: gold) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 14) {
                        EhsanLogoMark(height: 54)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(loc("المنصة الوطنية للعمل الخيري"))
                                .font(Theme.display(16, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            Text(loc("منصة حكومية تشرف عليها «سدايا». تختار الحالة أو المشروع، ويصل تبرعك عبر جهات معتمدة."))
                                .font(Theme.display(12))
                                .foregroundStyle(Theme.inkSoft)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                        ForEach(Giving.doors) { door in
                            Button { open(door.url) } label: { doorTile(door) }
                                .pressable()
                                .accessibilityLabel(door.title)
                                .accessibilityHint(loc("يفتح منصة إحسان"))
                        }
                    }

                    Button { open(Giving.ehsanURL) } label: {
                        HStack(spacing: 6) {
                            Text(loc("افتح منصة إحسان"))
                            Image(systemName: "arrow.up.forward").font(.system(size: 11, weight: .bold))
                        }
                        .font(Theme.display(14, weight: .semibold))
                        .softButton(gold)
                    }
                    .pressable()
                }
            }
        }
    }

    private func doorTile(_ door: GivingDoor) -> some View {
        let tint = Theme.accent(for: door.accent)
        return VStack(alignment: .leading, spacing: 8) {
            IconChip(icon: door.icon, tint: tint, size: .sm)
            Text(door.title)
                .font(Theme.display(14, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let service = door.service {
                Text(loc("خدمة %1$@", service))
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
            .strokeBorder(tint.opacity(0.16), lineWidth: 0.6))
    }

    // MARK: المنصات الأخرى

    private var platformsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: loc("منصات رسمية أخرى"), tint: Theme.accent)
            SettingsCard {
                ForEach(Array(Giving.platforms.enumerated()), id: \.element.id) { i, platform in
                    Button { open(platform.url) } label: {
                        HStack(spacing: 13) {
                            IconChip(icon: platform.icon, tint: Theme.accent(for: platform.accent), size: .sm)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(platform.name)
                                    .font(Theme.display(16, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                Text(platform.detail)
                                    .font(Theme.display(12))
                                    .foregroundStyle(Theme.inkSoft)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(platform.owner)
                                    .font(Theme.display(11))
                                    .foregroundStyle(Theme.inkFaint)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "arrow.up.forward")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.inkFaint)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(loc("يفتح موقع المنصة"))
                    SettingsDivider()
                }
                // حاسبة الزكاة آخرُ صفوف البطاقة بنسقها نفسه — كانت رابطًا سائبًا بين قسمين.
                NavigationLink { ZakatView() } label: {
                    HStack(spacing: 13) {
                        IconChip(icon: "plus.forwardslash.minus", tint: Theme.accent, size: .sm)
                        Text(loc("احسب زكاتك أولًا في حاسبة الزكاة"))
                            .font(Theme.display(16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: التذكير

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: loc("تذكير العطاء"), tint: Theme.accent(for: "dusk"))
            SettingsCard {
                ForEach(Array(GivingReminder.allCases.enumerated()), id: \.element.id) { i, mode in
                    Button { choose(mode) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: store.givingReminder == mode ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 18))
                                .foregroundStyle(store.givingReminder == mode ? Theme.accent : Theme.inkFaint)
                                .padding(.top, 1)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(mode.title)
                                    .font(Theme.display(16, weight: store.givingReminder == mode ? .semibold : .regular))
                                    .foregroundStyle(Theme.ink)
                                Text(mode.detail)
                                    .font(Theme.display(12))
                                    .foregroundStyle(Theme.inkFaint)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(store.givingReminder == mode ? .isSelected : [])
                    if i < GivingReminder.allCases.count - 1 { SettingsDivider(inset: 46) }
                }
            }
        }
    }

    private var footnote: some View {
        Text(loc("أثر لا يجمع التبرعات ولا يستلم أي مبلغ. كل رابط يفتح موقع الجهة الرسمية نفسها، والتبرع يتم هناك."))
            .font(Theme.display(12))
            .foregroundStyle(Theme.inkFaint)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
    }

    // MARK: Helpers

    private func open(_ url: URL) {
        Haptics.tap(enabled: store.hapticsEnabled)
        openURL(url)
    }

    private func choose(_ mode: GivingReminder) {
        Haptics.tap(enabled: store.hapticsEnabled)
        withAnimation(Motion.snappy) { store.givingReminder = mode }
        Task {
            if mode != .off, await !Reminders.requestAuthorization() {
                store.givingReminder = .off
                permissionDenied = true
                return
            }
            await Reminders.rescheduleAll(store: store)
        }
    }
}

// MARK: - بطاقة «اختيار أثر»

/// باب اليوم من أبواب العطاء. تُعرض في «اليوم» و«الجمعة» مختصرةً تفتح صفحة العطاء،
/// وفي صفحة العطاء نفسها مفصّلةً بآيتها. نسخةٌ واحدة، فلا يفترق اختيار اليوم بين موضعين.
struct GivingPickCard: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.openURL) private var openURL
    /// المفصّلة تعرض الآية ووصف الباب؛ والمختصرة عنوانٌ وزرّان.
    var detailed = false
    var date = Date()

    private var door: GivingDoor { Giving.pick(on: date) }
    private var isFriday: Bool { Giving.isFriday(date) }

    var body: some View {
        let gold = Theme.accent(for: "gold")
        let tint = Theme.accent(for: door.accent)
        return AtharCard(padding: 16, elevation: detailed ? .e2 : .e1, tint: gold) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(isFriday ? loc("صدقة الجمعة") : loc("اختيار أثر اليوم"))
                        .font(Theme.display(12, weight: .semibold))
                        .foregroundStyle(gold)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(gold.opacity(0.14)))
                    Spacer(minLength: 8)
                    // شعار إحسان بألوانه، وفي وضع الأيقونات الموحّد قالبًا بلون واحد.
                    EhsanLogoMark(height: detailed ? 30 : 34)
                        .accessibilityLabel(loc("منصة إحسان"))
                }

                HStack(alignment: .center, spacing: 12) {
                    IconChip(icon: door.icon, tint: tint, size: .lg)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(door.title)
                            .font(Theme.display(detailed ? 21 : 19, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(door.service.map { loc("خدمة «%1$@» في منصة إحسان", $0) } ?? loc("عبر منصة إحسان"))
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                    }
                }

                Text(door.detail)
                    .font(Theme.display(13))
                    .foregroundStyle(Theme.inkSoft)
                    .lineSpacing(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if detailed {
                    VStack(spacing: 8) {
                        Capsule().fill(Theme.goldGradient).frame(width: 46, height: 3).opacity(0.8)
                        MushafAyahText(ref: door.ayah, size: 17, scale: store.fontScale)
                            .frame(maxWidth: .infinity)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(door.ayahReference)
                            .font(Theme.display(11))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                }

                HStack(spacing: 10) {
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        openURL(door.url)
                    } label: {
                        HStack(spacing: 6) {
                            Text(loc("تبرّع الآن"))
                            Image(systemName: "arrow.up.forward").font(.system(size: 11, weight: .bold))
                        }
                        .font(Theme.display(14, weight: .semibold))
                        .gradientButton(Theme.goldButtonGradient, glow: gold)
                    }
                    .pressable()
                    .accessibilityHint(loc("يفتح منصة إحسان"))

                    if !detailed {
                        NavigationLink { GivingView() } label: {
                            Text(loc("كل الأبواب"))
                                .font(Theme.display(14, weight: .semibold))
                                .softButton(gold)
                        }
                        .pressable()
                    }
                }
                .padding(.top, 2)
            }
        }
    }
}

// MARK: - شعار إحسان

/// شعار إحسان بألوانه، وفي وضع الأيقونات الموحّد قالبًا بلون واحد. ألوانه الأصلية
/// فيروزيّةٌ داكنة تذوب في بطاقة الوضع الداكن، فتُوضع هناك على رقاقةٍ فاتحة صغيرة.
private struct EhsanLogoMark: View {
    var height: CGFloat
    @EnvironmentObject private var store: AtharStore
    @Environment(\.colorScheme) private var scheme

    private var onChip: Bool { scheme == .dark && !store.unifyIcons }

    var body: some View {
        Image("EhsanLogo")
            .renderingMode(store.unifyIcons ? .template : .original)
            .resizable()
            .scaledToFit()
            .foregroundStyle(Theme.accent)
            .frame(height: onChip ? height - 10 : height)
            .padding(onChip ? 5 : 0)
            .background {
                if onChip {
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .fill(Color.white.opacity(0.92))
                }
            }
    }
}
