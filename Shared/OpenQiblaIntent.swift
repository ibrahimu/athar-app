#if os(iOS)
import AppIntents

/// يفتح التطبيق على القبلة. يُترجم في التطبيق والودجة معًا (Shared) ليقدر زرُّ
/// مركز التحكّم أن يفتح التطبيق، ثمّ يجري perform في التطبيق نفسه فيضع التبويب
/// في `pendingTab` — كما يفعل StartTasbihIntent — ويختاره RootView متى رُسم.
@available(iOS 18.0, *)
struct OpenQiblaControlIntent: AppIntent {
    static var title: LocalizedStringResource { "القبلة" }
    static var openAppWhenRun: Bool { true }
    static var isDiscoverable: Bool { false }

    @MainActor
    func perform() async throws -> some IntentResult {
        AtharStore.shared.pendingTab = .qibla
        return .result()
    }
}
#endif
