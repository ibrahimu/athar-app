import SwiftUI

// MARK: - أدوات مشتركة

extension Double {
    /// توقيت التلاوة «د:ثث» — أرقام غربية كبقية عدّادات التطبيق.
    var clockText: String {
        guard isFinite, self >= 0 else { return "0:00" }
        let t = Int(self)
        let h = t / 3600, m = (t % 3600) / 60, s = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s)
                     : String(format: "%d:%02d", m, s)
    }
}

/// تمييز العدد لـ«سورة»: واحدة، ومثنّى، وجمعٌ مجرور من ٣ إلى ١٠، ومفردٌ لما فوقها.
/// المثنّى يتبع موضعه: «سورتان» خبرًا أو فاعلًا، و«سورتين» مضافًا إليه بعد «تنزيل».
private func surahCountText(_ n: Int, genitive: Bool = false) -> String {
    switch n {
    case 1: return loc("سورة واحدة")
    case 2: return genitive ? loc("سورتين") : loc("سورتان")
    case 3...10: return loc("%1$@ سور", n.counterText)
    default: return loc("%1$@ سورة", n.counterText)
    }
}

/// «سورتان محمَّلتان» و«٣ سور محمَّلة»: الصفة تطابق المعدود لا العدد.
private func downloadedSurahsText(_ n: Int) -> String {
    switch n {
    case 1: return loc("سورة واحدة محمَّلة")
    case 2: return loc("سورتان محمَّلتان")
    default: return loc("%1$@ محمَّلة", surahCountText(n))
    }
}

// MARK: - لوحة التلاوة

/// لوحة الاستماع: ما يُتلى الآن، والقارئ، والمحمَّل، ثم السور.
struct RecitationView: View {
    /// أُوقف الطابور: ما بدأ يُكمل، فيُقال ذلك ويُعطَّل الزرّ بدل أن يبقى لا يستجيب.
    @State private var queueStopped = false
    var isRootTab = false

    @EnvironmentObject private var store: AtharStore
    @StateObject private var audio = Recitation.shared
    @State private var query = ""
    @State private var showReciters = false
    @State private var showPlayer = false
    @State private var showSleep = false
    @State private var onlyDownloaded = false
    @State private var selecting = false
    /// وضعُ التحديد للحذف لا للتنزيل: يُختار من المحمَّل ما يُحذف دفعةً واحدة.
    /// طلبُ صاحب التطبيق: «إذا حمّلت سور ما أقدر أحذفها… مو وحدة وحدة».
    @State private var deleting = false
    @State private var confirmDeletePicked = false
    @State private var picked: Set<Int> = []
    @State private var confirmAll = false

    private var summary: (count: Int, bytes: Int64) {
        audio.downloadedSummary(reciter: audio.reciterId)
    }

    private var surahs: [Surah] {
        let q = query.trimmingCharacters(in: .whitespaces)
        var out = Quran.surahs
        if onlyDownloaded {
            out = out.filter { RecitationLibrary.isDownloaded(reciter: audio.reciterId, surah: $0.id) }
        }
        guard !q.isEmpty else { return out }
        let n = q.searchKey
        return out.filter { ArabicSearch.matchesSurahName($0.name, q) || String($0.id) == n }
    }

    var body: some View {
        ZStack {
            AtharBackground(tint: Theme.accent)
            ScrollView {
                LazyVStack(spacing: 14) {
                    hero.appearStagger(0)
                    reciterCard.appearStagger(1)
                    toolsRow.appearStagger(2)
                    queueBar
                    listHeader
                    SettingsCard {
                        ForEach(Array(surahs.enumerated()), id: \.element.id) { i, su in
                            surahRow(su)
                            if i < surahs.count - 1 { SettingsDivider() }
                        }
                    }
                    if surahs.isEmpty { emptyList }
                    credit
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 6)
                .padding(.bottom, selecting ? 96 : (audio.surah == nil ? 30 : 112))
                .readableWidth(620)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .overlay(alignment: .bottom) {
            // شريط التبويب مخفيّ هنا، فكانت صفوف القائمة تمرّ تحت الشريط وتظهر كاملةً في
            // شريحة مؤشّر الرئيسية؛ خلفية ورقية متدرّجة تُذيبها تحته وتغطّي تلك الشريحة.
            Group { if selecting { selectionBar } else { MiniPlayer() } }
                .background(alignment: .bottom) {
                    if selecting || audio.surah != nil {
                        LinearGradient(colors: [Theme.canvas.opacity(0), Theme.canvas],
                                       startPoint: .top, endPoint: .bottom)
                            .padding(.top, -28)
                            .ignoresSafeArea(edges: .bottom)
                            .allowsHitTesting(false)
                    }
                }
        }
        .searchable(text: $query, prompt: loc("ابحث عن سورة"))
        // العدد والحجم من المُنسِّقَين نفسيهما اللذين تستعملهما رقاقة «المحمَّل» وشريط
        // الطابور، فلا تُكتب ١١٤ و٨٠٠ هنا بأرقام هندية وهناك بأرقام غربية.
        .confirmationDialog(loc("تنزيل المصحف كاملًا؟"), isPresented: $confirmAll, titleVisibility: .visible) {
            Button(loc("نزّل %1$@", surahCountText(114))) { audio.downloadMany(Array(1...114)) }
            Button(loc("cancel"), role: .cancel) {}
        } message: {
            // الحجم يختلف باختلاف القارئ اختلافًا كبيرًا (من ٤٠ ك.ب/ث إلى ١٩٢)،
            // والرقم الواحد كان يُنسب إلى «هذا القارئ» فيدّعي دقّةً لا يملكها.
            Text(loc("يقارب حجمه %1$@ إلى %2$@ بحسب القارئ. يُفضَّل أن تكون على شبكة واي‑فاي.",
                     (Int64(800) * 1_048_576).fileSizeText,
                     (Int64(1600) * 1_048_576).fileSizeText))
        }
        .onChange(of: pendingHere) { _, n in if n == 0 { queueStopped = false } }
        .navigationTitle(loc("التلاوة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .sheet(isPresented: $showReciters) {
            ReciterPicker()
                .atharSheetChrome()
        }
        .sheet(isPresented: $showPlayer) {
            PlayerView()
                .atharSheetChrome()
        }
        .sheet(isPresented: $showSleep) {
            SleepTimerSheet()
                // ارتفاع ثابت (٤٣٠) كان أقصر من الصفوف الثمانية فالتصقت البطاقة بحافة الشاشة.
                .presentationDetents([.medium, .large])
                .atharSheetChrome()
        }
    }

    // MARK: البطل — ما يُتلى الآن أو متابعة ما انقطع

    @ViewBuilder
    private var hero: some View {
        if let s = audio.surah, let su = Quran.surah(s) {
            heroCard(su: su, caption: audio.isPlaying ? loc("يُتلى الآن") : loc("متوقّف"), resume: false)
        } else if let s = audio.lastPlayed, let su = Quran.surah(s) {
            // المحفوظ رقمُ السورة وحده لا موضعُ التلاوة، فالضغطة تبدأ من أوّلها.
            // فتُسمّى بما هي: «آخر ما استمعت» — لا وعدَ متابعةٍ لا يقع.
            heroCard(su: su, caption: loc("آخر ما استمعت"), resume: true)
        } else {
            AtharCard(padding: 20, elevation: .e2, tint: Theme.accent) {
                VStack(spacing: 10) {
                    ZStack {
                        EightPointStar(innerRatio: 0.62)
                            .fill(Theme.accent.opacity(0.10))
                            .frame(width: 74, height: 74)
                        Image(systemName: "waveform")
                            .font(.system(size: 26))
                            .foregroundStyle(Theme.accent)
                    }
                    Text(loc("اختر سورة لتبدأ"))
                        .font(Theme.display(17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(loc("تُشغَّل من الإنترنت، أو من السور التي نزّلتها فتعمل بدون إنترنت."))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func heroCard(su: Surah, caption: String, resume: Bool) -> some View {
        Button {
            if resume { audio.play(surah: su.id) } else { showPlayer = true }
        } label: {
            AtharCard(padding: 16, elevation: .e2, tint: Theme.accent) {
                VStack(spacing: 14) {
                    // زرّ التشغيل في البداية كما في كل صفٍّ وفي الشريط المصغّر تحته، والقرص في النهاية.
                    HStack(spacing: 14) {
                        PlayGlyph(playing: audio.isPlaying && !resume,
                                  buffering: audio.isBuffering && !resume, size: 46) {
                            resume ? audio.play(surah: su.id) : audio.toggle(surah: su.id)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(caption)
                                .font(Theme.display(11, weight: .medium))
                                .foregroundStyle(Theme.accent)
                            Text(loc("سورة %1$@", su.name))
                                .font(Theme.display(19, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            Text(audio.reciter.name)
                                .font(Theme.display(12))
                                .foregroundStyle(Theme.inkFaint)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        SurahDisc(number: su.id, size: 58, playing: audio.isPlaying)
                    }
                    if !resume {
                        // بلا سحبٍ هنا: الشريط قصير بلا مقبض، وهو داخل بطاقةٍ هي زرّ —
                        // فكانت لمسةُ فتح الصفحة تقع عليه فتقفز التلاوة. والسحب موضعُه
                        // صفحةُ المشغّل حيث الشريط طويل وله مقبض (كما أُطفئ في المصغّر).
                        ProgressStrip(progress: audio.progress,
                                      elapsed: audio.elapsed, duration: audio.duration,
                                      seekable: false) { _ in }
                    }
                }
            }
        }
        .pressable()
    }

    // MARK: القارئ

    private var reciterCard: some View {
        Button { showReciters = true } label: {
            AtharCard(padding: 13) {
                HStack(spacing: 13) {
                    IconChip(icon: "person.wave.2.fill", tint: Theme.accent, size: .md)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc("القارئ"))
                            .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                        Text(audio.reciter.name)
                            .font(Theme.display(16, weight: .semibold)).foregroundStyle(Theme.ink)
                    }
                    Spacer()
                    Text(loc("تغيير"))
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
        }
        .pressable()
    }

    // MARK: شريط الأدوات — المحمَّل، التكرار، مؤقّت النوم

    private var toolsRow: some View {
        HStack(spacing: 10) {
            toolChip(icon: "arrow.down.circle.fill",
                     title: summary.count > 0 ? summary.count.counterText : loc("لا شيء"),
                     sub: summary.count > 0 ? summary.bytes.fileSizeText : loc("محمَّل"),
                     on: onlyDownloaded) {
                withAnimation(Motion.snappy) { onlyDownloaded.toggle() }
            }
            toolChip(icon: audio.repeatMode.icon,
                     title: audio.repeatMode.title, sub: loc("التكرار"),
                     on: audio.repeatMode != .next) {
                withAnimation(Motion.snappy) { audio.repeatMode = audio.repeatMode.next_ }
            }
            toolChip(icon: "moon.zzz.fill",
                     title: audio.sleep.isOn ? loc("مفعَّل") : loc("مطفأ"),
                     sub: loc("مؤقّت النوم"), on: audio.sleep.isOn) {
                // الورقة مباشرةً: صفحة المشغّل فارغة حين لا تلاوة، والمؤقّت لا يحتاج سورة.
                showSleep = true
            }
        }
    }

    private func toolChip(icon: String, title: String, sub: String,
                          on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(on ? Theme.accent : Theme.inkSoft)
                Text(title)
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(sub)
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                .fill(on ? Theme.accent.opacity(0.10) : Theme.surfaceAlt))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                .strokeBorder(on ? Theme.accent.opacity(0.25) : Theme.hairline.opacity(0.5), lineWidth: 0.6))
        }
        .pressable()
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: القائمة

    private var listHeader: some View {
        HStack(spacing: 10) {
            SettingsGroupTitle(text: selecting
                               ? (deleting ? loc("اختر ما تحذفه") : loc("اختر ما تنزّله"))
                               : (onlyDownloaded ? loc("المحمَّلة") : loc("السور")))
            Spacer()
            if selecting {
                Button(loc("إلغاء")) { endSelection() }
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
            } else if onlyDownloaded {
                if summary.count > 0 {
                    Button { beginDeleting() } label: {
                        Label(loc("تحديد للحذف"), systemImage: "trash")
                            .font(Theme.display(13, weight: .medium))
                    }
                    .foregroundStyle(Theme.danger)
                }
                Button(loc("عرض الكل")) { withAnimation(Motion.snappy) { onlyDownloaded = false } }
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.accent)
            } else {
                downloadMenu
            }
        }
        .padding(.top, 2)
        .padding(.horizontal, 2)
    }

    /// قائمة التنزيل: الكل، أو تحديد ما يريد، أو جزء عمّ.
    private var downloadMenu: some View {
        Menu {
            Button(loc("تنزيل المصحف كاملًا"), systemImage: "square.and.arrow.down.on.square") {
                confirmAll = true
            }
            Button(loc("تحديد ما أنزّله"), systemImage: "checklist") {
                withAnimation(Motion.snappy) { deleting = false; selecting = true; picked.removeAll() }
            }
            Button(loc("تنزيل جزء عمّ"), systemImage: "text.book.closed") {
                audio.downloadMany(Array(78...114))
            }
            if summary.count > 0 {
                Divider()
                Button(loc("حذف سورٍ محمَّلة…"), systemImage: "trash", role: .destructive) { beginDeleting() }
            }
            if pendingHere > 0 {
                Divider()
                Button(loc("إيقاف التنزيل"), systemImage: "stop.circle", role: .destructive) {
                    audio.cancelQueue()
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.down.circle").font(.system(size: 12, weight: .semibold))
                Text(loc("تنزيل")).font(Theme.display(13, weight: .medium))
            }
            .foregroundStyle(Theme.accent)
        }
    }

    /// شريط تقدّم التنزيل الجماعي — يظهر ما دام في الطابور شيء.
    @ViewBuilder
    private var queueBar: some View {
        if pendingHere > 0 {
            HStack(spacing: 9) {
                ProgressView().controlSize(.small)
                Text(queueStopped
                     ? loc("إكمال التنزيل: %1$@", surahCountText(pendingHere, genitive: true))
                     : loc("جارٍ تنزيل %1$@…", surahCountText(pendingHere, genitive: true)))
                    .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 4)
                // ما بدأ من المهامّ يُكمل، فالزرّ يقول ذلك ويُعطَّل بعده بدل أن يبقى
                // معروضًا لا يستجيب فيظنّه المستخدم معطوبًا.
                Button(loc("إيقاف")) { audio.cancelQueue(reciter: audio.reciterId); queueStopped = true }
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(queueStopped ? Theme.inkFaint : Theme.accent)
                    .disabled(queueStopped)
            }
            .padding(.horizontal, 13).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                .fill(Theme.accent.opacity(0.08)))
        }
    }

    /// شريط الإجراء أسفل وضع التحديد.
    @ViewBuilder
    private var selectionBar: some View {
        if selecting {
            HStack(spacing: 10) {
                // المحمَّل لا يُختار فرادى ولا يُنزَّل ثانيةً، فلا يُعدّ في «تحديد الكل»
                // وإلا وعد الزرّ بمئةٍ وأربع عشرة ونزّل أربعًا وثمانين.
                Button(picked.count == selectableIds.count && !picked.isEmpty
                       ? loc("إلغاء الكل") : loc("تحديد الكل")) {
                    withAnimation(Motion.snappy) {
                        picked = picked.count == selectableIds.count ? [] : selectableIds
                    }
                }
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.accent)

                Spacer()

                Button {
                    if deleting {
                        confirmDeletePicked = true
                    } else {
                        audio.downloadMany(Array(picked))
                        endSelection()
                    }
                } label: {
                    // «نزّل سورتين» و«نزّل 3 سور» — العدد بمعدوده، كشريط الطابور لا رقمًا عاريًا.
                    Text(picked.isEmpty
                         ? loc("اختر سورًا")
                         : (deleting
                            ? loc("احذف %1$@ · %2$@", surahCountText(picked.count, genitive: true), pickedBytes.fileSizeText)
                            : loc("نزّل %1$@", surahCountText(picked.count, genitive: true))))
                        .font(Theme.display(14, weight: .semibold))
                        .foregroundStyle(picked.isEmpty ? Theme.inkFaint : Theme.onAccent)
                        .padding(.horizontal, 20).padding(.vertical, 11)
                        .background(Capsule().fill(picked.isEmpty
                                                   ? AnyShapeStyle(Theme.surfaceAlt)
                                                   : (deleting ? AnyShapeStyle(Theme.danger) : AnyShapeStyle(Theme.accentGradient))))
                }
                .buttonStyle(.plain)
                .disabled(picked.isEmpty)
                .confirmationDialog(loc("حذف السور المحدّدة؟"), isPresented: $confirmDeletePicked, titleVisibility: .visible) {
                    Button(loc("حذف %1$@ (%2$@)", surahCountText(picked.count, genitive: true), pickedBytes.fileSizeText),
                           role: .destructive) {
                        for id in picked { audio.delete(surah: id) }
                        endSelection()
                    }
                    Button(loc("cancel"), role: .cancel) {}
                } message: {
                    Text(loc("تُحذف من جهازك ولا يمكن استرجاعها إلا بتنزيلها من جديد."))
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            // السطح المشترك نفسه الذي يطفو فوقه، لا نسخة يدوية بتعبئة مسطّحة وحدّ أثقل.
            .background(CardSurface(radius: Theme.Radius.md, elevation: .e2))
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// المنتظر للقارئ المعروض وحده — لا لطابور القرّاء كلّهم.
    private var pendingHere: Int { audio.pendingCount(reciter: audio.reciterId) }

    /// ما يقبل الاختيار من المعروض: للتنزيل ما لم يُحمَّل، وللحذف المحمَّلُ وحده.
    private var selectableIds: Set<Int> {
        Set(surahs.filter { RecitationLibrary.isDownloaded(reciter: audio.reciterId, surah: $0.id) == deleting }.map(\.id))
    }

    /// حجمُ المحدَّد للحذف على القرص — يُقال قبل الحذف لا بعده.
    private var pickedBytes: Int64 {
        picked.reduce(Int64(0)) { sum, id in
            let url = RecitationLibrary.localURL(reciter: audio.reciterId, surah: id)
            return sum + Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
    }

    /// وضعُ الحذف يعرض المحمَّلَ وحده: لا معنى لتحديد ما ليس على الجهاز.
    private func beginDeleting() {
        withAnimation(Motion.snappy) {
            onlyDownloaded = true
            deleting = true
            selecting = true
            picked.removeAll()
        }
    }

    private func endSelection() {
        withAnimation(Motion.snappy) {
            selecting = false
            deleting = false
            picked.removeAll()
        }
    }

    private var emptyList: some View {
        // البحث يتقدّم على الترشيح في الوصف: من بحث في «المحمَّل» عمّا لم ينزّله
        // كان يُقال له «لم تنزّل شيئًا بعد» وفوقه رقاقةٌ تقول إنّ عنده خمسًا.
        ContentUnavailableView(
            !query.isEmpty ? loc("لا توجد نتائج")
            : (onlyDownloaded ? loc("لم تنزّل شيئًا بعد") : loc("لا توجد نتائج")),
            systemImage: !query.isEmpty ? "magnifyingglass"
            : (onlyDownloaded ? "arrow.down.circle" : "magnifyingglass"),
            description: Text(!query.isEmpty
                              ? (onlyDownloaded ? loc("لا سورة محمَّلة بهذا الاسم — جرّب «الكل».")
                                 : loc("جرّب اسم سورة أخرى."))
                              : (onlyDownloaded ? loc("نزّل سورة لتسمعها بدون إنترنت.")
                                 : loc("جرّب اسم سورة أخرى."))))
            .padding(.top, 30)
    }

    @ViewBuilder
    private func surahRow(_ su: Surah) -> some View {
        let isCurrent = audio.surah == su.id
        let has = RecitationLibrary.isDownloaded(reciter: audio.reciterId, surah: su.id)
        let on = picked.contains(su.id)

        HStack(spacing: 12) {
            if selecting {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19))
                    .foregroundStyle(has != deleting ? Theme.hairline : (on ? (deleting ? Theme.danger : Theme.accent) : Theme.inkFaint))
                    .frame(width: 34, height: 34)
            } else {
                PlayGlyph(playing: isCurrent && audio.isPlaying,
                          buffering: isCurrent && audio.isBuffering, size: 34, filled: isCurrent) {
                    audio.toggle(surah: su.id)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(loc("سورة %1$@", su.name))
                    .font(Theme.display(15, weight: isCurrent ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                Text(selecting && !deleting && has
                     ? loc("محمَّلة")
                     : "\(su.revelation) · \(su.ayahCount.ayahCountText)")
                    .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
            }
            Spacer(minLength: 6)
            if !selecting { DownloadGlyph(surah: su.id) }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(isCurrent && !selecting ? Theme.accent.opacity(0.05) : .clear)
        .opacity(selecting && has != deleting ? 0.5 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard selecting else { return }
            guard has == deleting else { return }   // المحمَّلة لا تُنزَّل مرّتين، وغيرُها لا يُحذف
            if on { picked.remove(su.id) } else { picked.insert(su.id) }
        }
    }

    private var credit: some View {
        VStack(spacing: 6) {
            Rectangle().fill(Theme.hairline.opacity(0.6))
                .frame(height: 0.7).padding(.horizontal, 50).padding(.top, 10)
            Text(loc("التلاوات من موقع MP3Quran.net، متاحة للجميع، برواية حفص عن عاصم."))
                .font(Theme.display(11))
                .foregroundStyle(Theme.inkFaint)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }
}

// MARK: - صفحة المشغّل

/// صفحة التلاوة الكاملة: عنوان السورة، وشريط الموضع، وكل أزرار التحكّم.
struct PlayerView: View {
    @EnvironmentObject private var store: AtharStore
    @StateObject private var audio = Recitation.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showReciters = false
    @State private var showSleep = false
    @State private var showSpeed = false
    @State private var confirmDelete = false
    @State private var tick = Date()

    /// في @State لا في let: المقدِّم يعيد إنشاء هذه البنية مع كل نبضة تقدّم، ولو كان
    /// الناشر خاصّيةً عاديةً لاستُبدل قبل أن يكمل ثانيته فلا يتحرّك عدّاد النوم.
    @State private var ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var surah: Surah? { audio.surah.flatMap(Quran.surah) }

    var body: some View {
        NavigationStack {
            ZStack {
                AtharBackground(tint: Theme.accent)
                if let su = surah {
                    ScrollView {
                        VStack(spacing: 18) {
                            discBlock(su)
                            titleBlock(su)
                            controlCard
                            optionsCard
                            if audio.sleep.isOn { sleepBanner }
                            if audio.failed { failureNote }
                            upNextCard(su)
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 2)
                        .padding(.bottom, 28)
                        .readableWidth(480)
                    }
                    .scrollIndicators(.hidden)
                    .modifier(PaperTopEdge())
                } else {
                    ContentUnavailableView(loc("لا تلاوة الآن"), systemImage: "waveform",
                                           description: Text(loc("اختر سورة من قائمة التلاوة.")))
                }
            }
            .navigationTitle(loc("التلاوة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(loc("تم")) { dismiss() }
                }
            }
            .sheet(isPresented: $showReciters) {
                ReciterPicker()
                    .atharSheetChrome()
            }
            .sheet(isPresented: $showSleep) {
                SleepTimerSheet()
                    .presentationDetents([.medium, .large])
                    .atharSheetChrome()
            }
            .sheet(isPresented: $showSpeed) {
                SpeedSheet()
                    // مقاسٌ بديل: خطوطها تتبع حجم خطّ النظام إلى ١٫٩ ضعفًا، فكان الصفّ الثاني
        // يُقصّ عند حافّة الورقة بلا سحبٍ يُظهره — كما عولج في ورقة مؤقّت النوم.
        .presentationDetents([.height(240), .large])
                    .atharSheetChrome()
            }
            // خليّة «محمَّلة» تجاور خلايا حالةٍ لا تُضغط فتُقرأ حالةً، ولمسةٌ عابرة تُسقط نحو ١٠ م.ب.
            .confirmationDialog(loc("حذف التنزيل؟"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(loc("حذف التنزيل"), role: .destructive) {
                    if let s = audio.surah { audio.delete(surah: s) }
                }
                Button(loc("cancel"), role: .cancel) {}
            } message: {
                Text(loc("ستبقى السورة متاحة للاستماع عبر الإنترنت."))
            }
        }
        .onReceive(ticker) { tick = $0 }
    }

    /// القرص وحوله حلقة تقدّم رفيعة — تُري موضع التلاوة بلمحة.
    private func discBlock(_ su: Surah) -> some View {
        ZStack {
            Circle()
                .stroke(Theme.accent.opacity(0.10), lineWidth: 3)
            Circle()
                .trim(from: 0, to: audio.progress)   // بلا حدٍّ أدنى، فلا تظهر شرطة عند البداية
                .stroke(Theme.accentGradient, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.4), value: audio.progress)
            SurahDisc(number: su.id, size: 128, playing: audio.isPlaying)
        }
        .frame(width: 176, height: 176)
        .padding(.top, 4)
        // الحلقة تدور مع الزمن، فلا تُعكس مع اتجاه الواجهة.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func titleBlock(_ su: Surah) -> some View {
        VStack(spacing: 7) {
            Text(loc("سورة %1$@", su.name))
                .font(Theme.naskhFont(size: 30, bold: true))
                .foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(verbatim: "\(su.revelation) · \(su.ayahCount.ayahCountText)")
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkFaint)
            Button { showReciters = true } label: {
                HStack(spacing: 5) {
                    Image(systemName: "person.wave.2.fill").font(.system(size: 10, weight: .semibold))
                    Text(audio.reciter.name).font(Theme.display(13, weight: .medium))
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(Theme.accent.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }

    // MARK: مركز التحكّم

    /// بطاقة واحدة تجمع شريط الموضع وأزرار النقل — أوضح من أزرارٍ عائمة.
    private var controlCard: some View {
        AtharCard(padding: 16, elevation: .e2) {
            VStack(spacing: 16) {
                ProgressStrip(progress: audio.progress,
                              elapsed: audio.elapsed, duration: audio.duration,
                              tall: true) { audio.seek(to: $0) }
                transport
            }
        }
    }

    /// السابق · ترجيع ١٠ · تشغيل · تقديم ١٠ · التالي.
    /// الصفّ مثبّت من اليسار كشريط الموضع تمامًا: بداية التلاوة يسارًا ونهايتها
    /// يمينًا، فالرجوع يسار والتقديم يمين — ولو عكسناه لخالف اتجاه الشريط فوقه.
    private var transport: some View {
        HStack(spacing: 12) {
            roundButton("backward.end.fill", label: loc("السورة السابقة"), diameter: 44, icon: 15,
                        enabled: (audio.surah ?? 1) > 1 || audio.elapsed > 3) { audio.previous() }
            roundButton("gobackward.10", label: loc("ترجيع عشر ثوانٍ"), diameter: 50, icon: 20,
                        tinted: true) { audio.seek(by: -10) }

            PlayGlyph(playing: audio.isPlaying, buffering: audio.isBuffering,
                      size: 68, filled: true, iconSize: 25) {
                audio.isPlaying ? audio.pause() : audio.resume()
            }

            roundButton("goforward.10", label: loc("تقديم عشر ثوانٍ"), diameter: 50, icon: 20,
                        tinted: true) { audio.seek(by: 10) }
            roundButton("forward.end.fill", label: loc("السورة التالية"), diameter: 44, icon: 15,
                        enabled: (audio.surah ?? 114) < 114) { audio.next() }
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// الأزرار أيقونات بلا نصّ، فالاسم المنطوق يُمرَّر معها كي يقرأه قارئ الشاشة.
    private func roundButton(_ icon: String, label: String, diameter: CGFloat, icon size: CGFloat,
                             tinted: Bool = false, enabled: Bool = true,
                             _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(enabled ? (tinted ? Theme.accent : Theme.inkSoft) : Theme.hairline)
                .frame(width: diameter, height: diameter)
                .background(Circle().fill(tinted ? Theme.accent.opacity(0.10) : Theme.surfaceAlt))
                .overlay(Circle().strokeBorder(Theme.hairline.opacity(tinted ? 0 : 0.5), lineWidth: 0.6))
        }
        .pressable()
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: الخيارات — تكرار، سرعة، مؤقّت، تنزيل

    private var optionsCard: some View {
        AtharCard(padding: 6) {
            HStack(spacing: 0) {
                optionCell(icon: audio.repeatMode.icon, label: audio.repeatMode.title,
                           on: audio.repeatMode != .next) {
                    withAnimation(Motion.snappy) { audio.repeatMode = audio.repeatMode.next_ }
                }
                cellDivider
                optionCell(icon: "speedometer",
                           label: audio.rate == 1 ? loc("عادي") : "×\(String(format: "%g", audio.rate))",
                           on: audio.rate != 1) { showSpeed = true }
                cellDivider
                optionCell(icon: "moon.zzz.fill",
                           label: audio.sleep.isOn ? sleepShort : loc("مؤقّت النوم"),
                           on: audio.sleep.isOn) { showSleep = true }
                cellDivider
                downloadCell
            }
        }
    }

    private var cellDivider: some View {
        Rectangle().fill(Theme.hairline.opacity(0.5))
            .frame(width: 0.7, height: 34)
    }

    @ViewBuilder
    private var downloadCell: some View {
        if let s = audio.surah {
            switch audio.state(reciter: audio.reciterId, surah: s) {
            case .done:
                optionCell(icon: "checkmark.circle.fill", label: loc("محمَّلة"), on: true) {
                    confirmDelete = true
                }
            // «إيقاف التنزيل» في القائمة يترك ما بدأ فعلًا يكمل؛ هاتان الخليّتان كانتا
            // خاملتين، فصارتا زرّ إلغاء لهذه السورة وحدها: الحالة في النصّ والفعل في الأيقونة.
            case .downloading(let f):
                optionCell(icon: "xmark.circle", label: "\(Int(f * 100).counterText)٪", on: true) {
                    audio.cancel(surah: s)
                }
                .accessibilityLabel(loc("إلغاء التنزيل"))
            case .waiting:
                optionCell(icon: "xmark.circle", label: loc("في الانتظار"), on: true) {
                    audio.cancel(surah: s)
                }
                .accessibilityLabel(loc("إلغاء التنزيل"))
            case .idle, .failed:
                optionCell(icon: "arrow.down.circle", label: loc("تنزيل"), on: false) {
                    audio.download(surah: s)
                }
            }
        }
    }

    private func optionCell(icon: String, label: String, on: Bool,
                            _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(on ? Theme.accent : Theme.inkSoft)
                    .frame(height: 18)
                Text(label)
                    .font(Theme.display(11, weight: .medium))
                    .foregroundStyle(on ? Theme.accent : Theme.inkFaint)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// يملأ ذيل الصفحة بما ينفع: التالية في الترتيب، وفتح السورة للقراءة.
    @ViewBuilder
    private func upNextCard(_ su: Surah) -> some View {
        AtharCard(padding: 6) {
            VStack(spacing: 0) {
                if su.id < 114, let nx = Quran.surah(su.id + 1) {
                    Button { audio.play(surah: nx.id) } label: {
                        HStack(spacing: 12) {
                            IconChip(icon: "text.line.first.and.arrowtriangle.forward", tint: Theme.accent, size: .sm)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(loc("التالية"))
                                    .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                                Text(loc("سورة %1$@", nx.name))
                                    .font(Theme.display(14, weight: .medium)).foregroundStyle(Theme.ink)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.inkFaint)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    SettingsDivider()
                }
                // القارئ هنا مدفوعٌ داخل صفحة المشغّل نفسها: نعلّم شريطه المصغّر كي يرجع
                // إليها بدل أن يفتح صفحةً ثانيةً فوقها فتتداخل الأوراق بلا نهاية.
                NavigationLink {
                    SurahReaderView(surahId: su.id).environment(\.insidePlayerSheet, true)
                } label: {
                    HStack(spacing: 12) {
                        IconChip(icon: "book.pages", tint: Theme.accent, size: .sm)
                        Text(loc("اقرأ السورة وأنت تسمعها"))
                            .font(Theme.display(14, weight: .medium)).foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var sleepShort: String {
        if case .endOfSurah = audio.sleep { return loc("للنهاية") }
        guard let end = audio.sleepEndsAt else { return loc("مفعَّل") }
        let left = max(0, end.timeIntervalSince(tick))
        return loc("%1$@ د", Int(ceil(left / 60)).counterText)
    }

    private var sleepBanner: some View {
        HStack(spacing: 9) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 12)).foregroundStyle(Theme.accent)
            Text(audio.sleep == .endOfSurah
                 ? loc("ستتوقّف التلاوة عند نهاية السورة.")
                 : loc("ستتوقّف التلاوة بعد %1$@.", sleepRemainingText))
                .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
            Spacer(minLength: 4)
            Button(loc("إلغاء")) { audio.cancelSleep() }
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
            .fill(Theme.accent.opacity(0.07)))
    }

    private var sleepRemainingText: String {
        guard let end = audio.sleepEndsAt else { return "" }
        return max(0, end.timeIntervalSince(tick)).clockText
    }

    private var failureNote: some View {
        HStack(spacing: 9) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 13)).foregroundStyle(Theme.danger)
            Text(loc("تعذّر التشغيل. تحقّق من الاتصال، أو نزّل السورة لتعمل بدون إنترنت."))
                .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
            .fill(Theme.danger.opacity(0.08)))
    }

    private func speedText(_ r: Float) -> String {
        r == rintf(r) ? String(Int(r)) : String(format: "%.2g", r)
    }
}

// MARK: - ورقة مؤقّت النوم

struct SleepTimerSheet: View {
    @StateObject private var audio = Recitation.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AtharBackground(tint: Theme.accent, motif: false)
                ScrollView {
                    VStack(spacing: 12) {
                        Text(loc("تتوقف التلاوة تلقائيًا، فتنام على ذكر الله."))
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkFaint)
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                        SettingsCard {
                            ForEach(Array(SleepTimer.choices.enumerated()), id: \.element.id) { i, t in
                                Button {
                                    audio.setSleep(t)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: audio.sleep == t ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 17))
                                            .foregroundStyle(audio.sleep == t ? Theme.accent : Theme.hairline)
                                        Text(t.title)
                                            .font(Theme.display(15, weight: audio.sleep == t ? .semibold : .regular))
                                            .foregroundStyle(Theme.ink)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 14).padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(audio.sleep == t ? .isSelected : [])
                                if i < SleepTimer.choices.count - 1 { SettingsDivider(inset: 46) }
                            }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 20)
                    .readableWidth(520)
                }
                .scrollIndicators(.hidden)
                .modifier(PaperTopEdge())
            }
            .navigationTitle(loc("مؤقّت النوم"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(loc("تم")) { dismiss() } } }
        }
    }
}

// MARK: - ورقة السرعة

struct SpeedSheet: View {
    @StateObject private var audio = Recitation.shared
    @Environment(\.dismiss) private var dismiss

    private let rates: [Float] = [0.75, 0.9, 1.0, 1.1, 1.25, 1.5]

    var body: some View {
        NavigationStack {
            ZStack {
                AtharBackground(tint: Theme.accent, motif: false)
                VStack(spacing: 14) {
                    Text(loc("السرعة الأبطأ تساعد على الحفظ والترديد."))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                        .padding(.top, 6)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                              spacing: 10) {
                        ForEach(rates, id: \.self) { r in
                            let on = abs(audio.rate - r) < 0.001
                            Button {
                                audio.rate = r
                                dismiss()
                            } label: {
                                Text(r == 1 ? loc("عادي") : "×\(String(format: "%g", r))")
                                    .font(Theme.display(15, weight: on ? .bold : .medium))
                                    .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                        .fill(on ? AnyShapeStyle(Theme.accentGradient)
                                                 : AnyShapeStyle(Theme.surfaceAlt)))
                            }
                            .pressable()
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, Theme.gutter)
                .readableWidth(520)
            }
            .navigationTitle(loc("سرعة التلاوة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(loc("تم")) { dismiss() } } }
        }
    }
}

// MARK: - اختيار القارئ

struct ReciterPicker: View {
    /// معرّف القارئ الذي طُلب حذف تنزيلاته — يُستأذن قبل المحو.
    @State private var confirmDeleteAll: String?
    @EnvironmentObject private var store: AtharStore
    @StateObject private var audio = Recitation.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AtharBackground(tint: Theme.accent)
                ScrollView {
                    VStack(spacing: 12) {
                        SettingsCard {
                            ForEach(Array(RecitationLibrary.reciters.enumerated()), id: \.element.id) { i, r in
                                reciterRow(r)
                                if i < RecitationLibrary.reciters.count - 1 { SettingsDivider(inset: 46) }
                            }
                        }
                        Text(loc("التلاوات من موقع MP3Quran.net، متاحة للجميع مجانًا، برواية حفص عن عاصم."))
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkFaint)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                    .readableWidth(560)
                }
                .scrollIndicators(.hidden)
                .modifier(PaperTopEdge())
            }
            .navigationTitle(loc("اختر القارئ"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(loc("تم")) { dismiss() } } }
            .confirmationDialog(loc("حذف تنزيلات هذا القارئ؟"),
                                isPresented: Binding(get: { confirmDeleteAll != nil },
                                                     set: { if !$0 { confirmDeleteAll = nil } }),
                                titleVisibility: .visible) {
                if let id = confirmDeleteAll {
                    let sum = audio.downloadedSummary(reciter: id)
                    Button(loc("حذف %1$@ (%2$@)", downloadedSurahsText(sum.count), sum.bytes.fileSizeText),
                           role: .destructive) {
                        audio.deleteAll(reciter: id)
                        confirmDeleteAll = nil
                    }
                }
                Button(loc("cancel"), role: .cancel) { confirmDeleteAll = nil }
            } message: {
                Text(loc("تُحذف من جهازك ولا يمكن استرجاعها إلا بتنزيلها من جديد."))
            }
        }
    }

    private func reciterRow(_ r: Reciter) -> some View {
        let sum = audio.downloadedSummary(reciter: r.id)
        let on = audio.reciterId == r.id
        return Button {
            audio.select(r)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(on ? Theme.accent : Theme.hairline)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name)
                        .font(Theme.display(15, weight: on ? .semibold : .regular))
                        .foregroundStyle(Theme.ink)
                    if sum.count > 0 {
                        Text(verbatim: "\(downloadedSurahsText(sum.count)) · \(sum.bytes.fileSizeText)")
                            .font(Theme.display(11))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
                Spacer()
                if sum.count > 0 {
                    Menu {
                        // يُستأذن كما يُستأذن حذف السورة الواحدة في صفحة المشغّل — وهذا
                        // أعمّ منه: مئةٌ وأربع عشرة سورة تذهب بضغطة، ولا رجعة.
                        Button(loc("حذف تنزيلات هذا القارئ"), systemImage: "trash", role: .destructive) {
                            confirmDeleteAll = r.id
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.inkFaint)
                            .frame(width: 34, height: 34)
                            .contentShape(Rectangle().inset(by: -5))
                    }
                    .accessibilityLabel(loc("خيارات تنزيلات القارئ"))
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - قطع مشتركة

/// قرص السورة — نجمة ثمانية بالرقم، تنبض برفق أثناء التلاوة.
struct SurahDisc: View {
    let number: Int
    var size: CGFloat = 60
    var playing: Bool = false
    /// اللونان قيمتان مخزّنتان لا قراءةً ساكنة، وإلا بقي القرص بطابع الثيم السابق
    /// حين تتساوى مدخلاته بعد التبديل.
    var tint: Color = Theme.accent
    var tint2: Color = Theme.accent2

    /// النبض يتوقّف مع «تقليل الحركة» كسائر حركات التطبيق.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            EightPointStar(innerRatio: 0.66)
                .fill(tint.opacity(0.10))
            EightPointStar(innerRatio: 0.66)
                .stroke(LinearGradient(colors: [tint, tint2],
                                       startPoint: .topTrailing, endPoint: .bottomLeading),
                        lineWidth: size > 100 ? 2 : 1.2)
            EightPointStar(innerRatio: 0.74)
                .stroke(tint.opacity(0.30), lineWidth: 0.7)
                .padding(size * 0.11)
            Text(number.counterText)
                .font(.system(size: size * 0.26, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        // الحركة مربوطة بـ playing نفسها: كانت مربوطة بعلمٍ يتبدّل مرّةً عند الظهور،
        // فلا ينبض القرص إلا إن كان يُتلى لحظة ظهوره، وإلا قفز إلى ١٫٠٢٥ وجمد.
        .scaleEffect(playing && !reduceMotion ? 1.025 : 1)
        .animation(playing && !reduceMotion
                   ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true)
                   : Motion.snappy,
                   value: playing)
    }
}

/// زرّ تشغيل/إيقاف موحّد — يعرض دوّامة أثناء التحميل من الشبكة.
struct PlayGlyph: View {
    var playing: Bool
    var buffering: Bool = false
    var size: CGFloat = 40
    var filled: Bool = false
    var iconSize: CGFloat? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(filled ? AnyShapeStyle(Theme.accentGradient)
                                 : AnyShapeStyle(Theme.accent.opacity(0.12)))
                if buffering {
                    ProgressView()
                        .controlSize(.small)
                        .tint(filled ? Theme.onAccent : Theme.accent)
                } else {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .font(.system(size: iconSize ?? size * 0.38, weight: .bold))
                        .foregroundStyle(filled ? Theme.onAccent : Theme.accent)
                }
            }
            .frame(width: size, height: size)
            // الأقراص الصغيرة (٣٤ و٣٨) تحتفظ بحجمها المرسوم، ويتّسع ملمسها إلى ٤٤ نقطة.
            .contentShape(Rectangle().inset(by: min(0, (size - 44) / 2)))
        }
        .pressable()
        // في حال التحميل لا أيقونة أصلًا، فقارئ الشاشة لا يجد ما يقرؤه بلا اسم صريح.
        .accessibilityLabel(buffering ? loc("جارٍ التحميل") : (playing ? loc("إيقاف مؤقّت") : loc("تشغيل")))
    }
}

/// شريط موضع التلاوة مع الزمن المنقضي والمتبقّي، قابل للسحب.
struct ProgressStrip: View {
    let progress: Double
    let elapsed: Double
    let duration: Double
    var tall: Bool = false
    /// الشريط المصغّر لا يُسحب: مساحة لمسه الموسّعة كانت تبتلع ضغطة زرّ التشغيل
    /// فوقه، والسحب متاحٌ في صفحة المشغّل.
    var seekable: Bool = true
    /// الألوان قيمًا مخزّنة لا قراءةً ساكنة في الجسم: SwiftUI يتخطّى الجسم إن تساوت
    /// مدخلاته، فبقي امتلاء الشريط المصغّر أخضر بعد الانتقال إلى الطابع النيلي.
    var tint: Color = Theme.accent
    var tint2: Color = Theme.accent2
    var surface: Color = Theme.surface
    var inkFaint: Color = Theme.inkFaint
    var onSeek: (Double) -> Void

    private var clamped: Double { min(1, max(0, progress)) }

    var body: some View {
        VStack(spacing: tall ? 11 : 5) {
            GeometryReader { g in
                let h: CGFloat = tall ? 7 : 4
                let knob: CGFloat = 14
                ZStack(alignment: .leading) {
                    Capsule().fill(tint.opacity(0.14))
                        .frame(height: h)
                    Capsule().fill(LinearGradient(colors: [tint, tint2],
                                                  startPoint: .topTrailing, endPoint: .bottomLeading))
                        .frame(width: max(h, g.size.width * clamped), height: h)
                    if tall && duration > 0 {
                        // المقبض يسير داخل الشريط لا خارجه، فلا يبرز عند الطرفين.
                        Circle()
                            .fill(surface)
                            .overlay(Circle().strokeBorder(tint, lineWidth: 3.2))
                            .frame(width: knob, height: knob)
                            .offset(x: (g.size.width - knob) * clamped)
                            .shadow(color: tint.opacity(0.25), radius: 3, y: 1)
                    }
                }
                .frame(height: max(h, tall ? 14 : h), alignment: .center)
                .contentShape(seekable ? Rectangle().inset(by: -14) : Rectangle().inset(by: 0))
                .gesture(seekable
                         ? DragGesture(minimumDistance: 0)
                            .onEnded { v in onSeek(v.location.x / max(1, g.size.width)) }
                         : nil)
            }
            .frame(height: tall ? 14 : 4)

            if tall || duration > 0 {
                HStack {
                    Text(elapsed.clockText)
                    Spacer()
                    Text(duration > 0 ? "−" + max(0, duration - elapsed).clockText : "—")
                }
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(inkFaint)
                .monospacedDigit()
            }
        }
        // الزمن يجري من اليسار دائمًا، فلا يُعكس الشريط مع اتجاه الواجهة.
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - مشغّل مصغّر

/// المشغّل المصغّر داخل قارئٍ فتحته صفحة المشغّل نفسها: لمسة عنوانه ترجع إليها
/// بدل أن تفتح صفحةً ثانيةً فوقها.
private struct InsidePlayerSheetKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var insidePlayerSheet: Bool {
        get { self[InsidePlayerSheetKey.self] }
        set { self[InsidePlayerSheetKey.self] = newValue }
    }
}

/// شريط ثابت أسفل الشاشة ما دامت هناك تلاوة — لمسه يفتح صفحة المشغّل.
struct MiniPlayer: View {
    @EnvironmentObject private var store: AtharStore
    @StateObject private var audio = Recitation.shared
    @Environment(\.insidePlayerSheet) private var insidePlayer
    @Environment(\.dismiss) private var dismiss
    @State private var showPlayer = false

    var body: some View {
        // الورقة معلّقة على حاويةٍ باقية لا على الشريط الشرطي: لو صارت السورة nil
        // والصفحة مفتوحة بقي مقدِّمها، فتعرض «لا تلاوة الآن» بدل أن تُسحب من تحت المستخدم.
        ZStack {
            if let s = audio.surah, let su = Quran.surah(s) { bar(s, su) }
        }
        .sheet(isPresented: $showPlayer) {
            PlayerView()
                .atharSheetChrome()
        }
    }

    private func bar(_ s: Int, _ su: Surah) -> some View {
        VStack(spacing: 7) {
            HStack(spacing: 11) {
                PlayGlyph(playing: audio.isPlaying, buffering: audio.isBuffering,
                          size: 38, filled: true) {
                    audio.isPlaying ? audio.pause() : audio.resume()
                }
                Button {
                    if insidePlayer { dismiss() } else { showPlayer = true }
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(loc("سورة %1$@", su.name))
                            .font(Theme.display(14, weight: .semibold))
                            .foregroundStyle(Theme.ink).lineLimit(1)
                        Text(audio.failed ? loc("تعذّر التشغيل — تحقّق من الاتصال")
                                          : audio.reciter.name)
                            .font(Theme.display(11))
                            .foregroundStyle(audio.failed ? Theme.danger : Theme.inkFaint)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                // الرمزان صغيران عمدًا، لكن ملمسهما ٤٤ نقطة؛ و«×» يوقف التلاوة لا يغلق شيئًا،
                // فاسمه المنطوق يقول ذلك بدل وصف الرمز الافتراضي.
                Button { audio.next() } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(s >= 114)
                .accessibilityLabel(loc("السورة التالية"))

                Button { audio.stop() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc("إيقاف التلاوة"))
            }

            ProgressStrip(progress: audio.progress, elapsed: audio.elapsed,
                          duration: 0, seekable: false) { _ in }
        }
        .padding(.horizontal, 13).padding(.vertical, 9)
        // السطح المشترك نفسه الذي يطفو فوقه، لا نسخة يدوية بتعبئة مسطّحة وحدّ أثقل.
        .background(CardSurface(radius: Theme.Radius.md, elevation: .e2))
        .padding(.horizontal, Theme.gutter)   // بمحاذاة القوائم التي يطفو فوقها لا أعرض منها
        .padding(.bottom, 8)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(Motion.smooth, value: audio.surah)
    }
}

/// زرّ التنزيل بحالاته الأربع.
struct DownloadGlyph: View {
    let surah: Int
    /// الألوان قيمًا مخزّنة: مدخل الرمز الوحيد هو رقم السورة، فلا يعيد SwiftUI رسمه
    /// بعد تبديل الثيم لو قرأ ألوانه ساكنةً في الجسم.
    var tint: Color = Theme.accent
    var danger: Color = Theme.danger
    var inkFaint: Color = Theme.inkFaint
    @StateObject private var audio = Recitation.shared

    /// الرمز ٣٤ نقطة كي لا يرتفع الصفّ، وملمسه يتّسع إلى ٤٤.
    private var hitArea: some Shape { Rectangle().inset(by: -5) }

    var body: some View {
        switch audio.state(reciter: audio.reciterId, surah: surah) {
        case .idle, .failed:
            let failed = audio.state(reciter: audio.reciterId, surah: surah) == .failed
            Button { audio.download(surah: surah) } label: {
                Image(systemName: failed ? "exclamationmark.arrow.circlepath" : "arrow.down.circle")
                    .font(.system(size: 18))
                    .foregroundStyle(failed ? danger : inkFaint)
                    .frame(width: 34, height: 34)
                    .contentShape(hitArea)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(failed ? loc("إعادة محاولة التنزيل") : loc("تنزيل السورة"))
        case .waiting:
            cancelButton { ProgressView().controlSize(.small) }
        case .downloading(let f):
            cancelButton {
                ZStack {
                    Circle().stroke(tint.opacity(0.15), lineWidth: 2.5)
                    Circle().trim(from: 0, to: max(0.02, f))
                        .stroke(tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 20, height: 20)
                .animation(Motion.snappy, value: f)
            }
        case .done:
            Menu {
                Button(loc("حذف التنزيل"), systemImage: "trash", role: .destructive) {
                    audio.delete(surah: surah)
                }
            } label: {
                // علامة صحّ مفرّغة لا قرصًا مصمتًا: القرص المملوء كان أعلى عنصرٍ في الصفّ
                // وقرأه الناس دعوةً للتنزيل على السور التي لا تحتاج شيئًا.
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 18))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .contentShape(hitArea)
            }
            .accessibilityLabel(loc("محمَّلة — خيارات"))
        }
    }

    /// الدوّامة والحلقة كانتا خاملتين، و«إيقاف التنزيل» يترك ما بدأ يكمل؛ فصارتا
    /// زرّ إلغاء لهذه السورة وحدها، بعلامة × صغيرة في وسطهما تقول ذلك.
    private func cancelButton<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        Button { audio.cancel(surah: surah) } label: {
            content()
                .overlay(Image(systemName: "xmark")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(tint))
                .frame(width: 34, height: 34)
                .contentShape(hitArea)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("إلغاء التنزيل"))
    }
}
