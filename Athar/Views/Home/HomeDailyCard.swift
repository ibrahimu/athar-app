import SwiftUI

// MARK: - «يومك»: آية اليوم وحديثه ودعاؤه
//
// بطاقةٌ واحدة بثلاثة ألسنة بدل بطاقتين متجاورتين («ذكر اليوم» و«حديث اليوم»).
// الألسنةُ نصوصٌ مسطّحة تحتها خطٌّ رفيع للمختار — لا كبسولات ولا تدرّج — وتُسحب
// البطاقة يمينًا ويسارًا للتنقّل بينها كذلك. والنصوص كلّها من `DailyContent`.

struct HomeDailyCard: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    let now: Date
    /// اللون يُمرَّر قيمةً من الأب ليُعاد الرسم فور تبديل الطابع.
    var tint: Color

    enum Tab: Int, CaseIterable, Identifiable {
        case ayah, hadith, dua
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .ayah:   return loc("آية اليوم")
            case .hadith: return loc("حديث اليوم")
            case .dua:    return loc("دعاء اليوم")
            }
        }
    }

    @State private var tab: Tab = .ayah

    private var ayah: AyahRef? { DailyContent.ayah(for: now) }
    private var hadith: Hadith? { DailyContent.hadith(for: now) }
    private var dua: Dhikr? { DailyContent.dua(for: now) }

    /// الألسنة التي لها محتوى فعلًا — فلا يُعرض لسانٌ فارغ إن غابت بياناته.
    private var tabs: [Tab] {
        Tab.allCases.filter { t in
            switch t {
            case .ayah:   return ayah != nil
            case .hadith: return hadith != nil
            case .dua:    return dua != nil
            }
        }
    }

    var body: some View {
        if !tabs.isEmpty {
            let current = tabs.contains(tab) ? tab : tabs[0]
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                SectionHeader(title: loc("يومك"), tint: tint)
                AtharCard(padding: Theme.Space.lg, elevation: .e1) {
                    VStack(alignment: .leading, spacing: Theme.Space.lg) {
                        tabBar(current)
                        content(current)
                            .id(current)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 6)))
                    }
                    .contentShape(Rectangle())
                    .simultaneousGesture(swipe)
                }
            }
        }
    }

    // MARK: الألسنة

    private func tabBar(_ current: Tab) -> some View {
        HStack(spacing: Theme.Space.lg) {
            ForEach(tabs) { t in
                Button { select(t) } label: {
                    VStack(spacing: 7) {
                        Text(t.title)
                            .font(Theme.display(14, weight: t == current ? .bold : .medium))
                            .foregroundStyle(t == current ? Theme.ink : Theme.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Rectangle()
                            .fill(t == current ? tint : Color.clear)
                            .frame(height: 2)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(t == current ? [.isSelected] : [])
            }
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
        }
    }

    private func select(_ t: Tab) {
        guard t != tab else { return }
        Haptics.tap(enabled: store.hapticsEnabled)
        withAnimation(reduceMotion ? nil : Motion.smooth) { tab = t }
    }

    /// سحبٌ أفقيّ ينقل إلى اللسان المجاور. في العربية السحبُ يسارًا يتقدّم (كتقليب
    /// الكتاب)، ويُعكس في الواجهات اليسارية.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                guard abs(dx) > 50, abs(dx) > abs(dy) * 1.5 else { return }
                let list = tabs
                guard let i = list.firstIndex(of: tabs.contains(tab) ? tab : list[0]) else { return }
                let forward = layoutDirection == .rightToLeft ? dx < 0 : dx > 0
                let j = forward ? i + 1 : i - 1
                guard list.indices.contains(j) else { return }
                select(list[j])
            }
    }

    // MARK: المحتوى

    @ViewBuilder
    private func content(_ t: Tab) -> some View {
        switch t {
        case .ayah:
            if let ref = ayah { ayahBody(ref) }
        case .hadith:
            if let h = hadith { hadithBody(h) }
        case .dua:
            if let d = dua { duaBody(d) }
        }
    }

    private func ayahBody(_ ref: AyahRef) -> some View {
        let source = DailyContent.ayahSource(ref)
        let plain = AyahTypography.plain([ref])
        return VStack(alignment: .leading, spacing: Theme.Space.md) {
            NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
                AyahText(ref: ref, size: 20, scale: store.fontScale, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint(loc("يفتح الآية في المصحف"))
            footer(source: source, share: "\(plain)\n\n\(source)\n\nمن تطبيق أثر")
        }
    }

    private func hadithBody(_ h: Hadith) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            NavigationLink { HadithDetailView(hadith: h) } label: {
                Text(h.text)
                    .font(Theme.dhikrFont(size: 17, scale: store.fontScale))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(7)
                    .lineLimit(7)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint(loc("يفتح الحديث كاملًا"))
            footer(source: h.citation, share: "\(h.text)\n\n\(h.citation)\n\nمن تطبيق أثر")
        }
    }

    private func duaBody(_ d: Dhikr) -> some View {
        // التخريج بياناتٌ وصفية، فأرقامه لاتينية كسائر التطبيق (مراجع الآيات فيه بأرقامٍ هندية).
        let source = Attribution.wrapped(d.reference).westernDigits
        return VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(d.text)
                .font(Theme.dhikrFont(size: 18, scale: store.fontScale))
                .foregroundStyle(Theme.ink)
                .lineSpacing(8)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            footer(source: source, share: "\(d.text)\n\n\(source)\n\nمن تطبيق أثر")
        }
    }

    /// سطر المصدر وزرّ المشاركة، يفصلهما عن النصّ خطٌّ شعريّ.
    private func footer(source: String, share: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
            HStack(alignment: .center, spacing: Theme.Space.sm) {
                Text(source)
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ShareLink(item: share) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(loc("انشر الأجر"))
            }
        }
    }
}
