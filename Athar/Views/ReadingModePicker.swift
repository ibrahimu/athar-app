import SwiftUI

/// خانة «طريقة العرض»: بلاطاتٌ على شبكةٍ واحدة، الأيقونة في مربّعٍ ثابت والاسم
/// وشرحه يبدآن من حافّةٍ واحدة — فتصطفّ الأيقونات عمودًا والنصوص عمودًا، مهما
/// اختلف عرض الرمز أو طول الاسم. كانت الأيقونة والاسم يتوسّطان البلاطة معًا،
/// فيقع كل رمزٍ في موضعٍ غير موضع جاره وتبدو الخانة مائلة.
struct ReadingModePicker: View {
    @EnvironmentObject private var store: AtharStore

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
        let on = store.readingMode == mode
        return Button {
            store.readingMode = mode
            Haptics.tap(enabled: store.hapticsEnabled)
        } label: {
            HStack(spacing: 10) {
                // رقاقة الأيقونة المشتركة في عمودٍ ثابت: صبغةٌ خفيفة ورمزٌ بلون العلامة،
                // فتصطفّ الرموز عمودًا والنصوص عمودًا كما في صفوف الفهرس.
                IconChip(icon: mode.icon, tint: Theme.mark, size: .sm)
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(Theme.display(14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(mode.hint)
                        .font(Theme.display(11, weight: .regular))
                        .foregroundStyle(Theme.inkFaint)
                }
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
