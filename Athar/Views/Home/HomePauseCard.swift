import SwiftUI

// MARK: - «وقفة اليوم»
//
// نصٌّ واحدٌ في اليوم يختاره سياقُه، بلا ألسنةٍ ولا تنقّل: يوم الجمعة آيةٌ من الكهف،
// وفي رمضان من آيات الصيام، وإلا فآيةٌ في النهار، ودعاءٌ بعد العصر، وحديثٌ في الليل
// (`DailyContent.pause`). الصفحةُ بياضٌ واسع، وحليتُها الوحيدة خطُّ حبرٍ رفيعٌ قائم
// على حافّة السطر الأولى — كخطّ القلم في هامش كتاب. والنصوص كلّها من البيانات.

struct HomePauseCard: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let now: Date
    /// اللون يُمرَّر قيمةً من الأب ليُعاد الرسم فور تبديل الطابع.
    var tint: Color

    private var pause: DailyContent.Pause? {
        DailyContent.pause(at: now, times: store.prayerTimes(for: now)?.times,
                           isRamadan: store.isRamadanDay(now))
    }

    var body: some View {
        if let pause {
            AtharCard(padding: Theme.Space.xl, elevation: .e1) {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(loc("وقفة اليوم"))
                            .font(Theme.display(12, weight: .medium))
                            .foregroundStyle(Theme.inkFaint)
                        Text(context(pause))
                            .font(Theme.display(14, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                    }
                    .accessibilityElement(children: .combine)
                    content(pause)
                        .id(contentId(pause))
                        .transition(.opacity)
                }
                .padding(.leading, Theme.Space.lg)
                // الحلية الوحيدة: خطُّ حبرٍ قائمٌ على حافّة السطر الأولى بطول الوقفة كلّها.
                .overlay(alignment: .leading) {
                    InkStroke(axis: .vertical, progress: 1, weight: 1.5, ink: tint)
                        .padding(.vertical, 2)
                }
                .animation(reduceMotion ? nil : Motion.gentle, value: contentId(pause))
            }
        }
    }

    // MARK: السياق

    private func context(_ p: DailyContent.Pause) -> String {
        switch p {
        case .kahf:    return loc("يوم الجمعة · من سورة الكهف")
        case .ramadan: return loc("رمضان · من آيات الصيام")
        case .ayah:    return loc("في نهارك · آية")
        case .dua:     return loc("بعد العصر · دعاء")
        case .hadith:  return loc("في ليلك · حديث")
        }
    }

    private func contentId(_ p: DailyContent.Pause) -> String {
        switch p {
        case .kahf(let r), .ramadan(let r), .ayah(let r): return "a" + r.id
        case .dua(let d):    return "d" + d.id
        case .hadith(let h): return "h" + h.id
        }
    }

    // MARK: النصّ

    @ViewBuilder
    private func content(_ p: DailyContent.Pause) -> some View {
        switch p {
        case .kahf(let r), .ramadan(let r), .ayah(let r): ayahBody(r)
        case .dua(let d):    duaBody(d)
        case .hadith(let h): hadithBody(h)
        }
    }

    private func ayahBody(_ ref: AyahRef) -> some View {
        let source = DailyContent.ayahSource(ref)
        let plain = AyahTypography.plain([ref])
        return VStack(alignment: .leading, spacing: Theme.Space.lg) {
            NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
                AyahText(ref: ref, size: 21, scale: store.fontScale, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint(loc("يفتح الآية في المصحف"))
            footer(source: source, share: "\(plain)\n\n\(source)\n\nمن تطبيق أثر")
        }
    }

    private func hadithBody(_ h: Hadith) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            NavigationLink { HadithDetailView(hadith: h) } label: {
                Text(h.text)
                    .font(Theme.dhikrFont(size: 18, scale: store.fontScale))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(8)
                    .lineLimit(8)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint(loc("يفتح الحديث كاملًا"))
            footer(source: h.citation.westernDigits, share: "\(h.text)\n\n\(h.citation)\n\nمن تطبيق أثر")
        }
    }

    private func duaBody(_ d: Dhikr) -> some View {
        // التخريج بياناتٌ وصفية، فأرقامه لاتينية كسائر التطبيق (مراجع الآيات فيه بأرقامٍ هندية).
        let source = Attribution.wrapped(d.reference).westernDigits
        return VStack(alignment: .leading, spacing: Theme.Space.lg) {
            Text(d.text)
                .font(Theme.dhikrFont(size: 19, scale: store.fontScale))
                .foregroundStyle(Theme.ink)
                .lineSpacing(9)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            footer(source: source, share: "\(d.text)\n\n\(source)\n\nمن تطبيق أثر")
        }
    }

    /// المرجع بخطٍّ صغير وزرّ المشاركة بجواره — بلا فاصل: البياضُ يفصل.
    private func footer(source: String, share: String) -> some View {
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
        .padding(.trailing, -Theme.Space.sm)
    }
}
