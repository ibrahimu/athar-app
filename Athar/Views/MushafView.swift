import SwiftUI
import Combine

struct MushafView: View {
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false
    @EnvironmentObject private var store: AtharStore
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// بطاقة التلاوة تعرض اسم القارئ وعدد السور المحمَّلة، ولا شيء في المتجر يُعيد رسم
    /// الشاشة عند تغيّرهما — فيُنسخ ما يلزم منهما. ولا يُراقَب المحرّك كلّه: تقدّم التلاوة
    /// يُنشر كلّ ٠٫٤ ث فكان يعيد بناء فهرس السور كلّه مع كل نبضة.
    private var audio: Recitation { Recitation.shared }
    @State private var audioSurah: Int? = Recitation.shared.surah
    @State private var reciterId: String = Recitation.shared.reciterId
    @State private var downloadedCount = 0
    @State private var query = ""
    /// نتائج البحث في نصّ المصحف — تُحسب مرّةً واحدة لكل استعلام لا مع كل رسم.
    @State private var hits: [AyahRef] = []
    /// البحث في النصّ جارٍ — تُميَّز عن «لا نتائج».
    @State private var searching = false

    /// رقمٌ مجرّد كتبه الباحث: مقصده موضعٌ في المصحف لا كلمةٌ في آية —
    /// «أذكر رقم الصفحة، وما في إلّا أن أقرّب لأرى أقرب صورة ثم أسحب».
    private var bareNumber: Int? { query.bareNumberValue }
    /// صفحةٌ قائمة — وما جاوز ٦٠٤ فلا صفّ له، بلا رسالة خطأ تقاطع الكتابة.
    private var pageJump: Int? {
        guard let n = bareNumber, n >= 1, n <= Quran.pageCount else { return nil }
        return n
    }
    /// والرقم نفسه قد يكون سورةً — فيُعرَض المقصدان معًا، والصفحة أولًا.
    private var surahJump: Int? {
        guard let n = bareNumber, n >= 1, n <= 114 else { return nil }
        return n
    }
    /// وقد يكون جزءًا: كثيرٌ يحفظ موضعه بالجزء لا بالصفحة. الثلاثون أضيق مدًى فتأتي بينهما.
    private var juzJump: Int? {
        guard let n = bareNumber, n >= 1, n <= Quran.juzCount else { return nil }
        return n
    }

    private var filtered: [Surah] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return Quran.surahs }
        // الرقم المجرّد له صفّاه أعلى الشاشة، فلا تُكرَّر سورته في القائمة تحتهما.
        guard bareNumber == nil else { return [] }
        let n = q.searchKey
        return Quran.surahs.filter {
            ArabicSearch.matchesSurahName($0.name, q)
            || $0.nameSimple.searchKey.contains(n)
            || String($0.id) == n
        }
    }

    /// الشاشةُ العريضة — اللوحُ، والهاتفُ المطويّ حين يُفتح.
    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        MaybeStack(embedded: embedded) {
            ZStack {
                AtharBackground()
                ScrollView {
                    LazyVStack(spacing: 16) {
                        if query.isEmpty {
                            // فهرسٌ هادئ كصفحة كتاب: «أين وقفتُ» أوّلًا، ثم العلامات، ثم
                            // الأبواب صفوفًا على سطحٍ واحد بفواصل شعرية، ثم السور. كلّ صفٍّ
                            // برقاقة أيقونته الملوّنة (لون القسم أو لون الطابع)، والتقدّم خطٌّ بلونها.
                            readingGroup
                            if !store.bookmarks.isEmpty { bookmarksCard }
                            practiceGroup
                            moreGroup
                            InkGroupTitle(loc("suras"))
                                .padding(.top, 6)
                        }

                        // الرقم المجرّد فوق كل شيء: صفحةً أولًا، ثم جزءًا، ثم سورةً إن صلح لها.
                        if let n = pageJump { pageJumpCard(n) }
                        if let j = juzJump { juzJumpCard(j) }
                        if let s = surahJump, let su = Quran.surah(s) {
                            InkGroup {
                                NavigationLink { SurahReaderView(surahId: s) } label: {
                                    SurahRow(surah: su, plain: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // السور صفوفًا مسطّحة على سطحٍ واحد بفواصل شعرية، كأبواب الفهرس فوقها:
                        // رقمٌ في رقاقةٍ بلون الفهرس، والاسم، ووصفٌ خافت. والمكدّس الداخليّ كسولٌ
                        // كالخارجيّ فلا تُبنى ١١٤ صفًّا دفعةً واحدة.
                        // وعلى الشاشة العريضة عمودان داخل السطح نفسه: صفٌّ عرضُه سبعُمئة نقطة
                        // يحمل اسمًا وسطرًا وبقيّتُه بياض، والفهرسُ يطول حتى يُملّ التمرير.
                        if !filtered.isEmpty {
                            InkGroup {
                                if wide {
                                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 0, alignment: .top),
                                                        GridItem(.flexible(), spacing: 0, alignment: .top)],
                                              spacing: 0) {
                                        ForEach(Array(filtered.enumerated()), id: \.element.id) { i, surah in
                                            surahLink(surah, divider: i >= 2)
                                        }
                                    }
                                } else {
                                    LazyVStack(spacing: 0) {
                                        ForEach(Array(filtered.enumerated()), id: \.element.id) { i, surah in
                                            surahLink(surah, divider: i > 0)
                                        }
                                    }
                                }
                            }
                        }

                        if !hits.isEmpty {
                            InkGroupTitle(loc("آيات مطابقة"))
                            // الآيات المطابقة مجموعةٌ واحدة بفواصل شعرية كسائر الفهرس، لا بطاقاتٍ متفرّقة.
                            InkGroup {
                                ForEach(Array(hits.enumerated()), id: \.element.id) { i, ref in
                                    if i > 0 { InkDivider(inset: 16) }
                                    NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
                                        SearchHitRow(ref: ref, query: query)
                                    }
                                    .pressable()
                                }
                            }
                        }

                        if query.isEmpty { sourceCredit }

                        // البحث في النصّ مؤجَّل ثم يجري خارج الخيط الرئيسي، وكانت الحالة الفارغة
            // تتحقّق أثناءه فتقفز «لا توجد نتائج» في وجه من لم يُبحث له بعد.
            if searching {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(.top, 40)
            } else if filtered.isEmpty && hits.isEmpty && pageJump == nil && !query.isEmpty {
                            QuranEmptyState(icon: "magnifyingglass",
                                            tint: Theme.accent(for: AppTab.mushaf.accentKey),
                                            title: loc("لا توجد نتائج"),
                                            description: loc("جرّب اسم سورة أو جزءًا من آية"))
                                .padding(.top, 50)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    // المشغّل المصغّر يطفو فوق آخر صف ورابط تنزيل؛ فيُحجز له
                    // أسفل القائمة بالقدر نفسه الذي تحجزه شاشة التلاوة.
                    .padding(.bottom, audioSurah == nil ? 30 : 112)
                    .readableWidth(wide ? 1000 : 620)
                }
                .scrollIndicators(.hidden)
                .modifier(PaperTopEdge())
                // البحث يمسح ٦٢٣٦ آية ويجرّد تشكيلها — لو جرى في الخيط الرئيسي
                // مع كل حرف لتقطّعت الكتابة. فيُمهَل ربع ثانية ويُلغى بالحرف
                // التالي، ثم يجري خارج الخيط الرئيسي مرّةً واحدة لكل استعلام.
                .task(id: query) {
                    searching = false
                    let q = query.trimmingCharacters(in: .whitespaces)
                    // الرقم المجرّد مقصده الصفحة والسورة، ولا رقم في الرسم العثماني
                    // يُطابَق — فلا يُمشى به على ٦٢٣٦ آية.
                    guard bareNumber == nil else {
                        hits = []
                        return
                    }
                    guard q.count >= 3, filtered.isEmpty || q.count >= 4 else {
                        hits = []
                        return
                    }
                    searching = true
                    defer { searching = false }
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    let found = await Task.detached(priority: .userInitiated) {
                        Quran.search(q, limit: 25)
                    }.value
                    guard !Task.isCancelled else { return }
                    hits = found
                }
            }
            .overlay(alignment: .bottom) { MiniPlayer() }
            .onAppear { store.prepareReadingPaths() }
            .onReceive(Recitation.shared.$surah.removeDuplicates()) { audioSurah = $0 }
            .onReceive(Recitation.shared.$reciterId.removeDuplicates()) { id in
                reciterId = id
                downloadedCount = audio.downloadedSummary(reciter: id).count
            }
            .onReceive(Recitation.shared.$downloads.debounce(for: .milliseconds(300), scheduler: RunLoop.main)) { _ in
                downloadedCount = audio.downloadedSummary(reciter: audio.reciterId).count
            }
            .navigationTitle(loc("mushaf"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: Text(loc("searchMushaf")))
            // لوحة المفاتيح تغطّي نصف الشاشة ولا تنزل: من مرّر ليقرأ النتائج بقيت
            // فوقها. فتنزل بأوّل تمريرة كما في سائر شاشات البحث.
            .scrollDismissesKeyboard(.immediately)
        }
    }

    // MARK: الانتقال بالرقم

    /// صفّ الصفحة: الرقم عنوانًا، وتحته إلى أين يقع من المصحف — فلا يقفز في العمياء.
    private func pageJumpCard(_ n: Int) -> some View {
        jumpCard(icon: "doc.plaintext.fill",
                 title: loc("الانتقال إلى صفحة %1$@", n.counterText),
                 ref: Quran.firstAyah(ofPage: n))
    }

    private func juzJumpCard(_ n: Int) -> some View {
        jumpCard(icon: "square.stack.3d.up.fill",
                 title: loc("الانتقال إلى الجزء %1$@", n.counterText),
                 ref: Quran.firstAyah(ofJuz: n))
    }

    /// بطاقة مقصدٍ في المصحف: عنوانها ما طُلب، وتحته موضعه — سورةً وجزءًا وصفحة —
    /// ليتبيّن الطالب قبل أن يذهب أهو الموضع الذي أراد.
    private func jumpCard(icon: String, title: String, ref: AyahRef) -> some View {
        NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
            InkGroup {
                indexRow(icon: icon, tint: Theme.accent(for: AppTab.mushaf.accentKey), title: title,
                         subtitle: loc("سورة %1$@ · الجزء %2$@ · صفحة %3$@",
                                       Quran.surah(ref.surah)?.name ?? "",
                                       Quran.juz(of: ref).counterText,
                                       Quran.page(of: ref).counterText))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: التلاوة

    /// وصف صفّ التلاوة: القارئ، وما حُمِّل من سوره إن وُجد.
    private var recitationSubtitle: String {
        let name = (RecitationLibrary.reciter(id: reciterId) ?? RecitationLibrary.default).name
        return downloadedCount > 0
            ? loc("%1$@ · %2$@", name, downloadedLabel(downloadedCount))
            : name
    }

    /// تمييز العدد في العربية: مثنّى لاثنتين، جمع مجرور من ٣ إلى ١٠، ومفرد فيما فوقها.
    private func downloadedLabel(_ n: Int) -> String {
        switch n {
        case 1:      return loc("سورة واحدة محمَّلة")
        case 2:      return loc("سورتان محمَّلتان")
        case 3...10: return loc("%1$@ سور محمَّلة", n.counterText)
        default:     return loc("%1$@ سورة محمَّلة", n.counterText)
        }
    }

    /// إسناد نص المصحف — شرط رخصة Tanzil: إظهار المصدر بوضوح مع رابط.
    private var sourceCredit: some View {
        VStack(spacing: 7) {
            Rectangle().fill(Theme.hairline.opacity(0.6))
                .frame(height: 0.7).padding(.horizontal, 40).padding(.top, 10)
            Link(destination: URL(string: "https://tanzil.net")!) {
                HStack(spacing: 4) {
                    Text(loc("مشروع تنزيل — tanzil.net"))
                        .font(Theme.display(12, weight: .medium))
                    Image(systemName: "arrow.up.forward").font(.system(size: Theme.scaled(9), weight: .semibold))
                }
                .foregroundStyle(Theme.mark)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    // MARK: أين وقفتُ

    /// «تابع القراءة» صفٌّ بارز على سطحٍ مسطّح: اسم السورة كبيرًا، وموضعه تحته، وخطُّ حبرٍ
    /// بما بلغه القارئ من المصحف. وتحته بفاصلٍ شعري «وقفتي» التي وضعها بيده.
    @ViewBuilder
    private var readingGroup: some View {
        let last = store.lastRead.flatMap { r in Quran.surah(r.surah).map { (r, $0) } }
        let stop = store.stopMark.flatMap { r in Quran.surah(r.surah).map { (r, $0) } }
        if last != nil || stop != nil {
            InkGroup {
                if let (ref, su) = last {
                    NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
                        continueRow(ref, su)
                    }
                    .buttonStyle(.plain)
                    if stop != nil { InkDivider() }
                }
                if let (mark, su) = stop {
                    NavigationLink { SurahReaderView(surahId: mark.surah, scrollTo: mark) } label: {
                        indexRow(icon: "pin.fill", tint: Theme.accent(for: "maghrib"), title: loc("myStop"),
                                 subtitle: loc("سورة %1$@ · آية %2$@ · ص %3$@", su.name,
                                               mark.ayah.counterText, Quran.page(of: mark).counterText))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func continueRow(_ ref: AyahRef, _ su: Surah) -> some View {
        let page = Quran.page(of: ref)
        let meta = loc("ص %1$@ · الجزء %2$@", page.counterText, Quran.juz(of: ref).counterText)
        return HStack(alignment: .center, spacing: 12) {
            IconChip(icon: "book.fill", tint: Theme.accent(for: AppTab.mushaf.accentKey), size: .md)
            VStack(alignment: .leading, spacing: 6) {
                Text(loc("continueReading"))
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                Text(loc("سورة %1$@", su.name))
                    .font(Theme.display(24, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(meta)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
                    .monospacedDigit()
                InkStroke(progress: Double(page) / Double(Quran.pageCount), weight: 1.5,
                          ink: Theme.iconTint(Theme.accent(for: AppTab.mushaf.accentKey)))
                    .padding(.top, 8)
            }
            Spacer(minLength: Theme.Space.sm)
            chevron
        }
        .padding(.horizontal, 16)
        .padding(.vertical, Theme.Space.lg)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، سورة %2$@، %3$@", loc("continueReading"), su.name, meta))
    }

    // MARK: الأبواب

    /// الحفظ والختمة والورد والتدبّر والقراءات: ما يعود إليه القارئ كلّ يوم.
    /// ألوان الرقائق ألوان أقسامها في شاشة «الأقسام» (AppTab.accentKey) — فتبقى
    /// الختمة ذهبيّةً والحفظ بحريًّا في الوضع المتعدّد، وكلّها لون الطابع في الموحّد.
    private var practiceGroup: some View {
        InkGroup {
            NavigationLink { HifzView() } label: {
                indexRow(icon: "brain.head.profile.fill", tint: Theme.accent(for: AppTab.hifz.accentKey),
                         title: loc("memorize"), subtitle: hifzSubtitle,
                         badge: !store.dueForReview.isEmpty)
            }
            .buttonStyle(.plain)
            InkDivider()
            NavigationLink { KhatmahView() } label: {
                indexRow(icon: "book.closed.fill", tint: Theme.accent(for: AppTab.khatmah.accentKey),
                         title: loc("khatmah"),
                         subtitle: store.khatmahActive
                             ? loc("%1$@ — اليوم %2$@", Int((khatmahProgress * 100).rounded()).percentText, store.khatmahDayIndex.counterText)
                             : nil,
                         badge: store.khatmahActive && store.khatmahDelta < 0,
                         progress: store.khatmahActive ? khatmahProgress : nil)
            }
            .buttonStyle(.plain)
            InkDivider()
            NavigationLink { WirdView() } label: {
                // رمز قسم الورد في «الأقسام» نفسه؛ والشروق للشروق وأذكار الصباح وحدهما.
                indexRow(icon: AppTab.wird.icon, tint: Theme.accent(for: AppTab.wird.accentKey),
                         title: loc("الورد"), subtitle: wirdSubtitle,
                         badge: store.wirdEnabled && store.wirdDoneToday < store.wirdTarget,
                         progress: store.wirdDoneToday > 0
                             ? min(1, Double(store.wirdDoneToday) / Double(max(1, store.wirdTarget))) : nil)
            }
            .buttonStyle(.plain)
            InkDivider()
            NavigationLink { NotesView() } label: {
                indexRow(icon: "square.and.pencil.circle.fill", tint: Theme.accent(for: "dusk"),
                         title: loc("تدبّراتي"), subtitle: notesSubtitle)
            }
            .buttonStyle(.plain)
            InkDivider()
            // الشاخصة لا الإشارة المرجعية: تلك رمز «العلامات»، فلا يختلط البابان.
            NavigationLink { ReadingPathsView() } label: {
                indexRow(icon: "signpost.right.fill", tint: Theme.accent(for: AppTab.mushaf.accentKey),
                         title: loc("قراءاتي"))
            }
            .buttonStyle(.plain)
        }
    }

    /// الاستماع والقيام والدعاء.
    private var moreGroup: some View {
        InkGroup {
            NavigationLink { RecitationView() } label: {
                // «التلاوة» اسمُ القسم في الأقسام وعنوانِ شاشته؛ والوصفُ في السطر تحته.
                indexRow(icon: "waveform", tint: Theme.accent(for: AppTab.recitation.accentKey),
                         title: loc("التلاوة"), subtitle: recitationSubtitle)
            }
            .buttonStyle(.plain)
            InkDivider()
            NavigationLink { QiyamReaderView() } label: {
                indexRow(icon: "book.pages.fill", tint: Theme.accent(for: "night"),
                         title: loc("مصحف القيام"))
            }
            .buttonStyle(.plain)
            InkDivider()
            // بابٌ ظاهر لا يُشترط لبلوغه ختمة: كثيرٌ ممّن يختم لا يمرّ بتحدّي الختمة أصلًا.
            NavigationLink { KhatmahDuaView() } label: {
                // غير يدَي «أذكار بعد الصلاة»: دعاءٌ يُختم به المصحف.
                indexRow(icon: "heart.text.square.fill", tint: Theme.accent(for: "gold"),
                         title: loc("دعاء الختمة"))
            }
            .buttonStyle(.plain)
        }
    }

    private var khatmahProgress: Double {
        min(1, max(0, Double(store.khatmahPagesDone) / Double(Quran.pageCount)))
    }

    // MARK: لبنات الفهرس

    /// صفّ سورةٍ في مجموعة السور، وفوقه فاصلٌ شعري إلا في أوّل صفّ.
    private func surahLink(_ surah: Surah, divider: Bool) -> some View {
        VStack(spacing: 0) {
            if divider { InkDivider() }
            NavigationLink { SurahReaderView(surahId: surah.id) } label: {
                SurahRow(surah: surah, plain: true)
            }
            // صفٌّ داخل سطحٍ مقسوم: لا ينكمش وحده بين جيرانه.
            .buttonStyle(.plain)
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.forward")
            .font(.system(size: Theme.scaled(12), weight: .semibold))
            .foregroundStyle(Theme.inkFaint)
            .accessibilityHidden(true)
    }

    /// صفّ الفهرس على InkRow المشترك: رقاقة الأيقونة الملوّنة، والعنوان ووصفه، ونقطةٌ
    /// بلون القسم إن كان الباب ينتظر صاحبه (مراجعةٌ مستحقّة، ختمةٌ متأخّرة، وردٌ لم يتمّ)،
    /// وخطُّ تقدّمٍ بلونه حيث له معنى.
    private func indexRow(icon: String, tint: Color, title: String, subtitle: String? = nil,
                          badge: Bool = false, progress: Double? = nil) -> some View {
        InkRow(icon: icon, tint: tint, title: title, subtitle: subtitle, progress: progress) {
            HStack(spacing: 8) {
                if badge { InkHeaderDot(tint: tint, size: 7) }
                chevron
            }
        }
        .frame(minHeight: 60)
        .modifier(IndexRowWaiting(badge: badge, progress: progress))
    }

    /// عنوان بلاطة الحفظ: المستحقّ اليوم أولًا، وإلا المحفوظ. يُفرَد ويُثنّى هنا لأن
    /// `ayahCountText` مبنيّ على عدد آيات السورة (٣ فأكثر) ولا يعرف الصفر ولا الواحد.
    private var hifzSubtitle: String? {
        let due = store.dueForReview.count
        if due > 0 {
            return due == 1 ? loc("آية للمراجعة اليوم")
                 : due == 2 ? loc("آيتان للمراجعة اليوم")
                 : "\(due.ayahCountText) للمراجعة اليوم"
        }
        switch store.memorizedCount {
        case 0:  return nil
        case 1:  return loc("آية واحدة محفوظة")
        case 2:  return loc("آيتان محفوظتان")
        default: return "\(store.memorizedCount.ayahCountText) محفوظة"
        }
    }

    /// عنوان بلاطة الورد: ما أُنجز من مقدار اليوم، بتمييز العدد نفسه.
    private var wirdSubtitle: String {
        let done = store.wirdDoneToday, target = store.wirdTarget
        if done >= target { return loc("تمّ ورد اليوم") }
        switch target {
        case 1:  return loc("آية كل يوم")
        case 2:  return done == 0 ? loc("آيتان كل يوم") : loc("واحدة من آيتين")
        default: return done == 0 ? "\(target.ayahCountText) كل يوم"
                                  : "\(done.counterText) من \(target.ayahCountText)"
        }
    }

    /// عنوان بلاطة التدبّرات: كم كتب، بتمييز العدد كما في جارتيها.
    private var notesSubtitle: String? {
        let n = store.notes.count
        switch n {
        case 0:      return nil
        case 1:      return loc("تدبّر واحد")
        case 2:      return loc("تدبّران")
        case 3...10: return "\(n.counterText) تدبّرات"
        default:     return "\(n.counterText) تدبّرًا"
        }
    }

    // MARK: العلامات

    private var bookmarksCard: some View {
        let all = store.bookmarks
        let shown = Array(all.prefix(3))
        let more = all.count > shown.count
        return VStack(spacing: 8) {
            InkGroupTitle(loc("علاماتي"), tint: Theme.accent(for: "gold"))
            InkGroup {
                // العلامات محفوظة بترتيب المصحف، فالثلاثُ الأولى هي أوائله دائمًا — وما
                // بعدها يُبلَغ من صفّ «كل العلامات» بعددها، فلا تضيع علامةٌ في جزء عمّ.
                ForEach(Array(shown.enumerated()), id: \.element) { i, ref in
                    NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
                        BookmarkRow(ref: ref)
                    }
                    // صفٌّ داخل بطاقة مقسومة: لا ينكمش وحده بين جيرانه.
                    .buttonStyle(.plain)
                    if i < shown.count - 1 || more { InkDivider() }
                }
                if more {
                    NavigationLink { BookmarksListView() } label: {
                        InkRow(icon: "list.bullet", tint: Theme.accent(for: "gold"),
                               title: loc("كل العلامات"),
                               accessory: .value(all.count.counterText))
                            .frame(minHeight: 56)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// يعلن انتظار الباب لـVoiceOver مع نسبة تقدّمه إن كانت — بدل النقطة الملوّنة التي لا تُسمع.
private struct IndexRowWaiting: ViewModifier {
    let badge: Bool
    let progress: Double?
    func body(content: Content) -> some View {
        if badge {
            let pct = progress.map { Int((min(1, max(0, $0)) * 100).rounded()).percentText }
            content.accessibilityValue([pct, loc("بانتظارك")].compactMap { $0 }.joined(separator: "، "))
        } else {
            content
        }
    }
}

// MARK: - صف السورة

struct SurahRow: View {
    let surah: Surah
    // يُقرأ لون العلامة هنا (لا داخل النجمة) ليتبدّل الصف مع الثيم فورًا.
    var accent: Color = Theme.mark

    /// «مكية · 7 آيات» بالترتيب نفسه الذي يظهر في صفّ التلاوة: يُمرَّر String لا
    /// LocalizedStringKey (فذاك يفكّك الأجزاء المُدخَلة ويقلب ترتيبها)، وعلامة RLM
    /// تثبّت اتجاه القراءة مهما كان مسار Text.
    private var meta: String { "\u{200F}\(surah.revelation) · \(surah.ayahCount.ayahCountText)" }

    /// صفٌّ مسطّح داخل مجموعةٍ واحدة (فهرس المصحف): رقمٌ في رقاقةٍ ملوّنة، والاسم،
    /// ووصفٌ خافت — والفواصلُ الشعرية والسطحُ يرسمهما المُضيف. الافتراضيّ البطاقة كما كانت
    /// (نتائج البحث الشامل).
    var plain = false

    var body: some View {
        if plain { plainBody } else { cardBody }
    }

    private var plainBody: some View {
        HStack(alignment: .center, spacing: 12) {
            // رقم السورة في رقاقةٍ ملوّنة بحجم رقاقات الأبواب فوقها (٣٨) — فتصطفّ النصوص
            // والفواصل على عمودٍ واحد، ويبقى للفهرس لونه كما كانت نجومه.
            Text(surah.id.counterText)
                .font(Theme.display(13, weight: .semibold))
                .foregroundStyle(Theme.iconTint(accent))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: IconChip.Size.md.rawValue, height: IconChip.Size.md.rawValue)
                .background(Circle().fill(Theme.chipFill(Theme.iconTint(accent))))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(loc("سورة %1$@", surah.name))
                    .font(Theme.display(16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Text(meta)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
            }
            Spacer(minLength: Theme.Space.sm)
            Image(systemName: "chevron.forward")
                .font(.system(size: Theme.scaled(12), weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@", loc("سورة %1$@", surah.name), meta))
    }

    private var cardBody: some View {
        AtharCard(padding: 14) {
            HStack(spacing: 14) {
                SurahMedallion(number: surah.id, size: 46, tint: accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text(loc("سورة %1$@", surah.name))
                        .font(Theme.display(17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(meta)
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                }

                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.system(size: Theme.scaled(12), weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .accessibilityHidden(true)
            }
        }
    }
}

struct SearchHitRow: View {
    let ref: AyahRef
    let query: String
    // كـSurahRow: يُمرَّر لون العلامة قيمةً ليُعاد رسم الصف فور تبديل الثيم.
    var accent: Color = Theme.mark

    var body: some View {
        // صفٌّ داخل InkGroup (السطح والحدّ منها) لا بطاقةٌ قائمة بنفسها.
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "\(Quran.surah(ref.surah)?.name ?? "") · \(ref.ayah.counterText)")
                .font(Theme.display(12, weight: .semibold))
                .foregroundStyle(accent)
            AyahText(ref: ref, size: 17, alignment: .leading, lineLimit: 3, naskhSpacing: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

