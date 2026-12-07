import SwiftUI

/// لافتةُ تبدّل المكان (PlaceWatcher): تحيّةُ الواصل «نوّرتَ …»، أو عرضُ التحديث على من
/// اختار مدينتَه بيده ثم فارقها. لا تظهر إلا حين يكون ما يُقال، وتُغلق بضغطة.
struct PlaceMoveBanner: View {
    @EnvironmentObject private var store: AtharStore
    @ObservedObject private var watcher = PlaceWatcher.shared

    var body: some View {
        Group {
            if let s = watcher.suggestion {
                suggestionCard(s)
            } else if let city = watcher.welcome {
                welcomeCard(city)
            }
        }
        .animation(Motion.gentle, value: watcher.suggestion)
        .animation(Motion.gentle, value: watcher.welcome)
    }

    private func suggestionCard(_ s: PlaceWatcher.Suggestion) -> some View {
        let tint = Theme.accent(for: "gold")
        return AtharCard(padding: 14, elevation: .e2, tint: tint) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    IconChip(icon: "location.fill.viewfinder", tint: tint, size: .sm)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(loc("يبدو أنك غيّرت موقعك"))
                            .font(Theme.display(15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(s.name.map { loc("أنت الآن قرب %1$@، والمواقيت والقبلة ما زالت على %2$@.", $0, store.placeName) }
                             ?? loc("المواقيت والقبلة ما زالت على %1$@.", store.placeName))
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 8) {
                    Button {
                        Haptics.done(enabled: store.hapticsEnabled)
                        withAnimation(Motion.gentle) { watcher.acceptSuggestion(store: store) }
                    } label: {
                        Text(loc("حدّث المواقيت والقبلة"))
                            .font(Theme.display(13, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .softButton(tint)
                    }
                    .pressable()
                    Button {
                        withAnimation(Motion.gentle) { watcher.dismissSuggestion() }
                    } label: {
                        Text(loc("ليس الآن"))
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                            .padding(.horizontal, 12).padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func welcomeCard(_ city: String) -> some View {
        let tint = Theme.accent
        return AtharCard(padding: 14, elevation: .e2, tint: tint) {
            HStack(spacing: 12) {
                IconChip(icon: "sparkles", tint: tint, size: .md)
                VStack(alignment: .leading, spacing: 3) {
                    Text(loc("نوّرتَ %1$@", city))
                        .font(Theme.display(16, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(loc("حدّثنا مواقيت الصلاة والقبلة على موقعك الجديد."))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Button {
                    withAnimation(Motion.gentle) { watcher.dismissWelcome() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc("إغلاق"))
            }
        }
        .accessibilityElement(children: .contain)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
