import SwiftUI

/// «ما الجديد» — تُعرض مرة واحدة بعد كل تحديث كبير، لأن الإصدار يضيف أقسامًا
/// كاملة لن يكتشفها المستخدم وحده. تُحفظ نسخة العرض في التفضيلات فلا تعود.
struct WhatsNewView: View {
    @EnvironmentObject private var store: AtharStore
    /// يُغلق من الأب (يُعرض تراكبًا لا ورقة: الأوراق المطلوبة لحظة الإقلاع كانت تُهدم فور ظهورها).
    var onClose: () -> Void = {}

    /// يُرفع مع كل إصدار يستحق العرض.
    static let version = "2.0"

    struct Item: Identifiable {
        let id: String
        let icon: String
        let accent: String
        let title: String
        let detail: String
        let tab: AppTab?
    }

    /// نصوصُ البطاقات ساكنةٌ ومكشوفةٌ للاختبار: أرقامُها غربيةٌ كأرقام التطبيق كلّه،
    /// وهذا شرطٌ يُحرَس لا يُتذكَّر — الرقم الهنديّ هنا يخالف ما يقرؤه المستخدم في
    /// الإشعار نفسه وفي كل عدّادٍ في التطبيق.
    static let items: [Item] = [
        .init(id: "madinah", icon: "book.pages.fill", accent: "green", title: "مصحف المدينة صفحة بصفحة", detail: "", tab: .mushaf),
        .init(id: "comfort", icon: "textformat.size.larger", accent: "calm", title: "القراءة المريحة", detail: "", tab: .mushaf),
        .init(id: "studio", icon: "photo.on.rectangle.angled", accent: "gold", title: "استوديو الآيات", detail: "", tab: .phrases),
        .init(id: "giving", icon: "heart.fill", accent: "maghrib", title: "العطاء", detail: "", tab: .giving),
        .init(id: "ink", icon: "paintpalette.fill", accent: "dusk", title: "هوية جديدة باثني عشر لونًا وثمانية نقوش", detail: "", tab: .settings),
        .init(id: "travel", icon: "airplane", accent: "sea", title: "وضع السفر بضغطة", detail: "", tab: .prayer),
        .init(id: "athan", icon: "bell.badge.fill", accent: "noon", title: "أذان أوثق", detail: "", tab: .prayer),
    ]

    var onOpen: ((AppTab) -> Void)? = nil

    var body: some View {
        ZStack {
            AtharBackground(tint: Theme.accent, secondary: Theme.gold)
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        IconChip(icon: "sparkles", size: .lg)
                        Text(loc("جديد أثر %1$@", Self.version))
                            .font(Theme.display(24, weight: .bold))
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.top, 22)

                    InkGroup {
                        ForEach(Array(Self.items.enumerated()), id: \.element.id) { i, item in
                            Button {
                                onClose()
                                if let tab = item.tab { onOpen?(tab) }
                            } label: {
                                InkRow(icon: item.icon, tint: Theme.accent(for: item.accent),
                                       title: item.title,
                                       accessory: item.tab == nil ? .none : .chevron)
                            }
                            .buttonStyle(.plain)
                            .appearStagger(i)
                            if i < Self.items.count - 1 { InkDivider() }
                        }
                    }

                    Button {
                        onClose()
                    } label: {
                        Text(loc("ابدأ"))
                            .font(Theme.display(16, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .gradientButton()
                    }
                    .pressable()
                    .padding(.top, 4)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
        }
    }
}
