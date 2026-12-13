import SwiftUI
import UIKit

/// مكتبة نصوص من مصادر التطبيق، مع بحث لا يتأثر بتشكيل العربية.
struct PhrasesView: View {
    @EnvironmentObject private var store: AtharStore
    var isRootTab = false
    @State private var category: PhraseCategory?
    @State private var query = ""
    /// العبارة المفتوحة في مصمّم البطاقة (أو نصّ خاص فارغ يكتبه المستخدم).
    @State private var designing: Phrase?
    /// موضعُ العبارة التي يُفتح عليها التصفّحُ بالسحب (PhrasePagerView).
    @State private var reading: PagerStart?

    private struct PagerStart: Identifiable, Hashable { let id: Int }

    private var direction: LayoutDirection {
        AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection
    }
    private var phrases: [Phrase] {
        let key = ArabicSearch.key(query)
        return PhraseLibrary.phrases(in: category).filter {
            key.isEmpty || ArabicSearch.key($0.text + " " + $0.attribution + " " + $0.category.title).contains(key)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                introduction
                studioGroup
                categories
                HStack(spacing: 7) {
                    // رأس القائمة كرؤوس «الأقسام»: نقطةٌ بلون الصنف ثم العنوان بالحبر.
                    InkHeaderDot(tint: category.map { Theme.accent(for: $0.accentKey) } ?? Theme.mark, size: 7)
                    Text(category?.title ?? "كل العبارات")
                        .font(Theme.display(16, weight: .bold)).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(verbatim: "النصوص: \(phrases.count.counterText)")
                        .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                    if !phrases.isEmpty {
                        // واحدةً واحدة بالسحب — من أوّل القائمة، أو من أيّ بطاقةٍ بلمس نصّها.
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            reading = PagerStart(id: 0)
                        } label: {
                            // رابطٌ نصّيّ هادئ لا رقاقةٌ مصبوغة.
                            Label("تصفّح بالسحب", systemImage: "rectangle.portrait.on.rectangle.portrait.angled")
                                .font(Theme.display(12, weight: .semibold)).foregroundStyle(Theme.mark)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                if phrases.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ForEach(Array(phrases.enumerated()), id: \.element.id) { i, phrase in
                        PhraseCardView(phrase: phrase, fontScale: store.fontScale, haptics: store.hapticsEnabled,
                                       onOpen: { reading = PagerStart(id: i) }) {
                            designing = phrase
                        }
                    }
                }
                Text("الآيات والأحاديث والأذكار من مصادرها في التطبيق. التهاني والمواساة عبارات عامة، ولا تُنسب إلى السنة.")
                    .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
            }
            // المفتاح يعيد بناء المكدّس الكسول مع الطابع واختيار «موحّد/متعدّد»، كما في «الأذكار».
            .id("\(store.effectiveTheme.rawValue)-\(store.unifyIcons)")
            .padding(.horizontal, Theme.gutter).padding(.top, 12).padding(.bottom, 32)
            .readableWidth(620)
        }
        .scrollIndicators(.hidden)
        .modifier(PaperTopEdge())
        .background { AtharBackground() }
        .navigationTitle("عبارات")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "ابحث في النصوص والمصادر")
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .environment(\.layoutDirection, .rightToLeft)
        .navigationDestination(item: $reading) { start in
            PhrasePagerView(phrases: phrases, title: category?.title ?? "عبارات", index: start.id)
        }
        // مصمّم البطاقة: يُفتح بالشكل المعتمد، فالمشاركة الفورية ضغطة واحدة، والتخصيص لمن أراد.
        .sheet(item: $designing) { phrase in
            StoryDesignerView(phrase: phrase)
                .environment(\.layoutDirection, direction)
                .atharSheetChrome()
        }
    }

    /// استوديو الآيات وتصميم التهنئة: صفّان على سطح `InkGroup` بفاصلٍ شعري — رقاقة أيقونةٍ
    /// ملوّنة، والعنوان ووصفه، وسهم — كصفوف «الأقسام» والإعدادات.
    private var studioGroup: some View {
        InkGroup {
            // استوديو الآيات: آيةٌ فوق صورة — ثابتة أو متحركة.
            NavigationLink { AyahStudioView() } label: {
                InkRow(icon: "film.stack", tint: Theme.accent(for: PhraseCategory.ayat.accentKey), title: "استوديو الآيات",
                       subtitle: "آية بخط المصحف على صورتك: صورة ثابتة، أو مقطع مع التلاوة")
            }
            .buttonStyle(.plain)
            InkDivider()
            // نصّ خاص فوق صورة بشكل التطبيق: تهنئة أو كلمة يكتبها المستخدم ثم يختار لونها ونقشها وخطها.
            Button {
                Haptics.tap(enabled: store.hapticsEnabled)
                designing = Phrase.custom("", category: .occasions)
            } label: {
                InkRow(icon: "paintbrush.pointed", tint: Theme.accent(for: PhraseCategory.occasions.accentKey),
                       title: "صمّم تهنئتك",
                       subtitle: "اكتب نصّك، واختر اللون والنقش والخط، وشاركه صورة")
            }
            .buttonStyle(.plain)
        }
    }

    private var introduction: some View {
        // رأسٌ تحريريّ على الورق مباشرةً، لا بطاقةٌ مصبوغة: عنوانٌ بالحبر ووصفٌ ليّن ورابط.
        VStack(alignment: .leading, spacing: 10) {
                Text("كلمة طيبة، وأثر يبقى")
                    .font(Theme.display(22, weight: .bold)).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("آية تذكّر، ودعاء يطمئن، وكلمة تسعد من تحب. اختر نصًا وانسخه أو شاركه بصورة.")
                    .font(Theme.display(14)).foregroundStyle(Theme.inkSoft)
                    .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                Button {
                    category = PhraseLibrary.defaultCategory()
                    query = ""
                } label: {
                    Label("لوقتك الآن · \(PhraseLibrary.defaultCategory().title)" as String, systemImage: "sparkles")
                        .font(Theme.display(12, weight: .semibold)).foregroundStyle(Theme.mark)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private var categories: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                categoryButton(nil)
                ForEach(PhraseCategory.allCases) { categoryButton($0) }
            }
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, 1)
    }

    /// رقاقة صنف — InkChip المشتركة: المختارة حدٌّ ونصٌّ بلون الطابع، وغيرها ورقٌ بحدٍّ شعري.
    private func categoryButton(_ value: PhraseCategory?) -> some View {
        InkChip(title: value?.title ?? "الكل", icon: value?.icon ?? "square.grid.2x2",
                selected: category == value) {
            Haptics.tap(enabled: store.hapticsEnabled)
            category = value
        }
    }
}

private struct PhraseCardView: View {
    let phrase: Phrase
    let fontScale: Double
    let haptics: Bool
    /// لمسُ النصّ يفتح التصفّحَ بالسحب على هذه العبارة.
    var onOpen: () -> Void = {}
    let onImage: () -> Void
    @State private var copied = false
    @State private var copyGeneration = 0
    var body: some View {
        AtharCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 6) {
                        // الصنف: رمزه بلون الصنف (لون الطابع في الوضع الموحّد) واسمه بالحبر الخافت.
                        Image(systemName: phrase.category.icon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.iconTint(Theme.accent(for: phrase.category.accentKey)))
                            .accessibilityHidden(true)
                        Text(phrase.category.title)
                            .font(Theme.display(11, weight: .semibold)).foregroundStyle(Theme.inkFaint)
                        Spacer()
                        if !phrase.isSacred {
                            Text("عبارة عامة").font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                        }
                    }
                    Group {
                        if phrase.ayahRefs.isEmpty {
                            Text(phrase.text)
                                .font(phrase.isSacred ? Theme.dhikrFont(size: 21, scale: fontScale) : Theme.display(18, weight: .medium))
                                .foregroundStyle(Theme.ink).lineSpacing(7)
                                .multilineTextAlignment(.leading)
                                .textSelection(.enabled)
                        } else {
                            // بلا تحديد نصّ: نصّ المجمع بترميزه لا يُنسخ، والنسخ بزرّه من نصّ التطبيق.
                            AyahText(refs: phrase.ayahRefs, size: 21, scale: fontScale,
                                     alignment: .leading, naskhSpacing: 7)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    if !phrase.attribution.isEmpty {
                        Text(Attribution.wrapped(phrase.attribution)).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(20)
                .contentShape(Rectangle())
                .onTapGesture(perform: onOpen)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("يفتح التصفّح بالسحب على هذه العبارة")
                Rectangle().fill(Theme.hairline).frame(height: 0.75)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) { actions }
                    VStack(spacing: 0) { actions }
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
            }
        }
        .task(id: copyGeneration) {
            guard copied else { return }
            do { try await Task.sleep(for: .seconds(1.5)); copied = false } catch {}
        }
    }

    @ViewBuilder private var actions: some View {
        Button {
            UIPasteboard.general.string = phrase.shareText
            Haptics.done(enabled: haptics)
            copied = true; copyGeneration += 1
        } label: {
            actionLabel(copied ? "تم النسخ" : "نسخ", icon: copied ? "checkmark" : "doc.on.doc")
                .foregroundStyle(copied ? Theme.mark : Theme.inkSoft)
        }
        .buttonStyle(.plain)
        ShareLink(item: phrase.shareText) {
            actionLabel("مشاركة", icon: "square.and.arrow.up").foregroundStyle(Theme.inkSoft)
        }
        .buttonStyle(.plain)
        Button(action: onImage) {
            actionLabel("بطاقة صورة", icon: "photo").foregroundStyle(Theme.inkSoft)
        }
        .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon).font(Theme.display(12, weight: .semibold))
            .fixedSize().frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
    }
}
