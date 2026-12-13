import AppIntents
import WidgetKit
import SwiftUI

// MARK: - Timeline

struct ProgressEntry: TimelineEntry {
    let date: Date
    let streak: Int
    let total: Int
    let completedToday: Int
    let dailyGoal: Int
    let tasbihCount: Int
    let tasbihTarget: Int
    let moment: AtharStyle.Moment
}

struct ProgressProvider: TimelineProvider {
    private func snapshot(at date: Date) -> ProgressEntry {
        let store = AtharStore.shared
        return ProgressEntry(
            date: date,
            streak: store.displayStreak,
            total: store.totalDhikrCount,
            completedToday: store.completedToday.count,
            dailyGoal: 2, // أذكار الصباح + المساء
            tasbihCount: store.tasbihCount,
            tasbihTarget: store.tasbihTarget,
            moment: .resolved(at: date, times: store.prayerTimes(for: date))
        )
    }

    func placeholder(in context: Context) -> ProgressEntry {
        ProgressEntry(date: Date(), streak: 7, total: 1240, completedToday: 1, dailyGoal: 2,
                      tasbihCount: 19, tasbihTarget: 33, moment: .morning)
    }

    func getSnapshot(in context: Context, completion: @escaping (ProgressEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : snapshot(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ProgressEntry>) -> Void) {
        let entry = snapshot(at: Date())
        let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

// MARK: - Views

struct ProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    /// «تقليل الحركة»: يُكتب العدد الجديد مكان القديم بلا دحرجة.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: ProgressEntry

    private var fraction: Double {
        guard entry.dailyGoal > 0 else { return 0 }
        return min(1, Double(entry.completedToday) / Double(entry.dailyGoal))
    }

    /// ما مضى من الشوط الجاري — الرقم الذي تعرضه شاشة المسبحة نفسها.
    private var roundCount: Int { entry.tasbihCount % max(1, entry.tasbihTarget) }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(loc("أثر · %1$@", streakDays(entry.streak)))

        case .accessoryCircular:
            Gauge(value: fraction) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                Text(entry.streak.counterText)
            }
            .gaugeStyle(.accessoryCircular)
            .widgetAccentable()

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(loc("أثر اليوم"))
                    .font(.system(size: 11, weight: .semibold))
                    .widgetAccentable()
                Text(loc("%1$@ من %2$@ أذكار", entry.completedToday.counterText, entry.dailyGoal.counterText))
                    .font(.system(size: 13))
                Text(streakCaption(entry.streak))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)

        case .systemSmall:
            BareAware(moment: entry.moment) { smallCard } bare: { ink in glance(ink) }

        default:
            mediumCard
        }
    }

    /// وجه اللمحة في CarPlay وStandBy: العدّ كبيرًا وزرّ «سبّح» بعرض المربّع — يعدّ
    /// بالنيّة نفسها دون فتح التطبيق. ولا زرّ تصفير هنا: لمسةٌ خاطئة في السيارة تمحو
    /// العدّ ولا يلتفت إليها السائق.
    private func glance(_ ink: GlanceInk) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(loc("المسبحة"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(ink.soft)
                .lineLimit(1)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(plain(roundCount))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(ink.ink)
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(loc("من %1$@", plain(entry.tasbihTarget)))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(ink.soft)
                    .lineLimit(1)
            }
            .accessibilityHidden(true)
            tasbihButton {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                    Text(loc("سبّح"))
                        .font(.system(size: 17, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundStyle(ink.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(ink.tint.opacity(0.22)))
                .overlay(Capsule().strokeBorder(ink.tint.opacity(0.6), lineWidth: 1))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var smallCard: some View {
            // المربّع الصغير ضيّق عن عمودين، فالحلقة وعنوانها صفٌّ، والمسبحة تحتهما بعرضها.
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    streakRing(size: 52, numberSize: 19)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc("أثرك اليوم"))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(entry.moment.ink)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Text(loc("%1$@ من %2$@ أذكار", entry.completedToday.counterText, entry.dailyGoal.counterText))
                            .font(.system(size: 10))
                            .foregroundStyle(entry.moment.inkSoft)
                            .lineLimit(2).minimumScaleFactor(0.8)
                    }
                }
                Spacer(minLength: 0)
                // المربّع الصغير يسع ١٠٩ نقاط عرضًا على أضيق الشاشات، ويقتطع منها زرّ
                // التصفير وحدوده. فلا تجتمع فيه كلمة «سبّح» والعدّ معًا: كانت الكلمة
                // تنكسر حرفًا حرفًا — والحرف العربي إذا انفرد على سطره انفصل عن جاره
                // وخرج مشوَّهًا — ويُبتر العدّ إلى «…». فبقي العدّ وعلامةُ الزيادة،
                // وهما يقولان ما تقوله الكلمة، واسمُها في وصف الزرّ لقارئ الشاشة.
                HStack(spacing: 6) {
                    tasbihButton {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(entry.moment.tint)
                            // ثلاث صيغ للعدّ ينزل إليها كلّما ضاق المقاس، فيختار النظام
                            // أوّل ما يسع: «٠ من ٣٣» ثم «٠/٣٣» ثم العددُ وحده. وبلا هذا
                            // كان يُبتر إلى «…» على كل الآيفونات — والمبتور هو مقصود الودجة.
                            ViewThatFits(in: .horizontal) {
                                count(loc("%1$@ من %2$@", plain(roundCount), plain(entry.tasbihTarget)))
                                count("\(plain(roundCount))/\(plain(entry.tasbihTarget))")
                                count(plain(roundCount))
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .padding(.horizontal, 8)
                        .background(tasbihShell)
                    }
                    resetButton(side: 42)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var mediumCard: some View {
            HStack(spacing: 14) {
                streakRing(size: 74, numberSize: 24)

                VStack(alignment: .leading, spacing: 5) {
                    Text(loc("أثرك اليوم"))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(entry.moment.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(loc("%1$@ من %2$@ أذكار", entry.completedToday.counterText, entry.dailyGoal.counterText))
                        .font(.system(size: 12))
                        .foregroundStyle(entry.moment.inkSoft)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(loc("%1$@ ذكر بإذن الله", entry.total.counterText))
                        .font(.system(size: 12))
                        .foregroundStyle(entry.moment.tint)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 6) {
                    tasbihButton {
                        VStack(spacing: 3) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(entry.moment.tint)
                            Text(loc("%1$@ من %2$@", roundCount.counterText, entry.tasbihTarget.counterText))
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(entry.moment.ink)
                                .contentTransition(reduceMotion ? .identity : .numericText())
                                .lineLimit(1).minimumScaleFactor(0.6)
                            Text(loc("سبّح"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(entry.moment.inkSoft)
                                // حدُّ السطر يمنع الانكسار الحرفيّ مهما ضاق الإطار.
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(width: 74, height: 74)
                        .background(tasbihShell)
                    }
                    resetButton(side: 30)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: أجزاء

    /// حلقة التتابع: القوس يمتلئ بأذكار اليوم، والرقم في وسطه أيام التتابع.
    private func streakRing(size: CGFloat, numberSize: CGFloat) -> some View {
        ZStack {
            Circle().stroke(entry.moment.ink.opacity(0.16), lineWidth: size > 60 ? 9 : 7)
            // قوسٌ بلون واحد مسطّح — لا تدرّج ولا وهج.
            Circle()
                .trim(from: 0, to: max(0.02, fraction))
                .stroke(entry.moment.tint, style: StrokeStyle(lineWidth: size > 60 ? 9 : 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // رقمٌ فوق كلمته: «٢» عاريةً في حلقةٍ فوق سطر «٠ من ٢ أذكار» يقرؤها الناظر
            // ذكرين لا يومين — فتُسمّى أيامًا تحتها بحرفٍ صغير.
            VStack(spacing: -1) {
                Text(entry.streak.counterText)
                    .font(.system(size: numberSize, weight: .bold))
                    .foregroundStyle(entry.moment.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(entry.streak == 1 ? loc("يوم") : loc("أيام"))
                    .font(.system(size: max(8, numberSize * 0.42), weight: .semibold))
                    .foregroundStyle(entry.moment.inkSoft)
            }
            .padding(.horizontal, 4)
        }
        .frame(width: size, height: size)
        // رقمٌ عارٍ في حلقة: لولا هذا لقرأه الصوتُ «7» لا يدري السامعُ سبعةَ ماذا.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("أيام متتالية"))
        .accessibilityValue(streakCaption(entry.streak))
    }

    /// رقمٌ بلا فاصلة تجميع: «1,000» تكلّف حرفين في مقاسٍ يُحسب فيه كلّ نقطة.
    private func plain(_ n: Int) -> String { n.digits }

    /// صيغة العدّ في المربّع الصغير — واحدة من ثلاث تنزل إليها ViewThatFits.
    private func count(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(entry.moment.ink)
            .contentTransition(reduceMotion ? .identity : .numericText())
            .lineLimit(1)
            .frame(maxWidth: .infinity)
    }

    /// قِشرة المسبحة: تستطيل كبسولةً في الصفّ وتستدير في المربّع — حدٌّ خافت من لون
    /// اللحظة يُفرد الزرّ عمّا حوله فيُعرف أنه يُضغط.
    private var tasbihShell: some View {
        ZStack {
            Capsule().fill(entry.moment.ink.opacity(0.10))
            Capsule().strokeBorder(entry.moment.tint.opacity(0.38), lineWidth: 0.9)
        }
    }

    /// تصفير العدّاد من الودجة: كان لا سبيل إليه إلا بفتح المسبحة، فيقف الرقم عند صاحبه
    /// لا يدري كيف يبدأ من جديد. يصفّر ما يصفّره زرّ الشاشة سواءً — العدّاد وحده،
    /// لا المجموع ولا التتابع.
    private func resetButton(side: CGFloat) -> some View {
        Button(intent: TasbihResetIntent()) {
            Image(systemName: "arrow.counterclockwise")
                .font(.system(size: side > 36 ? 15 : 12, weight: .semibold))
                .foregroundStyle(entry.moment.inkSoft)
                .frame(width: side, height: side)
                .background(tasbihShell)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("تصفير العدّاد"))
    }

    /// المسبحة في مكانها: النيّة تُنفَّذ في العملية نفسها فلا يُفتح التطبيق ولا يُقطع الذكر.
    private func tasbihButton<Label: View>(@ViewBuilder label: () -> Label) -> some View {
        Button(intent: TasbihTapIntent(), label: label)
            .buttonStyle(.plain)
            .accessibilityLabel(loc("سبّح"))
            .accessibilityValue(loc("%1$@ من %2$@", roundCount.counterText, entry.tasbihTarget.counterText))
            .accessibilityHint(loc("اضغط مرّتين للعدّ"))
    }
}

// MARK: - Widget

struct AtharProgressWidget: Widget {
    private let kind = "AtharProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ProgressProvider()) { entry in
            ProgressWidgetView(entry: entry)
                .atharDigits()   // صيغة الأرقام المختارة في التطبيق
                .containerBackground(for: .widget) {
                    AtharStyle.Backdrop(moment: entry.moment, rippleScale: 0.8)
                }
                // ما حول زرّ المسبحة يفتح المسبحة نفسها — موضع العدّ الذي تعرضه الودجة.
                .widgetURL(URL(string: "athar://open/tasbih"))
        }
        .configurationDisplayName("أثري")
        .description("أيامك المتتالية ومجموع أذكارك، مع مسبحة تعدّ من الويدجت مباشرة.")
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryInline, .accessoryCircular, .accessoryRectangular
        ])
    }
}

// MARK: - تمييز العدد للأيام

/// «يوم واحد»، «يومان»، «٣ أيام»، «١١ يومًا» — لا «12 يوم».
private func streakDays(_ n: Int) -> String {
    switch n {
    case 1:      return loc("يوم واحد")
    case 2:      return loc("يومان")
    case 3...10: return loc("%1$@ أيام", n.counterText)
    default:     return loc("%1$@ يومًا", n.counterText)
    }
}

/// عنوان التتابع في الودجة الكبيرة، بالصفة موافقةً للعدد.
private func streakCaption(_ n: Int) -> String {
    switch n {
    case 0:      return loc("ابدأ سلسلتك اليوم")
    case 1:      return loc("يوم واحد متتابع")
    case 2:      return loc("يومان متتابعان")
    case 3...10: return loc("%1$@ أيام متتابعة", n.counterText)
    default:     return loc("%1$@ يومًا متتابعًا", n.counterText)
    }
}
