import SwiftUI
import UIKit

struct ReadingPathsView: View {
    @EnvironmentObject private var store: AtharStore
    @State private var adding = false
    @State private var title = ""
    @State private var page = 1
    @State private var editing: ReadingPath?
    @State private var remove: ReadingPath?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                // مقدّمةٌ نصّية على الورق مباشرة — عنوانٌ بالحبر وسطرُ شرحٍ خفيف، بلا بطاقة.
                VStack(alignment: .leading, spacing: 7) {
                    Text("لكل قراءة موضعها")
                        .font(Theme.display(22, weight: .bold)).foregroundStyle(Theme.ink)
                    Text("تابع ختمتك أو مراجعتك من هنا. البحث وفتح سورة أخرى لا يغيّران موضعها.")
                        .font(Theme.display(14)).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 4)
                Button {
                    editing = nil
                    page = Quran.page(of: store.lastRead ?? AyahRef(surah: 1, ayah: 1))
                    title = ""; adding = true
                } label: {
                    Label("قراءة جديدة من موضعي", systemImage: "bookmark.badge.plus")
                        .font(Theme.display(15, weight: .semibold))
                        .gradientButton()
                }.buttonStyle(.plain)
                // عنوان المجموعة المشترك: نقطة القسم ثم العنوان بالحبر — كرؤوس «الأقسام».
                if !store.readingPaths.isEmpty {
                    InkGroupTitle(loc("قراءاتك المحفوظة"))
                        .padding(.top, 8)
                }
                // القراءات مجموعةٌ واحدة مسطّحة بفواصل شعرية — كقائمة السور في المصحف:
                // صفّ InkRow برقاقته الملوّنة وخطّ تقدّمه في المصحف، وقائمة الخيارات في طرفه.
                if !store.readingPaths.isEmpty {
                InkGroup {
                ForEach(Array(store.readingPaths.enumerated()), id: \.element.id) { i, path in
                    if i > 0 { InkDivider() }
                        HStack(spacing: 0) {
                            NavigationLink {
                                SurahReaderView(surahId: path.position.surah, scrollTo: path.position, readingPathID: path.id)
                            } label: {
                                // لون المصحف كصفّ «قراءاتي» في فهرس المصحف ورأس هذه الشاشة — لونٌ واحد للقراءات.
                                InkRow(icon: "book.closed.fill",
                                       tint: Theme.accent(for: AppTab.mushaf.accentKey),
                                       title: path.title,
                                       subtitle: loc("سورة %1$@ · صفحة %2$@",
                                                     Quran.surah(path.position.surah)?.name ?? "",
                                                     Quran.page(of: path.position).counterText),
                                       progress: Double(Quran.page(of: path.position)) / Double(Quran.pageCount),
                                       accessory: .none)
                            }.buttonStyle(.plain)
                            Menu {
                                Button { editing = path; title = path.title; page = Quran.page(of: path.position); adding = true } label: {
                                    Label("تعديل القراءة", systemImage: "pencil")
                                }
                                Button(role: .destructive) { remove = path } label: {
                                    Label("حذف القراءة", systemImage: "trash")
                                }
                            } label: {
                                Image(systemName: "ellipsis").font(.system(size: 16, weight: .regular))
                                    .foregroundStyle(Theme.inkSoft).frame(width: 44, height: 44).contentShape(Rectangle())
                            }.accessibilityLabel("خيارات قراءة \(path.title)")
                            .padding(.trailing, 6)
                        }
                }
                }
                }
                if store.readingPaths.isEmpty {
                    AtharCard {
                        HStack(spacing: 12) {
                            IconChip(icon: "signpost.right.fill", tint: Theme.accent(for: AppTab.mushaf.accentKey), size: .md)
                            Text("احفظ ختمتك أو مراجعتك الأولى، ثم تنقّل في المصحف بحرية.")
                                .font(Theme.display(14)).foregroundStyle(Theme.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }.padding(Theme.gutter).readableWidth(620)
        }
        .modifier(PaperTopEdge())
        .background { AtharBackground(tint: Theme.accent) }
        .tint(Theme.mark)
        .onAppear { store.prepareReadingPaths() }
        .navigationTitle("قراءاتي").navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $adding, onDismiss: { editing = nil }) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        AtharCard {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 10) {
                                    IconChip(icon: "bookmark.fill", tint: Theme.accent(for: "gold"), size: .sm)
                                    Text("اسم القراءة").font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                                }
                                TextField("مثل ختمة رمضان", text: $title)
                                    .font(Theme.display(17)).padding(12)
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.75))
                            }
                        }
                        AtharCard {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 10) {
                                    IconChip(icon: "book.fill", tint: Theme.accent(for: AppTab.mushaf.accentKey), size: .sm)
                                    Text("موضع البداية").font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                                }
                                Stepper("صفحة \(page)", value: $page, in: 1...Quran.pageCount)
                                    .font(Theme.display(16))
                                HStack {
                                    Text("رقم الصفحة").font(Theme.display(14))
                                    TextField("رقم الصفحة", value: $page, format: .number)
                                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                                        .font(Theme.display(17)).padding(12)
                                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.75))

                                }
                                Text(verbatim: "من 1 إلى \(Quran.pageCount)").font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            }
                        }
                        Text("سيُحفظ موضع هذه القراءة وحدها أثناء تصفّحها.")
                            .font(Theme.display(13)).foregroundStyle(Theme.inkSoft)
                    }.padding(Theme.gutter).readableWidth(620)
                }
                .modifier(PaperTopEdge())
                .background { AtharBackground(tint: Theme.accent) }
                .foregroundStyle(Theme.ink)
                .navigationBarTitleDisplayMode(.inline)
                .navigationTitle(editing == nil ? "قراءة جديدة" : "تعديل القراءة")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { adding = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("حفظ") { save(); adding = false }
                            .disabled(!(1...Quran.pageCount).contains(page) || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }.tint(Theme.mark).environment(\.layoutDirection, .rightToLeft).atharSheetChrome()
        }
        .confirmationDialog("حذف القراءة المحفوظة؟", isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }), titleVisibility: .visible) {
            Button("حذف القراءة", role: .destructive) {
                if let remove { store.readingPaths = store.readingPaths.filter { $0.id != remove.id } }
                remove = nil
            }
        } message: { Text("يحذف الاسم والموضع فقط؛ لا يحذف تدبّراتك أو علاماتك.") }
    }
    private func save() {
        let ref = Quran.firstAyah(ofPage: page)
        if let editing, let index = store.readingPaths.firstIndex(where: { $0.id == editing.id }) {
            var paths = store.readingPaths
            paths[index].title = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
            if page != Quran.page(of: editing.position) { paths[index].position = ref }
            store.readingPaths = paths
        } else { store.addReadingPath(title: title, at: ref) }
    }
}

struct QiyamReaderView: View {
    @EnvironmentObject private var store: AtharStore
    @State private var page = 1
    @State private var size: Double = 23
    @State private var showJump = false
    @State private var jump = 1
    private var originals: ClosedRange<Int> { QiyamLayout.originalPages(for: page) }
    private var refs: [AyahRef] { originals.flatMap { Quran.ayahs(inPage: $0) } }
    private var groups: [(surah: Int, refs: [AyahRef])] {
        let all = refs
        return Array(Set(all.map(\.surah))).sorted().map { s in (s, all.filter { $0.surah == s }) }
    }
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 22) {
                    VStack(spacing: 8) {
                        Text(verbatim: "اللوحة \(page) من \(QiyamLayout.count)").font(Theme.display(18, weight: .bold))
                        Text(verbatim: "صفحات المصحف الأصلية: \(originals.lowerBound)–\(originals.upperBound)")
                            .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                        Text("عرض مكثّف للنص الكامل؛ ليست هذه أرقام صفحات طبعة جديدة. مرّر لقراءة بقية اللوحة، وكبّر الخط بما يريحك.")
                            .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                        HStack {
                            Image(systemName: "textformat.size")
                            Slider(value: $size, in: 16...36, step: 1).accessibilityLabel("حجم خط مصحف القيام")
                        }
                    }.id("top")
                    ForEach(groups, id: \.surah) { group in
                        VStack(spacing: 14) {
                            Text(verbatim: "سورة \(Quran.surah(group.surah)?.name ?? "")").font(Theme.display(19, weight: .semibold))
                            if group.refs.first?.ayah == 1 && group.surah != 1 && group.surah != 9 {
                                Text(Quran.basmalah).font(Theme.dhikrFont(size: CGFloat(size)))
                            }
                            QiyamJustifiedText(
                                text: group.refs.map { "\(Quran.text($0) ?? "") ﴿\($0.ayah)﴾" }.joined(separator: " "),
                                fontSize: CGFloat(size)
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }
                    NavigationLink("افتح الموضع في المصحف الأصلي") {
                        let ref = Quran.firstAyah(ofPage: originals.lowerBound)
                        SurahReaderView(surahId: ref.surah, scrollTo: ref)
                    }.font(Theme.display(14))
                }.padding(Theme.gutter).readableWidth(820)
            }
            .onChange(of: page) { _, value in
                store.defaults.set(value, forKey: "athar.mushaf.qiyam.page")
                proxy.scrollTo("top", anchor: .top)
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button("السابق") { page -= 1 }.disabled(page <= 1)
                Spacer()
                Button("\(page) / 200") { jump = page; showJump = true }.accessibilityLabel("الانتقال إلى لوحة")
                Spacer()
                Button("التالي") { page += 1 }.disabled(page >= QiyamLayout.count)
            }.font(Theme.display(16, weight: .semibold)).padding().background(Theme.canvas)
        }
        .background(Theme.canvas)
        .navigationTitle("مصحف القيام").navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            page = max(1, min(200, store.defaults.integer(forKey: "athar.mushaf.qiyam.page")))
        }
        .sheet(isPresented: $showJump) {
            NavigationStack {
                Form {
                    Stepper("اللوحة \(jump)", value: $jump, in: 1...200)
                    TextField("رقم اللوحة", value: $jump, format: .number).keyboardType(.numberPad)
                    Button("انتقل") { page = jump; showJump = false }.disabled(!(1...200).contains(jump))
                }
                .scrollContentBackground(.hidden)
                .background { AtharBackground(tint: Theme.accent) }
                .font(Theme.display(15)).foregroundStyle(Theme.ink).tint(Theme.mark)
                .navigationTitle("انتقال")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { showJump = false } } }
            }
            .atharSheetChrome()
        }
    }
}


/// Native paragraph layout keeps Arabic shaping and selection while aligning both margins.
private struct QiyamJustifiedText: UIViewRepresentable {
    let text: String
    let fontSize: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.lineSpacing = 8
        paragraph.lineBreakMode = .byWordWrapping
        let base = UIFont(name: "NotoNaskhArabic-Regular", size: fontSize) ?? .systemFont(ofSize: fontSize)
        let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: base, compatibleWith: view.traitCollection)
        let content = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: UIColor(Theme.ink),
            .paragraphStyle: paragraph
        ])
        if !view.attributedText.isEqual(to: content) {
            view.attributedText = content
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        let height = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: ceil(height))
    }
}
