import SwiftUI

struct HomeView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var store: AtharStore
    @StateObject private var updates = UpdateCheck.shared
    var onOpenTab: (AppTab) -> Void
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false

    @State private var now = Date()
    /// «الجمعة» شاشةٌ تُدفع من هنا، فرابطُ athar://open/friday يصل إليها عبر «اليوم».
    @State private var openFriday = false
    private let ticker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private var suggested: DhikrCategory? {
        AdhkarLibrary.category(id: DhikrCategory.suggestedNow(date: now))
    }

    var body: some View {
        MaybeStack(embedded: embedded) {
            ZStack {
                AtharBackground(tint: dayTint, secondary: Theme.gold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        header.appearStagger(0)
                        // تحديثٌ في المتجر لم يبلغه: بطاقةٌ فوق كل شيء تُغلق ولا تعود،
                        // ولا تُعرض إلا إن وُجد أحدثُ ولم يُغلقها صاحبها.
                        updateBanner
                        // «نوّرتَ …» لمن وصل مدينةً جديدة، أو عرضُ التحديث على من فارق مدينتَه.
                        PlaceMoveBanner()
                        // «اليوم على كيفي»: البطاقات وترتيبها من اختيار المستخدم (المظهر ← بطاقات اليوم).
                        cards
                        footerNote.appearStagger(store.homeCards.count + 1)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 32)
                    .readableWidth(wide ? 1000 : 680)
                    // عرضُ المحتوى يُثبَّت على عرض الحاوية بالضبط: `ScrollView` عموديٌّ
                    // يسمح بالجرّ الأفقي متى صار محتواه أعرضَ من إطاره ولو بنقطة —
                    // وقد رُئيت الشاشةُ الرئيسية على جهاز مُختبِرٍ تنزلق يمينًا ويسارًا.
                    // فبهذا لا يستطيع عنصرٌ في بطاقةٍ أن يوسّع الصفحةَ كلَّها.
                    .containerRelativeFrame(.horizontal)
                }
                .modifier(PaperTopEdge())
            }
            // طلب الرابط قد يسبق ظهور الشاشة (إقلاع بارد) وقد يأتي وهي قائمة — يُستهلك في الحالين.
            .navigationDestination(isPresented: $openFriday) { FridayView() }
            .onAppear { consumeFridayRequest() }
            .settingsHost(store)
            .onChange(of: store.pendingFriday) { _, _ in consumeFridayRequest() }
            // الشريط يعرض «أثر» في وسطه (principal)، لكن قائمة الرجوع (ضغطة مطوّلة على
            // زر الرجوع) تقرأ عنوان الشاشة نفسه — وبدونه كان صفُّ «اليوم» فيها أبيضَ فارغًا.
            .navigationTitle(loc("today"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(loc("أثر")).font(Theme.display(18, weight: .bold)).foregroundStyle(Theme.ink)
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink { SettingsSheet() } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .accessibilityLabel(loc("settings"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    // تُمرَّر onOpenTab كي تبدّل «الأقسام» التبويبَ الحيّ بدل دفع نسخة ثانية منه.
                    NavigationLink { SectionsView(onOpenTab: onOpenTab) } label: {
                        Image(systemName: "square.grid.2x2.fill")
                    }
                    .accessibilityLabel(loc("الأقسام"))
                }
            }
        }
        .onReceive(ticker) { now = $0 }
        // ولا إعادة تحميل للودجات هنا: الجذر (AtharApp) يعيدها عند الانتقال إلى الخلفية —
        // وهي اللحظة التي تُرى فيها الودجات — فكان نداؤها مع كل ظهورٍ لـ«اليوم» تكرارًا
        // يوقظ إضافة الودجة مع كل تبديل تبويب ورجوعٍ من قسم.
    }

    /// يُستهلك الطلب مرّة واحدة ثم يُخفض علَمُه، وإلا أُعيد فتح «الجمعة» مع كل
    /// رجوعٍ إلى «اليوم» ما بقي التطبيق حيًّا.
    private func consumeFridayRequest() {
        guard store.pendingFriday else { return }
        store.pendingFriday = false
        openFriday = true
    }

    // MARK: بطاقات اليوم

    /// الشاشةُ العريضة: اللوحُ المفتوح (iPad، والهاتفُ المطويّ حين يُفتح) يسع
    /// عمودين. وعمودٌ واحدٌ عليه يترك نصفَ اللوح بياضًا ويمطّ كلَّ بطاقةٍ حتى
    /// يتباعد عنوانُها عن قيمتها بشبرٍ من الفراغ.
    private var wide: Bool { sizeClass == .regular }

    /// البطاقات: عمودٌ على الهاتف المطبق، وعمودان على اللوح المفتوح.
    ///
    /// والقسمةُ تبادلٌ لا نصفان: ترتيبُ صاحبها محفوظٌ في القراءة — الأولى في
    /// أعلى اليمين، والثانية في أعلى اليسار، والثالثة تحت الأولى — فمن رتّب
    /// «اليوم» على هاتفه وجده على اللوح بالترتيب نفسه، لا مقلوبًا ولا مبعثرًا.
    /// (ولا قياسَ لارتفاعاتٍ يوازَن بها: البطاقاتُ تتبدّل بتبدّل اليوم نفسه،
    /// فميزانٌ يُحسب مرّةً يختلّ في الساعة التالية.)
    @ViewBuilder private var cards: some View {
        if wide {
            let split = Self.twoColumns(store.homeCards)
            HStack(alignment: .top, spacing: 18) {
                column(split.first)
                column(split.second)
            }
        } else {
            ForEach(Array(store.homeCards.enumerated()), id: \.element) { i, card in
                homeCard(card).appearStagger(i + 1)
            }
        }
    }

    /// القسمةُ نفسُها منفصلةً عن الرسم لتُقاس: الأولى والثالثة والخامسة في
    /// العمود الأوّل (الأيمن في العربية)، والثانية والرابعة في الثاني. ويُحمل
    /// مع كل بطاقةٍ رقمُها الأصلُ فيبقى تسلسلُ ظهورها كما هو على الهاتف.
    static func twoColumns(_ cards: [HomeCard]) -> (first: [(Int, HomeCard)], second: [(Int, HomeCard)]) {
        let all = cards.enumerated().map { ($0.offset, $0.element) }
        return (all.filter { $0.0.isMultiple(of: 2) }, all.filter { !$0.0.isMultiple(of: 2) })
    }

    private func column(_ items: [(Int, HomeCard)]) -> some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(items, id: \.1) { i, card in
                homeCard(card).appearStagger(i + 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    @ViewBuilder
    private func homeCard(_ card: HomeCard) -> some View {
        switch card {
        case .prayer:      prayerStrip
        // «خطّ اليوم»: الصلوات نقاطٌ على خطّ حبرٍ واحد، تُحبَّر بلمسة (Home/HomeDayLineCard).
        case .checkin:     HomeDayLineCard(now: now)
        case .radio:       radioStrip
        case .continueReading: continueReadingCard
        case .stats:       statsRow
        case .suggestion:  if let suggested { suggestionCard(suggested) }
        // «وقفة اليوم»: نصٌّ واحد يختاره سياق اليوم (Home/HomePauseCard).
        case .dailyDhikr:  HomePauseCard(now: now)
        case .occasion:    if let next = Occasions.upcoming(from: now, limit: 1).first { occasionCard(next) }
        case .friday:      if Calendar.current.component(.weekday, from: now) == 6 { fridayCard }
        case .ramadan:     if store.isRamadanDay(now) { ramadanCard }
        case .quickGrid:   quickGrid
        case .sections:    moreSections
        case .sadaqah:     sadaqahCard
        }
    }

    // MARK: تابع القراءة

    /// موضع القارئ من المصحف: علامة «وقوفي» إن وضعها بيده — فهي أوثق من التصفّح —
    /// وإلا آخر موضع بلغه. ومن لم يفتح المصحف بعد فلا بطاقة له تُذكّره بلا شيء.
    @ViewBuilder
    private var continueReadingCard: some View {
        if let ref = store.stopMark ?? store.lastRead, let surah = Quran.surah(ref.surah) {
            let marked = store.stopMark != nil
            let page = Quran.page(of: ref)
            let label = marked ? loc("myStop") : loc("continueReading")
            let meta = loc("ص %1$@ · الجزء %2$@", page.counterText, Quran.juz(of: ref).counterText)
            // صفٌّ نظيف من عائلة الصفوف: رقاقة المصحف بلونه، والسورة بالحبر، وموضعها باهت،
            // وتحتها خطُّ ما بلغه من المصحف بلون العلامة. والعلامة اليدوية تُعرف من اسمها ودبّوسها.
            NavigationLink { SurahReaderView(surahId: ref.surah, scrollTo: ref) } label: {
                AtharCard(padding: 14, elevation: .e0) {
                    HStack(alignment: .center, spacing: 12) {
                        IconChip(icon: marked ? "pin.fill" : "book.closed.fill",
                                 tint: Theme.accent(for: AppTab.mushaf.accentKey), size: .lg)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(label)
                                .font(Theme.display(12, weight: .semibold))
                                .foregroundStyle(Theme.inkSoft)
                            Text(loc("سورة %1$@", surah.name))
                                .font(Theme.display(18, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(meta)
                                .font(Theme.display(12))
                                .foregroundStyle(Theme.inkFaint)
                                .monospacedDigit()
                            InkStroke(progress: Double(page) / Double(Quran.pageCount), weight: 1.5)
                                .padding(.top, 5)
                        }
                        Spacer(minLength: Theme.Space.sm)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: Theme.scaled(12), weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(loc("%1$@، سورة %2$@، %3$@", label, surah.name, meta))
            }
            .pressable()
        }
    }

    /// المناسبة القادمة أو الجارية من مناسبات السنّة، وعدّها التنازلي.
    private func occasionCard(_ next: (occasion: HijriOccasion, start: Date, end: Date)) -> some View {
        let o = next.occasion
        let days = Occasions.daysUntil(next.start, from: now)
        let when: String = days <= 0 ? loc("جارية الآن")
            : days == 1 ? loc("غدًا")
            : days == 2 ? loc("بعد يومين")
            : days <= 10 ? loc("بعد %1$@ أيام", days.counterText)
            : loc("بعد %1$@ يومًا", days.counterText)
        return NavigationLink { HijriCalendarView() } label: {
            AtharCard(padding: 14, elevation: .e0) {
                HStack(spacing: 12) {
                    IconChip(icon: o.icon, tint: Theme.accent(for: o.accent), size: .lg)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(o.title).font(Theme.display(16, weight: .semibold)).foregroundStyle(Theme.ink)
                        // `verbatim`: الاستيفاء في نصٍّ حرفيّ يصير مفتاح ترجمة تعزل SwiftUI قيمَه،
                        // فينقلب السطر يسارًا ويتبدّل ترتيب مقاطعه.
                        Text(verbatim: "\(when) · \(o.day.counterText) \(o.isMonthly ? loc("من كل شهر") : Occasions.monthName(o.month))")
                            .font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: Theme.scaled(12), weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
        }
        .pressable()
    }

    // MARK: الجمعة ورمضان

    /// يوم الجمعة: بابٌ واحد إلى شاشتها، وفيه حصيلةُ سننها وحال الكهف من الدفتر —
    /// كانت هنا قائمةُ سننٍ صمّاء لا تُعلَّم ولا تُتبَع، فصارت السنن تُعمل هناك.
    private var fridayCard: some View {
        let read = store.isKahfRead(on: now)
        let p = store.fridayProgress
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: loc("جمعة مباركة"))
            NavigationLink { FridayView() } label: {
                // رقاقة الجمعة بلونها، وحصيلة السنن خطٌّ رفيع بلون العلامة تحت العنوان.
                AtharCard(padding: 14, elevation: .e0) {
                    HStack(spacing: 12) {
                        IconChip(icon: p.isComplete ? "checkmark" : "sun.max.fill",
                                 tint: Theme.accent(for: AppTab.friday.accentKey), size: .lg)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(loc("%1$@ من %2$@ من سنن اليوم", p.done.counterText, p.total.counterText))
                                .font(Theme.display(15, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            if read {
                                Text(loc("قرأت الكهف اليوم"))
                                    .font(Theme.display(12))
                                    .foregroundStyle(Theme.inkFaint)
                            }
                            InkStroke(progress: p.fraction, weight: 1.5)
                                .frame(maxWidth: 180)
                                .accessibilityHidden(true)
                                .padding(.top, 6)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: Theme.scaled(12), weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            }
            .pressable()
        }
    }

    /// رمضان: الإمساك والإفطار بعدّ تنازلي، ودعاء الإفطار، وخطة الختمة.
    private var ramadanCard: some View {
        let t = store.prayerTimes(for: now)
        let fajr = t?[.fajr], maghrib = t?[.maghrib]
        // بعد المغرب ينقضي فجرُ اليوم فيسقط العدّ كلّه — وتلك ساعاتُ السحور التي
        // يُسأل فيها «كم بقي على الإمساك». فيُقرأ فجرُ الغد كما تفعل «الصلاة القادمة».
        // وليلةُ العيد لا إمساك بعدها: فجرُ الغد لا يُعدّ إليه إلا والغدُ من رمضان،
        // وإلا قيل لصاحبه «الإمساك بعد…» صبيحةَ يومٍ يحرم صومه. و«من رمضان» بضبط
        // صاحبه لا بالحساب وحده: من أُعلن له الشهر ثلاثين يُعدّ له إمساكُ الثلاثين.
        let tomorrowFajr = Calendar.current.date(byAdding: .day, value: 1, to: now)
            .flatMap { store.isRamadanDay($0) ? store.prayerTimes(for: $0)?[.fajr] : nil }
        let target: (label: String, date: Date)? = {
            if let f = fajr, f > now { return (loc("الإمساك"), f) }
            if let m = maghrib, m > now { return (loc("الإفطار"), m) }
            if let f = tomorrowFajr { return (loc("الإمساك"), f) }
            return nil
        }()
        // ورقمُ الإمساك المعروض يتبعه: بعد المغرب يُعرض فجرُ الغد لا فجرٌ مضى.
        let imsak = (maghrib.map { $0 <= now } ?? false) ? tomorrowFajr : fajr
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: loc("رمضان كريم"))
            // عرضُ وضع رمضان: مرّةً في السنة، يُقبل أو يُردّ.
            if store.showsRamadanOffer { RamadanModeOfferRow() }
            // صفٌّ من عائلة الصفوف كرابط الختمة تحته: رقاقةٌ بلون الغسق، والنصّ بالحبر، وسهم.
            NavigationLink { RamadanView() } label: {
                HStack(spacing: 10) {
                    IconChip(icon: "moon.stars.fill", tint: Theme.accent(for: "dusk"), size: .sm)
                    Text(loc("صفحة رمضان"))
                        .font(Theme.display(14, weight: .semibold)).foregroundStyle(Theme.ink)
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold)).foregroundStyle(Theme.inkFaint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            AtharCard(padding: 16, elevation: .e0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 0) {
                        VStack(spacing: 3) {
                            Text(loc("الإمساك")).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            Text(imsak.map(clockText) ?? "—").font(.system(size: Theme.scaled(20), weight: .bold, design: .rounded)).foregroundStyle(Theme.ink).monospacedDigit()
                        }.frame(maxWidth: .infinity)
                        Rectangle().fill(Theme.hairline).frame(width: 1, height: 36)
                        VStack(spacing: 3) {
                            Text(loc("الإفطار")).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            Text(maghrib.map(clockText) ?? "—").font(.system(size: Theme.scaled(20), weight: .bold, design: .rounded)).foregroundStyle(Theme.ink).monospacedDigit()
                        }.frame(maxWidth: .infinity)
                    }
                    if let target {
                        HStack(spacing: 6) {
                            Image(systemName: "timer").font(.system(size: Theme.scaled(12), weight: .regular)).foregroundStyle(Theme.mark)
                            Text(loc("%1$@ بعد", target.label)).font(Theme.display(12)).foregroundStyle(Theme.inkSoft)
                            Text(timerInterval: now...target.date, countsDown: true)
                                .font(.system(size: Theme.scaled(13), weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.ink)
                                .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))
                        }
                    }
                    SettingsDivider(inset: 0)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(loc("دعاء الإفطار")).font(Theme.display(12, weight: .semibold)).foregroundStyle(Theme.inkSoft)
                        Text("ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الأَجْرُ إِنْ شَاءَ اللَّهُ")
                            .font(Theme.dhikrFont(size: 17)).foregroundStyle(Theme.ink).lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(Attribution.wrapped(loc("رواه أبو داود"))).font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                    }
                    NavigationLink { KhatmahView() } label: {
                        HStack(spacing: 10) {
                            IconChip(icon: "books.vertical.fill", tint: Theme.accent(for: AppTab.khatmah.accentKey), size: .sm)
                            Text(store.khatmahActive ? loc("تابع ختمتك") : loc("ابدأ ختمة رمضان"))
                                .font(Theme.display(14, weight: .semibold)).foregroundStyle(Theme.ink)
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.forward").font(.system(size: Theme.scaled(12), weight: .semibold)).foregroundStyle(Theme.inkFaint)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func clockText(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.timeZone = store.placeTimeZone
        f.dateFormat = "h:mm"
        return f.string(from: d)
    }

    // MARK: Header

    /// لون اليوم — يتبدّل مع الصلاة القادمة (فجر كهرماني ← عشاء نيليّ).
    private var dayTint: Color {
        Theme.accent(for: (athanNow ?? upcomingPrayer)?.prayer.accentKey ?? "green")
    }

    private var timeSymbol: String {
        switch Calendar.current.component(.hour, from: now) {
        case 4..<12:  return "sun.max.fill"
        case 12..<17: return "sun.min.fill"
        case 17..<20: return "sunset.fill"
        default:      return "moon.stars.fill"
        }
    }

    /// التحيّة، وتحتها سطرُ التاريخين صغيرًا: الهجريّ في أوّل السطر (اليمين) بعلامة
    /// الوقت، والميلاديّ في آخره (اليسار)، وبينهما خطُّ حبرٍ شعريّ كخطّ الدليل في
    /// فهرس كتاب. يُفتح منه التقويم الهجري.
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(greeting)
                .font(Theme.display(28, weight: .bold))
                .foregroundStyle(Theme.ink)
            NavigationLink { HijriCalendarView() } label: {
                HStack(alignment: .center, spacing: Theme.Space.sm) {
                    HStack(spacing: 6) {
                        // بلون العلامة لا بلون اليوم: لون الظهر الذهبي يقصر تباينه عن ٣:١ في رمزٍ بهذا الصغر.
                        Image(systemName: timeSymbol)
                            .font(.system(size: Theme.scaled(11), weight: .regular))
                            .foregroundStyle(Theme.mark)
                        Text(hijriDate)
                            .font(Theme.display(12, weight: .medium))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                    }
                    .layoutPriority(1)
                    InkStroke(progress: 0, weight: 0.5, paper: Theme.hairline)
                        .frame(minWidth: 12)
                    Text(gregorianDate)
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .lineLimit(1)
                        .layoutPriority(1)
                }
                .minimumScaleFactor(0.8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loc("%1$@، الموافق %2$@", hijriDate, gregorianDate))
            .accessibilityHint(loc("يفتح التقويم الهجري"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 10)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: now)
        switch hour {
        case 4..<12:  return loc("goodMorning")
        case 12..<17: return loc("goodDay")
        case 17..<21: return loc("goodEvening")
        default:      return loc("goodNight")
        }
    }

    private var hijriDate: String {
        // أرقام لاتينية كبقية أرقام التطبيق — الأرقام الهندية ٠ تُقرأ نقطةً عند العرض.
        // ويُركَّب السطر تركيبًا ولا يُترك لمنسّقٍ واحد: ضبط المطالع يزيح اليومَ الهجري
        // وحده، ولو أُزيح التاريخ كلّه لسُمّي اليومُ باسم يومٍ لم يأتِ بعد.
        let c = Occasions.hijriComponents(now)
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.dateFormat = "EEEE"
        return "\(f.string(from: now))، \(c.day.counterText) \(Occasions.monthName(c.month)) \(String(c.year)) هـ"
    }

    /// «13 ديسمبر 2026 م» — بلا اسم اليوم، فقد سبق في الهجريّ.
    private var gregorianDate: String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.dateFormat = "d MMMM yyyy"
        return loc("%1$@ م", f.string(from: now))
    }

    // MARK: Next prayer

    /// الشروق ليس صلاة فيُتخطّى — وإلا صبغ لونُه اليومَ وملأ الحلقة صباحًا كل يوم.
    private var upcomingPrayer: (prayer: Prayer, date: Date)? {
        if let next = store.prayerTimes(for: now)?.nextPrayer(after: now) { return next }
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now),
              let t = store.prayerTimes(for: tomorrow), let fajr = t[.fajr]
        else { return nil }
        return (.fajr, fajr)
    }

    /// نسبة انقضاء الوقت بين الصلاة السابقة والقادمة — تملأ خطَّ الحبر في بطاقة الصلاة.
    /// بين منتصف الليل والفجر لا صلاةَ مضت من اليوم، فالسابقةُ عشاءُ الأمس.
    private var prayerArc: Double {
        guard let up = upcomingPrayer else { return 0 }
        let next = up.date
        let prev: Date
        if let times = store.prayerTimes(for: now),
           let earlier = Prayer.allCases.filter({ $0.isPrayer })
               .compactMap({ times[$0] }).filter({ $0 <= now }).max() {
            prev = earlier
        } else if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now),
                  let isha = store.prayerTimes(for: yesterday)?[.isha], isha < next {
            prev = isha
        } else {
            prev = next.addingTimeInterval(-6 * 3600)
        }
        let total = next.timeIntervalSince(prev)
        guard total > 0 else { return 0 }
        return min(1, max(0, now.timeIntervalSince(prev) / total))
    }

    /// الصلاةُ التي في «فترة أذانها» الآن: تُعرض هي لا التي بعدها (PrayerTimes.athanWindow).
    private var athanNow: (prayer: Prayer, date: Date)? { store.athanInProgress(at: now) }

    @ViewBuilder
    private var prayerStrip: some View {
        let due = athanNow
        if let shown = due ?? upcomingPrayer {
            // تبويب الصلاة قد يُخفى من الشريط؛ عندها يُدفع القسم في المكدّس نفسه
            // كبلاطات «أقسام أخرى»، لا كورقة بلا زرّ إغلاق.
            if store.visibleTabs.contains(.prayer) {
                Button { onOpenTab(.prayer) } label: { prayerCard(shown, due: due != nil) }
                    .pressable()
            } else {
                NavigationLink { SectionDestination(tab: .prayer) } label: { prayerCard(shown, due: due != nil) }
                    .pressable()
            }
        }
    }

    /// due: دخل وقتُها وما زالت فترةُ الأذان — «حان وقت العصر · مضى 5 دقائق» والخطّ مُحبَّرٌ كلّه.
    /// بلغة الحبر: اسم الصلاة كبيرًا والمدينة تحته، والوقت والعدّ في الطرف الآخر، وتحتهما
    /// خطٌّ رفيع بما مضى من الوقت منذ الصلاة السابقة وعلامة الشمس حيث «الآن». سطحٌ مسطّح
    /// بحدٍّ شعري، بلا صبغة ولا حلقة.
    private func prayerCard(_ upcoming: (prayer: Prayer, date: Date), due: Bool) -> some View {
        let p = due ? 1 : prayerArc
        let time = PrayerView.time(upcoming.date, in: store.placeTimeZone)
        let remaining = due ? PrayerView.elapsedText(since: upcoming.date, now: now) : countdown(to: upcoming.date)
        let title = due ? loc("حان وقت %1$@", upcoming.prayer.title) : upcoming.prayer.title
        return AtharCard(padding: Theme.Space.lg, elevation: .e0) {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                HStack(alignment: .center, spacing: Theme.Space.md) {
                    // رقاقة الصلاة بلون اليوم في الطرف القائد، كبطاقتَي الجمعة والمناسبة.
                    IconChip(icon: upcoming.prayer.icon, tint: dayTint, size: .lg)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(Theme.display(24, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(store.placeName)
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkFaint)
                            .lineLimit(1)
                    }
                    Spacer(minLength: Theme.Space.sm)
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(verbatim: time)
                            .font(Theme.display(20, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .monospacedDigit()
                        Text(remaining)
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .monospacedDigit()
                    }
                }
                PrayerInkLine(progress: p, ink: Theme.mark, track: Theme.hairline, paper: Theme.surface)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("%1$@، %2$@، %3$@", title, time, remaining))
        .accessibilityHint(loc("يفتح مواقيت الصلاة"))
    }

    // MARK: الإذاعة

    /// بطاقة الإذاعة: طرفها القائد يفتح القسم (تبويبًا إن كان في الشريط، وإلا دُفع في المكدّس
    /// كبطاقة الصلاة)، وزرّها الطرفي يشغّل ويوقف من غير مغادرة «اليوم». مراقبة المشغّل محصورة
    /// في البطاقة نفسها كي لا تُعاد «اليوم» كلها مع كل تغيّر في حالة البثّ.
    private var radioStrip: some View {
        HomeRadioCard(tint: Theme.accent(for: "sea"), live: Theme.danger,
                      inBar: store.visibleTabs.contains(.radio)) { onOpenTab(.radio) }
    }

    private func countdown(to date: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now)))
        let h = seconds / 3600, m = (seconds % 3600) / 60
        return h > 0 ? loc("بعد %1$@ س %2$@ د", h.counterText, m.counterText) : loc("بعد %1$@ د", m.counterText)
    }

    // MARK: Stats

    /// الإحصاءات تُفتح إلى صفحتها كاملة.
    private var statsRow: some View {
        VStack(spacing: 12) {
            NavigationLink { StatsView() } label: {
                HStack(spacing: 12) {
                    statTile(value: store.displayStreak.counterText,
                             label: loc("statStreak"),
                             icon: "flame.fill", tint: Theme.accent(for: "dawn"))
                    statTile(value: store.totalDhikrCount.counterText,
                             label: loc("statTotal"),
                             icon: "infinity", tint: Theme.accent(for: "calm"))
                }
            }
            .pressable()
            .accessibilityHint(loc("يفتح الإحصاءات"))

            // تسبيح اليوم: خيطٌ رفيع بطول الهدف تحت البلاطتين، يفتح إحصاء التسبيح.
            NavigationLink { TasbihStatsView() } label: {
                AtharCard(padding: 14, elevation: .e0) {
                    TasbihDayChart(compact: true, framed: false)
                }
            }
            .pressable()
            .accessibilityHint(loc("يفتح إحصاء التسبيح"))
        }
    }

    private func statTile(value: String, label: String, icon: String, tint: Color) -> some View {
        // الرقمُ هو الخبر فيُكتب بالحبر الداكن، ورقاقةُ رمزه ملوّنة والوصف باهت بجوارها.
        AtharCard(padding: 14, elevation: .e0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    IconChip(icon: icon, tint: tint, size: .sm)
                    Text(label)
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }

                Text(value)
                    .font(Theme.display(30, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
    }

    // MARK: Suggestion

    private func suggestionCard(_ category: DhikrCategory) -> some View {
        let done = store.completedToday.contains(category.id)
        return NavigationLink {
            DhikrSessionView(category: category)
        } label: {
            AtharCard(padding: 18, elevation: .e0) {
                VStack(alignment: .leading, spacing: 12) {
                    // الشارة وحدها في الصفّ العلوي — سهم «arrow.forward» الذي كان يطفو
                    // في زاويتها استُبدل بسهم صغير في طرف صفّ العنوان كبقيّة بطاقات التنقّل.
                    HStack {
                        // الحال نقطةُ حبرٍ وكلمة — لا كبسولةٌ مصبوغة: مُصمتةٌ لما أُتمّ،
                        // وحلقةٌ بقلبٍ لما حان وقته الآن.
                        HStack(spacing: 6) {
                            InkDot(state: done ? .inked : .current, size: 9)
                            Text(done ? loc("أتممتها اليوم") : loc("وقتها الآن"))
                                .font(Theme.display(12, weight: .semibold))
                                .foregroundStyle(Theme.inkSoft)
                        }
                    }

                    HStack(alignment: .center, spacing: 14) {
                        // الرقاقة في الطرف البادئ كسائر بطاقات التطبيق (بطاقة الصلاة، البلاطات،
                        // صدقة اليوم)، فلا تقفز الأيقونة من حافة إلى أخرى أثناء التمرير.
                        IconChip(icon: category.icon, tint: Theme.accent(for: category.accent), size: .lg)

                        Text(category.title)
                            .font(Theme.display(23, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.forward")
                            .font(.system(size: Theme.scaled(12), weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            }
        }
        .pressable()
    }

    // MARK: Quick grid

    /// الأقسام التي لا يسعها الشريط السفلي (خمسة فقط) — تبقى في متناول اليد هنا.
    @ViewBuilder
    private var moreSections: some View {
        // أربع بلاطات فقط — وتمام الأقسام في شاشة «الأقسام» من الرأس. تُختار بأولويّة
        // `AppTab.suggested`، ويُترك منها ما له بطاقةٌ ظاهرة هنا الآن.
        let off = AppTab.moreSections(visibleTabs: store.visibleTabs, shownCards: shownCards)
        if !off.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                // رأسٌ بحجم رؤوس «اليوم» كلها (`SectionHeader`) لا برأس العائلة الصغير في «الأقسام»
                // (`InkGroupTitle`): هنا هو عنوان بطاقةٍ بين بطاقات، وهناك عنوانُ فصلٍ في فهرس.
                NavigationLink { SectionsView(onOpenTab: onOpenTab) } label: {
                    SectionHeader(title: loc("أقسام أخرى"))
                }
                .buttonStyle(.plain)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12, alignment: .top),
                                    GridItem(.flexible(), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(off) { tab in
                        NavigationLink { SectionDestination(tab: tab) } label: {
                            SectionTile(tab: tab, tint: Theme.accent(for: tab.accentKey))
                        }
                        .pressable()
                    }
                }
                .id(themeKey)    // الشبكة الكسولة تخبّئ بلاطاتها؛ المفتاح يعيد بناءها مع الثيم
            }
        }
    }

    /// البطاقات المرسومة فعلًا الآن: الجمعة ورمضان في المخزون طوال السنة، ولا تظهران
    /// إلا في يومهما — فلا يُترك قسمُهما من «أقسام أخرى» في غير أوانهما.
    private var shownCards: [HomeCard] {
        store.homeCards.filter { card in
            switch card {
            case .friday:  return Calendar.current.component(.weekday, from: now) == 6
            case .ramadan: return store.isRamadanDay(now)
            // شريط الصلاة لا يُرسم حيث لا تُحسب مواقيت (نهار قطبيّ أو ليله): فيبقى قسمها بين البلاطات.
            case .prayer:  return (athanNow ?? upcomingPrayer) != nil
            default:       return true
            }
        }
    }

    /// يتبدّل مع الطابع وتوحيد الأيقونات — لإعادة بناء الشبكات الكسولة التي لا
    /// تُعاد صبغتها وإن مُرِّر لها اللون قيمةً (ظهر ذلك في لقطة إبراهيم).
    private var themeKey: String { "\(store.effectiveTheme.rawValue)-\(store.unifyIcons)" }

    private var quickGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            // «الكل» يبدّل إلى تبويب الأذكار إن كان في الشريط، وإلا دُفع القسم هنا كرأس «أقسام أخرى».
            if store.visibleTabs.contains(.adhkar) {
                SectionHeader(title: loc("startNow")) { onOpenTab(.adhkar) }
            } else {
                NavigationLink { SectionDestination(tab: .adhkar) } label: {
                    SectionHeader(title: loc("startNow"))
                }
                .buttonStyle(.plain)
            }
            // عمودان دائمًا لا ثلاثة على اللوح: هذه الشبكة داخل بطاقةٍ من بطاقات
            // «اليوم»، وعلى الشاشة العريضة تصير البطاقاتُ عمودين — فثلاثُ بلاطاتٍ
            // في نصف لوحٍ تضيق حتى يُقطَّع اسمُ الذكر.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                ForEach(AdhkarLibrary.categories.prefix(6)) { category in
                    NavigationLink {
                        DhikrSessionView(category: category)
                    } label: {
                        CategoryTile(category: category,
                                     completed: store.completedToday.contains(category.id),
                                     tint: Theme.accent(for: category.accent))
                    }
                    .pressable()
                }
            }
            .id(themeKey)
        }
    }

    /// «اختيار أثر» للعطاء: البطاقة نفسها هنا وفي «الجمعة» — نسخةٌ واحدة، فلا يفترق
    /// اختيار اليوم ولا شعار المنصة في موضعٍ دون موضع.
    private var sadaqahCard: some View { GivingPickCard() }

    /// «فيه تحديث»: من أطفأ التحديث التلقائي يبقى على نسخته أشهرًا، فتُصلَح العلّة
    /// ولا تصل إليه. تُقال له هنا — بطاقةٌ تُؤجَّل ثلاثةَ أيامٍ بـ«لاحقًا» ثم تعود حتى
    /// يُحدِّث، لا جدارٌ يمنعه.
    @ViewBuilder
    private var updateBanner: some View {
        if let v = updates.available, !updates.dismissed {
            AtharCard(padding: 14, elevation: .e0) {
                HStack(spacing: 12) {
                    IconChip(icon: "arrow.down.circle.fill", size: .lg)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc("يوجد تحديث جديد لأثر"))
                            .font(Theme.display(15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(loc("الإصدار %1$@", v))
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    VStack(spacing: 6) {
                        Button(loc("حدّث")) {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            UIApplication.shared.open(SettingsView.appStoreURL)
                        }
                        .font(Theme.display(13, weight: .semibold))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(Theme.mark))
                        .buttonStyle(.plain)
                        Button(loc("لاحقًا")) { withAnimation(Motion.smooth) { updates.dismiss() } }
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkFaint)
                            .buttonStyle(.plain)
                    }
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private static let footerRef = AyahRef(surah: 2, ayah: 152)

    /// النسخ: أوّل كلمتين من نصّ التطبيق — لقارئ الشاشة، وللعرض حين يُختار النسخ.
    private var footerPlain: String {
        Quran.text(Self.footerRef).map {
            $0.split(separator: " ").prefix(2).joined(separator: " ")
        } ?? ""
    }

    @ViewBuilder
    private var footerNote: some View {
        // النصّ يُحلّ من quran.json بمعرّفه: كان مكتوبًا بالرسم الإملائي فيختلف
        // حرفُه عن الآية نفسها في المصحف (٢:١٥٢) داخل التطبيق الواحد.
        // وبلا قوسين مزخرفين: خطّ Noto Naskh المضمَّن لا يحوي ﴿ ﴾ فتُرسمان نقطتين
        // مشوّهتين في ذيل الشاشة — والقاعدة نفسها في ورقة التفسير.
        AyahFlourish(rule: Theme.inkFaint.opacity(0.5),
                     glyphSize: store.ayahFont == .uthmani ? 16 * AyahTypography.uthmaniScale : 16) {
            if store.ayahFont == .uthmani,
               let words = AyahTypography.uthmaniPrefix(Self.footerRef, words: 2) {
                Text(words)
                    .font(.custom(AyahTypography.uthmaniFontName,
                                  size: 16 * AyahTypography.uthmaniScale, relativeTo: .body))
            } else {
                Text(footerPlain)
                    .font(Theme.dhikrFont(size: 16))
            }
        }
        .foregroundStyle(Theme.inkFaint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(footerPlain)
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}

// MARK: - حلية الآية

/// آيةٌ قصيرة بين خطّين دقيقين عن يمينها ويسارها: «——  الآية  ——». مسطّحة، والخطّان
/// متساويان (٢٠–٧٠ نقطة) على مستوى جسم الحروف لا منتصف إطار السطر: خطّ المجمع عالي
/// الصعود فمنتصف إطاره فوق الحروف بنقطتين تقريبًا. القياس من الخطّ نفسه (CoreText):
/// منتصف هيكل الحروف بلا تشكيل نحو ٠٫١٧ من حجم الخطّ فوق خطّ القاعدة، في المجمع
/// والنسخ معًا. اللون قيمةٌ من الأب ليُعاد رسمه مع تبديل الطابع. تُشترك بين ذيل
/// «اليوم» وخاتمة «الإعدادات».
struct AyahFlourish<Content: View>: View {
    var rule: Color
    @ScaledMetric private var lift: CGFloat
    private let content: Content

    /// `glyphSize`: حجم خطّ النصّ قبل تكبير «حجم النص» (يكبر الرفع معه كما يكبر النصّ).
    init(rule: Color, glyphSize: CGFloat, @ViewBuilder content: () -> Content) {
        self.rule = rule
        _lift = ScaledMetric(wrappedValue: glyphSize * 0.17, relativeTo: .body)
        self.content = content()
    }

    private var line: some View {
        Rectangle()
            .fill(rule)
            .frame(minWidth: 20, maxWidth: 70)
            .frame(height: 0.75)
            // منتصف الخطّ على ارتفاع `lift` فوق قاعدة السطر الأوّل.
            .alignmentGuide(.firstTextBaseline) { d in d.height / 2 + lift }
            .accessibilityHidden(true)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            line
            content
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            line
        }
        .frame(maxWidth: 360)
    }
}

// MARK: - بطاقة الإذاعة

/// تراقب RadioPlayer وحدها؛ الألوان تُمرَّر قيمةً من الأب لتُعاد صبغتها مع تبديل الطابع.
private struct HomeRadioCard: View {
    @EnvironmentObject private var store: AtharStore
    @ObservedObject private var radio = RadioPlayer.shared
    var tint: Color
    var live: Color
    /// التبويب في الشريط السفلي؟ عندها تُبدَّل التبويبات بدل دفع نسخة ثانية من القسم.
    var inBar: Bool
    var onOpenTab: () -> Void

    private let source: LiveSource = .radio
    private var isThisSource: Bool { radio.source?.id == source.id }
    private var playing: Bool { isThisSource && radio.isPlaying }

    /// سطر الحالة تحت العنوان — من المشغّل نفسه، ولا سطر قبل التشغيل.
    private var statusText: String? {
        if isThisSource, radio.error != nil { return loc("تعذّر الاتصال") }
        if isThisSource, radio.isBuffering { return loc("جارٍ الاتصال…") }
        if playing { return loc("يُبثّ الآن") }
        if isThisSource { return loc("متوقّف") }   // محمَّلة لكن موقوفة — بلفظ RadioView نفسه
        return nil
    }

    var body: some View {
        AtharCard(padding: 14, elevation: .e0) {
            HStack(spacing: 12) {
                if inBar {
                    Button(action: onOpenTab) { front }.pressable()
                } else {
                    NavigationLink { SectionDestination(tab: .radio) } label: { front }.pressable()
                }
                toggleButton
            }
        }
        .animation(Motion.snappy, value: playing)
    }

    private var front: some View {
        HStack(spacing: 12) {
            IconChip(icon: "radio.fill", tint: tint, size: .lg)
            VStack(alignment: .leading, spacing: 4) {
                Text(loc("إذاعة القرآن"))
                    .font(Theme.display(17, weight: .bold))
                    .foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    RadioLivePill(color: live)
                    if let statusText {
                        Text(statusText)
                            .font(Theme.display(11))
                            .foregroundStyle(playing ? Theme.inkSoft : Theme.inkFaint)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }

    /// تشغيل/إيقاف من البطاقة مباشرة — نظير الزرّ الكبير في شاشة الإذاعة، مصغّرًا.
    private var toggleButton: some View {
        Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            if playing { radio.pause() } else if isThisSource { radio.resume() } else { radio.play(source) }
        } label: {
            ZStack {
                // زرّ العلامة: حلقةٌ بلون العلامة على الورق، وقرصٌ مُصمتٌ بلونها وهو يُبثّ.
                if playing {
                    Circle().fill(Theme.mark)
                } else {
                    Circle().strokeBorder(Theme.mark, lineWidth: 1.25)
                }
                if isThisSource, radio.isBuffering {
                    ProgressView().controlSize(.small).tint(playing ? Theme.onAccent : Theme.mark)
                } else {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .font(.system(size: Theme.scaled(16), weight: .semibold))
                        .foregroundStyle(playing ? Theme.onAccent : Theme.mark)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .frame(width: 46, height: 46)
        }
        .pressable()
        .accessibilityLabel(playing ? loc("إيقاف مؤقّت") : loc("تشغيل"))
    }
}

// MARK: - Tile

struct CategoryTile: View {
    let category: DhikrCategory
    var completed: Bool = false
    /// اللون يُمرَّر قيمةً من الأب لا يُقرأ ساكنًا، ليُعاد رسم البلاطة فور تبديل الطابع
    /// (وإلا حسبتها SwiftUI متساوية القيمة وأبقتها بلونها القديم).
    var tint: Color

    var body: some View {
        return AtharCard(padding: 14, elevation: .e0) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                HStack {
                    IconChip(icon: category.icon, tint: tint, size: .lg)
                    Spacer()
                    if completed {
                        // تمّ: نقطةٌ مُصمتة بلون العلامة كسائر حالات الإتمام.
                        InkDot(state: .inked, size: 9)
                            .accessibilityLabel(loc("أتممتها اليوم"))
                    }
                }
                Text(category.title)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(itemsLabel(category.items.count))
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// تمييز العدد في العربية: جمع مجرور من ٣ إلى ١٠، ومفرد منصوب منوّن فيما فوقها.
    private func itemsLabel(_ n: Int) -> String {
        switch n {
        case 1:      return "ذكر واحد"
        case 2:      return "ذكران"
        case 3...10: return "\(n.counterText) أذكار"
        default:     return "\(n.counterText) ذكرًا"
        }
    }
}

/// خطّ الوقت في بطاقة الصلاة: ما مضى منذ الصلاة السابقة مُحبَّر وما بقي باهت، وعلامة
/// الشمس حيث «الآن». يبدأ من أوّل السطر (اليمين). الألوان قيمٌ من الأب: لو قُرئت
/// ساكنةً هنا لتخطّت SwiftUI الجسم (المدخل الوحيد `progress`) فبقي الخطّ بلون الطابع السابق.
private struct PrayerInkLine: View {
    var progress: Double
    var ink: Color
    var track: Color
    var paper: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let f = min(1, max(0, progress))
        let s: CGFloat = 12
        ZStack {
            InkStroke(progress: f, weight: 1.5, ink: ink, paper: track)
            GeometryReader { g in
                InkSunMark(size: s, ink: ink, paper: paper)
                    .padding(.leading, max(0, min(g.size.width - s, g.size.width * f - s / 2)))
                    .frame(width: g.size.width, height: g.size.height, alignment: .leading)
                    .animation(reduceMotion ? nil : Motion.smooth, value: f)
            }
        }
        .frame(height: s)
        .accessibilityHidden(true)
    }
}
