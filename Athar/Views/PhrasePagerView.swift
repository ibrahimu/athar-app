import SwiftUI
import UIKit

/// تصفّح العبارات واحدةً واحدة بالسحب — دعاءٌ يملأ الصفحة، ثم سحبةٌ إلى الذي بعده.
/// طلبُ صاحب التطبيق: «في خانة الأدعية خلّ يمديك تسحب بين الأدعية وتروح للدعاء اللي بعده».
/// القائمة باقيةٌ كما هي؛ هذه قراءةٌ مركَّزة تُفتح من أيّ بطاقةٍ فيها وتبدأ منها.
struct PhrasePagerView: View {
    let phrases: [Phrase]
    let title: String
    @State var index: Int

    @EnvironmentObject private var store: AtharStore
    @State private var designing: Phrase?
    @State private var copied = false
    @State private var copyGeneration = 0

    private var safeIndex: Int { max(0, min(index, phrases.count - 1)) }
    private var current: Phrase? { phrases.isEmpty ? nil : phrases[safeIndex] }
    private var direction: LayoutDirection {
        AppConfig.arabicOnly ? .rightToLeft : store.appLanguage.layoutDirection
    }

    var body: some View {
        ZStack {
            AtharBackground()

            VStack(spacing: 0) {
                TabView(selection: $index) {
                    ForEach(Array(phrases.enumerated()), id: \.element.id) { i, phrase in
                        page(phrase).tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                // النصوص عربية دائمًا: السحبُ يمينًا إلى اليسار يأتي بالتالي، كتقليب المصحف.
                .environment(\.layoutDirection, .rightToLeft)

                bottomBar
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Text(loc("%1$@ من %2$@", (safeIndex + 1).counterText, phrases.count.counterText))
                    .font(Theme.display(13, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .monospacedDigit()
                    .accessibilityLabel(loc("العبارة %1$@ من %2$@", (safeIndex + 1).counterText, phrases.count.counterText))
            }
        }
        .onChange(of: index) { _, _ in
            copied = false
            Haptics.tap(enabled: store.hapticsEnabled)
        }
        .task(id: copyGeneration) {
            guard copied else { return }
            do { try await Task.sleep(for: .seconds(1.5)); copied = false } catch {}
        }
        .sheet(item: $designing) { phrase in
            StoryDesignerView(phrase: phrase)
                .environment(\.layoutDirection, direction)
                .atharSheetChrome()
        }
    }

    // MARK: الصفحة

    private func page(_ phrase: Phrase) -> some View {
        ScrollView {
            VStack(spacing: 22) {
                // الصنف فوق النصّ: رقاقة أيقونته بلون الصنف (لون الطابع في الوضع الموحّد) واسمه.
                HStack(spacing: 8) {
                    IconChip(icon: phrase.category.icon,
                             tint: Theme.accent(for: phrase.category.accentKey), size: .sm)
                    Text(phrase.category.title)
                        .font(Theme.display(13, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                }
                .accessibilityElement(children: .combine)

                // النصّ الشرعي بحبر الصفحة — لا يُلوَّن ولا يُقصّ. الآية بخطّ المصحف إن اختير،
                // وبلا تحديد نصّ: نصّ المجمع بترميزه لا يُنسخ، والنسخ بزرّه من نصّ التطبيق.
                Group {
                    if phrase.ayahRefs.isEmpty {
                        Text(phrase.text)
                            .font(phrase.isSacred ? Theme.dhikrFont(size: 26, scale: store.fontScale)
                                                  : Theme.display(22, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .lineSpacing(phrase.isSacred ? 14 : 8)
                            .multilineTextAlignment(.center)
                            .textSelection(.enabled)
                    } else {
                        AyahText(refs: phrase.ayahRefs, size: 26, scale: store.fontScale, naskhSpacing: 14)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                if !phrase.attribution.isEmpty {
                    Text(Attribution.wrapped(phrase.attribution))
                        .font(Theme.display(13, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !phrase.isSacred {
                    Text(loc("عبارة عامة"))
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.inkFaint)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 26)
            .padding(.vertical, 36)
            .readableWidth(620)
            .environment(\.layoutDirection, direction)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: الشريط السفلي

    private var bottomBar: some View {
        HStack(spacing: 6) {
            stepButton(icon: "chevron.backward", label: loc("السابق"), enabled: safeIndex > 0) { move(-1) }
            Spacer(minLength: 0)
            if let phrase = current {
                Button {
                    UIPasteboard.general.string = phrase.shareText
                    Haptics.done(enabled: store.hapticsEnabled)
                    copied = true; copyGeneration += 1
                } label: {
                    barLabel(copied ? loc("تم النسخ") : loc("نسخ"), icon: copied ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(copied ? Theme.mark : Theme.inkSoft)
                }
                .buttonStyle(.plain)
                ShareLink(item: phrase.shareText) {
                    barLabel(loc("مشاركة"), icon: "square.and.arrow.up").foregroundStyle(Theme.inkSoft)
                }
                .buttonStyle(.plain)
                Button { designing = phrase } label: {
                    barLabel(loc("بطاقة صورة"), icon: "photo").foregroundStyle(Theme.inkSoft)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            stepButton(icon: "chevron.forward", label: loc("التالي"), enabled: safeIndex < phrases.count - 1) { move(1) }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
        // ورقٌ مصمت تحت شعرة، لا ضباب.
        .background(Theme.canvasDeep.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            // موضع العبارة من القائمة خطُّ حبرٍ رفيع بلون الطابع على الشعرة نفسها.
            InkStroke(progress: phrases.isEmpty ? 0 : Double(safeIndex + 1) / Double(phrases.count),
                      weight: 1, ink: Theme.mark)
        }
        .environment(\.layoutDirection, direction)
    }

    private func move(_ delta: Int) {
        let next = safeIndex + delta
        guard phrases.indices.contains(next) else { return }
        withAnimation(Motion.snappy) { index = next }
    }

    private func stepButton(icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(enabled ? Theme.mark : Theme.inkFaint.opacity(0.5))
                .frame(width: 46, height: 46)
                .background(Circle().fill(Theme.surface))
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 0.75))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func barLabel(_ title: String, icon: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: Theme.scaled(16, cap: 1.35), weight: .medium))
            Text(title).font(Theme.display(11, weight: .medium))
        }
        .frame(minWidth: 62, minHeight: 46)
        .contentShape(Rectangle())
    }
}
