import SwiftUI
import PhotosUI

/// «استوديو الآيات»: آيةٌ على صورة — ثابتةً أو متحركة، ومعها تلاوتُها إن شئت.
///
/// الشاشة محرّرٌ لا قائمة: المعاينة ثابتةٌ في الأعلى، وتحتها خمس أدوات (الآيات، الخلفية،
/// النص، الحركة، المقاس) تُعرض واحدةً واحدة، وزرّ المشاركة ثابتٌ في الأسفل — فلا تمريرَ
/// طويلًا بين الاختيار وأثره، ولا بحثَ عن الزرّ في آخر الصفحة.
struct AyahStudioView: View {
    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss

    /// تُفتح على آيةٍ بعينها من ورقة الآية.
    var initial: StudioPassage?
    /// معروضةً ورقةً لا مدفوعةً في مكدّس: يظهر زرّ الإغلاق.
    var presentedAsSheet = false

    /// أدوات المحرّر بترتيب العمل: ماذا، على ماذا، بأي خطٍّ ولون، كيف يتحرّك، بأي مقاس.
    enum Tool: String, CaseIterable, Identifiable {
        case passage, backdrop, text, motion, size
        var id: String { rawValue }
        var title: String {
            switch self {
            case .passage:  return loc("الآيات")
            case .backdrop: return loc("الخلفية")
            case .text:     return loc("النص")
            case .motion:   return loc("الحركة")
            case .size:     return loc("المقاس")
            }
        }
        var icon: String {
            switch self {
            case .passage:  return "text.book.closed.fill"
            case .backdrop: return "photo.fill"
            case .text:     return "textformat"
            case .motion:   return "play.circle.fill"
            case .size:     return "aspectratio.fill"
            }
        }
    }

    @State private var tool: Tool = .passage
    @State private var design = StudioDesign()
    @State private var text = StudioText(passage: StudioDesign().passage, font: StudioDesign().font)
    @State private var timeline = StudioTimeline(text: StudioText(passage: StudioDesign().passage,
                                                                   font: StudioDesign().font), motion: .still)
    @StateObject private var voice = StudioVoice()
    /// قارئ المقاطع: «auto» قارئُ المصحف المختار، «off» بلا تلاوة، وما سواهما معرّفُ قارئ.
    @AppStorage("athar.studio.voice") private var voiceChoice = "auto"
    /// صاحبُ المعاينة يريد سماعها (زرّ السمّاعة فوقها).
    @State private var soundOn = true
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
    @Namespace private var toolSpace

    private var tint: Color { Theme.accent(for: "gold") }
    private var presetID: String? { StudioPreset.all.first { $0.passage == design.passage }?.id }
    /// النص يسعه هذا المقاسُ وهذه الخلفية بحجمٍ يُقرأ — وإلا عُطّل التصدير ودُلَّ على البديل.
    private var readable: Bool { AyahStudioCanvas.isReadable(text: text, design: design) }
    /// القارئ المختار للمقطع؛ `nil` بلا تلاوة.
    private var reciter: AyahReciter? {
        switch voiceChoice {
        case "off":  return nil
        case "auto": return AyahAudio.shared.reciter
        default:     return AyahReciters.all.first { $0.id == voiceChoice } ?? AyahAudio.shared.reciter
        }
    }
    /// التلاوة التي سيحملها المقطع الآن: جاهزةٌ لهذه الآيات ويسعها مقطع.
    private var voiceTrack: StudioVoiceTrack? {
        design.motion.isAnimated ? voice.usable(for: design.passage) : nil
    }
    /// التلاوة تُنزَّل: المقطع لا يُحفظ قبل أن تكتمل، وإلا خرج صامتًا وصاحبُه ينتظر صوتًا.
    private var voicePending: Bool { design.motion.isAnimated && reciter != nil && voice.state == .loading }
    private var canExport: Bool { design.passage.fits && readable && !voicePending }
    private var motions: [StudioMotion] { StudioMotion.available(ayahCount: text.ayahCount) }
    /// فاصلٌ بين دورةٍ من المعاينة والتي تليها.
    private static let loopGap = 0.9

    var body: some View {
        GeometryReader { geo in
            let stage = min(400, max(170, geo.size.height * 0.40))
            VStack(spacing: 0) {
                preview(height: stage, maxWidth: geo.size.width - Theme.gutter * 2)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                toolTabs
                    .padding(.horizontal, Theme.gutter)
                ScrollView {
                    panel
                        .padding(.horizontal, Theme.gutter)
                        .padding(.top, 16)
                        .padding(.bottom, 18)
                        .readableWidth(560)
                }
                .scrollIndicators(.hidden)
                .mask {
                    // حافةٌ ناعمة فوق اللوح وتحته بدل قصٍّ حادّ.
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                                           .init(color: .black, location: 0.05),
                                           .init(color: .black, location: 0.94),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                exportBar
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 4)
                    .padding(.bottom, 10)
                    .readableWidth(560)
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
        .onDisappear {
            exportTask?.cancel()
            voice.silence()
        }
        .onChange(of: design.passage) { _, _ in
            rebuild()
            syncVoice()
        }
        .onChange(of: design.font) { _, _ in rebuild() }
        .onChange(of: design.motion) { _, _ in
            rebuild()
            syncVoice()
        }
        .onChange(of: voiceChoice) { _, _ in
            syncVoice()
            rebuild()
        }
        // التلاوة وصلت (أو تعذّرت): الخطّ الزمني يُبنى عليها من جديد، والمعاينة تبدأ بصوتها.
        .onChange(of: voice.state) { _, _ in rebuild() }
        .onChange(of: photoItem) { _, item in loadPhoto(item) }
        .onChange(of: pickingPassage) { _, picking in
            // ورقة الآيات فوق المعاينة: تسكت لها، وتعود بعدها.
            if picking { voice.silence() } else { rebuild() }
        }
        .sheet(isPresented: $pickingPassage) {
            StudioPassagePicker(passage: design.passage, font: design.font) { design.passage = $0 }
                .presentationDetents([.large])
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
        let credit = AyahStudioExporter.credit(voiceTrack)
        return Group {
            if design.motion.isAnimated {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                    AyahStudioCanvas(design: design, text: text, timeline: timeline, photo: photo,
                                     time: previewTime(at: context.date), width: width, credit: credit)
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
        .overlay(alignment: .bottomTrailing) {
            soundBadge
                .padding(.trailing, Theme.gutter)
                .padding(.bottom, 4)
        }
    }

    /// لحظةُ المعاينة: ساعةُ الصوت ما دام يُسمع (فالحركة والتلاوة على لحظةٍ واحدة)، وإلا
    /// دورةٌ صامتة على ساعة الشاشة.
    private func previewTime(at date: Date) -> Double {
        if let start = voice.clockStart {
            return min(max(0, date.timeIntervalSince(start)), timeline.duration)
        }
        let loop = max(0.1, timeline.duration + Self.loopGap)
        let elapsed = date.timeIntervalSince(previewStart).truncatingRemainder(dividingBy: loop)
        return min(max(0, elapsed), timeline.duration)
    }

    /// حالُ التلاوة فوق المعاينة: تُنزَّل، أو تُسمع (زرٌّ يُسكتها)، أو تعذّرت (لمسةٌ تعيد المحاولة).
    @ViewBuilder
    private var soundBadge: some View {
        // أثناء إنشاء المقطع لا معاينةَ تُسمع ولا زرَّ لها.
        if design.motion.isAnimated, reciter != nil, !exporting {
            switch voice.state {
            case .loading:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(loc("جارٍ تحميل التلاوة")).font(Theme.display(11, weight: .medium))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10).frame(height: 30)
                .background(.thinMaterial, in: Capsule())
            case .ready where voiceTrack != nil:
                let sounding = voice.clockStart != nil
                Button {
                    Haptics.tap(enabled: store.hapticsEnabled)
                    if sounding {
                        soundOn = false
                        voice.silence()
                        previewStart = Date()
                    } else {
                        soundOn = true
                        rebuild()
                    }
                } label: {
                    Image(systemName: sounding ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 38, height: 38)
                        .background(.thinMaterial, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(sounding ? loc("أسكت التلاوة") : loc("أسمِع التلاوة"))
            case .failed:
                Button {
                    Haptics.tap(enabled: store.hapticsEnabled)
                    syncVoice()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .bold))
                        Text(loc("تعذّر تحميل التلاوة")).font(Theme.display(11, weight: .medium))
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10).frame(height: 30)
                    .background(.thinMaterial, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(loc("أعد المحاولة"))
            default:
                EmptyView()
            }
        }
    }

    // MARK: شريط الأدوات

    private var toolTabs: some View {
        HStack(spacing: 4) {
            ForEach(Tool.allCases) { item in
                let on = tool == item
                Button {
                    Haptics.tap(enabled: store.hapticsEnabled)
                    withAnimation(Motion.snappy) { tool = item }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon).font(.system(size: 15, weight: .medium))
                        Text(item.title)
                            .font(Theme.display(11, weight: on ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? Theme.onAccent : Theme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background {
                        if on {
                            RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                .fill(tint)
                                .matchedGeometryEffect(id: "tool", in: toolSpace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.sm + 4, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.sm + 4, style: .continuous)
            .strokeBorder(Theme.hairline.opacity(0.6), lineWidth: 0.6))
    }

    @ViewBuilder
    private var panel: some View {
        switch tool {
        case .passage:  passagePanel
        case .backdrop: backdropPanel
        case .text:     textPanel
        case .motion:   motionPanel
        case .size:     sizePanel
        }
    }

    // MARK: الآيات

    private var passagePanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button {
                Haptics.tap(enabled: store.hapticsEnabled)
                pickingPassage = true
            } label: {
                HStack(spacing: 12) {
                    IconChip(icon: "book.closed.fill", tint: tint, size: .md)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc("اختر من المصحف"))
                            .font(Theme.display(15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(design.passage.reference)
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(CardSurface(radius: Theme.Radius.md))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(loc("سورة وآية البدء وآية الختام"))

            VStack(alignment: .leading, spacing: 10) {
                groupTitle(loc("مختارات"), detail: nil)
                // FlowLayout يرصّ من اليمين بيده، فيُعطى بيئةً يسارية (انظر تحذيره)، وتعود
                // كل رقاقةٍ إلى العربية في داخلها.
                FlowLayout(lineSpacing: 8, wordSpacing: 8, justified: false) {
                    ForEach(StudioPreset.all) { preset in
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            withAnimation(Motion.snappy) { design.passage = preset.passage }
                        } label: {
                            chipLabel(preset.title, selected: presetID == preset.id)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(presetID == preset.id ? .isSelected : [])
                        .environment(\.layoutDirection, .rightToLeft)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
            }

            note(loc("نص الآيات من المصحف كما هو ولا يمكن تعديله."))
        }
    }

    // MARK: الخلفية

    private var backdropPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            groupTitle(loc("الخلفية"), detail: design.usesPhoto ? loc("صورتك") : design.backdrop.title)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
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
                    let on = !design.usesPhoto && design.backdrop == backdrop
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        withAnimation(Motion.snappy) { adopt(backdrop) }
                    } label: {
                        LinearGradient(colors: backdrop.colors, startPoint: .top, endPoint: .bottom)
                            .overlay { if let scene = backdrop.scene { StudioScenery(scene: scene) } }
                            .aspectRatio(0.74, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(swatchBorder(selected: on))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(backdrop.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            if design.usesPhoto {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Image(systemName: "circle.lefthalf.filled").foregroundStyle(Theme.inkSoft)
                        Slider(value: $design.dim, in: 0...0.8)
                            .tint(tint)
                            .accessibilityLabel(loc("تعتيم الصورة"))
                    }
                    note(loc("عتّم الصورة حتى يُقرأ النص بوضوح."))
                }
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
                Color.clear.overlay { Image(uiImage: photo).resizable().scaledToFill() }
            } else {
                Theme.surfaceAlt
            }
            VStack(spacing: 3) {
                Image(systemName: photo == nil ? "photo.badge.plus" : "photo.on.rectangle")
                    .font(.system(size: 15, weight: .medium))
                Text(loc("صورتي")).font(Theme.display(10, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(photo == nil ? Theme.ink : .white)
            .shadow(color: .black.opacity(photo == nil ? 0 : 0.6), radius: 3)
        }
        .aspectRatio(0.74, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(swatchBorder(selected: design.usesPhoto))
    }

    private func swatchBorder(selected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(selected ? tint : Theme.hairline.opacity(0.6), lineWidth: selected ? 2.5 : 0.6)
    }

    // MARK: النص: الخط واللون

    private var textPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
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

            VStack(alignment: .leading, spacing: 12) {
                groupTitle(loc("لون النص"), detail: design.ink.title)
                inkSuggestions
                inkPalette
                inkCustom
            }
        }
    }

    /// المقترحة: ما يليق بهذه الخلفية، دوائرَ كبيرة أولَ ما تقع عليه العين.
    private var inkSuggestions: some View {
        VStack(alignment: .leading, spacing: 8) {
            caption(loc("مقترحة لهذه الخلفية"))
            HStack(spacing: 6) {
                ForEach(StudioInk.suggested(for: design.backdrop, photo: design.usesPhoto)) { ink in
                    let on = design.ink == ink
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        design.ink = ink
                    } label: {
                        Circle()
                            .fill(ink.color)
                            .frame(width: 36, height: 36)
                            .overlay(Circle().strokeBorder(on ? tint : Theme.hairline, lineWidth: on ? 2.5 : 1))
                            .overlay {
                                if on {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(ink.isDark ? .white : .black.opacity(0.75))
                                }
                            }
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ink.title ?? loc("لون مقترح"))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// الجدول كاملًا: الرماديات ثم الصبغات بدرجاتها، خاناتٍ متلاصقة في إطارٍ واحد.
    private var inkPalette: some View {
        VStack(alignment: .leading, spacing: 8) {
            caption(loc("كل الألوان"))
            VStack(spacing: 0) {
                ForEach(Array(StudioInk.palette.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 0) {
                        ForEach(row) { ink in paletteCell(ink) }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.8))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(loc("جدول الألوان"))
        }
    }

    private func paletteCell(_ ink: StudioInk) -> some View {
        let on = design.ink == ink
        return Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            design.ink = ink
        } label: {
            Rectangle()
                .fill(ink.color)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .overlay {
                    if on {
                        Rectangle().strokeBorder(ink.isDark ? Color.white : Color.black.opacity(0.8), lineWidth: 2.5)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ink.title ?? loc("لون من الجدول"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// وما ليس في الجدول: منتقي ألوان النظام بطيفه ومنزلقاته.
    private var inkCustom: some View {
        HStack(spacing: 10) {
            Text(loc("لون آخر من عندك")).font(Theme.display(14)).foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            ColorPicker(loc("لون آخر من عندك"),
                        selection: Binding(get: { design.ink.color }, set: { design.ink = StudioInk($0) }),
                        supportsOpacity: false)
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(CardSurface(radius: Theme.Radius.md))
    }

    // MARK: الحركة والتلاوة

    private var motionPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                groupTitle(loc("الحركة"),
                           detail: design.motion.isAnimated
                               ? loc("مقطع %1$@ ثانية", Int(timeline.duration.rounded()).counterText)
                               : loc("صورة"))
                HStack(spacing: 8) {
                    ForEach(motions) { motion in motionCard(motion) }
                }
                note(motionNote)
            }

            VStack(alignment: .leading, spacing: 10) {
                groupTitle(loc("التلاوة"), detail: reciter?.name ?? loc("بلا تلاوة"))
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        Button {
                            Haptics.tap(enabled: store.hapticsEnabled)
                            voiceChoice = "off"
                        } label: { chipLabel(loc("بلا تلاوة"), icon: "speaker.slash.fill", selected: reciter == nil) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(reciter == nil ? .isSelected : [])

                        ForEach(AyahReciters.all) { item in
                            Button {
                                Haptics.tap(enabled: store.hapticsEnabled)
                                voiceChoice = item.id
                                // التلاوة للمقطع المتحرك: من اختار قارئًا والصورةُ ثابتة يريد أن يسمعه.
                                if !design.motion.isAnimated {
                                    withAnimation(Motion.snappy) { design.motion = text.ayahCount > 1 ? .byAyah : .fade }
                                }
                            } label: { chipLabel(item.name, selected: reciter == item) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(reciter == item ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                note(voiceNote, warning: voiceWarning)
            }
        }
    }

    private func motionCard(_ motion: StudioMotion) -> some View {
        let on = design.motion == motion
        return Button {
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
            .foregroundStyle(on ? Theme.onAccent : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .fill(on ? AnyShapeStyle(tint) : AnyShapeStyle(Theme.surface)))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .strokeBorder(Theme.hairline.opacity(on ? 0 : 0.6), lineWidth: 0.6))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// ما تفعله الحركة المختارة بكلمةٍ واحدة — فلا تتشابه حركتان في ظنّ من يختار.
    private var motionNote: String {
        switch design.motion {
        case .still:  return loc("صورة ثابتة تُحفظ في صورك.")
        case .fade:   return loc("تظهر الآيات كلها معًا بهدوء.")
        case .byAyah: return loc("كل آية وحدها بخط كبير، ثم التي تليها.")
        case .byWord: return loc("تُبنى الآيات كلمةً بعد كلمة.")
        }
    }

    private var voiceWarning: Bool {
        guard design.motion.isAnimated, reciter != nil else { return false }
        return voice.state == .failed || (voice.state == .ready && voice.track?.tooLong == true)
    }

    private var voiceNote: String {
        guard reciter != nil else { return loc("المقطع بلا صوت.") }
        guard design.motion.isAnimated else { return loc("التلاوة مع المقاطع المتحركة. اختر حركةً لتسمعها.") }
        switch voice.state {
        case .loading: return loc("جارٍ تحميل التلاوة…")
        case .failed:  return loc("تعذّر تحميل التلاوة، فالمقطع سيُحفظ بلا صوت. تأكّد من الاتصال ثم المس السهم فوق المعاينة.")
        case .ready where voice.track?.tooLong == true:
            return loc("التلاوة أطول من دقيقتين ونصف، فالمقطع سيُحفظ بلا صوت. اختر آيات أقل.")
        default:       return loc("تُحمَّل التلاوة من الإنترنت، وتُحفظ في المقطع مع ظهور كل آية.")
        }
    }

    // MARK: المقاس

    private var sizePanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            groupTitle(loc("المقاس"), detail: nil)
            HStack(spacing: 8) {
                ForEach(StudioAspect.allCases) { aspect in
                    let on = design.aspect == aspect
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        withAnimation(Motion.smooth) { design.aspect = aspect }
                    } label: {
                        VStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(on ? Theme.onAccent : Theme.inkSoft, lineWidth: 1.6)
                                .frame(width: 34 * min(1, aspect.ratio / 0.8), height: 34 * min(1, 0.8 / aspect.ratio))
                                .frame(height: 36)
                            Text(aspect.title)
                                .font(Theme.display(12, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 84)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .fill(on ? AnyShapeStyle(tint) : AnyShapeStyle(Theme.surface)))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .strokeBorder(Theme.hairline.opacity(on ? 0 : 0.6), lineWidth: 0.6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            Toggle(isOn: $design.signature) {
                Text(loc("اسم «أثر» أسفل الصورة")).font(Theme.display(14)).foregroundStyle(Theme.ink)
            }
            .tint(tint)
        }
    }

    // MARK: التصدير

    private var exportBar: some View {
        VStack(spacing: 8) {
            if !design.passage.fits {
                warning(loc("النص أطول مما تحمله صورة واحدة. اختر آيات أقل."))
            } else if !readable {
                warning(unreadableHint)
            }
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
                    Label(exportTitle, systemImage: design.motion.isAnimated ? "film" : "square.and.arrow.up")
                        .font(Theme.display(16, weight: .semibold))
                        .gradientButton(Theme.goldButtonGradient, glow: tint)
                }
                .pressable()
                .disabled(!canExport)
                .opacity(canExport ? 1 : 0.5)
            }
        }
    }

    private var exportTitle: String {
        if voicePending { return loc("جارٍ تحميل التلاوة…") }
        return design.motion.isAnimated ? loc("أنشئ المقطع وشاركه") : loc("شارك الصورة")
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

    private func caption(_ text: String) -> some View {
        Text(text).font(Theme.display(12, weight: .medium)).foregroundStyle(Theme.inkSoft)
    }

    private func note(_ text: String, warning: Bool = false) -> some View {
        Text(text)
            .font(Theme.display(11))
            .foregroundStyle(warning ? Theme.accent(for: "maghrib") : Theme.inkFaint)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func warning(_ text: String) -> some View {
        Text(text)
            .font(Theme.display(12))
            .foregroundStyle(Theme.accent(for: "maghrib"))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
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

    /// يبني النص وخطَّه الزمني من التصميم، ويبدأ المعاينة من أولها — بصوتها إن جهزت تلاوتها.
    private func rebuild() {
        text = StudioText(passage: design.passage, font: design.font)
        // «آية آية» لا تُعرض لآيةٍ واحدة: من انتقل إليها وهي مختارة يُردّ إلى أقرب حركة.
        if !StudioMotion.available(ayahCount: text.ayahCount).contains(design.motion) {
            design.motion = .fade
        }
        let track = voiceTrack
        timeline = StudioTimeline(text: text, motion: design.motion, voice: track?.durations)
        previewStart = Date()
        if track != nil, soundOn, !exporting, !pickingPassage {
            voice.play(starts: timeline.ayahStarts, loop: timeline.duration + Self.loopGap)
        } else {
            voice.silence()
        }
    }

    /// يجلب تلاوة المقطع حين يكون متحركًا وله قارئ — والشبكة لا تُمسّ قبل ذلك.
    private func syncVoice() {
        guard let reciter else {
            voice.turnOff()
            return
        }
        guard design.motion.isAnimated, design.passage.fits else {
            voice.silence()
            return
        }
        voice.load(passage: design.passage, reciter: reciter)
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
            let design = design, text = text, photo = photo, track = voiceTrack
            // الرسمُ إطارًا إطارًا يشغل الخيط الرئيس: المعاينة تسكت حتى لا يتقطّع صوتها.
            voice.silence()
            exportTask = Task {
                defer { exporting = false }
                do {
                    let url = try await AyahStudioExporter.video(design: design, text: text, photo: photo,
                                                                 voice: track) {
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

/// سورةٌ من قائمةٍ يُبحث فيها، ثم آيةُ البدء وآيةُ الختام بلمستين على أرقامها — آياتٌ
/// كاملة متتابعة، ونصُّها أمامك قبل أن تعتمدها.
struct StudioPassagePicker: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AtharStore
    @State private var path: [Int]
    @State private var from: Int
    @State private var to: Int
    @State private var query = ""
    let font: StudioFont
    let onDone: (StudioPassage) -> Void

    private var tint: Color { Theme.accent(for: "gold") }

    init(passage: StudioPassage, font: StudioFont, onDone: @escaping (StudioPassage) -> Void) {
        // تُفتح على آيات السورة المختارة: الغالبُ تعديلُ المدى لا تبديلُ السورة.
        _path = State(initialValue: [passage.surah])
        _from = State(initialValue: passage.from)
        _to = State(initialValue: passage.to)
        self.font = font
        self.onDone = onDone
    }

    private var filtered: [Surah] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return Quran.surahs }
        let n = q.searchKey
        return Quran.surahs.filter { ArabicSearch.matchesSurahName($0.name, q) || String($0.id) == n }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AtharBackground(tint: tint)
                ScrollView {
                    VStack(spacing: 14) {
                        if filtered.isEmpty {
                            ContentUnavailableView(loc("لا توجد نتائج"), systemImage: "magnifyingglass",
                                                   description: Text(loc("جرّب كلمة أخرى")))
                                .padding(.vertical, 30)
                        } else {
                            SettingsCard {
                                ForEach(Array(filtered.enumerated()), id: \.element.id) { i, surah in
                                    surahRow(surah)
                                    if i < filtered.count - 1 { SettingsDivider() }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 6)
                    .padding(.bottom, 30)
                    .readableWidth(560)
                }
                .scrollIndicators(.hidden)
            }
            .searchable(text: $query, prompt: loc("ابحث عن سورة"))
            .navigationTitle(loc("اختر السورة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(loc("إلغاء")) { dismiss() } }
            }
            .navigationDestination(for: Int.self) { surah in
                StudioRangePicker(surah: surah, from: $from, to: $to, font: font) {
                    onDone(StudioPassage(surah: surah, from: from, to: to))
                    dismiss()
                }
            }
        }
    }

    private func surahRow(_ surah: Surah) -> some View {
        Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            // السورة القصيرة تُؤخذ كاملة، والطويلة تبدأ بأول آية منها.
            from = 1
            to = StudioPassage(surah: surah.id, from: 1, to: surah.ayahCount).fits ? surah.ayahCount : 1
            path = [surah.id]
        } label: {
            HStack(spacing: 12) {
                // الرقم في خانةٍ ثابتة وحده: مكتوبًا مع الاسم في نصٍّ واحد كان يُقلب
                // «2. البقرة» إلى «البقرة .2».
                Text(surah.id.counterText)
                    .font(Theme.display(13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(tint.opacity(0.13)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc("سورة %1$@", surah.name))
                        .font(Theme.display(15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(verbatim: "\(surah.revelation) · \(surah.ayahCount.ayahCountText)")
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkFaint)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// آياتُ السورة أرقامًا: لمسةٌ لآية البدء ولمسةٌ بعدها لآية الختام.
private struct StudioRangePicker: View {
    let surah: Int
    @Binding var from: Int
    @Binding var to: Int
    let font: StudioFont
    let onDone: () -> Void

    @EnvironmentObject private var store: AtharStore
    private var tint: Color { Theme.accent(for: "gold") }
    private var count: Int { Quran.surah(surah)?.ayahCount ?? 1 }
    private var passage: StudioPassage { StudioPassage(surah: surah, from: from, to: to) }
    private var wholeFits: Bool { StudioPassage(surah: surah, from: 1, to: count).fits }

    var body: some View {
        ZStack {
            AtharBackground(tint: tint)
            ScrollView {
                VStack(spacing: 16) {
                    summary
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text(loc("المس آية البدء، ثم آية الختام."))
                                .font(Theme.display(12))
                                .foregroundStyle(Theme.inkSoft)
                            Spacer(minLength: 8)
                            if wholeFits, count > 1, !(from == 1 && to == count) {
                                Button {
                                    Haptics.tap(enabled: store.hapticsEnabled)
                                    withAnimation(Motion.snappy) { from = 1; to = count }
                                } label: {
                                    Text(loc("السورة كاملة"))
                                        .font(Theme.display(12, weight: .semibold))
                                        .foregroundStyle(tint)
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 32)
                                        .background(Capsule().fill(tint.opacity(0.14)))
                                        .frame(minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 6)], spacing: 6) {
                            ForEach(1...max(1, count), id: \.self) { n in cell(n) }
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(loc("سورة %1$@", passage.surahName))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(loc("تم"), action: onDone)
                    .fontWeight(.semibold)
                    .disabled(!passage.fits)
            }
        }
    }

    /// المختارُ الآن: مرجعُه ونصُّه كما سيُكتب، أو لماذا لا يصلح.
    private var summary: some View {
        AtharCard(padding: 16, elevation: .e1, tint: tint) {
            VStack(spacing: 10) {
                Text(passage.reference)
                    .font(Theme.display(15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                if passage.fits {
                    ScrollView {
                        Text(StudioText(passage: passage, font: font).string)
                            .font(.custom(AyahStudioCanvas.fontName(font), size: font == .mushaf ? 23 : 19))
                            .lineSpacing(font == .mushaf ? 6 : 11)
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxHeight: 168)
                    .scrollIndicators(.hidden)
                    Text(loc("%1$@ كلمة", passage.wordCount.counterText))
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkFaint)
                } else {
                    Text(loc("%1$@ كلمة، أطول مما تحمله صورة واحدة. قلّل الآيات.", passage.wordCount.counterText))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.accent(for: "maghrib"))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func cell(_ n: Int) -> some View {
        let edge = n == from || n == to
        let inside = n > from && n < to
        return Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            withAnimation(Motion.snappy) {
                // آيةٌ واحدة مختارة ولمسةٌ بعدها: هذه آيةُ الختام. وغيرُ ذلك بدايةٌ جديدة.
                if from == to, n > from { to = n } else { from = n; to = n }
            }
        } label: {
            Text(n.counterText)
                .font(Theme.display(14, weight: edge ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(edge ? Theme.onAccent : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(edge ? AnyShapeStyle(tint)
                          : inside ? AnyShapeStyle(tint.opacity(0.22)) : AnyShapeStyle(Theme.surface)))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Theme.hairline.opacity(edge || inside ? 0 : 0.6), lineWidth: 0.6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("الآية %1$@", n.counterText))
        .accessibilityAddTraits(edge || inside ? .isSelected : [])
    }
}
