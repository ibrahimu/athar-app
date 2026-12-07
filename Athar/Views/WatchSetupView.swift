import SwiftUI
import WatchConnectivity

/// أثر على الساعة: الحال أولًا (مقترنة؟ مثبَّت؟) ثم خطوات التثبيت ثم ما لا يملكه
/// التطبيق — بلبنات صفحات الإعدادات نفسها، لا قائمة نظامٍ لا تشبه شيئًا حولها.
struct WatchSetupView: View {
    @Environment(\.scenePhase) private var phase
    @State private var paired = false
    @State private var installed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 30) {
                status
                install
                notes
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .readableWidth(560)
        }
        .scrollIndicators(.hidden)
        .modifier(PaperTopEdge())
        .background { AtharBackground(tint: Theme.accent(for: "night")) }
        .navigationTitle(loc("أثر على الساعة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { WatchSync.shared.activate(); refresh() }
        .onChange(of: phase) { _, value in if value == .active { refresh() } }
    }

    // MARK: الحال

    private var statusText: String {
        paired ? (installed ? loc("أثر مثبّت على الساعة المقترنة.") : loc("الساعة مقترنة، وأثر غير مثبّت عليها بعد."))
               : loc("لم تظهر ساعة مقترنة بهذا الآيفون.")
    }

    private var status: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("الحالة"), tint: Theme.accent(for: "night"))
            SettingsCard {
                SettingsRow(icon: "applewatch", tint: Theme.accent(for: "night"),
                            title: loc("أثر على الساعة"), subtitle: statusText)
            }
            // الحال تُقرأ عند الظهور وعند العودة إلى التطبيق؛ والزرّ لمن ثبّته الآن وعينُه على الشاشة.
            Button { refresh() } label: {
                Label(loc("تحديث الحالة"), systemImage: "arrow.clockwise")
                    .font(Theme.display(15, weight: .semibold))
                    .softButton(Theme.accent(for: "night"))
            }
            .pressable()
            .padding(.top, 4)
        }
    }

    // MARK: التثبيت

    private var install: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("التثبيت مع تطبيق الآيفون"), tint: Theme.accent(for: "green"))
            SettingsCard {
                step(icon: "arrow.down.app.fill", tint: Theme.accent(for: "green"),
                     text: loc("تطبيق الساعة مضمّن مع أثر. فعّل «تثبيت التطبيقات تلقائيًا» من تطبيق Watch على الآيفون ← ساعتي ← عام، ليضيف النظام التطبيقات المتوافقة إلى ساعتك."))
                SettingsDivider()
                step(icon: "arrow.clockwise.circle.fill", tint: Theme.accent(for: "sea"),
                     text: loc("إذا كان أثر محذوفًا من الساعة، افتح Watch وانزل إلى «التطبيقات المتاحة»، ثم اختر تثبيت بجانب أثر. قد يحتاج التنزيل وقتًا واتصالًا بالإنترنت ومساحة كافية."))
            }
        }
    }

    // MARK: ملاحظات

    private var notes: some View {
        VStack(spacing: 8) {
            SettingsGroupTitle(text: loc("ملاحظات"), tint: Theme.accent(for: "dusk"))
            SettingsCard {
                step(icon: "lock.shield.fill", tint: Theme.accent(for: "dusk"),
                     text: loc("التثبيت التلقائي إعداد للنظام؛ لا يستطيع أثر تغييره أو تثبيت نفسه على الساعة دون سماحك. الألوان وإعدادات المواقيت تُرسل إلى الساعة المثبّت عليها التطبيق."))
                SettingsDivider()
                Link(destination: URL(string: "https://support.apple.com/guide/watch/get-apps-apd99e3c6a68/watchos")!) {
                    SettingsRow(icon: "book.fill", tint: Theme.accent(for: "sea"),
                                title: loc("دليل Apple لتطبيقات الساعة")) {
                        Image(systemName: "arrow.up.forward")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// خطوةٌ نصّها فقرة لا عنوان: رقاقة الصفّ نفسها، والنص بحجم الشرح لا بحجم العناوين.
    private func step(icon: String, tint: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            IconChip(icon: icon, tint: tint, size: .sm)
            Text(text)
                .font(Theme.display(14))
                .foregroundStyle(Theme.inkSoft)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func refresh() {
        guard WCSession.isSupported() else { return }
        paired = WCSession.default.isPaired
        installed = WCSession.default.isWatchAppInstalled
    }
}
