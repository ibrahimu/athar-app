import SwiftUI

struct AdhkarIndexView: View {
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false
    @EnvironmentObject private var store: AtharStore
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    /// عدّ الجلسة يُحفظ في الإعدادات مباشرةً لا في المخزن المنشور، فيُعاد حسابه عند كل ظهور.
    @State private var appearTick = 0

    /// الشاشةُ العريضة — اللوحُ، والهاتفُ المطويّ حين يُفتح.
    private var wide: Bool { sizeClass == .regular }

    private var filtered: [DhikrCategory] { AdhkarSearch.categories(matching: query) }

    /// بابا اليوم: الصباح والمساء أوّلًا، بخطّ حبرٍ لما قيل منهما.
    private static let dailyIds: Set<String> = ["morning", "evening"]

    /// بداية نصّ الصفّ — من `InkRow` نفسه، فتبدأ الفواصل والأسطر التابعة حيث يبدأ النصّ.
    private static let textInset: CGFloat = InkRow<EmptyView>.textInset

    /// الذكر المطابق في كل باب — من بحث عن «الحمد لله» كان يرى قائمة الأبواب كما هي
    /// بلا خبرٍ عمّا طابق ولا عن موضعه، فيفتح البابَ فيجد أوّله لا ما بحث عنه.
    private func firstMatch(in category: DhikrCategory) -> Dhikr? {
        AdhkarSearch.firstMatch(in: category, query: query)
    }

    /// ما قيل اليوم من تكرار الباب، من صفرٍ إلى واحد — من جلسة اليوم المحفوظة نفسها
    /// التي تستأنف بها شاشة الذكر، والمكتمل واحد.
    private func todayProgress(_ category: DhikrCategory) -> Double {
        _ = appearTick
        if store.completedToday.contains(category.id) { return 1 }
        let defaults = store.defaults
        guard category.totalRepetitions > 0,
              AtharStore.isDayStamp(defaults.string(forKey: "athar.session.day.\(category.id)"), for: Date()),
              let saved = defaults.dictionary(forKey: "athar.session.\(category.id)") as? [String: Int]
        else { return 0 }
        let done = category.items.reduce(0) { acc, item in
            acc + (item.count - min(max(0, saved[item.id] ?? item.count), item.count))
        }
        return Double(done) / Double(category.totalRepetitions)
    }

    var body: some View {
        // البحث يطبّع نصوص الأذكار كلّها؛ يُجرى مرّةً في كل رسم لا في كل موضع.
        let filtered = self.filtered
        MaybeStack(embedded: embedded) {
            ZStack {
                AtharBackground()
                ScrollView {
                    // فهرسٌ هادئ كفهرس المصحف: الأبواب صفوفًا على سطحٍ مسطّح بفواصل شعرية،
                    // ولكلّ بابٍ رقاقةُ أيقونةٍ ملوّنة، وما قيل اليوم خطُّ حبرٍ ونقطة بلون الطابع.
                    // والمفتاح يعيد بناء المكدّس الكسول مع الطابع، كما في «اليوم» و«الأقسام».
                    LazyVStack(spacing: 16) {
                        if query.isEmpty {
                            let daily = filtered.filter { Self.dailyIds.contains($0.id) }
                            let rest = filtered.filter { !Self.dailyIds.contains($0.id) }
                            if !daily.isEmpty {
                                InkGroupTitle(loc("أذكار اليوم"))
                                InkGroup { rows(daily, showProgress: true) }
                            }
                            if !rest.isEmpty {
                                InkGroupTitle(loc("الأبواب"))
                                    .padding(.top, 6)
                                InkGroup { rows(rest, showProgress: false) }
                            }
                        } else if !filtered.isEmpty {
                            InkGroup { rows(filtered, showProgress: false) }
                        }

                        if filtered.isEmpty {
                            ContentUnavailableView(loc("لا توجد نتائج"), systemImage: "magnifyingglass")
                                .padding(.top, 60)
                        }
                    }
                    .id("\(store.effectiveTheme.rawValue)-\(store.unifyIcons)")
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                    .readableWidth(wide ? 1000 : 680)
                }
                .modifier(PaperTopEdge())
            }
            .navigationTitle(loc("الأذكار"))
            // كل شاشات التطبيق بعنوان مضمَّن، والمصحف يجمعه مع البحث بالشكل نفسه.
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: loc("ابحث في الأذكار"))
            .onAppear { appearTick += 1 }
        }
    }

    /// صفوف الأبواب داخل سطحٍ واحد. وعلى الشاشة العريضة عمودان داخل السطح نفسه،
    /// كفهرس السور: صفٌّ عرضه سبعمئة نقطة يحمل اسمًا وسطرًا وبقيّته بياض.
    @ViewBuilder
    private func rows(_ items: [DhikrCategory], showProgress: Bool) -> some View {
        if wide && items.count > 1 {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 0, alignment: .top),
                                GridItem(.flexible(), spacing: 0, alignment: .top)],
                      spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, category in
                    link(category, divider: i >= 2, showProgress: showProgress)
                }
            }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, category in
                    link(category, divider: i > 0, showProgress: showProgress)
                }
            }
        }
    }

    private func link(_ category: DhikrCategory, divider: Bool, showProgress: Bool) -> some View {
        let match = firstMatch(in: category)
        return VStack(spacing: 0) {
            if divider { InkDivider() }
            NavigationLink {
                DhikrSessionView(category: category, startAt: match?.id)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    CategoryRow(category: category,
                                completed: store.completedToday.contains(category.id),
                                plain: true,
                                progress: showProgress ? todayProgress(category) : nil)
                    // سطرٌ من الذكر المطابق: يُرى ما طابق، ويُفتح الباب عليه.
                    if let match {
                        Text(match.text)
                            .font(Theme.dhikrFont(size: 14, scale: store.fontScale))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, Self.textInset)
                            .padding(.trailing, 16)
                            .padding(.bottom, 12)
                    }
                }
                .contentShape(Rectangle())
            }
            // صفٌّ داخل سطحٍ مقسوم: لا ينكمش وحده بين جيرانه.
            .buttonStyle(.plain)
        }
    }

}

/// صفّ باب الأذكار بلغة «الحبر الملوّن»: رقاقة أيقونةٍ بلون الباب (لون العلامة في الوضع
/// الموحّد)، والعنوان ووصفه، ونقطة حبرٍ تمتلئ إذا تمّ الباب اليوم. هو `InkRow` نفسه، فيشبه
/// صفوف «الأقسام» والإعدادات. `plain` صفٌّ داخل سطحٍ مقسوم (الفهرس)، وبدونه سطحٌ مستقلّ
/// بحدٍّ شعري (حيث يُعرض الباب وحده). و`progress` خطُّ حبرٍ لما قيل اليوم.
struct CategoryRow: View {
    let category: DhikrCategory
    var completed: Bool
    var plain: Bool = false
    var progress: Double? = nil

    /// لون الباب ولون نقطته يُحسبان عند الإنشاء — في جسم الأب — لا في جسم الصف: SwiftUI
    /// لا يعيد رسم صفٍّ لم تتغيّر مدخلاته، فلو قُرئ Theme هنا لبقي لون الطابع القديم بعد تبديله.
    /// `color` إن مُرّر غلب لون الباب من مفتاحه.
    let tint: Color
    let dotInk: Color

    init(category: DhikrCategory, completed: Bool, color: Color? = nil,
         plain: Bool = false, progress: Double? = nil) {
        self.category = category
        self.completed = completed
        self.plain = plain
        self.progress = progress
        // لون الباب: لون قسمه في الوضع المتعدّد، ولون العلامة في الموحّد.
        let tint = color ?? Theme.accent(for: category.accent)
        self.tint = tint
        self.dotInk = Theme.iconTint(tint)
    }

    private var dotState: InkDot.State {
        if completed { return .inked }
        if let progress, progress > 0 { return .current }
        return .upcoming
    }

    var body: some View {
        if plain {
            content
        } else {
            InkGroup { content }
        }
    }

    private var content: some View {
        InkRow(icon: category.icon, tint: tint, title: category.title,
               progress: progress) {
            HStack(spacing: 10) {
                // الحالة نقطة حبر: حلقةٌ تنتظر، وقلبٌ صغير لما بدأ، وقرصٌ لما تمّ.
                if completed || progress != nil {
                    InkDot(state: dotState, size: 10, ink: dotInk)
                }
                InkRowAccessoryView(accessory: .chevron)
            }
        }
        .frame(minHeight: 56)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(category.title)
        .accessibilityValue(accessibilityState)
    }

    private var accessibilityState: String {
        if completed { return loc("تمّ اليوم") }
        if let progress, progress > 0 {
            return loc("%1$@٪ من التكرار", Int(progress * 100).counterText)
        }
        return ""
    }
}

// MARK: - ترشيح الأبواب بالبحث

/// بحث الأذكار على ثلاث درجات، تُصعَد واحدةً واحدة ولا تُخلط.
///
/// خارج الواجهة كي يُختبر بالبيانات نفسها: علّتُه لم تكن في الرسم بل في الترتيب.
enum AdhkarSearch {

    /// الدرجات الدقيقة من `ArabicSearch` وحدها: المفتاح، ثمّ النحيل، ثمّ طيّ التكرار،
    /// ثمّ لام الجرّ — بلا الدرجة المتساهلة التي تُسقط الألفات.
    ///
    /// و`matches` تنزل إلى المتساهل من نفسها، فقلّ أن تخيب في متن: «الخلاء» متساهلُها
    /// «لخل» فتقع في «كَلِمَةِ الْإِخْلَاصِ» و«الْخَلِيفَةُ»، فتمتلئ درجةُ المتون بثلاثة
    /// أبوابٍ لا صلة لها، ولا يُبلغ المصدرُ والفضلُ بعدها — وهما وحدهما يقولان أين تُقال
    /// «غُفْرَانَكَ». فالتساهل يُؤخَّر إلى آخر الدرجات، ولا يُخنَق به ما قبله.
    static func precise(_ text: String, _ query: String) -> Bool {
        let n = ArabicSearch.key(query)
        guard !n.isEmpty else { return true }
        let textKey = ArabicSearch.key(text)
        if textKey.contains(n) { return true }
        let slim = ArabicSearch.slim(query)
        let textSlim = ArabicSearch.slim(text)
        if slim.count >= 2, textSlim.contains(slim) { return true }
        let collapsed = ArabicSearch.collapsed(query)
        if collapsed.count >= 2, ArabicSearch.collapsed(text).contains(collapsed) { return true }
        if let lam = ArabicSearch.lamPrefixed(n), textKey.contains(lam) { return true }
        if let lam = ArabicSearch.lamPrefixed(slim), textSlim.contains(lam) { return true }
        return false
    }

    /// آخرُ ما يُلجأ إليه: `ArabicSearch.matches` بدرجاتها كلّها، والمتساهلةُ فيها.
    private static func tolerant(_ text: String, _ query: String) -> Bool {
        ArabicSearch.matches(text, query)
    }

    /// الأبواب التي يقع فيها الاستعلام — أو الأبواب كلّها إن كان فارغًا.
    ///
    /// البحث ترشيح للأبواب لا بتر لأذكارها: لو دفعنا نسخة تحمل المطابق وحده
    /// لختمت الجلسة البابَ كاملًا بمعرّفه بعد تكرارات معدودة.
    static func categories(matching query: String) -> [DhikrCategory] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty,
              !ArabicSearch.key(query).isEmpty else { return AdhkarLibrary.categories }

        let byText = AdhkarLibrary.categories.filter { category in
            precise(category.title, query)
            || precise(category.subtitle, query)
            || category.items.contains { precise($0.text, query) }
        }
        guard byText.isEmpty else { return byText }

        // خابت المتون: يُجرَّب المصدرُ والفضل. وموضوعُ كثيرٍ من الأذكار لا يقع إلا
        // فيهما — «غُفْرَانَكَ» كلمةٌ واحدة، ومصدرها وحده يقول إنّها عند الخروج من
        // الخلاء. ولا يُضمّان من أوّل الأمر لأنّ «رواه مسلم» تُطابق الأبواب كلّها.
        let byMeta = AdhkarLibrary.categories.filter { category in
            category.items.contains { precise($0.reference, query) || precise($0.virtue, query) }
        }
        guard byMeta.isEmpty else { return byMeta }

        // وخابت الدقّةُ كلُّها: هنا وحده يُحتمل ضجيج التساهل، لأنّ البديل لا شيء.
        return AdhkarLibrary.categories.filter { category in
            tolerant(category.title, query) || tolerant(category.subtitle, query)
            || category.items.contains {
                tolerant($0.text, query) || tolerant($0.reference, query) || tolerant($0.virtue, query)
            }
        }
    }

    /// الذكر الذي طابق في هذا الباب — بترتيب الدرجات نفسه، كي يكون المعروض تحت
    /// عنوان الباب هو الذي رشّحه، ويُفتح البابُ عليه.
    static func firstMatch(in category: DhikrCategory, query: String) -> Dhikr? {
        guard !ArabicSearch.key(query).isEmpty, !precise(category.title, query) else { return nil }
        return category.items.first { precise($0.text, query) }
            ?? category.items.first { precise($0.reference, query) || precise($0.virtue, query) }
            ?? category.items.first { tolerant($0.text, query) }
            ?? category.items.first { tolerant($0.reference, query) || tolerant($0.virtue, query) }
    }
}

extension String {
    /// Strips tashkeel and normalizes alef/ya so search matches how people type.
    /// ونُسقِط كذلك علامات الوقف ورقم الآية (۝ ۚ ۖ …) وأرقامها الهندية، لأنّ النصّ
    /// المحفوظ يحملها بين الكلمتين فتُفشل بحث العبارة، ثم نوحّد الفراغات لأنّ
    /// إسقاطها يخلّف فراغًا مزدوجًا ولأنّ النصّ فيه أسطر جديدة.
    var normalizedArabic: String {
        let stripped = unicodeScalars.filter { scalar in
            !(0x0610...0x061A ~= scalar.value) &&
            !(0x064B...0x065F ~= scalar.value) &&
            !(0x06D6...0x06ED ~= scalar.value) &&
            !(0x0660...0x0669 ~= scalar.value) &&
            scalar.value != 0x0640 && scalar.value != 0x0670
        }
        return String(String.UnicodeScalarView(stripped))
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ة", with: "ه")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}
