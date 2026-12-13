import SwiftUI

/// تحدي الختمة: يختار المستخدم مدة الختمة أو مقدار اليوم، والتطبيق يحسب
/// الباقي ويوزّع ورد كل يوم، ويريه أهو متقدّم أم متأخّر عن خطته.
///
/// الهوية اللونية: أخضر ← ذهبي. الأخضر للتقدّم والخطة، والذهبي لِذُرى الإنجاز
/// (حلقة الإتمام والهالة). الزخرفة تحت النص لا تنافسه أبدًا.
struct KhatmahView: View {
    /// حين يكون تبويبًا في الشريط السفلي يبقى الشريط ظاهرًا.
    var isRootTab = false
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        ZStack {
            AtharBackground(tint: Theme.accent, secondary: Theme.gold)
            ScrollView {
                Group {
                    if store.khatmahActive { active } else { setup }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("الختمة"))
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { GroupKhatmahView() } label: { Image(systemName: "person.3.fill") }
                    .accessibilityLabel(loc("ختمة جماعية"))
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // تثبيت أساس «ورد اليوم» هنا لا في جسم الواجهة: الكتابة في التخزين
        // أثناء الرسم أثر جانبي يعيد الرسم بلا نهاية.
        .task {
            store.refreshKhatmahDayBase()
            store.refreshKhatmahPlanDayBase()
        }
        // رفض الإذن لا يُترك صامتًا: التذكير يرتدّ موقوفًا ونقول له لماذا، كما في الورد.
        .alert(loc("الإشعارات متوقفة"), isPresented: $permissionDenied) {
            Button(loc("فتح الإعدادات")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button(loc("later"), role: .cancel) {}
        } message: {
            Text(loc("لتفعيل التذكير، اسمح للتطبيق بالإشعارات من إعدادات الجهاز."))
        }
    }

    // MARK: الإعداد

    @State private var days = 30
    @State private var mode: KhatmahMode = .open

    private let dayOptions = [7, 10, 15, 30, 60]

    private var setup: some View {
        VStack(spacing: 24) {
            // مقدّمة: نجمة خضراء باهتة خلف الأيقونة الذهبية
            VStack(spacing: 10) {
                ZStack {
                    EightPointStar()
                        .fill(Theme.accent.opacity(0.04))
                        .frame(width: 96, height: 96)
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Theme.goldGradient)
                }
                Text(loc("ابدأ ختمتك"))
                    .font(Theme.display(24, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(loc("حدّد مدة الختمة، ونحسب لك ورد كل يوم\nونتابع معك أين وصلت."))
                    .font(Theme.display(14))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 10)
            .appearStagger(0)

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("أختمها في"))
                HStack(spacing: 8) {
                    ForEach(dayOptions, id: \.self) { d in
                        let on = days == d
                        Button {
                            days = d
                            Haptics.tap(enabled: store.hapticsEnabled)
                        } label: {
                            VStack(spacing: 2) {
                                Text(d.counterText)
                                    .font(.system(size: 19, weight: .bold, design: .rounded))
                                // تمييز العدد: ٧ و١٠ «أيام»، و١٥ و٣٠ و٦٠ «يومًا» — كما في planSummary تحتها.
                                Text(loc((3...10).contains(d) ? "أيام" : "يومًا")).font(Theme.display(11))
                            }
                            .foregroundStyle(on ? Theme.onAccent : Theme.inkSoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(dayChipBackground(on))
                            .scaleEffect(on ? 1.03 : 1)
                        }
                        .pressable()
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .animation(Motion.press, value: days)
                    }
                }
                Text(planSummary)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkFaint)
                    .frame(maxWidth: .infinity)
            }
            .appearStagger(1)

            VStack(spacing: 8) {
                SettingsGroupTitle(text: loc("توزيع الورد"))
                SettingsCard {
                    ForEach(Array(KhatmahMode.allCases.enumerated()), id: \.element.id) { i, m in
                        Button {
                            mode = m
                            Haptics.tap(enabled: store.hapticsEnabled)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: mode == m ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18))
                                    // الحلقة غير المختارة بلون الفاصل كانت تكاد تختفي على البطاقة البيضاء؛
                                    // رمادي أوضح يجعل الصفوف الثلاثة تُقرأ مجموعةً واحدة يُختار منها.
                                    .foregroundStyle(mode == m ? Theme.accent : Theme.inkFaint.opacity(0.55))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.title).font(Theme.display(15, weight: .semibold)).foregroundStyle(Theme.ink)
                                    Text(m.detail).font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 14).padding(.vertical, 11)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(mode == m ? .isSelected : [])
                        if i < KhatmahMode.allCases.count - 1 { SettingsDivider() }
                    }
                }
            }
            .appearStagger(2)

            Button {
                store.startKhatmah(days: days, mode: mode)
                // ختمةٌ جديدة بمرسًى جديد: موعد الختمة السابقة لو بقي لقِيس تقدّم
                // اليوم الأول على صفحات ختمةٍ انقضت، فقيل للمبتدئ «متأخّر».
                store.clearKhatmahTarget()
                Task { await Reminders.rescheduleKhatmah(store: store) }
                Haptics.done(enabled: store.hapticsEnabled)
            } label: {
                Text(loc("ابدأ الختمة"))
                    .font(Theme.display(17, weight: .semibold))
                    .gradientButton(Theme.gradient(for: "green"), glow: Theme.accent)
            }
            .pressable()
            .appearStagger(3)
        }
    }

    /// خلفية رقاقة اليوم: المختار تعبئة خضراء متدرّجة بظلّ ملوّن ونبض؛ غير المختار
    /// سطح ثانوي بحدّ شعري.
    @ViewBuilder
    private func dayChipBackground(_ on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
        if on {
            shape.fill(Theme.accentGradient)
                .shadow(color: Theme.accent.opacity(0.25), radius: 9, y: 5)
        } else {
            shape.fill(Theme.surfaceAlt)
                .overlay(shape.strokeBorder(Theme.hairline.opacity(0.6), lineWidth: 0.5))
        }
    }

    /// تمييز العدد في العربية: الواحد بلا عدد، والاثنان مثنّى، ومن ٣ إلى ١٠
    /// جمع قلّة (أجزاء). ولذلك لا يصحّ «٤ جزء» ولا «٢ جزء».
    private var planSummary: String {
        let per = Int((Double(Quran.pageCount) / Double(days)).rounded(.up))
        let juz = Double(30) / Double(days)
        let n = Int(juz.rounded())
        let juzText = juz < 1 ? loc("نحو نصف جزء")
                    : n == 1 ? loc("جزء")
                    : n == 2 ? loc("جزءان")
                    : loc("%1$@ أجزاء", n.counterText)
        return loc("%1$@ صفحة تقريبًا كل يوم — %2$@ يوميًّا", per.counterText, juzText)
    }

    // MARK: التحدي النشط

    private var active: some View {
        VStack(spacing: 22) {
            ringSection.appearStagger(0)
            // عند الإتمام لا معنى لبطاقة ورد اليوم ولا لأزرار العدّ: نطاقها
            // يصير ٦٠٤–٦٠٤، والضغط عليها لا يغيّر شيئًا ويكرّر هزّة الإتمام.
            if isComplete {
                completionCard.appearStagger(1)
            } else {
                statusLine.appearStagger(1)
                todayCard.appearStagger(2)
                if !store.khatmahMode.slotNames.isEmpty { slots.appearStagger(3) }
                actions.appearStagger(4)
                planSection.appearStagger(5)
            }
            cancelButton.appearStagger(6)
        }
    }

    private var progress: Double { Double(store.khatmahPagesDone) / Double(Quran.pageCount) }
    private var isComplete: Bool { store.khatmahPagesDone >= Quran.pageCount }

    /// أرقام «الجوهرة»: تعبئة خضراء متدرّجة، وتتحوّل ذهبية عند الإتمام.
    private var percentJewel: LinearGradient {
        isComplete
            ? Theme.goldGradient
            : LinearGradient(colors: [Theme.accent, Theme.accent2], startPoint: .top, endPoint: .bottom)
    }

    private var ringSection: some View {
        ZStack {
            // ختم القرآن: يتشرّب الحبر الذهبي من الحلقة في الورق ويبقى خطُّ جفافه حولها
            // — ذروة الإنجاز فقط.
            if isComplete {
                InkSoak(tint: Theme.gold, mark: 0, ring: 236)
                    .frame(width: 240, height: 240)
            }
            ZStack {
                KhatmahRing(progress: progress, lineWidth: 13, glow: true,
                            accent: Theme.accent, gold: Theme.gold)
                VStack(spacing: 3) {
                    Text(verbatim: "\(Int((progress * 100).rounded()).counterText)٪")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(percentJewel)
                        .contentTransition(.numericText())
                    Text(loc("%1$@ من %2$@ صفحة", store.khatmahPagesDone.counterText, Quran.pageCount.counterText))
                        .font(Theme.display(12)).foregroundStyle(Theme.inkFaint)
                    // مع الموعد يُعدّ الباقي لا الماضي: «اليوم ٣٠ من ٣٠» يتجمّد عند
                    // آخر أيام التحدي، وموعدُ الختم قد يمتدّ بعده.
                    Text(store.khatmahPlanActive ? planDaysLine
                         : loc("اليوم %1$@ من %2$@", store.khatmahDayIndex.counterText, store.khatmahTotalDays.counterText))
                        .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                }
            }
            .frame(width: 200, height: 200)
        }
        .padding(.top, 6)
    }

    /// سطر الحلقة الثالث حين يكون للختمة موعد — بقيّةُ الطريق لا ما مضى منه.
    private var planDaysLine: String {
        store.khatmahPlanOverdue
            ? loc("انتهى موعد ختمتك")
            : AtharStore.daysLeftText(store.khatmahPlanDaysLeft)
    }

    @ViewBuilder
    private var statusLine: some View {
        // الحكم من الموعد إن كان له موعد: من قاس تقدّمه بمدّة التحدي وقد نقلها
        // إلى تاريخٍ آخر قيل له «متأخّر» وهو سائرٌ على خطته الجديدة تمامًا.
        let d = store.khatmahPlanActive ? store.khatmahPlanDelta : store.khatmahDelta
        // تمييز العدد: صفحة واحدة، صفحتان، ثم جمع القلّة (٣–١٠ صفحات)،
        // ثم المفرد المنصوب (١١ فأكثر صفحة).
        let n = abs(d)
        let byPages = n == 1 ? loc("بصفحة واحدة")
                    : n == 2 ? loc("بصفحتين")
                    : n <= 10 ? loc("بـ%1$@ صفحات", n.counterText)
                    : loc("بـ%1$@ صفحة", n.counterText)
        Group {
            if d >= 0 {
                Label(d == 0 ? loc("على الخطة تمامًا") : loc("متقدّم %1$@ — ما شاء الله", byPages),
                      systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Theme.accent)
            } else {
                Label(loc("متأخّر %1$@ — عوّض ما فاتك على مهل", byPages),
                      systemImage: "arrow.counterclockwise")
                    .foregroundStyle(Theme.accent(for: "gold"))
            }
        }
        .font(Theme.display(13, weight: .semibold))
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill((d >= 0 ? Theme.accent : Theme.gold).opacity(0.12)))
    }

    // MARK: ورد اليوم — البطاقة البطلة

    /// نافذة ورد اليوم: من أساس اليوم المحفوظ — ما كان مقروءًا لحظة دخول
    /// اليوم — إلى هدف اليوم. الأساس ثابت لا يتحرّك
    /// مع كل صفحة تُقرأ، فلا يبقى شريط المتأخّر صفرًا، ولا تتبدّل حدود
    /// المواقيت تحت يد القارئ. مصدر واحد لبطاقة اليوم ولتوزيعه حتى لا يفترقا.
    /// الخطة تقود ورد اليوم ما دام موعدها قائمًا. فإن انقضى الموعد عاد النطاق إلى
    /// مدّة التحدي: أن يُلقى كلُّ ما بقي على يومٍ واحد تكليفٌ لا خطة، والحكمُ عليه
    /// بالتأخّر يبقى قائمًا في سطر الحالة فلا يضيع عليه الخبر.
    private var planLeadsToday: Bool { store.khatmahPlanActive && !store.khatmahPlanOverdue }

    private var wardWindow: (base: Int, upper: Int) {
        let base = planLeadsToday ? store.khatmahPlanDayBasePages : store.khatmahDayBasePages
        // متقدّمٌ على التحدّي: دخل يومَه وقد جاوز هدفَه. وردُ يومه إذن نصيبُ هذا اليوم
        // من الجدول وقد قُرئ؛ وكان يُعرض له صفحةُ الغد «وردَ اليوم» مكتملًا بـ«قرأت ١ من ١»
        // وهو لم يقرأ اليوم شيئًا. (مع الموعد لا يقع: هدفُه أساسُ يومه زائدًا نصيبَه.)
        if !planLeadsToday, base >= todayTarget, store.khatmahPagesPerDay > 0 {
            let scheduled = max(0, todayTarget - store.khatmahPagesPerDay)
            return (scheduled, max(scheduled + 1, todayTarget))
        }
        return (base, max(base + 1, todayTarget))
    }

    /// آخر صفحة في ورد اليوم. نطاق المتجر يبدأ من الصفحة التالية لما قُرئ، فإذا
    /// تمّ الورد تجاوز الهدف إلى صفحة الغد — والحدّ هنا هو الهدف نفسه لا النطاق.
    private var todayTarget: Int {
        planLeadsToday
            ? min(Quran.pageCount, store.khatmahPlanDayBasePages + store.khatmahPlanShareToday)
            : min(Quran.pageCount, store.khatmahDayIndex * store.khatmahPagesPerDay)
    }

    /// تمّ ورد اليوم: لا يُعرض بعده صفحةُ الغد وردًا لليوم، ولا يُحسب بالزرّ ما لم يُقرأ.
    private var wardComplete: Bool { store.khatmahPagesDone >= todayTarget }

    /// نطاق اليوم المعروض: من الموعد إن كان له موعد، وإلا من مدّة التحدي.
    /// نطاقٌ واحد للبطاقة وللتوزيع ولزرّ «أتممت الورد» حتى لا تفترق الثلاثة.
    private var todayRange: ClosedRange<Int> {
        let base = wardWindow.base
        if wardComplete, base < todayTarget { return (base + 1)...todayTarget }
        return planLeadsToday ? store.khatmahPlanTodayRange : store.khatmahTodayRange
    }

    private var todayCard: some View {
        let range = todayRange
        let startRef = Quran.firstAyah(ofPage: range.lowerBound)
        let surahName = Quran.surah(startRef.surah)?.name ?? ""
        let juz = Quran.juz(of: startRef)
        // القراءة تُستأنف من موضعه لا من أول الورد: إذا تمّ الورد عرض النطاقُ ما قرأ.
        let resumeRef = Quran.firstAyah(ofPage: min(store.khatmahPagesDone + 1, Quran.pageCount))
        let window = wardWindow
        let wardTotal = max(1, window.upper - window.base)
        let wardDone = wardComplete ? wardTotal : min(wardTotal, max(0, store.khatmahPagesDone - window.base))
        let wardFrac = Double(wardDone) / Double(wardTotal)
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.xl, style: .continuous)

        return VStack(alignment: .leading, spacing: 14) {
            // العنوان + شارة الجزء الذهبية
            HStack {
                Text(loc("ورد اليوم"))
                    .font(Theme.display(13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Spacer()
                Text(loc("الجزء %1$@", juz.counterText))
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(Theme.accent(for: "gold"))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.accent(for: "gold").opacity(0.14)))
            }

            // الأرقام الكبيرة المدوّرة لنطاق الصفحات
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(loc("صفحة"))
                    .font(Theme.display(14, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                Text(range.lowerBound.counterText)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(percentJewel)
                    .contentTransition(.numericText())
                Text("–")
                    .font(.system(size: 26, weight: .regular, design: .rounded))
                    .foregroundStyle(Theme.inkFaint)
                Text(range.upperBound.counterText)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(percentJewel)
                    .contentTransition(.numericText())
            }

            Text(loc("يبدأ من سورة %1$@", surahName))
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkSoft)

            // نصيب اليوم بعدده حين يكون للختمة موعد: الأرقام أعلاه حدود صفحات،
            // وهذا كم يقرأ اليوم — والسؤال الأول في نفس القارئ «كم عليّ اليوم؟».
            if planLeadsToday, let target = store.khatmahTargetDate {
                Label(loc("ورد اليوم: %1$@ — تختم يوم %2$@",
                          AtharStore.pagesText(wardTotal), AtharStore.khatmahDateText(target)),
                      systemImage: "calendar.badge.clock")
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.accent(for: "gold"))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // شريط رفيع لتقدّم ورد اليوم
            VStack(alignment: .leading, spacing: 5) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.accent.opacity(0.12))
                        Capsule().fill(Theme.gradient(for: "green"))
                            .frame(width: max(6, geo.size.width * wardFrac))
                    }
                }
                .frame(height: 6)
                .animation(Motion.smooth, value: wardFrac)

                Text(loc("قرأت %1$@ من %2$@ في ورد اليوم", wardDone.counterText, wardTotal.counterText))
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.top, 2)

            NavigationLink {
                SurahReaderView(surahId: resumeRef.surah, scrollTo: resumeRef)
            } label: {
                Label(loc("ابدأ القراءة من موضعك"), systemImage: "book.pages.fill")
                    .font(Theme.display(14, weight: .semibold))
                    .gradientButton(Theme.gradient(for: "green"), glow: Theme.accent)
            }
            .pressable()
            .padding(.top, 2)
        }
        .padding(Theme.Space.xl)
        .background(heroBackground(shape))
    }

    /// خلفية البطاقة البطلة: سطح البطاقة الموحّد (عمق .e2) + غسالة خضراء قطرية
    /// خفيفة (٠٫٠٥) + نجمة ثمانية باهتة في الزاوية (٠٫٠٣) مقصوصة داخل الحواف.
    private func heroBackground(_ shape: RoundedRectangle) -> some View {
        CardSurface(radius: Theme.Radius.xl, elevation: .e2)
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [Theme.accent.opacity(0.05), .clear],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    EightPointStar()
                        .fill(Theme.accent.opacity(0.03))
                        .frame(width: 150, height: 150)
                        .offset(x: -36, y: 40)
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            }
    }

    private var slots: some View {
        // يُقسَم ورد اليوم كاملًا لا ما تبقّى منه: لو قُسم الباقي لتبدّلت
        // حدود الفجر والظهر مع كل صفحة يسجّلها القارئ.
        let window = wardWindow
        let names = store.khatmahMode.slotNames
        let lower = window.base + 1
        let total = max(1, window.upper - lower + 1)
        // توزيعٌ متوازن لا رفعَ فيه للكسر: الرفع كان يستهلك الصفحات قبل آخر موقِت
        // فتسقط العشاء من الخمسة والوصفُ يَعِد بها — وأوائل الصفوف تأخذ الزائد.
        let n = max(1, names.count)
        let base = total / n, extra = total % n
        let spans: [(Int, Int)] = (0..<n).reduce(into: []) { acc, i in
            let start = (acc.last?.1 ?? lower - 1) + 1
            let size = base + (i < extra ? 1 : 0)
            acc.append((start, start + max(0, size - 1)))
        }
        return VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("توزيع اليوم"))
            SettingsCard {
                let shown = Array(names.enumerated()).filter { spans[$0.offset].0 <= window.upper }
                ForEach(shown, id: \.offset) { i, name in
                    let from = spans[i].0
                    let to = min(window.upper, spans[i].1)
                    do {
                        HStack {
                            Text(name).font(Theme.display(14, weight: .medium)).foregroundStyle(Theme.ink)
                            Spacer()
                            Text(loc("ص %1$@–%2$@", from.counterText, to.counterText))
                                .font(.system(size: 13, design: .rounded))
                                .foregroundStyle(Theme.inkSoft).monospacedDigit()
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        // الفاصل بين الصفوف الظاهرة فعلًا لا بعدد الأسماء — وكان يُرسم
                        // تحت آخر صفٍّ معلّقًا لا شيء بعده.
                        if i != shown.last?.offset { SettingsDivider() }
                    }
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                store.khatmahPagesDone += 1
                Haptics.step(enabled: store.hapticsEnabled)
                if store.khatmahPagesDone == Quran.pageCount {
                    Haptics.done(enabled: store.hapticsEnabled)
                }
            } label: {
                Label(loc("قرأت صفحة"), systemImage: "plus")
                    .font(Theme.display(15, weight: .semibold))
                    .gradientButton(Theme.gradient(for: "green"), glow: Theme.accent, radius: Theme.Radius.sm)
            }
            .pressable()

            Button {
                // لا يتجاوز هدف اليوم: لا يُحسب بضغطةٍ ما لم يُقرأ.
                store.khatmahPagesDone = max(store.khatmahPagesDone, todayTarget)
                Haptics.done(enabled: store.hapticsEnabled)
            } label: {
                Text(loc("أتممت الورد"))
                    .font(Theme.display(15, weight: .semibold))
                    .softButton(Theme.accent, radius: Theme.Radius.sm)
            }
            .pressable()
            .disabled(wardComplete)
            .opacity(wardComplete ? 0.5 : 1)
        }
    }

    // MARK: موعد الختم وتذكيره

    @State private var permissionDenied = false

    /// موعدٌ افتراضي حين يُشعل الخيار: آخر أيام التحدي القائم — أقرب ما في ذهنه،
    /// فلا يبدأ من تاريخ اليوم ثم يُطالَب بستمئة صفحة قبل الغروب.
    private var suggestedTarget: Date {
        let cal = Calendar.current
        // ما بقي من المدّة يصير يومًا واحدًا عند آخر التحدي وبعده، فيقترح «اليوم»
        // على من بقي عليه ثلثا المصحف — عينُ ما يقول التعليق إنّه يتجنّبه. فالاقتراح
        // من الصفحات الباقية بوردٍ معقول (عشرون صفحة)، وبأسبوعٍ حدًّا أدنى.
        let leftByPlan = store.khatmahTotalDays - store.khatmahDayIndex + 1
        let pagesLeft = max(0, Quran.pageCount - store.khatmahPagesDone)
        let byPages = Int((Double(pagesLeft) / 20.0).rounded(.up))
        let days = max(leftByPlan, byPages, pagesLeft > 0 ? 7 : 1)
        return cal.date(byAdding: .day, value: days - 1, to: cal.startOfDay(for: Date())) ?? Date()
    }

    /// «آخر رمضان» لا يُعرض إلا إذا كان في مدى ختمةٍ معقولة — عرضُه قبله بأحد
    /// عشر شهرًا اقتراحٌ لا يُنتفع به.
    private var ramadanTarget: Date? {
        guard let day = AtharStore.ramadanLastDay() else { return nil }
        return (2...120).contains(Occasions.daysUntil(day)) ? day : nil
    }

    /// تبديل الموعد يعيد الجدولة: نصّ التذكير يحمل نصيب اليوم، فلو بقي كما كان
    /// نادى بعدد الأمس.
    private func retarget(_ date: Date) {
        store.setKhatmahTarget(date)
        Task { await Reminders.rescheduleKhatmah(store: store) }
    }

    private var targetBinding: Binding<Date> {
        Binding(get: { store.khatmahTargetDate ?? suggestedTarget },
                set: { retarget($0) })
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: store.khatmahReminderMinutes / 60,
                                         minute: store.khatmahReminderMinutes % 60,
                                         second: 0, of: Date()) ?? Date() },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                store.khatmahReminderMinutes = (c.hour ?? 20) * 60 + (c.minute ?? 30)
                Task { await Reminders.rescheduleKhatmah(store: store) }
            }
        )
    }

    private var planSubtitle: String {
        guard store.khatmahPlanActive, let target = store.khatmahTargetDate else {
            return loc("وزّع ما بقي على الأيام حتى تاريخ تختاره")
        }
        return store.khatmahPlanOverdue
            ? loc("انتهى الموعد — اختر تاريخًا جديدًا")
            : loc("تختم يوم %1$@ — %2$@", AtharStore.khatmahDateText(target),
                  AtharStore.daysLeftText(store.khatmahPlanDaysLeft))
    }

    /// الموعد والتذكير في بطاقة إعدادات واحدة تحت الأزرار: أدواتٌ تُضبط مرة
    /// ثم تُنسى، فلا تُزاحم ورد اليوم في أعلى الشاشة.
    private var planSection: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("موعد الختم"), tint: Theme.accent(for: "gold"))
            SettingsCard {
                SettingsRow(icon: "calendar", tint: Theme.accent(for: "gold"),
                            title: loc("أختم في تاريخ"), subtitle: planSubtitle) {
                    Toggle("", isOn: Binding(
                        get: { store.khatmahPlanActive },
                        set: { on in
                            if on {
                                retarget(suggestedTarget)
                            } else {
                                store.clearKhatmahTarget()
                                Task { await Reminders.rescheduleKhatmah(store: store) }
                            }
                            Haptics.tap(enabled: store.hapticsEnabled)
                        }
                    ))
                    .labelsHidden()
                    .accessibilityLabel(loc("أختم في تاريخ"))
                }

                if store.khatmahPlanActive {
                    SettingsDivider()
                    SettingsRow(icon: "calendar.badge.clock", tint: Theme.accent, title: loc("تاريخ الختم")) {
                        DatePicker("", selection: targetBinding,
                                   in: Calendar.current.startOfDay(for: Date())...,
                                   displayedComponents: .date)
                            .labelsHidden()
                            .accessibilityLabel(loc("تاريخ الختم"))
                    }

                    if let ramadan = ramadanTarget {
                        SettingsDivider()
                        Button {
                            retarget(ramadan)
                            Haptics.done(enabled: store.hapticsEnabled)
                        } label: {
                            SettingsRow(icon: "moon.stars.fill", tint: Theme.accent(for: "night"),
                                        title: loc("اجعله آخر رمضان"),
                                        subtitle: AtharStore.khatmahDateText(ramadan)) {
                                Image(systemName: "arrow.forward.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(Theme.accent(for: "night"))
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(loc("يضبط موعد الختم على آخر يوم من رمضان"))
                    }
                }

                SettingsDivider()
                SettingsRow(icon: "bell.fill", tint: Theme.accent(for: "dusk"), title: loc("تذكير ورد الختمة")) {
                    Toggle("", isOn: Binding(
                        get: { store.khatmahReminder },
                        set: { on in
                            store.khatmahReminder = on
                            Task {
                                if on, await !Reminders.requestAuthorization() {
                                    store.khatmahReminder = false
                                    permissionDenied = true
                                    return
                                }
                                await Reminders.rescheduleKhatmah(store: store)
                            }
                        }
                    ))
                    .labelsHidden()
                    .accessibilityLabel(loc("تذكير ورد الختمة"))
                }

                if store.khatmahReminder {
                    SettingsDivider()
                    SettingsRow(icon: "clock.fill", tint: Theme.accent(for: "dawn"), title: loc("وقت التذكير")) {
                        DatePicker("", selection: reminderTimeBinding, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .accessibilityLabel(loc("وقت التذكير"))
                    }
                }
            }
        }
        .animation(Motion.smooth, value: store.khatmahPlanActive)
        .animation(Motion.smooth, value: store.khatmahReminder)
    }

    /// بطاقة الإتمام: تحلّ محلّ ورد اليوم والأزرار عند بلوغ ٦٠٤، وتفتح باب
    /// ختمة جديدة حتى لا يكون المخرج الوحيد هو حذف الختمة.
    private var completionCard: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.xl, style: .continuous)

        return VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 34))
                .foregroundStyle(Theme.goldGradient)
            Text(loc("تمّت الختمة — تقبّل الله"))
                .font(Theme.display(19, weight: .bold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(loc("ختمتَ المصحف كاملًا. ابدأ ختمة جديدة متى شئت."))
                .font(Theme.display(13))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)

            // الدعاء قبل «ختمة جديدة»: من ختم يدعو أوّلًا ثم يستأنف.
            NavigationLink { KhatmahDuaView() } label: {
                Label(loc("دعاء الختمة"), systemImage: "hands.sparkles.fill")
                    .font(Theme.display(15, weight: .semibold))
                    .softButton(Theme.gold)
            }
            .pressable()
            .padding(.top, 2)

            Button {
                store.startKhatmah(days: store.khatmahTotalDays, mode: store.khatmahMode)
                store.clearKhatmahTarget()
                Task { await Reminders.rescheduleKhatmah(store: store) }
                Haptics.done(enabled: store.hapticsEnabled)
            } label: {
                Text(loc("ابدأ ختمة جديدة"))
                    .font(Theme.display(15, weight: .semibold))
                    .gradientButton(Theme.gradient(for: "green"), glow: Theme.accent)
            }
            .pressable()
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Space.xl)
        .background(heroBackground(shape))
    }

    @State private var confirmEnd = false

    /// «إنهاء التحدي» يمحو الصفحات المقروءة أيضًا ولا يمكن استرجاعها،
    /// فيُستأذن قبله كما في «تصفير كل الإحصائيات».
    private var cancelButton: some View {
        Button(loc("إنهاء الختمة")) { confirmEnd = true }
            .font(Theme.display(13))
            .foregroundStyle(Theme.inkFaint)
            .padding(.top, 4)
            .confirmationDialog(loc("إنهاء الختمة؟"), isPresented: $confirmEnd, titleVisibility: .visible) {
                Button(loc("إنهاء وحذف التقدّم"), role: .destructive) {
                    store.cancelKhatmah()
                    // الموعد وتذكيره يذهبان معها: تنبيهُ ورد لختمةٍ حُذفت نداءٌ في الفراغ.
                    store.clearKhatmahTarget()
                    Task { await Reminders.rescheduleKhatmah(store: store) }
                    Haptics.tap(enabled: store.hapticsEnabled)
                }
                Button(loc("cancel"), role: .cancel) {}
            } message: {
                Text(loc("سيُحذف تقدّمك في الختمة ولا يمكن استرجاعه."))
            }
    }
}

// MARK: - حلقة الختمة (أخضر ← ذهبي)

/// حلقة تقدّم بهوية الشاشة: قوس بتدرّج زاويّ من الأخضر إلى الذهبي، مسار خافت،
/// ثلاثون علامة (أجزاء المصحف)، وتوهّج يشتدّ قرب الإتمام. مخصّصة لهذه الشاشة
/// لأن التدرّج ثنائي النغمة (أخضر←ذهبي) لا توفّره الحلقة المشتركة.
private struct KhatmahRing: View {
    var progress: Double
    var lineWidth: CGFloat = 13
    var glow: Bool = true
    // يُقرأ لونا الطابع في الأب ويُمرَّران قيمتين: بنية الحلقة قيم بسيطة، فلو قرأت
    // Theme.* ساكنةً في جسمها لتخطّاها SwiftUI عند تبدّل الطابع وبقيت بلونها القديم.
    var accent: Color = Theme.accent
    var gold: Color = Theme.gold

    private var p: Double { max(0.001, min(1, progress)) }

    private var sweep: AngularGradient {
        AngularGradient(colors: [accent, gold, accent],
                        center: .center, angle: .degrees(-90))
    }

    var body: some View {
        ZStack {
            Circle().stroke(accent.opacity(0.16), lineWidth: lineWidth)

            // ثلاثون علامة خافتة حول المسار — أجزاء المصحف
            ForEach(0..<30, id: \.self) { i in
                Capsule()
                    .fill(accent.opacity(0.22))
                    .frame(width: lineWidth * 0.14, height: lineWidth * 0.5)
                    .offset(y: -0.5)
                    .rotationEffect(.degrees(Double(i) / 30 * 360))
            }
            .padding(lineWidth / 2)

            let arc = Circle()
                .trim(from: 0, to: p)
                .stroke(sweep, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))

            if glow {
                arc.blur(radius: 7).opacity(0.25 + 0.5 * p)
            }
            arc.animation(Motion.smooth, value: progress)
        }
    }
}
