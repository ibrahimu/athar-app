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

    /// بداية نصّ الصفّ: هامش السطح + الأيقونة + الفُرجة — منها تبدأ الفواصل والأسطر التابعة.
    private static let textInset: CGFloat = Theme.Space.lg + 24 + Theme.Space.md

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
        MaybeStack(embedded: embedded) {
            ZStack {
                AtharBackground()
                ScrollView {
                    // فهرسٌ هادئ كفهرس المصحف: الأبواب صفوفًا على سطحٍ مسطّح بفواصل شعرية،
                    // الأيقونة حبرٌ رفيع، وما قيل اليوم خطُّ حبرٍ ونقطة. لا بلاطات ملوّنة.
                    // والمفتاح يعيد بناء المكدّس الكسول مع الطابع، كما في «اليوم» و«الأقسام».
                    LazyVStack(spacing: 16) {
                        if query.isEmpty {
                            let daily = filtered.filter { Self.dailyIds.contains($0.id) }
                            let rest = filtered.filter { !Self.dailyIds.contains($0.id) }
                            if !daily.isEmpty {
                                groupTitle(loc("أذكار اليوم"))
                                inkGroup { rows(daily, showProgress: true) }
                            }
                            if !rest.isEmpty {
                                groupTitle(loc("الأبواب"))
                                    .padding(.top, 6)
                                inkGroup { rows(rest, showProgress: false) }
                            }
                        } else if !filtered.isEmpty {
                            inkGroup { rows(filtered, showProgress: false) }
                        }

                        if filtered.isEmpty {
                            ContentUnavailableView(loc("لا توجد نتائج"), systemImage: "magnifyingglass",
                                                   description: Text(loc("جرّب كلمة أخرى")))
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
            if divider { SettingsDivider(inset: Self.textInset) }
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
                            .padding(.trailing, Theme.Space.lg)
                            .padding(.bottom, 12)
                    }
                }
                .contentShape(Rectangle())
            }
            // صفٌّ داخل سطحٍ مقسوم: لا ينكمش وحده بين جيرانه.
            .buttonStyle(.plain)
        }
    }

    /// سطحٌ مسطّح واحد بحدٍّ شعري، بلا صبغة ولا ظلّ — كفهرس المصحف.
    private func inkGroup<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing: 0) { content() }
            .background(CardSurface(radius: Theme.Radius.md, elevation: .e0))
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
    }

    private func groupTitle(_ text: String) -> some View {
        Text(text)
            .font(Theme.display(13, weight: .semibold))
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// صفّ باب الأذكار بلغة الحبر: أيقونةٌ بالحبر الليّن، والعنوان ووصفه، ونقطة حبرٍ
/// تمتلئ إذا تمّ الباب اليوم. `plain` صفٌّ داخل سطحٍ مقسوم (الفهرس)، وبدونه بطاقةٌ
/// مستقلّة بحدٍّ شعري (حيث يُعرض الباب وحده). و`progress` خطُّ حبرٍ لما قيل اليوم.
struct CategoryRow: View {
    let category: DhikrCategory
    var completed: Bool
    var plain: Bool = false
    var progress: Double? = nil

    /// `color` باقٍ للتوافق مع من يمرّر لون القسم؛ الصفّ حبرٌ لا يُصبغ.
    init(category: DhikrCategory, completed: Bool, color: Color? = nil,
         plain: Bool = false, progress: Double? = nil) {
        self.category = category
        self.completed = completed
        self.plain = plain
        self.progress = progress
    }

    private var dotState: InkDot.State {
        if completed { return .inked }
        if let progress, progress > 0 { return .current }
        return .upcoming
    }

    var body: some View {
        if plain {
            content
                .padding(.horizontal, Theme.Space.lg)
                .padding(.vertical, 13)
                .frame(minHeight: 56)
        } else {
            AtharCard(padding: 16) { content }
        }
    }

    private var content: some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            IconChip(icon: category.icon, size: .sm)

            VStack(alignment: .leading, spacing: 3) {
                Text(category.title)
                    .font(Theme.display(plain ? 15 : 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(category.subtitle)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let progress {
                    InkStroke(progress: progress, weight: 1.5)
                        .frame(maxWidth: 180)
                        .padding(.top, 6)
                }
            }

            Spacer(minLength: Theme.Space.sm)

            // الحالة نقطة حبر: حلقةٌ تنتظر، وقلبٌ صغير لما بدأ، وقرصٌ لما تمّ.
            if completed || progress != nil {
                InkDot(state: dotState, size: 9)
            }

            Image(systemName: "chevron.forward")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@", category.title, category.subtitle))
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
