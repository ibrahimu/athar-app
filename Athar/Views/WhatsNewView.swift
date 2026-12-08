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
        .init(id: "madinah", icon: "book.pages.fill", accent: "green", title: "مصحف المدينة صفحة بصفحة",
              detail: "اقرأ كما في المصحف المطبوع ذي الخمسة عشر سطرًا: 604 صفحات بخط مجمع الملك فهد، سطرًا بسطر.", tab: .mushaf),
        .init(id: "comfort", icon: "textformat.size.larger", accent: "calm", title: "القراءة المريحة",
              detail: "خط كبير يتحرّك وحده بالسرعة التي تختارها، بلا لمس ولا تقليب. مناسبة لكبار السن ولمن يتعبه الخط الصغير.", tab: .mushaf),
        .init(id: "studio", icon: "photo.on.rectangle.angled", accent: "gold", title: "استوديو الآيات",
              detail: "ضع آية بخط المصحف على صورتك أو على خلفية جاهزة، واختر لون النص. صورة ثابتة، أو مقطع تظهر فيه الآيات آية آية أو كلمة كلمة مع تلاوتها بصوت القارئ الذي تختاره.", tab: .phrases),
        .init(id: "giving", icon: "heart.fill", accent: "maghrib", title: "العطاء",
              detail: "باب خير يختاره لك أثر كل يوم عبر منصة إحسان، ومعه المنصات الرسمية الأخرى للتبرع. أثر لا يجمع التبرعات، يوصلك إلى المنصة فقط.", tab: .giving),
        .init(id: "athan", icon: "bell.badge.fill", accent: "dusk", title: "أذان أوثق",
              detail: "أصلحنا سبب اختفاء الأذان عند بعض المستخدمين، وصار وقت الصلاة يبقى ظاهرًا مدة أطول بعد الأذان. وإن طال غيابك عن أثر صارت التنبيهات تكفي أيامًا أطول، وينبّهك أثر قبل أن تتوقف وبعد توقفها.", tab: .prayer),
        .init(id: "city", icon: "location.fill", accent: "sea", title: "يعرف أنك انتقلت",
              detail: "إذا وصلت مدينة أخرى رحّب بك أثر وعرض عليك مواقيتها، وأسماء المدن صارت بالعربية.", tab: .prayer),
        .init(id: "more", icon: "sparkles", accent: "noon", title: "وأشياء أخرى",
              detail: "الآيات في العبارات والعلامات والأحكام صارت بخط المصحف، ومن أراد النسخ بدّله من الإعدادات. وسورة الكهف تُحتسب لك من ليلة الجمعة، والتنقل بين الأدعية بالسحب، وحذف عدة سور محمّلة مرة واحدة، وتخريج الحديث بين قوسين وشارته تسمّي الصحيح الذي ورد فيه.", tab: nil),
    ]

    var onOpen: ((AppTab) -> Void)? = nil

    var body: some View {
        ZStack {
            AtharBackground(tint: Theme.accent, secondary: Theme.gold)
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        IconChip(icon: "sparkles", tint: Theme.gold, size: .lg)
                        Text(loc("جديد أثر %1$@", Self.version))
                            .font(Theme.display(24, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text(loc("مصحف المدينة، والقراءة المريحة، واستوديو الآيات، والعطاء."))
                            .font(Theme.display(13))
                            .foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 22)

                    SettingsCard {
                        ForEach(Array(Self.items.enumerated()), id: \.element.id) { i, item in
                            Button {
                                onClose()
                                if let tab = item.tab { onOpen?(tab) }
                            } label: {
                                SettingsRow(icon: item.icon, tint: Theme.accent(for: item.accent),
                                            title: item.title, subtitle: item.detail) {
                                    Image(systemName: "chevron.forward")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Theme.inkFaint)
                                }
                            }
                            .buttonStyle(.plain)
                            .appearStagger(i)
                            if i < Self.items.count - 1 { SettingsDivider() }
                        }
                    }

                    Button {
                        onClose()
                    } label: {
                        Text(loc("ابدأ"))
                            .font(Theme.display(16, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .gradientButton(Theme.goldButtonGradient, glow: Theme.gold)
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
