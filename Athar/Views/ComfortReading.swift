import SwiftUI
import UIKit

// MARK: - القراءة المريحة
//
// وضعٌ لمن تُتعبه الصفحةُ الصغيرة وتقليبُها: خطٌّ كبير، والآياتُ تصعد من أسفل
// الشاشة إلى أعلاها وحدها، فلا يلزم القارئَ إلا أن يقرأ. يضع إصبعه فتقف، ويرفعه
// فتمضي؛ ويسحب ليرجع أو يتقدّم؛ وزرّان كبيران للرجوع والتقديم، وآخران للسرعة.
//
// والتمريرُ تمريرُ `UIScrollView` نفسِه لا إزاحةٌ مرسومة فوقه: فالسحبُ باليد
// والقصورُ بعده والوصولُ إلى آخر السورة كلُّها كما في أيّ قائمة، والحركةُ الآليّة
// تُضاف إليها ولا تنازعها — تقف ما دام الإصبعُ على الشاشة أو القائمةُ تنزلق.

/// يحرّك قائمة «القراءة المريحة» بسرعةٍ ثابتة، إطارًا بإطار.
@MainActor
final class ComfortScroller: NSObject, ObservableObject {
    @Published private(set) var isRunning = false

    weak var scrollView: UIScrollView?
    /// نقاطٌ في الثانية.
    var pointsPerSecond: CGFloat = 20
    /// بلغ آخرَ السورة ووقف عنده لحظة — لينتقل القارئ إلى التي بعدها.
    var onReachedEnd: (() -> Void)?

    private var link: CADisplayLink?
    private var lastStamp: CFTimeInterval = 0
    /// بعد رفع الإصبع أو ضغطة «رجوع»: مهلةٌ قصيرة قبل أن تعود الحركة، فلا يُخطف
    /// السطرُ من تحت العين لحظةَ تركه.
    private var holdUntil: CFTimeInterval = 0
    /// القائمة كسولة، فطولُها يُقدَّر ثم يُصحَّح: لا يُصدَّق «الآخر» حتى يثبت.
    private var endSince: CFTimeInterval?
    private var endReported = false

    func start() {
        guard !isRunning else { return }
        isRunning = true
        endReported = false
        endSince = nil
        lastStamp = 0
        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    func pause() {
        guard isRunning else { return }
        isRunning = false
        link?.invalidate()
        link = nil
    }

    func toggle() { isRunning ? pause() : start() }

    /// قفزةٌ بقدر أكثرِ الشاشة إلى الوراء أو الأمام — لمن فاته سطرٌ أو استعجل.
    func page(forward: Bool) {
        guard let sv = scrollView else { return }
        let step = sv.bounds.height * 0.6
        let y = min(maxOffset(sv), max(minOffset(sv), sv.contentOffset.y + (forward ? step : -step)))
        sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: y), animated: true)
        holdUntil = CACurrentMediaTime() + 1.0
        endSince = nil
        endReported = false
    }

    /// سورةٌ جديدة تحت القائمة نفسها: يُنسى «الآخر» القديم.
    func resetEnd() {
        endSince = nil
        endReported = false
        holdUntil = CACurrentMediaTime() + 1.2
    }

    private func minOffset(_ sv: UIScrollView) -> CGFloat { -sv.adjustedContentInset.top }
    private func maxOffset(_ sv: UIScrollView) -> CGFloat {
        max(minOffset(sv), sv.contentSize.height - sv.bounds.height + sv.adjustedContentInset.bottom)
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard isRunning, let sv = scrollView else { return }
        let now = link.timestamp
        defer { lastStamp = now }
        guard lastStamp > 0 else { return }
        let dt = min(0.05, now - lastStamp)

        // الإصبعُ على الشاشة، أو القائمةُ تنزلق بعد سحبة: الحركةُ لصاحبها.
        if sv.isTracking || sv.isDragging || sv.isDecelerating {
            holdUntil = now + 0.7
            endSince = nil
            return
        }
        if now < holdUntil { return }

        let end = maxOffset(sv)
        let y = sv.contentOffset.y + pointsPerSecond * CGFloat(dt)
        if y >= end {
            if sv.contentOffset.y != end { sv.contentOffset.y = end }
            if endSince == nil { endSince = now }
            if !endReported, let since = endSince, now - since > 0.9 {
                endReported = true
                onReachedEnd?()
            }
            return
        }
        endSince = nil
        sv.contentOffset.y = y
    }
}

/// يلتقط `UIScrollView` الذي تحت قائمة SwiftUI: يوضع خلفيّةً لمحتواها، فيصعد في
/// سلسلة الآباء حتى يجده.
struct ScrollViewGrabber: UIViewRepresentable {
    let onFound: (UIScrollView) -> Void

    func makeUIView(context: Context) -> Probe {
        let v = Probe()
        v.isUserInteractionEnabled = false
        v.onFound = onFound
        return v
    }

    func updateUIView(_ uiView: Probe, context: Context) {
        uiView.onFound = onFound
        uiView.seek()
    }

    final class Probe: UIView {
        var onFound: ((UIScrollView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            seek()
        }

        func seek() {
            DispatchQueue.main.async { [weak self] in
                var v = self?.superview
                while let cur = v {
                    if let sv = cur as? UIScrollView { self?.onFound?(sv); return }
                    v = cur.superview
                }
            }
        }
    }
}

// MARK: - الآيات بخطٍّ كبير

/// آياتُ السورة فقرةً فقرة بخطّ المصحف مكبَّرًا. لا بطاقاتٍ ولا حدود: العينُ تمضي
/// في النصّ، والتظليلُ وحده يقول أين الآيةُ المنقورة والمتلوّة والمعلَّمة.
struct ComfortAyahList: View {
    let surahId: Int
    let palette: ReadingPalette
    let scale: Double
    let bookmarks: Set<AyahRef>
    let highlights: [String: String]
    var noted: Set<AyahRef> = []
    var playing: AyahRef? = nil
    var selected: AyahRef? = nil
    let isDark: Bool
    let onTapAyah: (AyahRef) -> Void
    let onVisible: (AyahRef) -> Void

    private var count: Int { Quran.surah(surahId)?.ayahCount ?? 1 }

    var body: some View {
        LazyVStack(spacing: 4) {
            ForEach(1...count, id: \.self) { n in
                block(AyahRef(surah: surahId, ayah: n))
            }
        }
    }

    private func block(_ ref: AyahRef) -> some View {
        ComfortAyahText(ref: ref, scale: scale, color: palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill(ref)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(outline(ref), lineWidth: ref == selected ? 1.2 : 0.9))
            .overlay(alignment: .topTrailing) { marks(ref) }
            .contentShape(Rectangle())
            .onTapGesture { onTapAyah(ref) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(noted.contains(ref) ? loc("لديك تدبّر هنا") : "")
            .accessibilityHint(loc("يفتح خيارات الآية"))
            .onAppear { onVisible(ref) }
    }

    @ViewBuilder
    private func marks(_ ref: AyahRef) -> some View {
        HStack(spacing: 6) {
            if noted.contains(ref) {
                Image(systemName: "leaf").font(.system(size: Theme.scaled(12)))
                    .foregroundStyle(palette.secondary)
            }
            if bookmarks.contains(ref) {
                Image(systemName: "bookmark.fill").font(.system(size: Theme.scaled(13)))
                    .foregroundStyle(palette.secondary)
            }
        }
        .padding(6)
        .accessibilityHidden(true)
    }

    /// لونُ التظليل الذي اختاره القارئ وحده — المحدّدة والمتلوّة لا تُصبغ بل يُحدّ حولها.
    private func fill(_ ref: AyahRef) -> Color {
        highlights[ref.id].flatMap(HighlightColor.init(rawValue:))?.color(dark: isDark) ?? .clear
    }

    /// حدُّ الآية: بالحبر للمحدّدة، وبحبرٍ ثانٍ للمتلوّة الآن — حالةٌ تُرى بلا تعبئة ملوّنة.
    private func outline(_ ref: AyahRef) -> Color {
        if ref == selected { return palette.ink }
        if ref == playing { return palette.secondary.opacity(0.7) }
        return .clear
    }
}

/// نصُّ الآية الكبير: خطُّ المجمع ونصُّه بعلامة الآية، وإن غاب فنصُّ التطبيق بخطّ النسخ.
struct ComfortAyahText: View {
    let ref: AyahRef
    let scale: Double
    let color: Color

    /// مقاسُ الأساس: عند المقياس الافتراضي (١٫٧) يخرج الخطّ نحو ٤٤ نقطة — ثلاثُ
    /// كلماتٍ إلى أربعٍ في سطر الهاتف، تُقرأ من بُعد الذراع بلا نظّارة.
    static let baseSize: CGFloat = 26

    var body: some View {
        if MadinahMushaf.isAvailable,
           let text = MadinahMushaf.book?.text(surah: ref.surah, ayah: ref.ayah, withMarker: true) {
            // أسطرٌ مستويةُ الطرفين كسطر المصحف: النصّ المرسَل يترك طرفه الأيسر مسنّنًا
            // فيبدو مبعثرًا، وأظهرُ ما يكون على عرض iPad.
            ComfortJustifiedText(text: text, size: Self.baseSize * scale, lineSpacing: 5 * scale, color: color)
                .accessibilityElement()
                .accessibilityLabel(Quran.text(ref) ?? "")
        } else {
            Text(Quran.text(ref) ?? "")
                .font(Theme.dhikrFont(fixed: (Self.baseSize - 3) * scale))
                .foregroundStyle(color)
                .lineSpacing(12 * scale)
                .multilineTextAlignment(.leading)
        }
    }
}

/// نصّ الآية بخطّ المجمع مضبوطًا من الطرفين. الأداة لا تُلمس — اللمسة للصفّ حولها
/// (خيارات الآية)، فلا تحديد ولا تفاعل هنا.
private struct ComfortJustifiedText: UIViewRepresentable {
    let text: String
    let size: CGFloat
    let lineSpacing: CGFloat
    let color: Color

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.isUserInteractionEnabled = false
        label.backgroundColor = .clear
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.lineSpacing = lineSpacing
        paragraph.lineBreakMode = .byWordWrapping
        let font = UIFont(name: MadinahTypesetter.fontName, size: size) ?? .systemFont(ofSize: size)
        let ink = UIColor(color).resolvedColor(with: label.traitCollection)
        let content = AyahMarker.attributed(text, fontName: MadinahTypesetter.fontName, size: size, color: ink,
                                            attributes: [.font: font, .foregroundColor: ink, .paragraphStyle: paragraph])
        if label.attributedText?.isEqual(to: content) != true { label.attributedText = content }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        uiView.preferredMaxLayoutWidth = width
        let h = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: ceil(h))
    }
}

// MARK: - شريط التحكّم

/// خمسةُ أزرارٍ كبيرة في صفٍّ واحد: أبطأ، رجوع، تشغيل، تقديم، أسرع. كلُّ زرٍّ
/// باسمه تحته — لا رمزَ يُخمَّن معناه — وهدفُ لمسه أوسعُ من رسمه.
struct ComfortBar: View {
    @ObservedObject var scroller: ComfortScroller
    let palette: ReadingPalette
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .center, spacing: 0) {
                side("tortoise.fill", loc("أبطأ"), enabled: store.comfortSpeed > 1) {
                    store.comfortSpeed -= 1
                }
                side("arrow.up", loc("رجوع"), enabled: true) { scroller.page(forward: false) }
                play
                side("arrow.down", loc("تقديم"), enabled: true) { scroller.page(forward: true) }
                side("hare.fill", loc("أسرع"), enabled: store.comfortSpeed < ComfortPace.levels) {
                    store.comfortSpeed += 1
                }
            }
            Text(caption)
                .font(Theme.display(12.5, weight: .medium))
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 9)
        .frame(maxWidth: 520)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(palette.paper)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 8)
    }

    private var caption: String {
        loc("السرعة %1$@ من %2$@", store.comfortSpeed.counterText, ComfortPace.levels.counterText)
    }

    private var play: some View {
        Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            scroller.toggle()
        } label: {
            Image(systemName: scroller.isRunning ? "pause.fill" : "play.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(palette.paper)
                .frame(width: 66, height: 66)
                // الزرّ الرئيس حبرٌ مصمت على ورق الصفحة — كالزرّ الأساسي في التطبيق.
                .background(Circle().fill(palette.ink))
                .frame(maxWidth: .infinity)
        }
        .pressable()
        .accessibilityLabel(scroller.isRunning ? loc("إيقاف الحركة") : loc("تشغيل الحركة"))
    }

    private func side(_ icon: String, _ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .regular))
                    .frame(width: 50, height: 40)
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
                Text(title)
                    .font(Theme.display(12.5, weight: .semibold))
            }
            .foregroundStyle(palette.ink)

            .frame(maxWidth: .infinity, minHeight: 64)
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.35)
        }
        .pressable()
        .disabled(!enabled)
        .accessibilityLabel(title)
    }
}
