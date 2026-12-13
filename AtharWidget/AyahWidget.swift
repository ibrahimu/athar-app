import WidgetKit
import SwiftUI

// MARK: - آية اليوم
//
// آيةٌ كل يوم من قائمةٍ مختارة بمراجعها وحدها (سورة:آية) — والنصّ لا يُكتب هنا أبدًا:
// يُقرأ من quran.json المدقَّق بـQuran.text(ref)، فإن غاب الملف خلت البطاقة من النصّ
// ولم تُملأ ببديل. والاختيار آياتٌ تامّةُ المعنى بنفسها، لا تبدأ في وسط جملة.
//
// والآية بخطّ المجمع ونصّه وعلامة رأسها كسائر الآيات في التطبيق: الخطّ وجدول المصحف
// في حزمة الودجة (`WidgetMushafText`)، ولا يُخلط خطّ المجمع بنصٍّ غير نصّه — فإن غابا
// عُرض نصّ التطبيق بالنسخ.

/// القائمة المختارة ومقاساتها: لكلّ مقاس ما يسعه من الآيات، فلا تُبتر آيةٌ في المربّع الصغير.
private enum AyahPicks {
    /// مراجع لا نصوص.
    static let refs: [AyahRef] = [
        (2, 152), (2, 153), (2, 186), (2, 201), (2, 255), (2, 286), (3, 8), (3, 139),
        (3, 200), (6, 162), (7, 23), (7, 56), (8, 46), (9, 51), (10, 62), (11, 115),
        (13, 28), (14, 7), (14, 40), (15, 98), (16, 97), (16, 128), (17, 24), (17, 80),
        (18, 10), (20, 25), (20, 114), (21, 87), (21, 89), (23, 118), (24, 35), (25, 74),
        (29, 69), (33, 41), (33, 56), (35, 15), (39, 10), (39, 53), (40, 60), (42, 19),
        (50, 16), (52, 48), (55, 13), (57, 4), (59, 22), (64, 11), (73, 8), (93, 3),
        (93, 5), (94, 6), (94, 8)
    ].map { AyahRef(surah: $0.0, ayah: $0.1) }

    /// أطول ما يسعه كل مقاس بعدد المحارف مع علامات التشكيل (unicodeScalars لا count: الحرف
    /// وحركاته عند Swift محرفٌ واحد) — قيس على خطّ النسخ بأحجام البطاقات أدناه: في الصغير
    /// إحدى وعشرون آية، وفي المتوسط ستٌّ وأربعون، والكبير يسع القائمة كلّها.
    static func limit(for family: WidgetFamily) -> Int {
        switch family {
        case .systemSmall:  return 95
        case .systemMedium: return 185
        default:            return .max
        }
    }

    /// آية اليوم للمقاس: يومٌ بعد يوم في القائمة، ثابتةٌ طول اليوم مهما أُعيد بناء الودجة.
    static func pick(for date: Date, family: WidgetFamily) -> (ref: AyahRef, text: String)? {
        let limit = limit(for: family)
        let fitting: [(ref: AyahRef, text: String)] = refs.compactMap { ref in
            guard let text = Quran.text(ref), text.unicodeScalars.count <= limit else { return nil }
            return (ref, text)
        }
        guard !fitting.isEmpty else { return nil }
        let cal = Calendar.current
        let epoch = cal.date(from: DateComponents(year: 2024, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let day = cal.dateComponents([.day], from: cal.startOfDay(for: epoch), to: cal.startOfDay(for: date)).day ?? 0
        return fitting[((day % fitting.count) + fitting.count) % fitting.count]
    }

    /// نصّ المجمع للقائمة كلّها، يُستخرج مرّةً واحدة في عمر الإضافة.
    static let uthmani: [AyahRef: String] = WidgetMushafText.texts(for: refs)
}

struct AyahEntry: TimelineEntry {
    let date: Date
    let ref: AyahRef?
    let text: String?
    /// نصّ المجمع بعلامة رأس الآية — أو nil فيُعرض `text` بالنسخ.
    let uthmani: String?
    let moment: AtharStyle.Moment

    /// «سورة البقرة · 152» — اسم السورة من بيانات المصحف نفسها.
    var citation: String? {
        guard let ref, let surah = Quran.surah(ref.surah) else { return nil }
        return loc("سورة %1$@ · %2$@", surah.name, ref.ayah.counterText)
    }

    var url: URL? {
        URL(string: ref.map { "athar://open/surah/\($0.surah)" } ?? "athar://open/mushaf")
    }
}

struct AyahProvider: TimelineProvider {
    private func entry(at date: Date, family: WidgetFamily) -> AyahEntry {
        let pick = AyahPicks.pick(for: date, family: family)
        return AyahEntry(date: date, ref: pick?.ref, text: pick?.text,
                         uthmani: pick.flatMap { AyahPicks.uthmani[$0.ref] },
                         moment: .resolved(at: date, times: AtharStore.shared.prayerTimes(for: date)))
    }

    func placeholder(in context: Context) -> AyahEntry { entry(at: Date(), family: context.family) }
    func getSnapshot(in context: Context, completion: @escaping (AyahEntry) -> Void) {
        completion(entry(at: Date(), family: context.family))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AyahEntry>) -> Void) {
        // الآية تتبدّل عند منتصف الليل، واللوحة عند مطالع الصلوات — كحديث اليوم سواء.
        completion(Timeline(entries: PaletteTimeline.moments(from: Date()).map { entry(at: $0, family: context.family) },
                            policy: .atEnd))
    }
}

struct AyahWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AyahEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                BareAware(moment: entry.moment) {
                    card(size: 16, lines: 5, spacing: 4)
                } bare: { ink in
                    GlanceCard(ink: ink, icon: "book.closed.fill", label: loc("آية اليوم")) {
                        WidgetAyahText(uthmani: entry.uthmani, plain: entry.text ?? "", size: 20)
                            .lineSpacing(4)
                            .lineLimit(3)
                            .minimumScaleFactor(0.5)
                    } detail: {
                        if let c = entry.citation { glanceDetail(c) }
                    }
                }
            case .systemMedium:
                card(size: 19, lines: 4, spacing: 6)
            default:
                card(size: 24, lines: 12, spacing: 10)
            }
        }
        .widgetURL(entry.url)
    }

    /// البطاقة: عنوانٌ صغير، والآية في وسطها بخطّ المجمع، وتحتها مرجعها بعد خطٍّ رفيع.
    private func card(size: CGFloat, lines: Int, spacing: CGFloat) -> some View {
        let m = entry.moment
        return VStack(alignment: .leading, spacing: 0) {
            Text(loc("آية اليوم"))
                .font(.system(size: family == .systemLarge ? 13 : 11, weight: .semibold))
                .foregroundStyle(m.tint)

            WidgetAyahText(uthmani: entry.uthmani, plain: entry.text ?? "", size: size)
                .foregroundStyle(m.ink)
                .lineSpacing(spacing)
                .lineLimit(lines)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

            if let c = entry.citation {
                Rectangle().fill(m.hairline).frame(height: 1)
                    .padding(.bottom, family == .systemSmall ? 4 : 6)
                Text(c)
                    .font(.system(size: family == .systemLarge ? 12 : 10, weight: .medium))
                    .foregroundStyle(m.inkSoft)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
    }
}

struct AyahWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AtharAyahWidget", provider: AyahProvider()) { entry in
            AyahWidgetView(entry: entry)
                .atharDigits()   // صيغة الأرقام المختارة في التطبيق
                .containerBackground(for: .widget) { AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.7) }
        }
        .configurationDisplayName("آية اليوم")
        .description("آية من كتاب الله كل يوم، تفتح سورتها بلمسة.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
