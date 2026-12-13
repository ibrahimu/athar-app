import SwiftUI

// MARK: - علاماتي كلّها

/// صفّ علامةٍ واحد — يشترك فيه بطاقة «علاماتي» في المصحف وقائمتها الكاملة، فلا يختلف شكلاهما.
struct BookmarkRow: View {
    let ref: AyahRef
    /// صفٌّ داخل مجموعةٍ أحاديّة اللون (فهرس المصحف): الرمز بحبرٍ خافت لا بالذهب، وإطاره
    /// ومسافاته كإطار صفوف المجموعة (٢٤ نقطة · Theme.Space.md) فتصطفّ النصوص والفواصل.
    var plain = false

    var body: some View {
        HStack(spacing: plain ? Theme.Space.md : 12) {
            Image(systemName: plain ? "bookmark" : "bookmark.fill")
                .font(.system(size: plain ? 16 : 13, weight: .regular))
                .foregroundStyle(plain ? Theme.inkSoft : Theme.gold)
                .frame(width: plain ? 24 : 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "\(Quran.surah(ref.surah)?.name ?? "") · \(ref.ayah.counterText)")
                    .font(Theme.display(15))
                    .foregroundStyle(Theme.ink)
                // نصّ الآية كما هو، والنظام يقصّه عند حدّ السطر: لا يُبتر بيدٍ ولا تُلحق
                // نقاطٌ بآيةٍ قصيرة تمّت.
                AyahText(ref: ref, size: 13, color: Theme.inkFaint, alignment: .leading, lineLimit: 1)
            }
            Spacer()
            Image(systemName: "chevron.forward")
                .font(.system(size: plain ? 12 : 11, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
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
                ContentUnavailableView(
                    loc("لا علامات بعد"),
                    systemImage: "bookmark",
                    description: Text(loc("اضغط على آية في المصحف ثم علّمها لتجدها هنا."))
                )
            } else {
                // قائمة النظام (السحب للحذف من عندها) بهيئة مجموعة المصحف: ورقٌ واحد مقسومٌ
                // بفواصل شعرية، وصفّ العلامة نفسه الذي في بطاقة «علاماتي» بحبرٍ خافت.
                List {
                    ForEach(refs, id: \.self) { ref in
                        // الرابط خفيٌّ تحت الصفّ: سهمُ القائمة يقع خارجه، والصفّ يحمل سهمه بنفسه.
                        ZStack {
                            NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: { EmptyView() }
                                .opacity(0)
                            BookmarkRow(ref: ref, plain: true)
                                .padding(.vertical, 4)
                        }
                        // الرابط الخفيّ لا يراه قارئ الشاشة: الصفّ عنصرٌ واحد يُقرأ زرًّا يفتح موضعه.
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .listRowBackground(Theme.surface)
                        .listRowSeparatorTint(Theme.hairline)
                        .listRowInsets(EdgeInsets(top: 8, leading: Theme.Space.lg, bottom: 8, trailing: Theme.Space.lg))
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
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)

                .scrollIndicators(.hidden)
            }
        }
        .animation(Motion.smooth, value: refs)
        .navigationTitle(loc("علاماتي"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}
