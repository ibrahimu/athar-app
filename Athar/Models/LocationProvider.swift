import Foundation
import CoreLocation

/// One-shot location lookup. The coordinate is written to the shared store so prayer
/// times can be computed on device. The only thing that leaves the device is the
/// coordinate handed to Apple's CLGeocoder for a display-only city name.
@MainActor
final class LocationProvider: NSObject, ObservableObject {
    @Published var status: CLAuthorizationStatus
    @Published var isResolving = false
    @Published var failed = false

    private let manager = CLLocationManager()
    private let store: AtharStore
    /// سؤالٌ تلقائيّ عند العودة إلى التطبيق (لا بضغطةٍ من صاحبه): يُقارَن ما وصل بالمحفوظ،
    /// فيُحيّى من وصل مدينةً جديدة، ويُعرَض التحديثُ على من اختار مدينتَه بيده ثم فارقها.
    private var automatic = false

    init(store: AtharStore) {
        self.store = store
        self.status = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    /// آخر مرّةٍ طُلب فيها موقعٌ تلقائيًّا — لا يُسأل النظام مع كل فتحةٍ للتطبيق.
    private static var lastAutoRefresh: Date?

    /// تحديثٌ تلقائي لمن اختار «موقع الجهاز»: كان الموقع لا يُطلب إلا بضغطةٍ من صاحبه،
    /// فمن سافر بقيت مواقيتُه على مدينته الأولى إلى أن ينتبه — والتطبيق يَعِد بأنّه
    /// يتبع موقعه. ولا يُسأل إلا كل نصف ساعة، وبإذنٍ قائم لا يُطلب من جديد.
    ///
    /// ومن اختار مدينتَه بيده يُسأل النظامُ له كذلك (إن كان الإذنُ قائمًا): لا يُبدَّل
    /// موقعُه من ورائه، لكن إن وُجد بعيدًا عن مدينته عُرض عليه التحديثُ في لافتة —
    /// «مرّات الناس إذا نقلت من مدينة لمدينة يحسبونه للحين على المدينة اللي قبل».
    static func refreshIfNeeded(store: AtharStore) {
        let status = CLLocationManager().authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return }
        if let last = lastAutoRefresh, Date().timeIntervalSince(last) < 10 * 60 { return }
        lastAutoRefresh = Date()
        let provider = LocationProvider(store: store)
        provider.automatic = true
        autoProvider = provider
        provider.request()
    }

    /// يُمسك المزوّد حيًّا حتى يصل الجواب — بلا هذا يُحرَّر قبل نداء المندوب.
    private static var autoProvider: LocationProvider?

    func request() {
        failed = false
        switch manager.authorizationStatus {
        case .notDetermined:
            begin()
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            begin()
            manager.requestLocation()
        default:
            failed = true
        }
    }

    /// المكانُ كما كان لحظةَ الطلب: إن بدّله صاحبُه بيده قبل وصول الجواب (اختار مدينةً
    /// واسمُ الموقع لم يصل بعد) فاختيارُه هو الباقي، ولا يُكتب فوقه موقعُ الجهاز.
    private var placeAtRequest: String?
    private var placeStamp: String {
        "\(store.usesDeviceLocation)|\(store.cityId ?? "")|\(store.coordinate.latitude)|\(store.coordinate.longitude)"
    }

    /// بدءُ طلب: ما يصل بعده جوابٌ له. وما يصل بلا طلبٍ قائم لا يُكتب (انظر `deliver`).
    func begin() {
        isResolving = true
        placeAtRequest = placeStamp
    }

    /// ما يُفعل بموقعٍ وصل. لا يُكتب إلا جوابُ طلبٍ قائم: المديرُ يُنادي مندوبَه بحال الإذن
    /// عند إنشائه لا عند منحه فقط، فكان كلُّ مزوّدٍ يُنشأ — وفتحُ تبويب الصلاة يكفي —
    /// يجلب الموقع ويكتبه فوق مدينةٍ اختارها صاحبُها بيده، وتُعاد جدولة الأذان عليها.
    func deliver(_ coordinate: CLLocationCoordinate2D, name: String?) {
        guard isResolving else { return }
        guard automatic else {
            if placeStamp == placeAtRequest {
                apply(coordinate, name: name)
            } else {
                isResolving = false
            }
            return
        }
        let moved = PlaceWatcher.distanceKm(store.coordinate, coordinate)
        if store.usesDeviceLocation {
            let previous = store.placeName
            apply(coordinate, name: name)
            // مدينةٌ أخرى لا حيٌّ آخر: البُعدُ يتخطّى اتّساعَ المدينة، والاسمُ تبدّل.
            if moved >= PlaceWatcher.cityKm, let name, name != previous {
                PlaceWatcher.shared.arrived(at: name, store: store)
            }
        } else {
            isResolving = false
            if moved >= PlaceWatcher.cityKm {
                PlaceWatcher.shared.suggest(name: name, coordinate: coordinate)
            } else {
                PlaceWatcher.shared.clearSuggestion()
            }
        }
    }

    /// كتابةُ ما وصل: الإحداثيّ، والاسمُ كما جاء من الجيوكودر — ولو كان خيبة.
    ///
    /// اسمُ المدينة نداءٌ شبكيّ يخيب بلا إنترنت، والإحداثيّ وحده يكفي للمواقيت. فإن خاب
    /// مرّ الغياب إلى المخزن ليكتب اسمه الاحتياطي. أمّا أن نُعيد إليه الاسمَ المحفوظ —
    /// وهو ما كان — فيعني أن يقرأ المسافرُ «الرياض» فوق مواقيت أبها، وأن يرى فاتحُ
    /// التطبيق أوّلَ مرّةٍ بلا شبكة «مكة المكرمة» فوق إحداثيّ بيته: اسمٌ كاذب أسوأ من
    /// لا اسم، والحارسُ الذي في المخزن يبطُل بذلك ولا يُحسّ.
    func apply(_ coordinate: CLLocationCoordinate2D, name: String?) {
        store.setDeviceLocation(coordinate, name: name)
        isResolving = false
    }
}

extension LocationProvider: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        Task { @MainActor in
            status = newStatus
            // يُنادى عند إنشاء المدير أيضًا: فلا موقعَ يُطلب ولا تعذّرَ يُعلن إلا لطلبٍ قائم.
            guard isResolving else { return }
            switch newStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                manager.requestLocation()
            case .denied, .restricted:
                isResolving = false
                failed = true
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            guard isResolving else { return }
            let name = await Self.placeName(for: location)
            deliver(location.coordinate, name: name)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            isResolving = false
            failed = true
        }
    }

    /// اسمُ المكان بالعربية — أو لا شيء، فيكتب المخزنُ اسمَه الاحتياطي.
    ///
    /// الجيوكودر يُسأل بالعربية، لكنه لا يعرف لكل بلدةٍ اسمًا عربيًّا فيعيدها بلغة أهلها
    /// (وصل صاحبَ التطبيق اسمُ مدينةٍ بالتايلندية). فلا يُقبل منه إلا ما كُتب بالعربية:
    /// البلدة، ثم جدولُ مدن العالم بالاسم الإنجليزي (WorldCitiesAr)، ثم المحافظة
    /// والمنطقة إن عُرِّبتا، ثم اسمُ البلد بالعربية من رمزه — ولا يظهر حرفٌ غيرُ عربيّ.
    private static func placeName(for location: CLLocation) async -> String? {
        let geocoder = CLGeocoder()
        let arabic = Locale(identifier: "ar")
        guard let placemark = try? await geocoder.reverseGeocodeLocation(location, preferredLocale: arabic).first
        else { return nil }
        if let city = placemark.locality, isArabic(city) { return city }
        // البلدةُ بلا اسمٍ عربيّ عند Apple: تُسأل بالإنجليزية ويُعرَّب اسمُها من الجدول.
        if let english = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en_US")).first {
            for candidate in [english.locality, english.subAdministrativeArea, english.administrativeArea] {
                if let candidate, let known = WorldCitiesAr.name(forEnglish: candidate) { return known }
            }
        }
        for wider in [placemark.subAdministrativeArea, placemark.administrativeArea] {
            if let wider, isArabic(wider) { return wider }
        }
        if let code = placemark.isoCountryCode, let country = arabic.localizedString(forRegionCode: code) { return country }
        if let country = placemark.country, isArabic(country) { return country }
        return nil
    }

    /// عربيُّ الحروف: فيه حرفٌ عربيّ، وليس فيه حرفٌ من كتابةٍ أخرى (الأرقامُ والفواصل لا تُعدّ).
    nonisolated static func isArabic(_ text: String) -> Bool {
        var sawArabic = false
        for scalar in text.unicodeScalars where CharacterSet.letters.contains(scalar) {
            let v = scalar.value
            let arabic = (0x0600...0x06FF).contains(v) || (0x0750...0x077F).contains(v)
                || (0x08A0...0x08FF).contains(v) || (0xFB50...0xFDFF).contains(v) || (0xFE70...0xFEFF).contains(v)
            if !arabic { return false }
            sawArabic = true
        }
        return sawArabic
    }
}
