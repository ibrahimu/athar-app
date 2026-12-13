import WidgetKit
import SwiftUI

// MARK: - Timeline

struct DhikrEntry: TimelineEntry {
    let date: Date
    /// قد يخلو المدخل من ذكر حين يعزّ ملف الأذكار — ولا يُكتب هنا بديلٌ عنه: نصٌّ
    /// شرعيّ يُملى في السويفت أسوأ من بطاقةٍ تحمل اسم التطبيق وحده. وهو صنيع
    /// مضاعفة الساعة نفسه (DhikrComplication).
    let dhikr: Dhikr?
    let categoryTitle: String
    /// معرّف الباب حين يختاره صاحب الودجة — به تفتح على بابه لا على رأس الأذكار.
    let categoryId: String?
    let moment: AtharStyle.Moment

    /// من الودجة إلى موضعها من التطبيق: الباب المختار إن كان، وإلا الأذكار جملةً.
    var url: URL? {
        URL(string: categoryId.map { "athar://open/adhkar/\($0)" } ?? "athar://open/adhkar")
    }
}

struct DhikrProvider: AppIntentTimelineProvider {
    /// Rotation pool: short, self-contained adhkar that read well small.
    /// وفي الباب المختار: قصاره وحدها بميزان المكتبة نفسه — فإن لم يكن فيه قصير عُرض على طوله.
    private func pool(for section: DhikrSectionChoice) -> [Dhikr] {
        guard let category = section.category else {
            let short = AdhkarLibrary.shortItems
            return short.isEmpty ? AdhkarLibrary.allItems : short
        }
        let ids = Set(category.items.map(\.id))
        let short = AdhkarLibrary.shortItems.filter { ids.contains($0.id) }
        return short.isEmpty ? category.items : short
    }

    private func dhikr(at date: Date, section: DhikrSectionChoice) -> Dhikr? {
        let items = pool(for: section)
        guard !items.isEmpty else { return nil }
        // New dhikr every 30 minutes, stable across widget reloads.
        let slot = Int(date.timeIntervalSince1970 / 1800)
        return items[abs(slot) % items.count]
    }

    private func category(for dhikr: Dhikr) -> String {
        AdhkarLibrary.categories.first { $0.items.contains(where: { $0.id == dhikr.id }) }?.title ?? "أثر"
    }

    private func entry(at date: Date, section: DhikrSectionChoice) -> DhikrEntry {
        let d = dhikr(at: date, section: section)
        return DhikrEntry(date: date, dhikr: d,
                          categoryTitle: section.category?.title ?? d.map { category(for: $0) } ?? "أثر",
                          categoryId: section.category?.id,
                          moment: .resolved(at: date, times: AtharStore.shared.prayerTimes(for: date)))
    }

    func placeholder(in context: Context) -> DhikrEntry {
        entry(at: Date(), section: .auto)
    }

    func snapshot(for configuration: DhikrWidgetIntent, in context: Context) async -> DhikrEntry {
        entry(at: Date(), section: configuration.section)
    }

    func timeline(for configuration: DhikrWidgetIntent, in context: Context) async -> Timeline<DhikrEntry> {
        let now = Date()
        // Twelve half-hour slots — six hours of content per refresh.
        let entries = (0..<12).map { entry(at: now.addingTimeInterval(Double($0) * 1800), section: configuration.section) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

// MARK: - Views

struct DhikrWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DhikrEntry

    /// صدر الذكر للسطر المفرد: كاملًا إن وسعه، وإلا ما قبل أوّل فاصلةٍ عربية موصولًا
    /// بـ«…»، وإلا النصّ كلّه يبتره النظام بـ«…» من عنده. ولا يُقطع بحدّ كلمة بلا
    /// علامة: فيُقرأ النفيُ بلا استثنائه جملةً تامّة، وقد تغيّر المعنى.
    static func inlineHead(_ text: String) -> String {
        guard text.count > 34 else { return text }
        if let comma = text.firstIndex(of: "،") {
            let head = String(text[text.startIndex..<comma])
            if head.count >= 8 { return head + "…" }
        }
        return text
    }

    /// ما تكتبه البطاقة: الذكر إن حضر، وإلا اسمُ التطبيق. البطاقةُ تخلو ولا تُملأ
    /// بذكرٍ يُكتب في السويفت — والاسم أصدق من نصٍّ لا أصل له في adhkar.json.
    private var text: String { entry.dhikr?.text ?? "أثر" }

    var body: some View {
        switch family {
        case .accessoryInline:
            // سطرٌ واحد يفرضه النظام: الذكر كاملًا يُبتر في وسطه بـ«…»، فيُدفع إليه
            // صدرُه إلى أوّل فاصلة — وعلامةُ «…» باقيةٌ على كل ذكرٍ لم يتمّ.
            Text(DhikrWidgetView.inlineHead(text))

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "sparkles").font(.system(size: 11, weight: .semibold))
                    Text(loc("ذِكر")).font(.system(size: 11, weight: .semibold))
                }
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.categoryTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .widgetAccentable()
                // ونصُّ القفل شرعيٌّ كنصّ الشاشة: بخطّ النسخ لا بخطّ النظام، وإلا
                // خرج تشكيلُه ضعيفًا واختلف عن الذكر نفسه في بطاقة الشاشة.
                Text(text)
                    .font(Theme.dhikrFont(fixed: 13))
                    .lineLimit(3)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)

        case .systemSmall:
            BareAware(moment: entry.moment) {
                homeCard(textSize: 15, lines: 5, showFooter: false)
            } bare: { ink in
                // في السيارة وعلى StandBy: الذكر وحده بخطّ النسخ كبيرًا، يُقرأ بلمحة.
                GlanceCard(ink: ink, icon: "sparkles", label: entry.categoryTitle) {
                    Text(text)
                        .font(Theme.dhikrFont(fixed: 22))
                        .lineSpacing(4)
                        .lineLimit(3)
                        .minimumScaleFactor(0.5)
                        .multilineTextAlignment(.leading)
                }
            }

        case .systemLarge:
            homeCard(textSize: 24, lines: 10, showFooter: true)

        default: // systemMedium
            homeCard(textSize: 19, lines: 5, showFooter: true)
        }
    }

    private func homeCard(textSize: CGFloat, lines: Int, showFooter: Bool) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Circle()
                    .fill(entry.moment.tint)
                    .frame(width: 5, height: 5)
                Text(entry.categoryTitle)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(entry.moment.tint)
                Spacer()
            }

            Text(text)
                // نصٌّ شرعي بخطّ النسخ كالحديث واسم اليوم في الحزمة نفسها — وكان
                // بخطّ النظام فيخرج تشكيلُه أضعف ويختلف عن جاره على الشاشة.
                // و«الثابت» لأن لوحة الودجة بأبعادٍ مقطوعة لا تتّسع لتضخّم Dynamic Type.
                .font(Theme.dhikrFont(fixed: textSize))
                .foregroundStyle(entry.moment.ink)
                .lineSpacing(7)
                .lineLimit(lines)
                .minimumScaleFactor(0.55)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

            if showFooter, let d = entry.dhikr, d.hasReference {
                Text(Attribution.wrapped(d.reference))
                    .font(.system(size: 9))
                    .foregroundStyle(entry.moment.inkSoft)
                    .lineLimit(1)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - Widget

struct DhikrWidget: Widget {
    private let kind = "AtharDhikrWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: DhikrWidgetIntent.self, provider: DhikrProvider()) { entry in
            DhikrWidgetView(entry: entry)
                .atharDigits()   // صيغة الأرقام المختارة في التطبيق
                .containerBackground(for: .widget) {
                    AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.75)
                }
                // إلى الباب المختار حين يُختار، وإلا فإلى الأذكار جملةً كما كانت.
                .widgetURL(entry.url)
        }
        .configurationDisplayName("ذِكر")
        .description("ذكر يتجدّد على مدار اليوم — من كل الأقسام أو من قسم تختاره.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryInline, .accessoryCircular, .accessoryRectangular
        ])
    }
}
