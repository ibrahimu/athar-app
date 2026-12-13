import SwiftUI

/// الاختيار المحدَّد بلغة «الحبر الملوّن»، كـ`InkChip`: غير المختار ورقٌ مسطّح بحدٍّ شعريّ،
/// والمختارُ حدُّه بلون العلامة (لون الطابع) على صبغةٍ خفيفة منه — بلا ظلّ ولا تدرّج.
/// يُلبَس للنصّ أو للمحتوى، ويُلوَّن ما فيه بـ`Theme.choiceInk`.
extension View {
    func settingsInkChoice(_ on: Bool, radius: CGFloat = Theme.Radius.sm) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(shape.fill(on ? Theme.chipFill(Theme.mark) : Theme.surface))
            .overlay(shape.strokeBorder(on ? Theme.mark : Theme.hairline, lineWidth: on ? 1.25 : 0.75))
    }

    /// النسخة الكبسوليّة للرقائق المستديرة الطرفين.
    func settingsInkCapsule(_ on: Bool) -> some View {
        background(Capsule().fill(on ? Theme.chipFill(Theme.mark) : Theme.surface))
            .overlay(Capsule().strokeBorder(on ? Theme.mark : Theme.hairline, lineWidth: on ? 1.25 : 0.75))
    }
}

extension Theme {
    /// لون نصّ الاختيار: لون العلامة للمختار، والحبر الليّن لغيره.
    static func choiceInk(_ on: Bool) -> Color { on ? Theme.mark : Theme.inkSoft }
}
