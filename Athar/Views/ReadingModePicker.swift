import SwiftUI

/// خانة «طريقة العرض»: بلاطاتٌ على شبكةٍ واحدة، الأيقونة في مربّعٍ ثابت والاسم
/// وشرحه يبدآن من حافّةٍ واحدة — فتصطفّ الأيقونات عمودًا والنصوص عمودًا، مهما
/// اختلف عرض الرمز أو طول الاسم. كانت الأيقونة والاسم يتوسّطان البلاطة معًا،
/// فيقع كل رمزٍ في موضعٍ غير موضع جاره وتبدو الخانة مائلة.
///
/// النقرة تُبرز البلاطة فورًا، ويُطبَّق الوضع على المصحف بعدها بلحظة: إعادة رسم الصفحة
/// ثقيلة، فلو جرت في النقرة نفسها لتأخّر الإبراز وعلقت الورقة حتى تنتهي.
struct ReadingModePicker: View {
    /// ما اختاره القارئ ولم يُطبَّق بعد — يمرّره الأب ليبدّل خاناته معه فورًا.
    var pending: Binding<ReadingMode?>? = nil

    @EnvironmentObject private var store: AtharStore
    @State private var picked: ReadingMode?
    @State private var apply: DispatchWorkItem?

    /// المُبرَز: آخر ما نُقر، ثم ما في المخزن.
    private var current: ReadingMode { pending?.wrappedValue ?? picked ?? store.readingMode }

    /// المهلة قبل التطبيق: بقدر حركة الخانات تحت الشبكة، فلا تتقطّع.
    static let applyDelay = Motion.standard

    private func choose(_ mode: ReadingMode) {
        guard mode != current else { return }
        Haptics.tap(enabled: store.hapticsEnabled)
        picked = mode
        pending?.wrappedValue = mode
        apply?.cancel()
        let work = DispatchWorkItem {
            store.readingMode = mode
            picked = nil
            pending?.wrappedValue = nil
        }
        apply = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.applyDelay, execute: work)
    }

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(ReadingMode.pageModes) { tile($0) }
            }
            // «القراءة المريحة» ليست صفحةً خامسة بل طريقةٌ أخرى في القراءة، فلها
            // سطرٌ كامل تحت الشبكة يسع شرحَها.
            tile(.comfort)
        }
    }

    private func tile(_ mode: ReadingMode) -> some View {
        let on = current == mode
        return Button {
            choose(mode)
        } label: {
            HStack(spacing: 10) {
                // رقاقة الأيقونة المشتركة في عمودٍ ثابت: صبغةٌ خفيفة ورمزٌ بلون العلامة،
                // فتصطفّ الرموز عمودًا والنصوص عمودًا كما في صفوف الفهرس.
                IconChip(icon: mode.icon, tint: Theme.mark, size: .sm)
                Text(mode.title)
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            // المختارة حدُّها بلون العلامة وغيرها بحدٍّ شعري — على الورق نفسه، لا تعبئة.
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(on ? Theme.mark : Theme.hairline, lineWidth: on ? 1.25 : 0.75))
        }

        .pressable()
        .accessibilityLabel(Text(verbatim: "\(mode.title)، \(mode.hint)"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
