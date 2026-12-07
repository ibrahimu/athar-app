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
                Image(systemName: mode.icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(on ? Theme.onAccent : Theme.accent)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(on ? Theme.onAccent.opacity(0.18) : Theme.accent.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(Theme.display(14, weight: .semibold))
                        .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                    Text(mode.hint)
                        .font(Theme.display(11, weight: .regular))
                        .foregroundStyle(on ? Theme.onAccent.opacity(0.85) : Theme.inkFaint)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(on ? Theme.accent : Theme.surfaceAlt))
        }
        .pressable()
        .accessibilityLabel(Text(verbatim: "\(mode.title)، \(mode.hint)"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
