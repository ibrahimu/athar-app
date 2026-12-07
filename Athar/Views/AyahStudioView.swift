import SwiftUI
import PhotosUI

/// «استوديو الآيات»: آيةٌ على صورة — ثابتةً أو متحركة. تختار الآيات من المختارات أو من
/// المصحف، والخلفية من المرسومات أو من صورك، ثم الخط والحركة والمقاس، وتشاركها.
struct AyahStudioView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss

    /// تُفتح على آيةٍ بعينها من ورقة الآية.
    var initial: StudioPassage?
    /// معروضةً ورقةً لا مدفوعةً في مكدّس: يظهر زرّ الإغلاق.
    var presentedAsSheet = false

    @State private var design = StudioDesign()
    @State private var text = StudioText(passage: StudioDesign().passage, font: StudioDesign().font)
    @State private var timeline = StudioTimeline(text: StudioText(passage: StudioDesign().passage,
                                                                   font: StudioDesign().font), motion: .still)
    @State private var photo: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var pickingPassage = false
    @State private var previewStart = Date()
    @State private var exporting = false
    @State private var exportProgress = 0.0
    @State private var exportTask: Task<Void, Never>?
    @State private var share: StoryShareItem?
    @State private var failed = false
    @State private var photoFailed = false
    @State private var photoLoad = 0
    @State private var didSetUp = false

    private var tint: Color { Theme.accent(for: "gold") }
    private var presetID: String? { StudioPreset.all.first { $0.passage == design.passage }?.id }
    /// النص يسعه هذا المقاسُ وهذه الخلفية بحجمٍ يُقرأ — وإلا عُطّل التصدير ودُلَّ على البديل.
    private var readable: Bool { AyahStudioCanvas.isReadable(text: text, design: design) }
    private var canExport: Bool { design.passage.fits && readable }

    var body: some View {
        // المعاينة ثابتةٌ في الأعلى والاختيارات تتحرّك تحتها: ترى أثر كل اختيارٍ وأنت تغيّره.
        GeometryReader { geo in
            let stage = min(380, max(200, geo.size.height * 0.44))
            VStack(spacing: 0) {
                preview(height: stage, maxWidth: geo.size.width - Theme.gutter * 2)
                    .padding(.top, 8)
                    .padding(.bottom, 14)
                ScrollView {
                    VStack(spacing: 22) {
                        passageSection
                        motionSection
                        backdropSection
                        styleSection
                        exportSection
                        footnote
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 6)
                    .padding(.bottom, 36)
                    .readableWidth(560)
                }
                .scrollIndicators(.hidden)
                .mask {
                    // حافةٌ ناعمة تحت المعاينة بدل قصٍّ حادّ.
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                                           .init(color: .black, location: 0.03),
                                           .init(color: .black, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
        }
        .background { AtharBackground(tint: tint, secondary: Theme.accent) }
        .navigationTitle(loc("استوديو الآيات"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if presentedAsSheet {
                ToolbarItem(placement: .cancellationAction) {
                    Button(loc("إغلاق")) { dismiss() }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear(perform: setUp)
        .onDisappear { exportTask?.cancel() }
        .onChange(of: design.passage) { _, _ in rebuild() }
        .onChange(of: design.font) { _, _ in rebuild() }
        .onChange(of: design.motion) { _, _ in rebuild() }
        .onChange(of: photoItem) { _, item in loadPhoto(item) }
        .sheet(isPresented: $pickingPassage) {
            StudioPassagePicker(passage: design.passage) { design.passage = $0 }
                .presentationDetents([.medium, .large])
                .atharSheetChrome()
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(item: $share) { item in
            ShareSheet(items: [item.payload])
        }
        .alert(loc("تعذّر إنشاء الملف"), isPresented: $failed) {
            Button(loc("حسنًا"), role: .cancel) {}
        } message: {
            Text(loc("حاول مرة أخرى، أو اختر آيات أقل."))
        }
        .alert(loc("تعذّر فتح الصورة"), isPresented: $photoFailed) {
            Button(loc("حسنًا"), role: .cancel) {}
        } message: {
            Text(loc("اختر صورة أخرى، أو تأكّد أنها محمَّلة على جهازك."))
        }
    }

    // MARK: المعاينة

    private func preview(height: CGFloat, maxWidth: CGFloat) -> some View {
        let width = min(max(120, maxWidth), height * design.aspect.ratio)
        return Group {
            if design.motion.isAnimated {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                    let loop = max(0.1, timeline.duration + 0.9)
                    let elapsed = context.date.timeIntervalSince(previewStart).truncatingRemainder(dividingBy: loop)
                    AyahStudioCanvas(design: design, text: text, timeline: timeline, photo: photo,
                                     time: min(max(0, elapsed), timeline.duration), width: width)
                }
            } else {
                AyahStudioCanvas(design: design, text: text, timeline: timeline, photo: photo,
                                 time: nil, width: width)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(Theme.hairline.opacity(0.6), lineWidth: 0.6))
        .atharElevation(.e2)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .animation(Motion.smooth, value: design.aspect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("معاينة: %1$@", design.passage.reference))
    }

    // MARK: الآيات

    private var passageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            groupTitle(loc("الآيات"), detail: design.passage.reference)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        pickingPassage = true
                    } label: {
                        chipLabel(loc("من المصحف"), icon: "book.closed.fill", selected: presetID == nil)
                    }
                    .buttonStyle(.plain)
                    ForEach(StudioPreset.all) { preset in
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            withAnimation(Motion.snappy) { design.passage = preset.passage }
                        } label: {
                            chipLabel(preset.title, selected: presetID == preset.id)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(presetID == preset.id ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: الحركة

    private var motionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            groupTitle(loc("الحركة"),
                       detail: design.motion.isAnimated
                           ? loc("مقطع %1$@ ثانية", Int(timeline.duration.rounded()).counterText)
                           : loc("صورة"))
            HStack(spacing: 8) {
                ForEach(StudioMotion.allCases) { motion in
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        withAnimation(Motion.snappy) { design.motion = motion }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: motion.icon).font(.system(size: 16, weight: .medium))
                            Text(motion.title)
                                .font(Theme.display(12, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(design.motion == motion ? Theme.onAccent : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 62)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .fill(design.motion == motion ? AnyShapeStyle(tint) : AnyShapeStyle(Theme.surface)))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .strokeBorder(Theme.hairline.opacity(design.motion == motion ? 0 : 0.6), lineWidth: 0.6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(design.motion == motion ? .isSelected : [])
                }
            }
        }
    }

    // MARK: الخلفية

    private var backdropSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            groupTitle(loc("الخلفية"), detail: design.usesPhoto ? loc("صورتك") : design.backdrop.title)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    // صورةٌ اختيرت ثم تُركت إلى خلفيةٍ مرسومة: اللمسة الأولى تعيدها كما هي،
                    // والثانية (وهي مختارة) تفتح الصور لتبديلها.
                    if photo != nil, !design.usesPhoto {
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            withAnimation(Motion.snappy) { adoptPhoto() }
                        } label: { photoSwatch }
                        .buttonStyle(.plain)
                        .accessibilityLabel(loc("عُد إلى صورتك"))
                    } else {
                        PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                            photoSwatch
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(photo == nil ? loc("اختر صورة من صورك") : loc("بدّل الصورة"))
                        .accessibilityAddTraits(design.usesPhoto ? .isSelected : [])
                    }

                    ForEach(StudioBackdrop.allCases) { backdrop in
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            withAnimation(Motion.snappy) { adopt(backdrop) }
                        } label: {
                            LinearGradient(colors: backdrop.colors, startPoint: .top, endPoint: .bottom)
                                .overlay { if let scene = backdrop.scene { StudioScenery(scene: scene) } }
                                .frame(width: 62, height: 84)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(swatchBorder(selected: !design.usesPhoto && design.backdrop == backdrop))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(backdrop.title)
                        .accessibilityAddTraits(!design.usesPhoto && design.backdrop == backdrop ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 3)
            }
            .scrollIndicators(.hidden)

            if design.usesPhoto {
                HStack(spacing: 12) {
                    Image(systemName: "circle.lefthalf.filled").foregroundStyle(Theme.inkSoft)
                    Slider(value: $design.dim, in: 0...0.8)
                        .tint(tint)
                        .accessibilityLabel(loc("تعتيم الصورة"))
                }
                Text(loc("عتّم الصورة حتى يُقرأ النص بوضوح."))
                    .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
            } else if design.backdrop.scene == nil {
                Toggle(isOn: $design.pattern) {
                    Text(loc("نقش خفيف")).font(Theme.display(14)).foregroundStyle(Theme.ink)
                }
                .tint(tint)
            }
        }
    }

    private var photoSwatch: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Theme.surfaceAlt
            }
            VStack(spacing: 4) {
                Image(systemName: photo == nil ? "photo.badge.plus" : "photo.on.rectangle")
                    .font(.system(size: 17, weight: .medium))
                Text(loc("صورتي")).font(Theme.display(11, weight: .semibold))
            }
            .foregroundStyle(photo == nil ? Theme.ink : .white)
            .shadow(color: .black.opacity(photo == nil ? 0 : 0.6), radius: 3)
        }
        .frame(width: 62, height: 84)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(swatchBorder(selected: design.usesPhoto))
    }

    private func swatchBorder(selected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(selected ? tint : Theme.hairline.opacity(0.6), lineWidth: selected ? 2.5 : 0.6)
    }

    // MARK: الخط واللون والمقاس

    private var styleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if StudioFont.available.count > 1 {
                VStack(alignment: .leading, spacing: 10) {
                    groupTitle(loc("الخط"), detail: nil)
                    HStack(spacing: 8) {
                        ForEach(StudioFont.available) { font in
                            Button {
                                Haptics.tap(enabled: store.hapticsEnabled)
                                withAnimation(Motion.snappy) { design.font = font }
                            } label: { chipLabel(font.title, selected: design.font == font) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(design.font == font ? .isSelected : [])
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                groupTitle(loc("لون النص"), detail: design.ink.title)
                HStack(spacing: 6) {
                    ForEach(StudioInk.allCases) { ink in
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            design.ink = ink
                        } label: {
                            Circle()
                                .fill(ink.color)
                                .frame(width: 34, height: 34)
                                .overlay(Circle().strokeBorder(design.ink == ink ? tint : Theme.hairline,
                                                               lineWidth: design.ink == ink ? 2.5 : 1))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(ink.title)
                        .accessibilityAddTraits(design.ink == ink ? .isSelected : [])
                    }
                    Spacer()
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                groupTitle(loc("المقاس"), detail: nil)
                HStack(spacing: 8) {
                    ForEach(StudioAspect.allCases) { aspect in
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            withAnimation(Motion.smooth) { design.aspect = aspect }
                        } label: { chipLabel(aspect.title, selected: design.aspect == aspect) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(design.aspect == aspect ? .isSelected : [])
                    }
                }
            }

            Toggle(isOn: $design.signature) {
                Text(loc("اسم «أثر» أسفل الصورة")).font(Theme.display(14)).foregroundStyle(Theme.ink)
            }
            .tint(tint)
        }
    }

    // MARK: التصدير

    private var exportSection: some View {
        VStack(spacing: 10) {
            if exporting {
                VStack(spacing: 10) {
                    ProgressView(value: exportProgress)
                        .tint(tint)
                    HStack {
                        Text(loc("جارٍ إنشاء المقطع… %1$@٪", Int((exportProgress * 100).rounded()).counterText))
                            .font(Theme.display(13)).foregroundStyle(Theme.inkSoft)
                        Spacer()
                        Button(loc("إلغاء")) { exportTask?.cancel() }
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(14)
                .background(CardSurface(radius: Theme.Radius.md))
            } else {
                Button(action: export) {
                    Label(design.motion.isAnimated ? loc("أنشئ المقطع وشاركه") : loc("شارك الصورة"),
                          systemImage: design.motion.isAnimated ? "film" : "square.and.arrow.up")
                        .font(Theme.display(16, weight: .semibold))
                        .gradientButton(Theme.goldGradient, glow: tint)
                }
                .pressable()
                .disabled(!canExport)
                .opacity(canExport ? 1 : 0.5)
            }
            if !design.passage.fits {
                Text(loc("النص أطول مما تحمله صورة واحدة. اختر آيات أقل."))
                    .font(Theme.display(12)).foregroundStyle(Theme.accent(for: "maghrib"))
            } else if !readable {
                Text(unreadableHint)
                    .font(Theme.display(12)).foregroundStyle(Theme.accent(for: "maghrib"))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// يدلّ على ما يوسّع للنص فعلًا في هذا التصميم، لا على كل الاحتمالات.
    private var unreadableHint: String {
        if AyahStudioCanvas.hasScenery(design) {
            return loc("النص يصغر في هذا التصميم حتى لا يُقرأ. اختر خلفية بلا مشهد، أو آيات أقل.")
        }
        if design.aspect != .story {
            return loc("النص يصغر في هذا المقاس حتى لا يُقرأ. اختر مقاس القصة، أو آيات أقل.")
        }
        return loc("النص يصغر حتى لا يُقرأ. اختر آيات أقل.")
    }

    private var footnote: some View {
        Text(loc("نص الآيات من المصحف كما هو ولا يمكن تعديله. المقطع بلا صوت."))
            .font(Theme.display(11))
            .foregroundStyle(Theme.inkFaint)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    // MARK: قطع مشتركة

    private func groupTitle(_ title: String, detail: String?) -> some View {
        HStack(spacing: 8) {
            Capsule().fill(tint).frame(width: 3, height: 15)
            Text(title).font(Theme.display(15, weight: .bold)).foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func chipLabel(_ title: String, icon: String? = nil, selected: Bool) -> some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
            Text(title).font(Theme.display(13, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(selected ? Theme.onAccent : Theme.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 40)
        .background(Capsule().fill(selected ? AnyShapeStyle(tint) : AnyShapeStyle(Theme.surface)))
        .overlay(Capsule().strokeBorder(Theme.hairline.opacity(selected ? 0 : 0.6), lineWidth: 0.6))
        .contentShape(Capsule())
    }

    // MARK: الأفعال

    private func setUp() {
        guard !didSetUp else { return }
        didSetUp = true
        if let initial { design.passage = initial }
        design.font = StudioFont.preferred
        rebuild()
    }

    private func rebuild() {
        text = StudioText(passage: design.passage, font: design.font)
        timeline = StudioTimeline(text: text, motion: design.motion)
        previewStart = Date()
    }

    /// الخلفية الفاتحة يليق بها الحبر الداكن، والداكنة الفاتح — يُبدَّل معها إن لم يناسب.
    /// في فعل الاختيار نفسه لا في مراقبة القيمة: العودة من صورةٍ إلى الخلفية ذاتها
    /// لا تغيّر القيمة، والحبرُ قد تبدّل مع الصورة.
    private func adopt(_ backdrop: StudioBackdrop) {
        design.usesPhoto = false
        design.backdrop = backdrop
        if backdrop.isLight, !design.ink.isDark { design.ink = .ink }
        if !backdrop.isLight, design.ink.isDark { design.ink = .white }
    }

    private func adoptPhoto() {
        design.usesPhoto = true
        if design.ink.isDark { design.ink = .white }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        // يُفرَّغ الاختيار فورًا: اختيارُ الصورة نفسها مرةً أخرى تغيّرٌ يُرى، لا قيمةٌ لم تتبدّل.
        photoItem = nil
        photoLoad += 1
        let load = photoLoad
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            // اختيارٌ أحدث سبق هذا — نتيجته هي المعتمدة.
            guard load == photoLoad else { return }
            guard let data, let image = UIImage(data: data) else {
                photoFailed = true
                return
            }
            // تُصغَّر إلى ما يكفي التصدير: صورةُ الكاميرا الكاملة تُثقل الذاكرة بلا فائدة تُرى.
            let fitted = image.studioFitted(maxSide: 2400)
            withAnimation(Motion.smooth) {
                photo = fitted
                adoptPhoto()
            }
        }
    }

    private func export() {
        Haptics.tap(enabled: store.hapticsEnabled)
        guard canExport else { return }
        if design.motion.isAnimated {
            exporting = true
            exportProgress = 0
            let design = design, text = text, photo = photo
            exportTask = Task {
                defer { exporting = false }
                do {
                    let url = try await AyahStudioExporter.video(design: design, text: text, photo: photo) {
                        exportProgress = $0
                    }
                    Haptics.done(enabled: store.hapticsEnabled)
                    share = StoryShareItem(payload: url)
                } catch AyahStudioExporter.Failure.cancelled {
                    // أُلغي بيد صاحبه — لا رسالة.
                } catch is CancellationError {
                    // كذلك.
                } catch {
                    failed = true
                }
            }
        } else if let image = AyahStudioExporter.image(design: design, text: text, photo: photo) {
            share = StoryShareItem(payload: image)
        } else {
            failed = true
        }
    }
}

private extension UIImage {
    /// نسخةٌ لا يتجاوز ضلعها الأطول حدًّا، واتجاهُها مثبَّتٌ في بكسلاتها.
    func studioFitted(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        let ratio = min(1, maxSide / max(longest, 1))
        let target = CGSize(width: (size.width * ratio).rounded(), height: (size.height * ratio).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

// MARK: - اختيار الآيات من المصحف

/// سورةٌ ثم آيةُ البدء وآيةُ الختام — آياتٌ كاملة متتابعة.
struct StudioPassagePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var surah: Int
    @State private var from: Int
    @State private var to: Int
    let onDone: (StudioPassage) -> Void

    init(passage: StudioPassage, onDone: @escaping (StudioPassage) -> Void) {
        _surah = State(initialValue: passage.surah)
        _from = State(initialValue: passage.from)
        _to = State(initialValue: passage.to)
        self.onDone = onDone
    }

    private var count: Int { Quran.surah(surah)?.ayahCount ?? 1 }
    private var passage: StudioPassage { StudioPassage(surah: surah, from: from, to: to) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack(spacing: 0) {
                    Text(loc("السورة")).frame(maxWidth: .infinity)
                    Text(loc("من")).frame(width: 78)
                    Text(loc("إلى")).frame(width: 78)
                }
                .font(Theme.display(12, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)

                HStack(spacing: 0) {
                    Picker(loc("السورة"), selection: $surah) {
                        ForEach(Quran.surahs) { s in
                            Text("\(s.id.counterText). \(s.name)").tag(s.id)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)

                    Picker(loc("من الآية"), selection: $from) {
                        ForEach(1...max(1, count), id: \.self) { Text($0.counterText).tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 78)

                    Picker(loc("إلى الآية"), selection: $to) {
                        ForEach(from...max(from, count), id: \.self) { Text($0.counterText).tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 78)
                }
                .frame(height: 170)

                Text(passage.reference)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(passage.fits
                     ? loc("%1$@ كلمة", passage.wordCount.counterText)
                     : loc("%1$@ كلمة، أطول مما تحمله صورة واحدة. قلّل الآيات.", passage.wordCount.counterText))
                    .font(Theme.display(12))
                    .foregroundStyle(passage.fits ? Theme.inkSoft : Theme.accent(for: "maghrib"))
                    .multilineTextAlignment(.center)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 8)
            .navigationTitle(loc("اختر الآيات"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(loc("إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(loc("تم")) { onDone(passage); dismiss() }
                        .disabled(!passage.fits)
                }
            }
            .onChange(of: surah) { _, new in
                // السورة القصيرة تُؤخذ كاملة، والطويلة تبدأ بأول آية منها.
                let all = Quran.surah(new)?.ayahCount ?? 1
                from = 1
                to = StudioPassage(surah: new, from: 1, to: all).fits ? all : 1
            }
            .onChange(of: from) { _, new in if to < new { to = new } }
        }
    }
}
