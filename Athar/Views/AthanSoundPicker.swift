import SwiftUI

/// اختيار صوت الأذان مع الاستماع داخل القائمة نفسها: يقارن المستخدم بين
/// الأصوات قبل أن يقرّر، لذا لا يُغلق الاختيارُ الشاشةَ — زرّ «تم» يفعل ذلك.
/// تُدفع داخل مكدّس الإعدادات، فلا تنشئ مكدّسًا خاصًّا بها.
struct AthanSoundPicker: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var store: AtharStore
    // بالنمط نفسه الذي تراقب به بقية الشاشات المفردات المشتركة (Recitation.shared).
    @StateObject private var preview = AthanPreview.shared
    @Environment(\.dismiss) private var dismiss

    /// يُستدعى عند تغيّر الاختيار — ليعيد الأبُ جدولة تنبيهات الأذان بالصوت الجديد.
    var onChange: () -> Void = {}

    private var tint: Color { Theme.accent(for: "dusk") }
    private let options = AthanSound.allCases

    var body: some View {
        ZStack {
            AtharBackground(tint: tint)
            ScrollView {
                VStack(spacing: 10) {
                    SettingsCard {
                        ForEach(Array(options.enumerated()), id: \.element.id) { i, sound in
                            row(sound)
                            if i < options.count - 1 { SettingsDivider(inset: 46) }
                        }
                    }
                    footnote
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("صوت الأذان"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(loc("done")) { dismiss() } } }
        // مغادرة الشاشة توقف الاستماع: لا يبقى أذان يعمل خلف شاشة أخرى.
        .onDisappear { preview.stop() }
        // الخلفية توقف الاستماع أيضًا — onDisappear لا يُطلق عند قفل الشاشة.
        .onChange(of: scenePhase) { _, phase in if phase != .active { preview.stopIfBackgrounded() } }
    }

    // MARK: - صف صوت

    private func row(_ sound: AthanSound) -> some View {
        let selected = store.athanSound == sound
        let isPlaying = preview.playing == sound

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Button {
                    guard !selected else { return }
                    store.athanSound = sound
                    Haptics.tap(enabled: store.hapticsEnabled)
                    onChange()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 18))
                            .foregroundStyle(selected ? Theme.mark : Theme.inkFaint)   // المختار بلون العلامة؛ وغيره بالحبر الخافت لا hairline (تباين 1٫3:1)
                            .padding(.top, 1)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(sound.title)
                                .font(Theme.display(16, weight: selected ? .semibold : .regular))
                                .foregroundStyle(Theme.ink)
                                .multilineTextAlignment(.leading)
                            Text(sound.detail)
                                .font(Theme.display(12))
                                .foregroundStyle(Theme.inkFaint)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])

                // نغمة النظام لا ملفّ لها فلا زرّ استماع.
                if sound != .system {
                    Button { preview.toggle(sound) } label: {
                        // زرّ الاستماع رمزٌ مخطوط لا قرصٌ مصمت — بلون العلامة وهو يعمل.
                        Image(systemName: isPlaying ? "stop.circle" : "play.circle")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(isPlaying ? Theme.mark : Theme.inkSoft)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isPlaying ? loc("إيقاف الاستماع إلى %1$@", sound.title) : loc("استمع إلى %1$@", sound.title))
                }
            }

            if isPlaying {
                Text(loc("يُشغَّل التسجيل الكامل — التنبيه يستخدم أوّل 30 ثانية"))
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.top, 8)
                    .padding(.leading, 30)
                    .transition(.opacity)
            }
        }
        .padding(14)
        .animation(Motion.snappy, value: isPlaying)
    }

    // MARK: - حاشية

    private var footnote: some View {
        Text(loc("يصلك التنبيه بأوّل ثلاثين ثانية من الأذان المختار — حدّ iOS لأصوات الإشعارات."))
            .font(Theme.display(11))
            .foregroundStyle(Theme.inkFaint)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
    }
}
