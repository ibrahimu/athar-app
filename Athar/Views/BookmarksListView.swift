import SwiftUI

// MARK: - علاماتي كلّها

/// صفّ علامةٍ واحد — يشترك فيه بطاقة «علاماتي» في المصحف وقائمتها الكاملة، فلا يختلف شكلاهما.
/// على مقاييس InkRow نفسها: رقاقة العلامة الملوّنة، ثم «السورة · الآية» بالحبر، وتحتها
/// أوّل الآية خافتًا، وسهمٌ باهت — فتصطفّ نصوصه وفواصله مع سائر صفوف الفهرس.
struct BookmarkRow: View {
    let ref: AyahRef
    /// باقٍ للتوافق مع من يمرّره: للصفّ هيئةٌ واحدة الآن.
    var plain = true
    /// لون رقاقة العلامة — لون «الختمة» الذهبيّ في الوضع المتعدّد، ولون العلامة في الموحّد.
    var tint: Color = Theme.accent(for: "gold")

    var body: some View {
        HStack(spacing: 12) {
            IconChip(icon: "bookmark.fill", tint: tint, size: .md)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "\(Quran.surah(ref.surah)?.name ?? "") · \(ref.ayah.counterText)")
                    .font(Theme.display(16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                // نصّ الآية كما هو، والنظام يقصّه عند حدّ السطر: لا يُبتر بيدٍ ولا تُلحق
                // نقاطٌ بآيةٍ قصيرة تمّت.
                AyahText(ref: ref, size: 13, color: Theme.inkFaint, alignment: .leading, lineLimit: 1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

/// كل العلامات بترتيب المصحف — البطاقة لا تسع إلا خمسًا، وما بعدها كان لا يُبلَغ من أي قائمة.
struct BookmarksListView: View {
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        let refs = store.bookmarks
        ZStack {
            AtharBackground()

            if refs.isEmpty {
                QuranEmptyState(
                    icon: "bookmark",
                    tint: Theme.accent(for: "gold"),
                    title: loc("لا علامات بعد"),
                    description: loc("اضغط على آية في المصحف ثم علّمها لتجدها هنا.")
                )
            } else {
                // قائمة النظام (السحب للحذف من عندها) بهيئة مجموعة المصحف InkGroup: ورقٌ واحد
                // بحدٍّ شعري مقسومٌ بفواصل تبدأ من النصّ، وصفّ العلامة نفسه الذي في بطاقة «علاماتي».
                List {
                    ForEach(Array(refs.enumerated()), id: \.element) { i, ref in
                        // الرابط خفيٌّ تحت الصفّ: سهمُ القائمة يقع خارجه، والصفّ يحمل سهمه بنفسه.
                        ZStack {
                            NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: { EmptyView() }
                                .opacity(0)
                            BookmarkRow(ref: ref)
                        }
                        // الرابط الخفيّ لا يراه قارئ الشاشة: الصفّ عنصرٌ واحد يُقرأ زرًّا يفتح موضعه.
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .quranListRow(first: i == 0, last: i == refs.count - 1)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.toggleBookmark(ref)
                                Haptics.tap(enabled: store.hapticsEnabled)
                            } label: {
                                Label(loc("حذف"), systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .contentMargins(.top, 10, for: .scrollContent)
                .scrollIndicators(.hidden)
                .readableWidth(620)
            }
        }
        .animation(Motion.smooth, value: refs)
        .navigationTitle(loc("علاماتي"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}
