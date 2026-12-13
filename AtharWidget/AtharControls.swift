import AppIntents
import SwiftUI
import WidgetKit

// MARK: - أزرار مركز التحكّم وشاشة القفل وزرّ الإجراء (iOS 18)
//
// ثلاثة أزرار لا غير: حبّةُ تسبيح، وتقييدُ الصلاة الحاضرة، وفتحُ القبلة.
// الأوّلان يعملان في مكانهما بلا فتح التطبيق، والثالث يفتحه على القبلة.

// MARK: الصلاة الحاضرة

/// «صلّيتها»: يقيّد الصلاة التي دخل وقتها آخرًا «في وقتها» — بلا سؤالٍ عن اسمها،
/// فزرّ مركز التحكّم لا يحمل اختيارًا. وما قبل الفجر عشاءُ الليلة الماضية في يومها،
/// كما يفعل LogPrayerIntent وزرّ بطاقة الأذان.
struct LogCurrentPrayerIntent: AppIntent {
    static var title: LocalizedStringResource { "صلّيتها" }
    static var openAppWhenRun: Bool { false }

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = AtharStore.shared
        let now = Date()
        let today = store.placeNoon(of: now)
        // بلا مواقيت (لا موضع بعد) لا يُقيَّد شيءٌ تخمينًا.
        guard let times = store.prayerTimes(for: today) else { return .result() }
        if let cur = times.ordered.last(where: { $0.prayer.isPrayer && $0.date <= now }) {
            store.setPrayerStatus(.onTime, for: cur.prayer, on: now)
        } else if let yesterday = store.placeCalendar.date(byAdding: .day, value: -1, to: now) {
            // لم تدخل صلاةٌ من اليوم بعد: ما قبل الفجر عشاءُ البارحة.
            store.setPrayerStatus(.onTime, for: .isha, on: yesterday)
        }
        // نادرٌ في اليوم (خمس مرّات على الأكثر)، فلا بأس بإنعاش الودجات كلّها:
        // أكثر من نوعٍ يرسم علامات السجل.
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// القبلة: OpenQiblaControlIntent في Shared/OpenQiblaIntent.swift — يلزم أن يُترجم في
// التطبيق أيضًا ليفتحه الزرّ.

// MARK: الأزرار

@available(iOS 18.0, *)
struct TasbihControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AtharTasbihControl") {
            ControlWidgetButton(action: TasbihTapIntent()) {
                Label(loc("تسبيحة"), systemImage: "circle.grid.cross.fill")
            }
        }
        .displayName("تسبيحة")
    }
}

@available(iOS 18.0, *)
struct LogPrayerControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AtharLogPrayerControl") {
            ControlWidgetButton(action: LogCurrentPrayerIntent()) {
                Label(loc("صلّيتها"), systemImage: "checkmark.circle.fill")
            }
        }
        .displayName("صلّيتها")
    }
}

@available(iOS 18.0, *)
struct QiblaControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AtharQiblaControl") {
            ControlWidgetButton(action: OpenQiblaControlIntent()) {
                Label(loc("القبلة"), systemImage: "location.north.line.fill")
            }
        }
        .displayName("القبلة")
    }
}
