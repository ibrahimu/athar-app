import WidgetKit
import SwiftUI

// MARK: - الودجة بلا خلفية: CarPlay وStandBy
//
// في CarPlay (iOS 26) لا يظهر إلا المربّع الصغير، بألوانه كاملةً لكن بلا خلفيته، على لوحة
// السيارة نفسها — وقد تكون فاتحةً أو داكنة. وفي StandBy كذلك تُنزع الخلفية ويُكبَّر المربّع
// على شاشةٍ سوداء، وفي الليل يُصبغ أحمرَ (الوضع «النابض» vibrant). فالودجة هناك تُقرأ
// بلمحة من بعيد: سطرٌ يقول ما هي، ورقمٌ أو كلمةٌ كبيرة، وسطرٌ يكمّلها — لا أكثر.
// وألوان اللحظة الفاتحة تختفي على لوحةٍ فاتحة، فالحبر هنا من النظام (primary/secondary)
// ولون التمييز من اللحظة في الداكن وحده.

/// ألوان المحتوى حين تُنزع الخلفية.
struct GlanceInk {
    let ink: Color
    let soft: Color
    let tint: Color
    let hairline: Color

    init(moment: AtharStyle.Moment, mode: WidgetRenderingMode, scheme: ColorScheme) {
        if mode == .fullColor {
            ink = .primary
            soft = .secondary
            tint = scheme == .dark ? moment.tint : .primary
        } else {
            // النابض والمصبوغ يلوّنان بأنفسهما: يكفي أن يُفرَّق بين الأوّل والثاني.
            ink = .primary
            soft = .secondary
            tint = .primary
        }
        hairline = Color.primary.opacity(0.2)
    }
}

/// يختار بين وجهَي الودجة: المعتاد فوق خلفيته، ووجه اللمحة حين تُنزع الخلفية.
struct BareAware<Regular: View, Bare: View>: View {
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.colorScheme) private var scheme

    let moment: AtharStyle.Moment
    @ViewBuilder let regular: () -> Regular
    @ViewBuilder let bare: (GlanceInk) -> Bare

    var body: some View {
        if showsBackground {
            regular()
        } else {
            bare(GlanceInk(moment: moment, mode: mode, scheme: scheme))
        }
    }
}

/// وجه اللمحة المعتاد: سطر صغير يُعرّف، ثم العنوان الكبير، ثم سطر يكمّله.
/// والعنوان يُمرَّر منسَّقًا لأن منه ما هو رقم ومنه ما هو نصٌّ شرعيّ بخطّ النسخ.
struct GlanceCard<Headline: View, Detail: View>: View {
    let ink: GlanceInk
    var icon: String?
    let label: String
    @ViewBuilder let headline: () -> Headline
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink.tint)
                        .widgetAccentable()
                        .accessibilityHidden(true)
                }
                Text(label)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ink.soft)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            headline()
                .foregroundStyle(ink.ink)
            detail()
                .foregroundStyle(ink.soft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, WidgetClock.locale)
        .accessibilityElement(children: .combine)
    }
}

extension GlanceCard where Detail == EmptyView {
    init(ink: GlanceInk, icon: String? = nil, label: String, @ViewBuilder headline: @escaping () -> Headline) {
        self.init(ink: ink, icon: icon, label: label, headline: headline, detail: { EmptyView() })
    }
}

/// العنوان الكبير في وجه اللمحة: رقمٌ أو كلمة تُقرأ من بعيد.
func glanceHeadline(_ text: String, size: CGFloat = 34) -> some View {
    Text(text)
        .font(.system(size: size, weight: .bold, design: .rounded))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .monospacedDigit()
}

/// السطر المكمّل في وجه اللمحة.
func glanceDetail(_ text: String) -> some View {
    Text(text)
        .font(.system(size: 15, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
}

// MARK: - الساعة

/// أوقات الودجات بأرقام لاتينية وبمنطقة المكان — تنسيقٌ واحد يُخبَّأ لكل منطقة،
/// فلا يُنشأ منسّقٌ جديد مع كل رسم.
enum WidgetClock {
    static var locale: Locale { Digits.locale }

    private static var cache: [String: DateFormatter] = [:]
    private static let lock = NSLock()

    static func formatter(_ format: String, zone: TimeZone, calendar: Calendar.Identifier = .gregorian) -> DateFormatter {
        let key = "\(format)|\(zone.identifier)|\(calendar)|\(Digits.style.rawValue)"
        lock.lock(); defer { lock.unlock() }
        if let f = cache[key] { return f }
        let f = DateFormatter()
        f.locale = locale
        f.calendar = Calendar(identifier: calendar)
        f.timeZone = zone
        f.dateFormat = format
        cache[key] = f
        return f
    }

    /// «4:12 ص».
    static func time(_ date: Date, zone: TimeZone) -> String {
        formatter("h:mm a", zone: zone).string(from: date)
    }

    /// الوقت بلا «ص/م» — للمساحات الضيّقة على الخطّ الزمني.
    static func shortTime(_ date: Date, zone: TimeZone) -> String {
        formatter("h:mm", zone: zone).string(from: date)
    }
}
