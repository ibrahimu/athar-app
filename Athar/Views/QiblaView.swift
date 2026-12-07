import SwiftUI
import CoreLocation

struct QiblaView: View {
    /// true حين تكون تبويبًا في الشريط السفلي (لا تُخفيه)،
    /// false حين تُفتح مدفوعة من شاشة الصلاة (تُخفي الشريط وتُظهر زر الرجوع).
    var isRootTab = false

    @EnvironmentObject private var store: AtharStore
    @StateObject private var compass = HeadingProvider()
    @State private var didAlignHaptic = false

    /// زوايا العرض بعد فكّ الالتفاف: قراءة البوصلة تقفز من ٣٥٩° إلى ٠°، ولو حرّكنا
    /// الرسم على الزاوية الخام لدار القرص والسهم دورة كاملة عكسية عند كل مرور بالشمال.
    /// تبقى nil قبل أول قراءة، فيتبع العرض الزاوية الخام — وجهاز بلا بوصلة يبقى سهمه على زاوية القبلة.
    @State private var shownArrow: Double?
    @State private var shownDial: Double?

    /// منتقي الموقع: يُنشأ عند أول فتح فقط، فشاشة القبلة لا تحتاج خدمات الموقع قبل ذلك.
    @State private var location: LocationProvider?
    @State private var showCityPicker = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                    accuracyNote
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
            // وجه البوصلة: سطح مرفوع، بريق علوي يمنحه حجمًا، وإطار خارجي متدرّج خلف التدريج
            Circle()
                .fill(Theme.surface)
                .overlay(
                    Circle().fill(
                        RadialGradient(colors: [Color.white.opacity(scheme == .dark ? 0.10 : 0.55), .clear],
                                       center: .top, startRadius: 0, endRadius: 210)
                    )
                )
                .overlay(
                    Circle().strokeBorder(
                        AngularGradient(colors: [Theme.gold.opacity(0.30),
                                                 Theme.accent.opacity(0.18),
                                                 Theme.gold.opacity(0.30)],
                                        center: .center),
                        lineWidth: 14)
                )
                .overlay(Circle().strokeBorder(Theme.hairline.opacity(0.7), lineWidth: 1))
                .atharElevation(.e2)

            // علامة مائية: نجمة ثمانية باهتة جدًا في القلب خلف السهم
            EightPointStar(innerRatio: 0.68)
                .fill(Theme.gold.opacity(0.04))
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

            // علامة القبلة الثابتة على الإطار — ماسة ذهبية عند زاوية القبلة، تدور مع القرص
            Image(systemName: "diamond.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.gold)
                .shadow(color: Theme.gold.opacity(0.35), radius: 3)
                .offset(y: -142)
                .rotationEffect(.degrees(arrowRotation))
                .animation(.smooth(duration: 0.25), value: arrowRotation)

            // سهم القبلة — أكبر عنصر في الشاشة، فيلبس لون الطابع دائمًا لا عند الانطباق فقط.
            // الانطباق يزيد شدّة الظلّ والتوهّج، ولا يغيّر اللون (الذهبي يبقى للزخرفة الصغيرة).
            QiblaArrow()
                .fill(Theme.accentGradient)
                .frame(width: 46, height: 128)
                .shadow(color: Theme.accent.opacity(isAligned ? 0.30 : 0.18),
                        radius: isAligned ? 8 : 5, y: 3)
                .overlay(alignment: .top) {
                    Circle()
                        .fill(Theme.accent)
                        .opacity(isAligned ? 1 : 0.75)
                        .frame(width: 7, height: 7)
                        .blur(radius: 2)
                        .offset(y: -2)
                }
                .offset(y: -46)
                .rotationEffect(.degrees(arrowRotation))
                .animation(.smooth(duration: 0.25), value: arrowRotation)
                .animation(.smooth(duration: 0.2), value: isAligned)

            // القلب: الكعبة — توهّج محيطي عند الانطباق، وهالة تتمدّد مرّة واحدة احتفاءً
            ZStack {
                // الهالة تُركَّب فتُشغَّل حركتها عند الظهور، فلو رُبطت بـ isAligned الخام
                // لأعادت التمدّد مع كل ذبذبة حسّاس حول الحدّ. نربطها بالعلَم ذي التخلّف
                // (ينطبق عند ≤٤° ولا يعود إلا فوق ١٢°) فتحتفي مرّة واحدة لكل اقتراب.
                if didAlignHaptic, !reduceMotion {
                    QiblaAlignHalo(tint: Theme.accent)
                }
                Circle()
                    .fill(isAligned ? Theme.accentSoft : Theme.surfaceAlt)
                    .frame(width: 64, height: 64)
                    .background(
                        Circle()
                            .fill(Theme.accent.opacity(isAligned ? 0.22 : 0))
                            .frame(width: 82, height: 82)
                            .blur(radius: 10)
                    )
                    .overlay(Circle().strokeBorder(Theme.accent.opacity(isAligned ? 0.4 : 0), lineWidth: 1.5))
                    .overlay(
                        Image(systemName: "cube.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(isAligned ? Theme.accent : Theme.inkSoft)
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

    /// ما يُنطق عن القرص: الانطباق، أو تعليمة الدوران، أو الزاوية المجرّدة حين لا بوصلة.
    private var dialAccessibilityValue: String {
        if isAligned { return loc("أنت تواجه القبلة") }
        if let off = offBy { return turnInstruction(off) }
        return String(format: "%.0f°", qiblaBearing ?? 0)
    }

    /// «أدِر الجهاز 37° يمينًا» — نصّ واحد للقراءة المرئية ولقيمة القرص الصوتية.
    private func turnInstruction(_ off: Double) -> String {
        String(format: loc("أدِر الجهاز %.0f° %@"), off,
               turnDirection == .right ? loc("يمينًا") : loc("يسارًا"))
    }

    // MARK: القراءة

    private var readout: some View {
        VStack(spacing: 10) {
            if let q = qiblaBearing {
                Text(String(format: "%.0f°", q))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(isAligned ? Theme.accent : Theme.ink)
                    .contentTransition(.numericText())

                // الزاوية محسوبة من الشمال الحقيقي دائمًا، فلا تُقرن بحالة البوصلة؛
                // تحفّظ الشمال المغناطيسي له بطاقته أدناه. و«نحو» تجعلها اتجاهًا لا موضعًا.
                Text(loc("من الشمال الحقيقي نحو %1$@", Qibla.compassName(for: q)))
                    .font(Theme.display(13))
                    .foregroundStyle(Theme.inkSoft)
            }

            if isAligned {
                Label(loc("أنت تواجه القبلة"), systemImage: "checkmark.seal.fill")
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Capsule().fill(Theme.accentSoft))
                    .transition(.scale.combined(with: .opacity))
            } else if let off = offBy {
                Text(turnInstruction(off))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                    .monospacedDigit()
                    // القيمة تتبدّل مع كل قراءة حسّاس؛ السمة تحدّثها بلا عاصفة إعلانات.
                    .accessibilityAddTraits(.updatesFrequently)
            }

            // رقاقة الموقع/المسافة — بنفس نبرة رقاقات الصلاة، تربط الشاشتين معًا.
            // وهي زرّ يفتح منتقي الموقع، فالاتجاه كلّه مبنيّ على هذا الموقع ولا بدّ من طريق لتغييره.
            Button { openCityPicker() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "location.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text(store.placeName)
                    Text("·")
                    Text(distanceText)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Capsule().fill(Theme.accentSoft))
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
        if km < 1 { return String(format: "%.0f م إلى الكعبة", km * 1000) }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return "\(f.string(from: NSNumber(value: km)) ?? "\(Int(km))") كم إلى الكعبة"
    }

    // MARK: حالات خاصة

    private var atKaabaCard: some View {
        AtharCard(padding: 24) {
            VStack(spacing: 12) {
                Image(systemName: "cube.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.accent)
                Text(loc("أنت عند الكعبة"))
                    .font(Theme.display(22, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(loc("استقبل الكعبة مباشرة — لا تحتاج إلى بوصلة."))
                    .font(Theme.display(14))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var unavailableCard: some View {
        AtharCard(padding: 22) {
            Text(loc("تعذّر تحديد اتجاه القبلة لهذا الموقع."))
                .font(Theme.display(15))
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity)
        }
    }

    /// بطاقة ملاحظة بنسيج بطاقة الملاحظة في شاشة الصلاة نفسه: رقاقة صغيرة، سطح
    /// ثانوي، حدّ شعري ونصف قطر md — لا نسخة ثالثة بزاوية ١٤ وأيقونة عارية.
    private func note(_ icon: String, _ text: String, color: Color, trailing: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconChip(icon: icon, tint: color, size: .sm)
            Text(text)
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if trailing {
                Image(systemName: "chevron.forward")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .padding(.top, 10)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
            .fill(Theme.surfaceAlt))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
            .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5))
    }

    private var calibrationNote: some View {
        // الرقم بالأرقام الغربية عمدًا: رسم ٨ العربي حرف عُلويّ (^)، لا ثمانية الحركة المطلوبة.
        note("dot.circle.and.hand.point.up.left.fill",
             loc("البوصلة تحتاج معايرة — حرّك الجهاز على شكل الرقم 8 في الهواء، وابتعد عن المعادن والمغناطيس."),
             color: Theme.gold)
    }

    private var noCompassNote: some View {
        note("exclamationmark.triangle.fill",
             loc("لا توجد بوصلة في هذا الجهاز، فالسهم ثابت. استعن بزاوية القبلة أعلاه مع بوصلة أخرى."),
             color: Theme.gold)
    }

    /// الملاحظة تطلب «فعّل الموقع»، فلا بدّ أن تقود إليه: تفتح منتقي الموقع حيث
    /// زرّ «استخدام موقعي الحالي» (ومنه «فتح الإعدادات» عند الرفض).
    private var magneticNote: some View {
        Button { openCityPicker() } label: {
            note("info.circle.fill",
                 loc("القراءة بالشمال المغناطيسي لأن خدمات الموقع مغلقة. فعّل الموقع لقراءة أدق بالشمال الحقيقي."),
                 color: Theme.inkFaint, trailing: true)
        }
        .buttonStyle(.plain)
        .accessibilityHint(loc("لتغيير الموقع"))
    }

    private var accuracyNote: some View {
        Text(loc("الاتجاه محسوب بالدائرة العظمى إلى الكعبة من موقعك المحدَّد، ودقّته تعتمد على دقّة موقعك وبوصلة جهازك."))
            .font(Theme.display(11))
            .foregroundStyle(Theme.inkFaint)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}

/// حرف جهة على قرص البوصلة مع زاويته من الشمال.
private struct QiblaCardinal: Identifiable {
    let letter: String
    let angle: Double
    var id: String { letter }
}

/// هالة تتمدّد مرّة واحدة خلف الكعبة لحظة الانطباق ثم تتلاشى (٠٫٦ ← ١٫٤، ٠٫٢٨ ← ٠).
/// تُركَّب مرّة لكل اقتراب (بعلَم ذي تخلّف لا بمقارنة خام) ومع تعطيل «تقليل الحركة»،
/// فتُشغَّل حركتها عند الظهور مرّة واحدة بدل أن تتكرّر مع ذبذبة الحسّاس.
private struct QiblaAlignHalo: View {
    var tint: Color
    @State private var expand = false

    var body: some View {
        Circle()
            .fill(tint.opacity(0.28))
            .frame(width: 72, height: 72)
            .scaleEffect(expand ? 1.4 : 0.6)
            .opacity(expand ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.5)) { expand = true } }
            .allowsHitTesting(false)
    }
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
