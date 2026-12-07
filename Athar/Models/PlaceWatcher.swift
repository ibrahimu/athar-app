import Foundation
import CoreLocation
import WidgetKit

/// «أشعر أنك غيّرت موقعك»: ما يُقال لصاحب التطبيق حين يُفتح في مدينةٍ غير المحفوظة.
///
/// حالتان — ولافتةٌ واحدة تعرضهما (PlaceMoveBanner) في «اليوم» و«الصلاة» و«القبلة»:
///  • يتبع موقعَ الجهاز: حُدِّثت المواقيتُ والقبلة من نفسها، فيُحيّا: «نوّرتَ أبها».
///  • اختار مدينتَه بيده: لا تُبدَّل من ورائه؛ يُعرَض عليه: «يبدو أنك غيّرت موقعك —
///    اضغط لتحديث المواقيت والقبلة»، فإن ضغط صار يتبع موقعَه وحُيّي.
///
/// والسؤالُ عن الموقع في LocationProvider.refreshIfNeeded (عند كل عودةٍ إلى التطبيق،
/// كل عشر دقائق على الأكثر، وبإذنٍ قائمٍ لا يُطلب من جديد).
@MainActor
final class PlaceWatcher: ObservableObject {
    static let shared = PlaceWatcher()

    /// من هنا فصاعدًا «مدينةٌ أخرى»: أبعدُ من اتّساع مدينةٍ كبيرة، وأقربُ من أقرب مدينتين
    /// تختلف مواقيتُهما بدقيقتين.
    nonisolated static let cityKm: Double = 45

    struct Suggestion: Equatable {
        /// اسمُ المكان الجديد بالعربية إن عُرف.
        let name: String?
        let latitude: Double
        let longitude: Double
    }

    /// المدينةُ التي وُصل إليها للتوّ — تُعرض تحيّتُها حتى تُغلق.
    @Published private(set) var welcome: String?
    /// اقتراحُ تحديثٍ لمن اختار مدينتَه بيده وهو الآن في غيرها.
    @Published private(set) var suggestion: Suggestion?

    private enum Key {
        static let dismissedLat = "athar.move.dismissedLat"
        static let dismissedLon = "athar.move.dismissedLon"
    }
    private var defaults: UserDefaults { UserDefaults(suiteName: AtharStore.appGroup) ?? .standard }

    // MARK: يتبع موقعَ الجهاز

    /// حُدِّث الموقعُ من نفسه إلى مدينةٍ جديدة: تُحيّا، وتُعاد الودجاتُ والساعة.
    /// (التنبيهاتُ يعيد جدولتَها مراقبُ المكان في Reminders متى تبدّل الإحداثيّ.)
    func arrived(at name: String, store: AtharStore) {
        suggestion = nil
        welcome = name
        WidgetCenter.shared.reloadAllTimelines()
        WatchSync.shared.push(store: store)
    }

    func dismissWelcome() { welcome = nil }

    // MARK: اختار مدينتَه بيده

    func suggest(name: String?, coordinate: CLLocationCoordinate2D) {
        // قال «ليس الآن» وهو في هذا المكان: لا يُعاد عليه حتى ينتقل إلى غيره.
        if let lat = defaults.object(forKey: Key.dismissedLat) as? Double,
           let lon = defaults.object(forKey: Key.dismissedLon) as? Double,
           Self.distanceKm(CLLocationCoordinate2D(latitude: lat, longitude: lon), coordinate) < Self.cityKm {
            return
        }
        suggestion = Suggestion(name: name, latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    func clearSuggestion() { suggestion = nil }

    /// «حدّث»: المواقيتُ والقبلة على الموقع الجديد، ومن الآن يتبع التطبيقُ موقعَ الجهاز.
    func acceptSuggestion(store: AtharStore) {
        guard let s = suggestion else { return }
        store.setDeviceLocation(CLLocationCoordinate2D(latitude: s.latitude, longitude: s.longitude), name: s.name)
        suggestion = nil
        defaults.removeObject(forKey: Key.dismissedLat)
        defaults.removeObject(forKey: Key.dismissedLon)
        welcome = store.placeName
        WidgetCenter.shared.reloadAllTimelines()
        WatchSync.shared.push(store: store)
        Task { await Reminders.rescheduleAll(store: store) }
    }

    /// «ليس الآن»: يُحفظ المكانُ الذي قيلت فيه فلا يُعاد السؤالُ ما دام فيه.
    func dismissSuggestion() {
        guard let s = suggestion else { return }
        defaults.set(s.latitude, forKey: Key.dismissedLat)
        defaults.set(s.longitude, forKey: Key.dismissedLon)
        suggestion = nil
    }

    // MARK: المسافة

    /// المسافةُ بالكيلومتر على الدائرة العظمى.
    nonisolated static func distanceKm(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)) / 1000
    }
}
