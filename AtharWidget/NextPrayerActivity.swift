import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit

// MARK: - النشاط الحيّ: الصلاة القادمة و«حان الآن»

/// وجهة النقر: شاشة المواقيت. يوضع على بطاقة شاشة القفل، وعلى الجزيرة نفسها لا على
/// مناطقها: `DynamicIsland.widgetURL` هو الرابط الأصل لهيئاتها كلّها — الموسّعة
/// والمضغوطة والصغرى — فمن نقر العدّ التنازلي وجد ما كان يعدّه. وكان موضوعًا في
/// المناطق الموسّعة وحدها، والمضغوطةُ والصغرى لا تَرِثان منها شيئًا: نقرةٌ لا تفتح شيئًا.
/// وواحدٌ لا اثنان — «تعدُّد widgetURL في شجرةٍ واحدة سلوكه غير معرَّف» كما تقول WidgetKit.
private let prayerLink = URL(string: "athar://open/prayer")

/// الصلاة القادمة بعدٍّ تنازلي، و«حان الآن أذان …» عند دخول الوقت، في Dynamic Island وشاشة القفل،
/// ومن iOS 18 بهيئته الصغرى أيضًا (CarPlay Dashboard ورزمة الساعة الذكية).
/// مسطّح بلا تدرّج ولا وهج: أرضيّةٌ واحدة من لوحة لحظة اليوم (أعمق ألوانها)، ولون تمييزٍ
/// واحد، وتراتبٌ بالحرف لا بالزخرفة — عنوانٌ صغير ملوّن، فاسم الصلاة كبيرًا، فسطرٌ هادئ.
/// وبلغة الحبر (WidgetInk.swift): خطّ اليوم والشمس ☉ عليه في شاشة القفل والجزيرة الموسّعة،
/// وقوسٌ صغير بالشمس في المضغوطة والصغرى والهيئة الصغرى، وحلقةٌ بقلبٍ متى حان الوقت.
/// والقرص المُحبَّر لا يعني إلا صلاةً سُجّلت في سجل الصلاة.
/// اللوحة من هوية الويدجت (AtharStyle) محمولةً في حالة النشاط وقت طلبه، فلا يخالف لونُ
/// شاشة القفل لونَ الشاشة الرئيسية. شاشة القفل لا تُعاد رسمها من تلقاء نفسها.
/// هدف النشر iOS 17، فواجهات ActivityKit (iOS 16.2) متاحة بلا حراسة #available.
struct NextPrayerActivity: Widget {
    var body: some WidgetConfiguration {
        // نوعٌ معتم بفرعين مشروطين بالإصدار وحده (SE-0360): الهيئة الصغرى من iOS 18.
        if #available(iOS 18.0, *) {
            return nextPrayerConfiguration().supplementalActivityFamilies([.small])
        } else {
            return nextPrayerConfiguration()
        }
    }
}

private func nextPrayerConfiguration() -> ActivityConfiguration<NextPrayerAttributes> {
    ActivityConfiguration(for: NextPrayerAttributes.self) { context in
        let look = NextPrayerLook(context: context)
        NextPrayerContentView(look: look)
            .activityBackgroundTint(look.ground)
            .activitySystemActionForegroundColor(look.moment.ink)
    } dynamicIsland: { context in
        let look = NextPrayerLook(context: context)
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                HStack(spacing: 7) {
                    // نقطة الصلاة: حلقةٌ فارغة تنتظر، وحلقةٌ بقلبٍ حين يحين الوقت — والقرص
                    // المُحبَّر لا يكون إلا لصلاةٍ سُجّلت.
                    InkDot(state: look.dotState, size: 10,
                           ink: look.tint, paper: .black, faint: look.tint)
                    Text(look.headline)
                        .font(.system(size: 17, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.top, 4)
            }
            DynamicIslandExpandedRegion(.trailing) {
                Group {
                    if look.isDue {
                        Text(look.clockShort)
                            .monospacedDigit()
                    } else {
                        Text(timerInterval: look.range, countsDown: true)
                            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))
                            .monospacedDigit()
                    }
                }
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(look.tint)
                .multilineTextAlignment(.trailing)
                .frame(width: 82, alignment: .trailing)
                .padding(.top, 4)
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(spacing: 8) {
                    // خطّ اليوم بالحبر والشمس عليه — على أرضيّة الجزيرة السوداء.
                    ActivityDayLine(look: look, ground: .black)
                        .frame(height: 14)
                    HStack {
                        Text(look.caption)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(look.tint)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text(look.state.place)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                }
                .padding(.top, 2)
            }
        } compactLeading: {
            // قوس اليوم الصغير والشمس عليه، وتحته اسم الصلاة — وعند دخول الوقت حلقةٌ
            // بقلبٍ قبل الاسم بدل القوس (المُحبَّرة لما سُجّل وحده). الاسم أطوله «العشاء» نحو 34 نقطة عند 11pt.
            Group {
                if look.isDue {
                    HStack(spacing: 4) {
                        InkDot(state: look.dueState, size: 6, ink: look.tint, paper: .clear)
                        Text(look.state.prayerTitle)
                    }
                } else {
                    VStack(spacing: 1) {
                        ActivityDayArc(look: look, weight: 1.5, sunSize: 7)
                            .frame(width: 30, height: 9)
                        Text(look.state.prayerTitle)
                    }
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(look.tint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: 46)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(look.accessibilitySummary)
        } compactTrailing: {
            // الجزيرة المضغوطة شقٌّ ضيّق حول الكاميرا، فما وُضع فيه يُقاس لا يُخمَّن:
            // «حان الوقت» يحتاج 57.6 نقطة عند 13pt والإطار 54 — فكان يُضغط ويلتصق
            // بالحافّتين. و«الآن» تكفي (19.2)، واسم الصلاة تحملُه البطاقة الموسّعة.
            // وبعد عمر «حان الآن» تُعرض ساعة الأذان «5:12» (أطولها «12:59» دون 40).
            // والعرض ثابت لأن العدّ يتغيّر كل ثانية، فلو ساير النصَّ لارتجفت الجزيرة —
            // و40 تسع أطولَ عدٍّ ممكن «29:59» (37.9) ولا تزيد عليه.
            // بلا محاذاةٍ اتجاهية: التوسيط لا يعرف يمينًا من يسار فلا ينقلب مع اللغة.
            Group {
                if look.isSettled {
                    Text(look.clockShort)
                        .monospacedDigit()
                        .lineLimit(1)
                } else if look.isDue {
                    Text(look.dueNow)
                        .lineLimit(1)
                } else {
                    Text(timerInterval: look.range, countsDown: true)
                        .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))
                        .monospacedDigit()
                }
            }
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(look.tint)
            .frame(width: 40)
        } minimal: {
            // دائرةٌ صغيرة: القوس والشمس في العدّ، وحلقةٌ بقلبٍ حين يحين الوقت.
            Group {
                if look.isDue {
                    InkDot(state: look.dueState, size: 9, ink: look.tint, paper: .clear)
                } else {
                    ActivityDayArc(look: look, weight: 1.5, sunSize: 7)
                        .frame(width: 20, height: 11)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(look.accessibilitySummary)
        }
        .widgetURL(prayerLink)
        .keylineTint(look.tint)
    }
}

// MARK: - اختيار الهيئة

/// شاشة القفل واللافتة، أو الهيئة الصغرى حيث يطلبها النظام (iOS 18+).
private struct NextPrayerContentView: View {
    let look: NextPrayerLook

    var body: some View {
        if #available(iOS 18.0, *) {
            FamilyAwareContent(look: look)
        } else {
            NextPrayerLockScreenView(look: look)
        }
    }
}

@available(iOS 18.0, *)
private struct FamilyAwareContent: View {
    let look: NextPrayerLook
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small:  NextPrayerSmallView(look: look)
        default:      NextPrayerLockScreenView(look: look)
        }
    }
}

// MARK: - شاشة القفل / اللافتة

private struct NextPrayerLockScreenView: View {
    let look: NextPrayerLook

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    // عنوانٌ صغير ملوّن: «الصلاة القادمة» أو «حان الآن».
                    Text(look.caption)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(look.tint)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        if look.isDue {
                            // «حان الآن أذان …»: حلقةٌ بقلبٍ قبل الاسم — والقرص المُحبَّر لما سُجّل وحده.
                            InkDot(state: look.dueState, size: 10, ink: look.tint, paper: look.ground)
                        }
                        Text(look.headline)
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(look.moment.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 3) {
                    if look.isDue {
                        // عند دخول الوقت: ساعة الأذان نفسها بدل عدٍّ صفري.
                        Text(look.clockShort)
                            .monospacedDigit()
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(look.tint)
                            .lineLimit(1)
                        Text(look.period)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(look.moment.inkSoft)
                    } else {
                        Text(timerInterval: look.range, countsDown: true)
                            .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))
                            .monospacedDigit()
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(look.tint)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(look.clock)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(look.moment.inkSoft)
                    }
                }
            }

            // خطّ اليوم بالحبر: ما مضى منه مُحبَّر، ونقطة كل صلاة بحالها، والشمس ☉ عند الآن.
            ActivityDayLine(look: look, ground: look.ground)
                .frame(height: 16)

            Text(look.state.place)
                .font(.system(size: 12))
                .foregroundStyle(look.moment.inkSoft)
                .lineLimit(1)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        // أرضيّة مسطّحة واحدة — لون شاشة القفل نفسه من activityBackgroundTint، بلا تدرّج ولا وهج.
        .background(look.ground)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(look.accessibilitySummary)
        .widgetURL(prayerLink)
    }
}

// MARK: - الهيئة الصغرى (CarPlay ورزمة الساعة الذكية)

/// مساحةٌ صغيرة تُقرأ بنظرة وهو يقود أو يرفع معصمه: قوس اليوم والشمس عليه، ثم اسم الصلاة
/// كبيرًا، والوقت والعدّ — وعند دخول الوقت حلقةٌ بقلبٍ قبل الاسم بدل القوس.
private struct NextPrayerSmallView: View {
    let look: NextPrayerLook

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if look.isDue {
                Text(look.caption)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(look.tint)
                    .lineLimit(1)
            } else {
                ActivityDayArc(look: look, weight: 2, sunSize: 10, showsMarks: true)
                    .frame(width: 64, height: 16)
            }
            HStack(spacing: 6) {
                if look.isDue {
                    InkDot(state: look.dueState, size: 9, ink: look.tint, paper: look.ground)
                }
                Text(look.state.prayerTitle)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(look.moment.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            HStack(spacing: 6) {
                Text(look.clockShort)
                    .monospacedDigit()
                    .foregroundStyle(look.moment.inkSoft)
                if !look.isDue {
                    Text(timerInterval: look.range, countsDown: true)
                        .environment(\.locale, Locale(identifier: "ar_SA@numbers=latn"))
                        .monospacedDigit()
                        .foregroundStyle(look.tint)
                }
            }
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(10)
        .background(look.ground)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(look.accessibilitySummary)
        .widgetURL(prayerLink)
    }
}

// MARK: - خطّ اليوم وقوسه

/// خطّ يوم الصلاة بالحبر (InkDayLineView) بمقياس الساعة: لا أعمدة تحته تُحاذى، فالصادق
/// أولى — والشمس عند الآن، ونقطة كل صلاةٍ بحالها كما في الودجات.
private struct ActivityDayLine: View {
    let look: NextPrayerLook
    /// الورق تحت النقاط: أرضيّة شاشة القفل، أو سواد الجزيرة.
    let ground: Color

    var body: some View {
        if let line = look.line {
            InkDayLineView(line: line, now: look.now, states: look.dots(on: line),
                           ink: look.tint, paper: look.moment.hairline, ground: ground,
                           faint: look.moment.inkSoft, sun: look.moment.ink, dot: 9)
        }
    }
}

/// قوس اليوم الصغير للجزيرة والهيئة الصغرى: حبرُه بلون التمييز، والشمس بيضاء في فُرجته.
/// في الأحجام الدقيقة بلا نقاط الصلوات — القوس والشمس وحدهما يكفيان للّمحة.
private struct ActivityDayArc: View {
    let look: NextPrayerLook
    var weight: CGFloat = 1.5
    var sunSize: CGFloat = 7
    var showsMarks = false

    var body: some View {
        if let line = look.line {
            InkDayArc(line: line, now: look.now, states: look.dots(on: line),
                      focus: look.prayer,
                      ink: look.tint, paper: look.tint.opacity(0.3), sun: look.moment.ink,
                      weight: weight, sunSize: sunSize, showsMarks: showsMarks)
        }
    }
}

// MARK: - المظهر

/// ما يُشتق من حالة النشاط لعرضه: الأيقونة واللون والمدى الزمني وساعة الأذان والنصوص.
private struct NextPrayerLook {
    let state: NextPrayerAttributes.ContentState
    let startedAt: Date
    /// هل بلغ النشاط تاريخ قِدَمه؟ للعدّ هو الأذان، ولـ«حان الآن» عشرون دقيقة بعده. النظام
    /// يعلّمه قديمًا فقط ولا يُنهيه — التطبيق يُنهيه عند تنشيطه التالي.
    let isStale: Bool

    init(context: ActivityViewContext<NextPrayerAttributes>) {
        state = context.state
        startedAt = context.attributes.startedAt
        isStale = context.isStale
    }

    var prayer: Prayer { Prayer(rawValue: state.prayerKey) ?? .isha }

    /// دخل الوقت: نشاط «حان الآن»، أو عدٌّ بلغ أذانه — فتُعرض ساعة الأذان لا عدٌّ صفري.
    var isDue: Bool { state.isArrival || isStale }

    /// «حان الآن» انقضى عمره (عشرون دقيقة بعد الأذان) ولم يُنهه التطبيق بعد: يهدأ إلى «دخل الوقت».
    var isSettled: Bool { state.isArrival && isStale }

    /// العنوان الصغير فوق اسم الصلاة.
    var caption: String {
        if isSettled { return loc("دخل الوقت") }
        if state.isArrival { return loc("حان الآن") }
        if isStale { return loc("حان الوقت") }
        return loc("الصلاة القادمة")
    }

    /// السطر الكبير: «أذان المغرب» عند دخول الوقت، واسم الصلاة وحده في العدّ.
    var headline: String {
        isDue ? loc("أذان %1$@", state.prayerTitle) : state.prayerTitle
    }

    /// «الآن» — للجزيرة المضغوطة وحدها: 19.2 نقطة عند 13pt في إطار 40.
    /// أخصرُ ما يدلّ على دخول الوقت، ومعه أيقونةُ الصلاة في الشقّ المقابل.
    var dueNow: String { loc("الآن") }

    /// ما يُقرأ لـVoiceOver جملةً واحدة.
    var accessibilitySummary: String {
        if isDue {
            return loc("%1$@، أذان %2$@، %3$@", caption, state.prayerTitle, clock)
        }
        return loc("الصلاة القادمة %1$@، الساعة %2$@، %3$@", state.prayerTitle, clock, state.place)
    }

    /// لحظة اليوم كما رآها التطبيق وقت طلب النشاط — لوحة الويدجتات نفسها (قبل العشاء غروبٌ
    /// ورديّ كالويدجت، لا ليلٌ أزرق). نشاطٌ قائم من إصدار سابق بلا مفتاح يسقط إلى لحظة
    /// الصلاة نفسها كما كان.
    var moment: AtharStyle.Moment {
        if let key = state.momentKey, let m = AtharStyle.Moment(activityKey: key) { return m }
        switch prayer {
        case .fajr, .sunrise: return .dawn
        case .dhuhr:          return .noon
        case .asr:            return .afternoon
        case .maghrib:        return .sunset
        case .isha:           return .night
        }
    }

    var tint: Color { moment.tint }

    /// خطّ يوم هذه الصلاة بمقياس الساعة وبمنطقة المكان — كما يحسبه التطبيق.
    var line: DayLine? { DayLine(store: .shared, date: state.time) }

    /// «الآن» على الخطّ: ساعة الرسم، محصورةً في العدّ بين بدء النشاط والأذان، وبعده لا
    /// تسبق الأذان. النشاط يُرسم عند كل تحديثٍ لا كل دقيقة، والعدّ نصف ساعةٍ على الأكثر،
    /// فلا تبعد الشمس عن موضعها الحقّ إلا نقطةً أو نقطتين على خطٍّ بعرض الشاشة.
    var now: Date {
        isDue ? max(Date(), state.time) : min(max(Date(), range.lowerBound), state.time)
    }

    /// هل سُجّلت هذه الصلاة صلاةً؟ يومُ السجلّ يومُ أذانها.
    var isLogged: Bool { WidgetInkState.isLogged(prayer, on: state.time) }

    /// نقطة «حان الوقت»: حلقةٌ بقلب — والقرص المُحبَّر إن سُجّلت فعلًا.
    var dueState: InkDot.State { isLogged ? .inked : .current }

    /// نقطة هذه الصلاة في الجزيرة الموسّعة: تنتظر حلقةً فارغة، وحين يحين وقتها حلقةٌ بقلب.
    var dotState: InkDot.State { isDue ? dueState : (isLogged ? .inked : .upcoming) }

    /// حال نقاط الصلوات بقاعدة الودجات نفسها، ونقطة هذه الصلاة حلقةٌ بقلبٍ متى حان وقتها
    /// (ما لم تُسجَّل صلاةً فتبقى مُحبَّرة).
    func dots(on line: DayLine) -> [Prayer: InkDot.State] {
        var out = WidgetInkState.dots(on: line, now: now, current: line.current(at: now)?.prayer)
        if isDue, out[prayer] != .inked { out[prayer] = .current }
        return out
    }

    /// الأرضيّة المسطّحة: أعمق ألوان اللحظة لونًا واحدًا، فيبقى النص فوقه مقروءًا.
    var ground: Color { moment.gradient.first ?? Color(hex: 0x0B1220) }

    /// من بدء النشاط إلى الأذان. الحدّ الأدنى لا يتجاوز الأعلى أبدًا — وإلا انهار
    /// ClosedRange عند التشغيل (يحدث لو انقضى الموعد قبل أن يُنهي التطبيق النشاط).
    var range: ClosedRange<Date> { min(startedAt, state.time)...state.time }

    /// ساعة الأذان بأرقام غربية وبمنطقة المكان المختار لا الجهاز — كما في ويدجت الأوقات.
    var clock: String { format("h:mm a") }

    /// الساعة بلا «ص/م» — للأرقام الكبيرة والأماكن الضيّقة.
    var clockShort: String { format("h:mm") }

    /// «ص» أو «م» وحدها، تحت الساعة الكبيرة.
    var period: String { format("a") }

    private func format(_ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.dateFormat = pattern
        f.timeZone = AtharStore.shared.placeTimeZone
        return f.string(from: state.time)
    }
}
#endif
