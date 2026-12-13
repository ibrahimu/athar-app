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
                                Image(systemName: "ellipsis").font(.system(size: Theme.scaled(16), weight: .regular))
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
                            Text("لا قراءات محفوظة بعد")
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
                                Stepper(value: $page, in: 1...Quran.pageCount) { Text(verbatim: "صفحة \(page.digits)") }
                                    .font(Theme.display(16))
                                HStack {
                                    Text("رقم الصفحة").font(Theme.display(14))
                                    TextField("رقم الصفحة", value: $page, format: .number)
                                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                                        .font(Theme.display(17)).padding(12)
                                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.75))

                                }
                                Text(verbatim: "من \(1.digits) إلى \(Quran.pageCount.digits)").font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            }
                        }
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

extension AtharStore {
    static let qiyamFontRange: ClosedRange<Double> = 16...36
    private static let qiyamFontKey = "athar.mushaf.qiyam.size"

    /// حجم خطّ «مصحف القيام» — له وحده، فلا يمسّ مكبِّرَ المصحف ولا القراءة المريحة.
    var qiyamFontSize: Double {
        get {
            let v = defaults.double(forKey: Self.qiyamFontKey)
            return v == 0 ? 23 : min(Self.qiyamFontRange.upperBound, max(Self.qiyamFontRange.lowerBound, v))
        }
        set {
            defaults.set(min(Self.qiyamFontRange.upperBound, max(Self.qiyamFontRange.lowerBound, newValue)),
                         forKey: Self.qiyamFontKey)
            objectWillChange.send()
        }
    }
}

/// «مصحف القيام»: لوحاتٌ أطول من الصفحة تُقرأ في الصلاة بلا تقليبٍ كثير. على ورق
/// المصحف نفسه (لونه وليليُّه)، داخل إطاره، وبلسان الوجه كصفحة المدينة.
struct QiyamReaderView: View {
    @EnvironmentObject private var store: AtharStore
    @State private var page = 1
    @State private var showJump = false
    @State private var showControls = false
    @State private var jump = 1
    private var originals: ClosedRange<Int> { QiyamLayout.originalPages(for: page) }
    private var refs: [AyahRef] { originals.flatMap { Quran.ayahs(inPage: $0) } }
    private var groups: [(surah: Int, refs: [AyahRef])] {
        let all = refs
        return Array(Set(all.map(\.surah))).sorted().map { s in (s, all.filter { $0.surah == s }) }
    }
    private var theme: ReadingTheme { store.readingThemeAuto && store.isNightNow() ? .night : store.readingTheme }
    private var palette: ReadingPalette { .of(theme) }
    private var size: CGFloat { CGFloat(store.qiyamFontSize) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    ForEach(groups, id: \.surah) { group in
                        surahBlock(group)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .background(frame)
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 12)
                .padding(.bottom, 12)
                .id("top")
                .readableWidth(820)

                NavigationLink(loc("افتح الموضع في المصحف الأصلي")) {
                    let ref = Quran.firstAyah(ofPage: originals.lowerBound)
                    SurahReaderView(surahId: ref.surah, scrollTo: ref)
                }
                .font(Theme.display(14))
                .tint(palette.accent)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .onChange(of: page) { _, value in
                store.defaults.set(value, forKey: "athar.mushaf.qiyam.page")
                proxy.scrollTo("top", anchor: .top)
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .background(palette.paper.ignoresSafeArea())
        .environment(\.colorScheme, theme == .night ? .dark : .light)
        .navigationTitle(loc("مصحف القيام")).navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(palette.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(theme == .night ? .dark : .light, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { showControls = true } label: { Image(systemName: "textformat.size") }
                    .accessibilityLabel(loc("إعدادات القراءة"))
            }
        }
        .tint(palette.accent)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            page = max(1, min(QiyamLayout.count, store.defaults.integer(forKey: "athar.mushaf.qiyam.page")))
        }
        .sheet(isPresented: $showControls) {
            ReaderControls(wide: false, qiyam: true)
                .sheetCloseButton()
                .presentationDetents([.medium, .large])
                .presentationContentInteraction(.scrolls)
                .presentationDragIndicator(.visible)
                .atharSheetChrome()
        }
        .sheet(isPresented: $showJump) { jumpSheet }
    }

    // MARK: الصفحة

    /// إطار الصفحة: خطّان رفيعان بلون الطابع كإطار صفحة المدينة — بلا ظلٍّ ولا تدرّج.
    private var frame: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.accent.opacity(theme == .night ? 0.06 : 0.03))
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.accent.opacity(0.7), lineWidth: 1.4)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(palette.accent.opacity(0.35), lineWidth: 0.7)
                .padding(5)
        }
    }

    @ViewBuilder
    private func surahBlock(_ group: (surah: Int, refs: [AyahRef])) -> some View {
        // نصّ المجمع بخطّه وعلامات رؤوس الآي كما في المصحف وفي «القراءة المريحة»؛
        // فإن غاب الخطّ أو الجدول فنصّ التطبيق بالنسخ — لا يُخلط خطّان.
        let uthmani = AyahTypography.uthmani(group.refs)
        VStack(spacing: 14) {
            if group.refs.first?.ayah == 1 { banner(group.surah, uthmani: uthmani != nil) }
            if group.refs.first?.ayah == 1 && group.surah != 1 && group.surah != 9 {
                if uthmani != nil, let basmala = AyahTypography.uthmaniBasmala {
                    Text(basmala)
                        .font(.custom(AyahTypography.uthmaniFontName,
                                      size: size * AyahTypography.uthmaniScale, relativeTo: .body))
                        .foregroundStyle(palette.ink)
                        .accessibilityLabel(Quran.basmalah)
                } else {
                    Text(Quran.basmalah).font(Theme.dhikrFont(size: size)).foregroundStyle(palette.ink)
                }
            }
            if let uthmani {
                QiyamJustifiedText(
                    text: uthmani,
                    fontName: AyahTypography.uthmaniFontName,
                    fontSize: size * AyahTypography.uthmaniScale,
                    // تباعد «القراءة المريحة» نفسه بنسبة الحجم.
                    lineSpacing: 5 * size * AyahTypography.uthmaniScale / ComfortAyahText.baseSize,
                    color: palette.ink
                )
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(AyahTypography.plain(group.refs))
            } else {
                QiyamJustifiedText(
                    text: AyahTypography.plainMarked(group.refs),
                    fontName: "NotoNaskhArabic-Regular",
                    fontSize: size,
                    lineSpacing: 8,
                    color: palette.ink
                )
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(AyahTypography.plain(group.refs))
            }
        }
    }

    /// لافتة السورة في أولها كما في الصفحة: اسمها بضبط المجمع إن حضر خطّه.
    private func banner(_ surah: Int, uthmani: Bool) -> some View {
        Group {
            if uthmani, let title = MadinahMushaf.book?.title(surah), !title.isEmpty {
                Text(title).font(.custom(MadinahTypesetter.fontName, size: 20, relativeTo: .headline))
            } else {
                Text(loc("سورة %1$@", Quran.surah(surah)?.name ?? "")).font(Theme.display(17, weight: .semibold))
            }
        }
        .foregroundStyle(palette.accent)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(palette.accent.opacity(theme == .night ? 0.16 : 0.09))
        )
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(palette.accent.opacity(0.6), lineWidth: 1))
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: الشريط

    private var bottomBar: some View {
        HStack {
            Button { page -= 1 } label: { Image(systemName: "chevron.right") }
                .disabled(page <= 1)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel(loc("اللوحة السابقة"))
            Spacer()
            Button { jump = page; showJump = true } label: {
                Text(loc("اللوحة %1$@ من %2$@", page.counterText, QiyamLayout.count.counterText))
                    .foregroundStyle(palette.secondary)
            }
            .accessibilityHint(loc("الانتقال إلى لوحة"))
            Spacer()
            Button { page += 1 } label: { Image(systemName: "chevron.left") }
                .disabled(page >= QiyamLayout.count)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel(loc("اللوحة التالية"))
        }
        .font(Theme.display(15, weight: .semibold))
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 6)
        .background {
            palette.paper
                .overlay(alignment: .top) { Rectangle().fill(palette.hairline).frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private var jumpSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Stepper(value: $jump, in: 1...QiyamLayout.count) {
                    Text(loc("اللوحة %1$@", jump.counterText)).font(Theme.display(16))
                }
                TextField(loc("رقم اللوحة"), value: $jump, format: .number)
                    .keyboardType(.numberPad)
                    .font(Theme.display(17)).padding(12)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.75))
                Button { page = jump; showJump = false } label: {
                    Text(loc("انتقل")).font(Theme.display(15, weight: .semibold)).gradientButton()
                }
                .buttonStyle(.plain)
                .disabled(!(1...QiyamLayout.count).contains(jump))
                Spacer(minLength: 0)
            }
            .padding(Theme.gutter)
            .background { AtharBackground(tint: Theme.accent) }
            .foregroundStyle(Theme.ink).tint(Theme.mark)
            .navigationTitle(loc("انتقال")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(loc("إغلاق")) { showJump = false } } }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.height(300)])
        .atharSheetChrome()
    }
}


/// Native paragraph layout keeps Arabic shaping and selection while aligning both margins.
private struct QiyamJustifiedText: UIViewRepresentable {
    let text: String
    let fontName: String
    let fontSize: CGFloat
    let lineSpacing: CGFloat
    var color: Color = Theme.ink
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
        paragraph.lineSpacing = lineSpacing
        paragraph.lineBreakMode = .byWordWrapping
        let base = UIFont(name: fontName, size: fontSize) ?? .systemFont(ofSize: fontSize)
        let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: base, compatibleWith: view.traitCollection)
        let ink = UIColor(color).resolvedColor(with: view.traitCollection)
        let content = AyahMarker.attributed(text, fontName: fontName, size: font.pointSize, color: ink,
                                            attributes: [.font: font, .foregroundColor: ink, .paragraphStyle: paragraph])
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
