import SwiftUI
import CoreLocation

struct QiblaView: View {
    /// true حين تكون تبويبًا في الشريط السفلي (لا تُخفيه)،
    /// false حين تُفتح مدفوعة من شاشة الصلاة (تُخفي الشريط وتُظهر زر الرجوع).
    var isRootTab = false

    @EnvironmentObject private var store: AtharStore
    @StateObject private var compass = HeadingProvider()
    @State private var didAlignHaptic = false

    /// آخر ما أُعلن للقارئ الصوتي: شريحة العشر درجات وجهتها، أو الانطباق. لا يُعلن
    /// إلا عند عبور شريحة أو بلوغ القبلة، وبمهلة بين الإعلانين، فلا تتدفّق الإعلانات مع كل قراءة.
    @State private var spokenBucket: Int?
    @State private var lastSpokenAt: Date = .distantPast

    /// زوايا العرض بعد فكّ الالتفاف: قراءة البوصلة تقفز من ٣٥٩° إلى ٠°، ولو حرّكنا
    /// الرسم على الزاوية الخام لدار القرص والسهم دورة كاملة عكسية عند كل مرور بالشمال.
    /// تبقى nil قبل أول قراءة، فيتبع العرض الزاوية الخام — وجهاز بلا بوصلة يبقى سهمه على زاوية القبلة.
    @State private var shownArrow: Double?
    @State private var shownDial: Double?

    /// منتقي الموقع: يُنشأ عند أول فتح فقط، فشاشة القبلة لا تحتاج خدمات الموقع قبل ذلك.
    @State private var location: LocationProvider?
    @State private var showCityPicker = false

    @Environment(\.scenePhase) private var scenePhase

    /// هل الشاشة ظاهرة الآن؟ تُقرأ عند عودة التطبيق إلى الواجهة، فلا نعيد البوصلة لتبويبٍ
    /// مطويّ: onDisappear لا يُسقط المعدِّلات، فتبويب القبلة غير المختار يبقى يتلقّى تغيّر المشهد.
    @State private var isShown = false

    /// حروف الجهات الأربع على القرص — الشمال (ش) أبرزها والبقية مُلمَّحة.
    private let cardinalMarks: [QiblaCardinal] = [
        .init(letter: "ش", angle: 0),
        .init(letter: "ق", angle: 90),
        .init(letter: "ج", angle: 180),
        .init(letter: "غ", angle: 270),
    ]

    private var qiblaBearing: Double? { Qibla.bearing(from: store.coordinate) }
    private var distanceKm: Double { Qibla.distanceKm(from: store.coordinate) }
    private var atKaaba: Bool { Qibla.isAtKaaba(store.coordinate) }

    /// زاوية سهم القبلة على الشاشة: اتجاه القبلة ناقص اتجاه الجهاز.
    private var arrowAngle: Double {
        guard let q = qiblaBearing else { return 0 }
        guard let h = compass.heading else { return q }
        return q - h
    }

    /// الفرق بين ما يشير إليه الجهاز والقبلة، ٠ إلى ١٨٠.
    private var offBy: Double? {
        guard let q = qiblaBearing, let h = compass.heading else { return nil }
        var d = abs(q - h).truncatingRemainder(dividingBy: 360)
        if d > 180 { d = 360 - d }
        return d
    }

    private var isAligned: Bool { (offBy ?? 999) <= 4 }

    /// هل تقع علامة القبلة قرب جهةٍ على القرص؟ كلتاهما تدوران معه، فالفرق بينهما
    /// اتجاه القبلة ناقص زاوية الجهة — لا يتغيّر باتجاه الجهاز.
    private func qiblaNear(_ angle: Double) -> Bool {
        guard let q = qiblaBearing else { return false }
        var d = abs(q - angle).truncatingRemainder(dividingBy: 360)
        if d > 180 { d = 360 - d }
        return d <= 14
    }

    /// أقرب زاوية مكافئة للهدف انطلاقًا من الزاوية الحالية (الفرق ضمن ±١٨٠°)،
    /// حتى يسلك الدوران الطريق الأقصر بدل الالتفاف الكامل.
    private static func unwound(_ current: Double, toward target: Double) -> Double {
        var d = (target - current).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 } else if d < -180 { d += 360 }
        return current + d
    }

    /// ما يُرسم فعلًا: الزاوية المفكوكة إن وُجدت، وإلا الزاوية الخام.
    private var arrowRotation: Double { shownArrow ?? arrowAngle }
    private var dialRotation: Double { shownDial ?? -(compass.heading ?? 0) }

    var body: some View {
        ZStack {
            AtharBackground()
            ScrollView {
                VStack(spacing: 22) {
                    // القبلةُ تتبع المكان: من فارق مدينتَه يُعرض عليه تحديثُها هنا أيضًا.
                    PlaceMoveBanner()
                    if atKaaba {
                        atKaabaCard
                    } else if qiblaBearing == nil {
                        unavailableCard
                    } else {
                        dial
                        readout
                        if compass.isAvailable, compass.needsCalibration { calibrationNote }
                        if !compass.isAvailable { noCompassNote }
                        if compass.isAvailable, !compass.usesTrueNorth, compass.heading != nil {
                            magneticNote
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 30)
                .readableWidth(520)
            }
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("القبلة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
        .onAppear { isShown = true; compass.start() }
        .onDisappear { isShown = false; compass.stop() }
        // قفل الشاشة أو الانتقال إلى تطبيق آخر لا يُطلق onDisappear، فكانت البوصلة (وسهم الموقع
        // في شريط الحالة) تبقى تعمل ما دام التطبيق حيًّا في الخلفية. نوقفها عند دخول الخلفية
        // — لا عند الخمول العابر (.inactive): مركز التحكّم، أو تنبيه إذن الموقع من منتقي المدينة،
        // أو شاشة معايرة البوصلة نفسها، فإيقافها هناك يغلق المعايرة ويعيد فتحها رفرفةً —
        // ونعيدها عند العودة إن كانت الشاشة ما زالت ظاهرة.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                compass.stop()
            } else if phase == .active, isShown {
                compass.start()
            }
        }
        .onChange(of: offBy) { _, off in
            guard let off else { return }
            // اهتزازة واحدة عند الانطباق (≤٤°)، ولا تعود إلا بعد ابتعاد حقيقي (>١٢°).
            // نراقب الزاوية لا الحالة، لأن اهتزاز اليد حول الحدّ يقلب الحالة كل ثانية مرارًا.
            if off <= 4, !didAlignHaptic {
                Haptics.done(enabled: store.hapticsEnabled)
                didAlignHaptic = true
            } else if off > 12 {
                didAlignHaptic = false
            }
            announceDirection(off)
        }
        .onChange(of: arrowAngle) { old, new in
            shownArrow = Self.unwound(shownArrow ?? old, toward: new)
        }
        .onChange(of: compass.heading) { old, new in
            shownDial = Self.unwound(shownDial ?? -(old ?? 0), toward: -(new ?? 0))
        }
        .sheet(isPresented: $showCityPicker) {
            if let location {
                LocationPickerView(location: location)
                    .atharSheetChrome()
            }
        }
    }

    /// يفتح منتقي الموقع، ويُنشئ مزوّد الموقع عند أول مرة.
    private func openCityPicker() {
        if location == nil { location = LocationProvider(store: store) }
        showCityPicker = true
    }

    // MARK: البوصلة

    // ملاحظة: حركة البوصلة تتبع قراءة الحسّاس المستمرة لا حدثًا، فمدتها
    // قصيرة ثابتة (٠٫٢٥ث) لتلاحق الدوران بسلاسة دون أن تتخلّف عن اليد.
    private var dial: some View {
        ZStack {
            // وجه البوصلة بلغة الحبر: ورقٌ مسطّح بحدٍّ شعري، وحلقةٌ شعرية ثانية في موضع
            // الإطار القديم تحفظ للتدريج والحروف مواضعها — بلا بريقٍ ولا تدرّجٍ ولا ظلّ.
            Circle()
                .fill(Theme.surface)
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 0.5).padding(14))

            // علامة مائية: نجمة ثمانية بخطٍّ شعري في القلب خلف السهم
            EightPointStar(innerRatio: 0.68)
                .stroke(Theme.hairline, lineWidth: 0.75)
                .frame(width: 148, height: 148)

            // تدريج كل ١٥ درجة، يدور مع الجهاز
            ForEach(0..<24, id: \.self) { i in
                let major = i % 6 == 0
                Capsule()
                    .fill(major ? Theme.inkSoft : Theme.hairline)
                    .frame(width: major ? 2.5 : 1.5, height: major ? 14 : 8)
                    .offset(y: -128)
                    .rotationEffect(.degrees(Double(i) * 15))
            }
            .rotationEffect(.degrees(dialRotation))
            .animation(.smooth(duration: 0.25), value: dialRotation)

            // حروف الجهات الأربع: مواضعها تدور مع الجهاز — الشمال أبرزها والبقية مُلمَّحة.
            // الحرف نفسه يُدار عكس دوران موضعه والقرص فيبقى قائمًا؛ وإلا قُرئت «ج»
            // المقلوبة «2»، ورقدت «ق» و«غ» على جنبيهما بلا معنى.
            // موضعها داخل التدريج (−١٠٨): على −١٥٢ كانت فوق الإطار الذهبي (١٣٦–١٥٠) فيقصّها،
            // والتدريج الأكبر يبدأ من ١٢١ فيبقى بينهما فسحة. ويخفت الحرف إن قاربته القبلة
            // (≤١٤°) فلا تعلو الماسةُ وطرفُ السهم حرفًا مقروءًا.
            ForEach(cardinalMarks) { mark in
                Text(mark.letter)
                    .font(Theme.display(mark.angle == 0 ? 13 : 12, weight: mark.angle == 0 ? .bold : .semibold))
                    .foregroundStyle(Theme.inkSoft.opacity(mark.angle == 0 ? 1 : 0.55))
                    .opacity(qiblaNear(mark.angle) ? 0.25 : 1)
                    .rotationEffect(.degrees(-(mark.angle + dialRotation)))   // يبقي الحرف قائمًا
                    .offset(y: -108)
                    .rotationEffect(.degrees(mark.angle))
            }
            .rotationEffect(.degrees(dialRotation))
            .animation(.smooth(duration: 0.25), value: dialRotation)

            // علامة القبلة الثابتة على الإطار — ماسةٌ بلون العلامة (لون الطابع) عند زاوية القبلة، تدور مع القرص
            Image(systemName: "diamond.fill")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Theme.mark)
                .offset(y: -142)
                .rotationEffect(.degrees(arrowRotation))
                .animation(.smooth(duration: 0.25), value: arrowRotation)

            // سهم القبلة — أكبر عنصر في الشاشة: مصمتٌ بلون العلامة، بلا ظلٍّ ولا توهّج.
            // قبل الانطباق أخفّ قليلًا، وعنده يكتمل لونُه.
            // يُركَّب فوق سهمٍ بلون الورق ويُجمَع طبقةً واحدة: الخفّة لونٌ مصمت لا شفافية،
            // فلا تظهر النجمة ولا الحلقة الشعرية من خلال رأس السهم.
            ZStack {
                QiblaArrow().fill(Theme.surface)
                QiblaArrow().fill(Theme.mark.opacity(isAligned ? 1 : 0.85))
            }
                .compositingGroup()
                .frame(width: 46, height: 128)
                .offset(y: -46)
                .rotationEffect(.degrees(arrowRotation))
                .animation(.smooth(duration: 0.25), value: arrowRotation)
                .animation(.smooth(duration: 0.2), value: isAligned)

            // القلب: الكعبة — حلقةٌ شعرية على الورق، تصير حلقةَ حبرٍ عند الانطباق،
            // وحبرٌ ينتشر في الورق مرّةً واحدة احتفاءً (InkSoak) ثم يجفّ.
            ZStack {
                // يُركَّب الانتشار فتُشغَّل حركته عند الظهور، فلو رُبط بـ isAligned الخام
                // لأعاد الانتشار مع كل ذبذبة حسّاس حول الحدّ. نربطه بالعلَم ذي التخلّف
                // (ينطبق عند ≤٤° ولا يعود إلا فوق ١٢°) فيحتفي مرّة واحدة لكل اقتراب.
                // ومع «تقليل الحركة» يرسم InkSoak أثره الأخير ساكنًا.
                if didAlignHaptic {
                    InkSoak(tint: Theme.mark, mark: 0, ring: 0, spread: 104)
                        .frame(width: 104, height: 104)
                        .allowsHitTesting(false)
                }
                Circle()
                    .fill(Theme.surface)
                    .frame(width: 64, height: 64)
                    .overlay(Circle().strokeBorder(isAligned ? Theme.mark : Theme.hairline,
                                                   lineWidth: isAligned ? 1.5 : 1))
                    .overlay(
                        Image(systemName: "cube")
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(isAligned ? Theme.mark : Theme.inkSoft)
                    )
                    .animation(.smooth(duration: 0.25), value: isAligned)
            }
        }
        // البوصلة شكل هندسي لا نص: بيئة RTL تعكس دوراتها أفقيًا فيشير السهم
        // إلى (٣٦٠ − الزاوية). نثبّتها على اتجاه تخطيط ثابت.
        .environment(\.layoutDirection, .leftToRight)
        // للقارئ الصوتي القرص عنصر واحد ناطق بحاله؛ وإلا قرأ حروف الجهات والماسة
        // والمكعّب واحدًا واحدًا بلا أيّ توجيه.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("بوصلة القبلة"))
        .accessibilityValue(dialAccessibilityValue)
        .accessibilityAddTraits(.updatesFrequently)
        .frame(width: 300, height: 300)
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    /// ما يُنطق عن القرص: الاتجاه الحيّ أولًا، ثم زاوية القبلة من الشمال الحقيقي.
    /// القراءة المرئية تحته مخفيّة عن القارئ الصوتي لأنها مجموعة هنا في عنصر واحد.
    private var dialAccessibilityValue: String {
        guard let q = qiblaBearing else { return "" }
        let bearing = loc("%1$@° من الشمال الحقيقي نحو %2$@",
                          String(Int(q.rounded())), Qibla.compassName(for: q))
        if let off = offBy { return directionPhrase(off) + "، " + bearing }
        return bearing
    }

    /// «القبلة على يمينك بـ20 درجة» أو «أنت متجه إلى القبلة».
    private func directionPhrase(_ off: Double) -> String {
        if off <= 4 { return loc("أنت متجه إلى القبلة") }
        let deg = String(Int(off.rounded()))
        return turnDirection == .right
            ? loc("القبلة على يمينك بـ%1$@ درجة", deg)
            : loc("القبلة على يسارك بـ%1$@ درجة", deg)
    }

    /// يُعلن الاتجاه للقارئ الصوتي عند الانطباق أو عبور شريحة عشر درجات (مع جهتها)،
    /// وبمهلة ثانية ونصف بين الإعلانين، إلا الانطباق فيُعلن فورًا.
    private func announceDirection(_ off: Double) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        // الانطباق شريحة خاصة (٠)، وما سواه ١… مضروبًا في جهة الدوران.
        let bucket: Int
        if off <= 4 {
            bucket = 0
        } else {
            let b = max(1, Int(off / 10) + 1)
            bucket = turnDirection == .right ? b : -b
        }
        guard bucket != spokenBucket else { return }
        let now = Date()
        if bucket != 0, now.timeIntervalSince(lastSpokenAt) < 1.5 { return }
        spokenBucket = bucket
        lastSpokenAt = now
        AccessibilityNotification.Announcement(directionPhrase(off)).post()
    }

    /// «أدِر الجهاز 37° يمينًا» — نصّ واحد للقراءة المرئية ولقيمة القرص الصوتية.
    private func turnInstruction(_ off: Double) -> String {
        Digits.string(String(format: loc("أدِر الجهاز %.0f° %@"), off,
               turnDirection == .right ? loc("يمينًا") : loc("يسارًا")))
    }

    // MARK: القراءة

    private var readout: some View {
        VStack(spacing: 10) {
            if let q = qiblaBearing {
                Text(verbatim: Digits.string(String(format: "%.0f°", q)))
                    .font(.system(size: Theme.scaled(44, cap: 1.35), weight: .bold, design: Digits.design))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                    .accessibilityHidden(true)

                // الزاوية محسوبة من الشمال الحقيقي دائمًا، فلا تُقرن بحالة البوصلة؛
                // تحفّظ الشمال المغناطيسي له بطاقته أدناه. و«نحو» تجعلها اتجاهًا لا موضعًا.
                Text(loc("من الشمال الحقيقي نحو %1$@", Qibla.compassName(for: q)))
                    .font(Theme.display(13))
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityHidden(true)
            }

            if isAligned {
                // الحال بلون العلامة: نقطةٌ مُصمتة وكلمة، في حدٍّ بلونها على صبغةٍ خفيفة منه
                // — كالرقاقة المختارة (InkChip).
                HStack(spacing: 7) {
                    InkDot(state: .inked, size: 8, ink: Theme.mark)
                    Text(loc("أنت تواجه القبلة"))
                }
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.mark)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Capsule().fill(Theme.chipFill(Theme.mark)))
                    .overlay(Capsule().strokeBorder(Theme.mark, lineWidth: 1.25))
                    // يُنطق في قيمة القرص؛ إخفاؤه هنا يُبقي الاتجاه في عنصر واحد.
                    .accessibilityHidden(true)
                    .transition(.scale.combined(with: .opacity))
            } else if let off = offBy {
                Text(turnInstruction(off))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                    .monospacedDigit()
                    // التعليمة نفسها تُنطق في قيمة القرص بصيغة «القبلة على يمينك…».
                    .accessibilityHidden(true)
            }

            // رقاقة الموقع/المسافة — بنفس نبرة رقاقات الصلاة، تربط الشاشتين معًا.
            // وهي زرّ يفتح منتقي الموقع، فالاتجاه كلّه مبنيّ على هذا الموقع ولا بدّ من طريق لتغييره.
            Button { openCityPicker() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "location.fill")
                        .font(.system(size: Theme.scaled(10), weight: .regular))
                        .foregroundStyle(Theme.mark)
                    Text(store.placeName)
                    Text("·")
                    Text(distanceText)
                    Image(systemName: "chevron.down")
                        .font(.system(size: Theme.scaled(9), weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Capsule().fill(Theme.surface))
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.75))
                // الكبسولة ٢٨ نقطة فقط؛ نوسّع منطقة اللمس لا الشكل حتى ٤٤ نقطة.
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // وسم الزرّ يحجب نصوص أبنائه، فنعيد المسافة داخله — وهي نصف فائدة الرقاقة
            // ولا تُذكر في مكان آخر من الشاشة.
            .accessibilityLabel(loc("الموقع: %1$@، %2$@", store.placeName, distanceText))
            .accessibilityHint(loc("لتغيير الموقع"))
        }
        .animation(.smooth(duration: 0.2), value: isAligned)
    }

    private enum Turn { case left, right }
    private var turnDirection: Turn {
        guard let q = qiblaBearing, let h = compass.heading else { return .right }
        let diff = (q - h + 360).truncatingRemainder(dividingBy: 360)
        return diff <= 180 ? .right : .left
    }

    private var distanceText: String {
        let km = distanceKm
        if km < 1 { return Digits.string(String(format: "%.0f م إلى الكعبة", km * 1000)) }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return Digits.string("\(f.string(from: NSNumber(value: km)) ?? "\(Int(km))") كم إلى الكعبة")
    }

    // MARK: حالات خاصة

    private var atKaabaCard: some View {
        AtharCard(padding: 24, elevation: .e0) {
            VStack(spacing: 12) {
                IconChip(icon: "cube", size: .lg)
                Text(loc("أنت عند الكعبة"))
                    .font(Theme.display(22, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var unavailableCard: some View {
        AtharCard(padding: 22, elevation: .e0) {
            Text(loc("تعذّر تحديد اتجاه القبلة لهذا الموقع."))
                .font(Theme.display(15))
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity)
        }
    }

    /// بطاقة ملاحظة بنسيج بطاقة الملاحظة في شاشة الصلاة نفسه: رقاقةٌ ملوّنة،
    /// ورقٌ مسطّح بحدٍّ شعري ونصف قطر الطابع.
    private func note(_ icon: String, _ text: String, tint: Color = Theme.mark,
                      trailing: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconChip(icon: icon, tint: tint, size: .md)
            Text(text)
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if trailing {
                Image(systemName: "chevron.forward")
                    .font(.system(size: Theme.scaled(11), weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .padding(.top, 13)
            }
        }
        .padding(14)
        .background(CardSurface(radius: Theme.corner, elevation: .e0))
    }

    private var calibrationNote: some View {
        // الرقم بالأرقام الغربية عمدًا: رسم ٨ العربي حرف عُلويّ (^)، لا ثمانية الحركة المطلوبة.
        note("dot.circle.and.hand.point.up.left",
             loc("البوصلة تحتاج معايرة — حرّك الجهاز على شكل الرقم 8 في الهواء، وابتعد عن المعادن والمغناطيس."),
             tint: Theme.accent(for: "dawn"))
    }

    private var noCompassNote: some View {
        note("exclamationmark.triangle",
             loc("لا توجد بوصلة في هذا الجهاز، فالسهم ثابت. استعن بزاوية القبلة أعلاه مع بوصلة أخرى."),
             tint: Theme.accent(for: "dawn"))
    }

    /// الملاحظة تطلب «فعّل الموقع»، فلا بدّ أن تقود إليه: تفتح منتقي الموقع حيث
    /// زرّ «استخدام موقعي الحالي» (ومنه «فتح الإعدادات» عند الرفض).
    private var magneticNote: some View {
        Button { openCityPicker() } label: {
            note("info.circle",
                 loc("القراءة بالشمال المغناطيسي لأن خدمات الموقع مغلقة. فعّل الموقع لقراءة أدق بالشمال الحقيقي."),
                 trailing: true)
        }
        .buttonStyle(.plain)
        .accessibilityHint(loc("لتغيير الموقع"))
    }
}

/// حرف جهة على قرص البوصلة مع زاويته من الشمال.
private struct QiblaCardinal: Identifiable {
    let letter: String
    let angle: Double
    var id: String { letter }
}

/// سهم مدبّب برأس عريض وذيل رفيع.
private struct QiblaArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w / 2, y: 0))                 // الرأس
        p.addLine(to: CGPoint(x: w, y: h * 0.42))
        p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.42))
        p.addLine(to: CGPoint(x: w * 0.62, y: h))
        p.addLine(to: CGPoint(x: w * 0.38, y: h))
        p.addLine(to: CGPoint(x: w * 0.38, y: h * 0.42))
        p.addLine(to: CGPoint(x: 0, y: h * 0.42))
        p.closeSubpath()
        return p
    }
}
