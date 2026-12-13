import SwiftUI

// MARK: - قطع القوائم المشتركة (الحبر الملوّن)
//
// عائلةٌ واحدة للبلاطات والصفوف حتى لا تنسخ الشاشات أشكالها:
// - `InkGroup`: سطح البطاقة (ورقٌ + حدٌّ شعري ٠٫٧٥ بنصف قطر Theme) يضمّ صفوفًا.
// - `InkRow`: رقاقة أيقونة ملوّنة + عنوانٌ بالحبر + وصفٌ اختياري + ذيل (سهم/قيمة/نقطة/تقدّم).
// - `InkDivider`: فاصلٌ شعريّ يبدأ حيث يبدأ نصّ الصفّ.
// - `InkGroupTitle`: نقطةٌ صغيرة ملوّنة ثم عنوان المجموعة بالحبر — كرؤوس «الأقسام».
// - `InkChip`: رقاقة اختيار — المختارة حدٌّ ونصٌّ بلون العلامة، وغيرها ورقٌ بحدٍّ شعري.
// كلّ الألوان من Theme عند الرسم فتتبع الطابع والوضع الفاتح/الداكن واختيار «موحّد/متعدّد».

/// نقطة رأس القسم: قرصٌ مصمت صغير باللون — بلا حلقة ولا ظلّ.
struct InkHeaderDot: View {
    var tint: Color = Theme.mark
    var size: CGFloat = 6

    var body: some View {
        Circle()
            .fill(Theme.iconTint(tint))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// عنوان مجموعة: نقطةٌ صغيرة بلون العلامة (أو لون القسم في الوضع المتعدّد) ثم العنوان بالحبر.
struct InkGroupTitle: View {
    let text: String
    var tint: Color = Theme.mark

    init(_ text: String, tint: Color = Theme.mark) {
        self.text = text
        self.tint = tint
    }

    var body: some View {
        HStack(spacing: 7) {
            InkHeaderDot(tint: tint, size: 6)
            Text(text)
                .font(Theme.display(13, weight: .semibold))
                .foregroundStyle(Theme.ink)
        }
        // عنوان المجموعة عنوانٌ حقيقة: يقفز إليه VoiceOver بدل تصفّح الصفوف صفًّا صفًّا.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, 4)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// مجموعة صفوف على سطح البطاقة الموحّد. الألوان قيمٌ مُمرَّرة (لا قراءةٌ ساكنة في الجسم)
/// حتى تُعاد صبغة السطح مع تبديل الطابع — كما في CardSurface.
struct InkGroup<Content: View>: View {
    var radius: CGFloat = Theme.corner
    var surface: Color = Theme.surface
    var hairline: Color = Theme.hairline
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        VStack(spacing: 0) { content }
            .background(surface)
            .clipShape(shape)
            .overlay(shape.strokeBorder(hairline, lineWidth: 0.75))
    }
}

/// فاصلٌ شعريّ بين صفوف `InkGroup`، يبدأ من حيث يبدأ نصّ `InkRow` لا من حافّة البطاقة.
struct InkDivider: View {
    var inset: CGFloat = InkRow<EmptyView>.textInset
    /// اللون قيمةٌ من الأب: لو قُرئ ساكنًا لبقي الفاصل بلون الطابع السابق (المدخل الوحيد رقم).
    var color: Color = Theme.hairline

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: 0.7)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// ذيل الصفّ الجاهز.
enum InkRowAccessory {
    case none
    /// سهمٌ باهت للتنقّل.
    case chevron
    /// قيمةٌ نصّية هادئة ثم سهم.
    case value(String)
    /// نقطة حبرٍ بحالتها (القادمة، الحاضرة، المُحبَّرة، الفائتة).
    case dot(InkDot.State)
    /// علامة اختيار بلون العلامة.
    case check(Bool)
}

/// صفٌّ موحّد: رقاقة أيقونة (اختيارية) + عنوان بالحبر + وصفٌ باهت + ذيل، وخطُّ تقدّمٍ
/// رفيعٌ اختياريّ تحت النصّ بلون العلامة. يُجمع لـVoiceOver عنصرًا واحدًا.
struct InkRow<Trailing: View>: View {
    /// بداية النصّ من الحافّة البادئة: هامش ١٦ + رقاقة ٣٨ + فُرجة ١٢.
    static var textInset: CGFloat { 16 + IconChip.Size.md.rawValue + 12 }

    var icon: String? = nil
    var tint: Color = Theme.mark
    let title: String
    var subtitle: String? = nil
    /// خطّ تقدّمٍ رفيع تحت النصّ (صفرٌ إلى واحد) — nil: لا خطّ.
    var progress: Double? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                IconChip(icon: icon, tint: tint, size: .md)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.display(16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let progress {
                    InkStroke(progress: progress, weight: 1.5, ink: Theme.iconTint(tint))
                        .padding(.top, 5)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .modifier(InkRowProgressValue(progress: progress))
    }
}

/// يعلن نسبة التقدّم لـVoiceOver حين يحمل الصفّ خطًّا.
private struct InkRowProgressValue: ViewModifier {
    let progress: Double?
    func body(content: Content) -> some View {
        if let progress {
            content.accessibilityValue(Int((min(1, max(0, progress)) * 100).rounded()).percentText)
        } else {
            content
        }
    }
}

extension InkRow where Trailing == InkRowAccessoryView {
    init(icon: String? = nil,
         tint: Color = Theme.mark,
         title: String,
         subtitle: String? = nil,
         progress: Double? = nil,
         accessory: InkRowAccessory = .chevron) {
        self.init(icon: icon, tint: tint, title: title, subtitle: subtitle, progress: progress) {
            InkRowAccessoryView(accessory: accessory, tint: tint)
        }
    }
}

/// رسم ذيل الصفّ الجاهز.
struct InkRowAccessoryView: View {
    let accessory: InkRowAccessory
    var tint: Color = Theme.mark
    /// ما أُتمّ اليوم: علامة صحٍّ بلون الصفّ قبل السهم — واحدةٌ في الأذكار والصلاة والرئيسة.
    var done: Bool = false

    var body: some View {
        switch accessory {
        case .none:
            EmptyView()
        case .chevron:
            HStack(spacing: 10) {
                if done { InkDoneCheck(tint: tint).accessibilityHidden(true) }
                chevron
            }
        case .value(let text):
            HStack(spacing: 6) {
                Text(text)
                    .font(Theme.display(15, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .monospacedDigit()
                    .lineLimit(1)
                chevron
            }
        case .dot(let state):
            InkDot(state: state, size: 10, ink: Theme.iconTint(tint))
        case .check(let on):
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                .font(.system(size: Theme.scaled(20)))
                .foregroundStyle(on ? Theme.iconTint(tint) : Theme.inkFaint)
                .accessibilityHidden(true)
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.forward")
            .font(.system(size: Theme.scaled(12), weight: .semibold))
            .foregroundStyle(Theme.inkFaint)
            .accessibilityHidden(true)
    }
}

/// علامة «تمّ اليوم» الصغيرة: صحٌّ بلون العلامة، يكبر مع حجم الخطّ كالسهم بجانبه.
struct InkDoneCheck: View {
    var tint: Color = Theme.mark

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: Theme.scaled(12), weight: .bold))
            .foregroundStyle(Theme.iconTint(tint))
    }
}

// MARK: - رقاقة الاختيار

/// رقاقة اختيار مسطّحة: المختارة حدٌّ بلون العلامة ونصٌّ بلونها على صبغةٍ خفيفة منه،
/// وغير المختارة ورقٌ بحدٍّ شعري ونصٌّ بالحبر الليّن. تحمل سمة «مختار» لـVoiceOver.
struct InkChip: View {
    let title: String
    var icon: String? = nil
    var selected: Bool
    var action: () -> Void

    var body: some View {
        let shape = Capsule()
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: Theme.scaled(12), weight: .semibold)) }
                Text(title)
            }
            .font(Theme.display(14, weight: selected ? .semibold : .medium))
            .foregroundStyle(selected ? Theme.mark : Theme.inkSoft)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(shape.fill(selected ? Theme.chipFill(Theme.mark) : Theme.surface))
            .overlay(shape.strokeBorder(selected ? Theme.mark : Theme.hairline,
                                        lineWidth: selected ? 1.25 : 0.75))
            .contentShape(shape)
            .frame(minHeight: 44)
        }
        // تصغيرٌ خفيف عند الضغط كسائر أزرار التطبيق (ويسكن مع «تقليل الحركة»).
        .pressable()
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
