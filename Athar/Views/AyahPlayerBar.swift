import SwiftUI

/// شريط تلاوة الآية بالآية أسفل المصحف: الموضع، القارئ، تحكّم، وتكرار للحفظ.
struct AyahPlayerBar: View {
    @ObservedObject var audio: AyahAudio
    let palette: ReadingPalette
    @EnvironmentObject private var store: AtharStore

    private var title: String {
        guard let r = audio.current, let s = Quran.surah(r.surah) else { return "" }
        return loc("%1$@ · الآية %2$@", s.name, r.ayah.counterText)
    }

    /// لون التمييز على ورق الصفحة: لون الطابع الخام يقصر عن ٤٫٥:١ على الورق الفاتح في
    /// العسليّ والنعناعيّ والزيتونيّ فيُعمَّق من لونه نفسه؛ والسيبيا والليليّ يبلغانه أصلًا.
    private var accent: Color { Theme.markOn(palette.accent, paper: palette.paper) }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.display(13, weight: .semibold)).foregroundStyle(palette.ink).lineLimit(1)
                // العلّة تُقال حيث يقع أثرُها: كان الشريط يعود إلى اسم القارئ بعد الفشل
                // كأن شيئًا لم يكن، والمشغّل المصغّر بجواره يقول «تعذّر التشغيل».
                Text(audio.failed ? loc("تعذّر التشغيل — تحقّق من الاتصال")
                     : (audio.isLoading ? loc("جارٍ التحميل…") : audio.reciter.name))
                    .font(Theme.display(11))
                    .foregroundStyle(audio.failed ? Theme.danger : palette.ink.opacity(0.6))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)

            // زرّ التكرار: ١ ← ٣ ← ٥ ← ١٠
            Button {
                let steps = [1, 3, 5, 10]
                let i = steps.firstIndex(of: audio.repeatCount) ?? 0
                audio.repeatCount = steps[(i + 1) % steps.count]
                Haptics.tap(enabled: store.hapticsEnabled)
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "repeat").font(.system(size: Theme.scaled(11), weight: .semibold))
                    Text(audio.repeatCount == 1 ? loc("مرة") : "×\(audio.repeatCount.counterText)")
                        .font(.system(size: Theme.scaled(11), weight: .bold, design: Digits.design))
                }
                // التكرار المفعّل حدُّه ونصّه بلون تمييز الصفحة (لون الطابع أو بُنّي السيبيا)،
                // وغيره بحدٍّ شعري — بلا تعبئة مصمتة.
                .foregroundStyle(audio.repeatCount > 1 ? accent : palette.secondary)
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(Capsule().fill(audio.repeatCount > 1 ? accent.opacity(0.12) : Color.clear))
                .overlay(Capsule().strokeBorder(audio.repeatCount > 1 ? accent : palette.hairline,
                                                lineWidth: audio.repeatCount > 1 ? 1.1 : 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(loc("تكرار الآية %1$@ مرات", audio.repeatCount.counterText))

            // الاتجاه ثابت LTR كأزرار المشغّل الكبير: السابق يسارًا والتالي يمينًا.
            HStack(spacing: 2) {
                control("backward.end.fill", label: loc("الآية السابقة")) { audio.previous() }
                    .disabled(!audio.canGoPrevious)
                    .opacity(audio.canGoPrevious ? 1 : 0.35)
                control(audio.isPlaying ? "pause.fill" : "play.fill", size: 18, tint: accent,
                        label: audio.isPlaying ? loc("إيقاف مؤقت") : loc("تشغيل")) { audio.toggle() }
                control("forward.end.fill", label: loc("الآية التالية")) { audio.next() }
                    .disabled(!audio.canGoNext)
                    .opacity(audio.canGoNext ? 1 : 0.35)
            }
            .environment(\.layoutDirection, .leftToRight)

            control("xmark", size: 12, label: loc("إنهاء التلاوة")) { audio.stop() }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        // ورق الصفحة نفسها بحدٍّ شعري — بلا ظلٍّ يرفعه عنها.
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous)
                .fill(palette.paper)
        )
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous)
            .strokeBorder(palette.hairline, lineWidth: 0.75))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func control(_ icon: String, size: CGFloat = 14, tint: Color? = nil,
                         label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(tint ?? palette.ink)

                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
