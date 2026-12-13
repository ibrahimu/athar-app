import SwiftUI

/// أسماء الله الحسنى: اسم اليوم في الصدر، وبحث بالاسم، وشبكة التسعة والتسعين،
/// ولكل اسم شرحه وشاهده. الشرح من كلام السعدي حين وُجد، والشاهد نصٌّ شرعي
/// يُعرض بخطّ الذكر وبالحبر لا بلون — كسائر النصّ الشرعي في التطبيق.
struct NamesView: View {
    @EnvironmentObject private var store: AtharStore
    var isRootTab = false
    @State private var query = ""

    private var names: [DivineName] { NamesLibrary.all }

    private var filtered: [DivineName] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return names }
        let needle = q.namesSearchKey
        guard !needle.isEmpty else { return names }
        return names.filter { $0.name.namesSearchKey.contains(needle) || String($0.id) == q }
    }

    /// ثلاثة أعمدة ثابتة: الاسم قصير، والبلاطة الصغيرة تُري الشبكة كلها في شاشتين.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        ZStack {
            AtharBackground()
            ScrollView {
                VStack(spacing: 14) {
                    if names.isEmpty {
                        placeholder
                    } else {
                        if let today = NamesLibrary.daily(for: Date()) {
                            dailyCard(today).appearStagger(0)
                        }
                        searchField.appearStagger(1)
                        grid
                        if filtered.isEmpty { noResults }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 6)
                .padding(.bottom, 30)
                .readableWidth(620)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle(loc("الأسماء الحسنى"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
    }

    // MARK: اسم اليوم

    private func dailyCard(_ n: DivineName) -> some View {
        NavigationLink {
            NameDetailView(name: n)
        } label: {
            AtharCard(padding: 20) {
                VStack(spacing: 12) {
                    HStack(spacing: 7) {
                        // رأس البطاقة كرؤوس «الأقسام»: نقطةٌ بلون الطابع ثم العنوان،
                        // و«الشرح» رابطٌ بلون الطابع.
                        InkHeaderDot(size: 6)
                        Text(loc("اسم اليوم"))
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer()
                        HStack(spacing: 4) {
                            Text(loc("الشرح"))
                                .font(Theme.display(13, weight: .semibold))
                            Image(systemName: "chevron.forward")
                                .font(.system(size: Theme.scaled(11), weight: .semibold))
                        }
                        .foregroundStyle(Theme.mark)
                    }

                    // خطٌّ قصير بلون الطابع فوق الاسم، والاسم نفسه بالحبر.
                    Rectangle().fill(Theme.mark)
                        .frame(width: 24, height: 1.5)
                        .accessibilityHidden(true)

                    Text(n.name)
                        .font(Theme.dhikrFont(size: 28))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)

                    Text(n.meaning)
                        .font(Theme.display(14, weight: .regular))
                        .foregroundStyle(Theme.inkSoft)
                        .lineSpacing(4)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .pressable()
    }

    // MARK: البحث

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: Theme.scaled(14), weight: .semibold))
                .foregroundStyle(Theme.mark)
                .accessibilityHidden(true)
            TextField(loc("ابحث عن اسم"), text: $query)
                .font(Theme.display(15, weight: .regular))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                    Haptics.tap(enabled: store.hapticsEnabled)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: Theme.scaled(16)))
                        .foregroundStyle(Theme.inkFaint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc("مسح البحث"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 44)
        .background(CardSurface(radius: Theme.Radius.md))
    }

    // MARK: الشبكة

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(filtered) { n in
                NavigationLink {
                    NameDetailView(name: n)
                } label: {
                    tile(n)
                }
                .pressable()
            }
        }
    }

    private func tile(_ n: DivineName) -> some View {
        VStack(spacing: 8) {
            // رقم الاسم علامةٌ صغيرة بلون الطابع، والاسم نفسه بالحبر.
            Text(n.id.counterText)
                .font(Theme.display(11, weight: .semibold))
                .foregroundStyle(Theme.mark)
                .monospacedDigit()
            Text(n.name)
                .font(Theme.dhikrFont(size: 18))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .background(CardSurface(radius: Theme.Radius.md))
        .accessibilityElement(children: .combine)
    }

    private var noResults: some View {
        ContentUnavailableView(loc("لا توجد نتائج"), systemImage: "magnifyingglass")
            .padding(.top, 20)
    }

    // MARK: الحالة الفارغة

    /// ملفّ الأسماء قد يكون فارغًا أثناء الإعداد — لا شاشة خطأ، بل هدوء.
    private var placeholder: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkle")
                .font(.system(size: Theme.scaled(30)))
                .foregroundStyle(Theme.mark)
                .accessibilityHidden(true)
            Text(loc("الأسماء الحسنى"))
                .font(Theme.display(18, weight: .bold))
                .foregroundStyle(Theme.ink)
            Text(loc("المحتوى قيد الإعداد"))
                .font(Theme.display(13))
                .foregroundStyle(Theme.inkFaint)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

// MARK: - شرح اسم

/// شرح اسم واحد: الاسم بخيط ذهبي، ومعناه، وشاهده، ومصدر الشرح، وتنقّل بين الأسماء.
struct NameDetailView: View {
    let name: DivineName
    @Environment(\.dynamicTypeSize) private var dynamicType
    @EnvironmentObject private var store: AtharStore
    @State private var index: Int
    @State private var copied = false

    init(name: DivineName) {
        self.name = name
        _index = State(initialValue: NamesLibrary.all.firstIndex { $0.id == name.id } ?? 0)
    }

    private var names: [DivineName] { NamesLibrary.all }
    /// الاسم المعروض: من الفهرس إن صحّ، وإلا الاسم الذي فُتحت به الشاشة.
    private var current: DivineName { names.indices.contains(index) ? names[index] : name }
    private var hasPrev: Bool { index > 0 && index < names.count }
    private var hasNext: Bool { index + 1 < names.count }

    private var sourceLine: String {
        current.source == "السعدي"
            ? loc("من كلام الشيخ السعدي — تفسير أسماء الله الحسنى")
            : loc("شرح موجز من إعداد التطبيق")
    }

    /// ترتيب النص المشارَك: الاسم، ثم الشرح وعزوه مباشرةً تحته، ثم الدليل وعزوه —
    /// حتى لا يقع عزو السعدي تحت الآية فيُظنّ أنه قائلها.
    private var shareText: String {
        var s = current.name + "\n\n" + current.meaning + "\n" + sourceLine
        if !current.evidence.isEmpty {
            s += "\n\n" + current.evidence
            if !current.evidenceSource.isEmpty { s += "\n" + Attribution.wrapped(current.evidenceSource) }
        }
        return s + "\n\nمن تطبيق أثر"
    }

    var body: some View {
        ZStack {
            AtharBackground()
            ScrollView {
                VStack(spacing: 14) {
                    hero.appearStagger(0)
                    meaningCard.appearStagger(1)
                    if !current.evidence.isEmpty { evidenceCard.appearStagger(2) }
                    actions.appearStagger(3)
                    pager.appearStagger(4)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 6)
                .padding(.bottom, 34)
                .readableWidth(620)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(current.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        // «نُسخ» تعود إلى «نسخ» بعد لحظة، فلا تبقى الشارة معلّقة.
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.6))
            copied = false
        }
    }

    // MARK: الاسم

    private var hero: some View {
        AtharCard(padding: 22) {
            VStack(spacing: 16) {
                Text(loc("%1$@ من %2$@", current.id.counterText, names.count.counterText))
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .monospacedDigit()

                goldThread
                Text(current.name)
                    .font(Theme.dhikrFont(size: 44))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 4)
                    .contentTransition(.opacity)
                goldThread
            }
            .frame(maxWidth: .infinity)
        }
        .animation(Motion.smooth, value: index)
    }

    /// خيطٌ شعري يتوسّطه سطرٌ قصير بلون الطابع — زخرفة حول الاسم لا عليه.
    private var goldThread: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Theme.hairline).frame(height: 0.7)
            Rectangle().fill(Theme.mark)
                .frame(width: 24, height: 1.5)
            Rectangle().fill(Theme.hairline).frame(height: 0.7)
        }
        .accessibilityHidden(true)
    }

    // MARK: المعنى

    private var meaningCard: some View {
        AtharCard {
            VStack(alignment: .leading, spacing: 10) {
                SettingsGroupTitle(text: loc("المعنى"))
                Text(current.meaning)
                    .font(Theme.dhikrFont(size: 17, scale: store.fontScale))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(8)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: Theme.scaled(11)))
                        .foregroundStyle(Theme.mark)
                        .accessibilityHidden(true)
                    Text(sourceLine)
                        .font(Theme.display(12, weight: .regular))
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: الشاهد

    /// الشاهد القرآني بخطّ المصحف ونصّ المجمع، كلماته مأخوذةٌ من آيته بمرجعها في العزو؛
    /// والحديث (أو ما لم تُطابَق كلماته) بالنسخ كما ورد.
    @ViewBuilder
    private var evidenceText: some View {
        if store.ayahFont == .uthmani,
           let ref = AyahTypography.ref(citation: current.evidenceSource),
           let text = AyahTypography.uthmaniFragment(current.evidence, in: ref) {
            let size = 17 * AyahTypography.uthmaniScale * store.fontScale
            AyahMarker.text(text, fontName: AyahTypography.uthmaniFontName,
                            size: AyahMarker.scaled(size, dynamicType))
                .font(.custom(AyahTypography.uthmaniFontName, size: size, relativeTo: .body))
                .lineSpacing(AyahTypography.uthmaniLineSpacing + 4)
                .accessibilityLabel(current.evidence)
        } else {
            Text(current.evidence)
                .font(Theme.dhikrFont(size: 17, scale: store.fontScale))
                .lineSpacing(9)
        }
    }

    private var evidenceCard: some View {
        AtharCard {
            VStack(alignment: .leading, spacing: 10) {
                SettingsGroupTitle(text: loc("الشاهد"))
                HStack(alignment: .top, spacing: 10) {
                    IconChip(icon: evidenceIcon, size: .sm)
                    VStack(alignment: .leading, spacing: 8) {
                        evidenceText
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !current.evidenceSource.isEmpty {
                            Text(Attribution.wrapped(current.evidenceSource))
                                .font(Theme.display(12, weight: .regular))
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                // الشاهد في إطارٍ شعريّ على الورق نفسه، بلا صبغة.
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 0.75))
            }
        }
    }

    /// أيقونة الشاهد بحسب عزوه: «رواه…» حديث، وما سواه آية.
    private var evidenceIcon: String {
        let s = current.evidenceSource
        let isHadith = s.contains("رواه") || s.contains("أخرجه") || s.contains("متفق")
        return isHadith ? "quote.opening" : "book.closed.fill"
    }

    // MARK: النسخ والمشاركة

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                UIPasteboard.general.string = shareText
                copied = true
                Haptics.done(enabled: store.hapticsEnabled)
            } label: {
                Label(copied ? loc("نُسخ") : loc("نسخ"), systemImage: copied ? "checkmark" : "doc.on.doc")
                    .font(Theme.display(14, weight: .semibold))
                    .softButton()
            }
            .pressable()
            .accessibilityLabel(loc("نسخ الاسم وشرحه"))

            ShareLink(item: shareText) {
                Label(loc("مشاركة"), systemImage: "square.and.arrow.up")
                    .font(Theme.display(14, weight: .semibold))
                    .softButton()
            }
            .pressable()
        }
        .animation(Motion.snappy, value: copied)
    }

    // MARK: التنقّل بين الأسماء

    /// السابق على اليمين والتالي على اليسار — اتجاه القراءة العربية.
    private var pager: some View {
        HStack(spacing: 10) {
            Button { go(-1) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: Theme.scaled(12), weight: .semibold))
                        .foregroundStyle(hasPrev ? Theme.mark : Theme.inkFaint)
                    if hasPrev {
                        Text(names[index - 1].name)
                            .font(Theme.dhikrFont(size: 15))
                            .lineLimit(1)
                    } else {
                        Text(loc("السابق"))
                            .font(Theme.display(14, weight: .semibold))
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(hasPrev ? Theme.ink : Theme.inkFaint)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(CardSurface(radius: Theme.Radius.md))
            }
            .pressable()
            .disabled(!hasPrev)
            .opacity(hasPrev ? 1 : 0.5)
            .accessibilityLabel(loc("الاسم السابق"))

            Button { go(1) } label: {
                HStack(spacing: 6) {
                    Spacer(minLength: 0)
                    if hasNext {
                        Text(names[index + 1].name)
                            .font(Theme.dhikrFont(size: 15))
                            .lineLimit(1)
                    } else {
                        Text(loc("التالي"))
                            .font(Theme.display(14, weight: .semibold))
                    }
                    Image(systemName: "chevron.forward")
                        .font(.system(size: Theme.scaled(12), weight: .semibold))
                        .foregroundStyle(hasNext ? Theme.mark : Theme.inkFaint)
                }
                .foregroundStyle(hasNext ? Theme.ink : Theme.inkFaint)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(CardSurface(radius: Theme.Radius.md))
            }
            .pressable()
            .disabled(!hasNext)
            .opacity(hasNext ? 1 : 0.5)
            .accessibilityLabel(loc("الاسم التالي"))
        }
    }

    private func go(_ step: Int) {
        let target = index + step
        guard names.indices.contains(target) else { return }
        withAnimation(Motion.smooth) { index = target }
        copied = false
        Haptics.tap(enabled: store.hapticsEnabled)
    }
}

// MARK: - مفتاح البحث

private extension String {
    /// مفتاح مطابقة الاسم: بلا تشكيل ولا «ال» التعريف ولا فراغات،
    /// فيجد «رحمن» و«الرحمن» و«الرَّحْمَن» معًا.
    var namesSearchKey: String {
        var s = strippedForSearch.replacingOccurrences(of: " ", with: "")
        if s.hasPrefix("ال") { s.removeFirst(2) }
        return s
    }
}
