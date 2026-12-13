import SwiftUI

/// الاختيار المحدَّد بلغة الحبر، كرقائق هدف المسبحة: ورقٌ مسطّح بحدٍّ شعريّ،
/// والمختارُ حدُّه بالحبر وأثقل قليلًا — لا تعبئة ملوّنة ولا ظلّ.
/// يُلبَس للنصّ أو للمحتوى، ويُلوَّن ما فيه بـ`settingsInkChoiceText`.
extension View {
    func settingsInkChoice(_ on: Bool, radius: CGFloat = Theme.Radius.sm) -> some View {
        background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(on ? Theme.ink : Theme.hairline, lineWidth: on ? 1 : 0.5)
        )
    }

    /// النسخة الكبسوليّة للرقائق المستديرة الطرفين.
    func settingsInkCapsule(_ on: Bool) -> some View {
        background(Capsule().fill(Theme.surface))
            .overlay(Capsule().strokeBorder(on ? Theme.ink : Theme.hairline, lineWidth: on ? 1 : 0.5))
    }
}

extension Theme {
    /// لون نصّ الاختيار: الحبر للمختار، والحبر الخفيف لغيره.
    static func choiceInk(_ on: Bool) -> Color { on ? Theme.ink : Theme.inkSoft }
}
