import SwiftUI

/// الحج والعمرة — مربّعان كبيران، كلٌّ يفتح دليلًا مفصّلًا منظّمًا بالأيقونات.
struct HajjView: View {
    /// حين تُفتح من شاشة «الأقسام» تكون داخل مكدّس قائم، فلا تصنع مكدّسًا آخر.
    var embedded = false
    /// الشاشة تقرأ ألوان الطابع من Theme ساكنةً ولا تحمل قيمةً تتغيّر معه، فلولا مراقبة
    /// المخزن لبقيت بألوانها القديمة بعد تبديل الطابع من «المظهر» حتى إعادة التشغيل.
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        MaybeStack(embedded: embedded) {
            ZStack {
                AtharBackground(tint: Theme.accent(for: "gold"), secondary: Theme.accent(for: "sea"))
                ScrollView {
                    VStack(spacing: 16) {
                        header
                        if let umrah = HajjData.umrah {
                            guideSquare(umrah, tint: Theme.accent(for: "sea"), badge: loc("العمرة"))
                                .appearStagger(1)
                        }
                        if let hajj = HajjData.hajj {
                            guideSquare(hajj, tint: Theme.accent(for: "gold"), badge: loc("الحج"))
                                .appearStagger(2)
                        }
                        footer.appearStagger(3)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                    .readableWidth(560)
                }
                .scrollIndicators(.hidden)
                .modifier(PaperTopEdge())
            }
            .navigationTitle(loc("الحج والعمرة"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            // عنوان الصفحة (٢٤ ثقيل) يعلو عناوين البطاقات (١٨ نصف ثقيل) فلا تنافسه.
            Text(loc("مناسك بين يديك"))
                .font(Theme.display(24, weight: .bold))
                .foregroundStyle(Theme.ink)
            Text(loc("دليل منظّم خطوة بخطوة، بالأدعية المأثورة."))
                .font(Theme.display(13))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .appearStagger(0)
    }

    private func guideSquare(_ guide: HajjGuide, tint: Color, badge: String) -> some View {
        // لون النسك يتبع اختيار «موحّد/متعدّد»: لون الطابع، أو لونه الخاص (البحر للعمرة والذهب للحج).
        let mark = Theme.iconTint(tint)
        return NavigationLink {
            HajjGuideView(guide: guide, tint: tint)
        } label: {
            AtharCard(padding: 20, elevation: .e0) {
                VStack(alignment: .leading, spacing: 14) {
                    // الشارة تتوسّط دائرة الأيقونة رأسيًا لا تتعلّق بحافتها العليا.
                    HStack(alignment: .center) {
                        // رمز مختلف لكل نسك في رقاقةٍ ملوّنة كسائر رقائق التطبيق (دائرةٌ خفيفة من اللون).
                        ZStack {
                            Circle().fill(Theme.chipFill(mark))
                            if badge == loc("العمرة") {
                                KaabaMark(color: mark).padding(16)      // العمرة: الكعبة
                            } else {
                                Image(systemName: "mountain.2.fill")     // الحج: عرفة
                                    .font(.system(size: 22, weight: .medium)).foregroundStyle(mark)
                            }
                        }
                        .frame(width: 54, height: 54)
                        .accessibilityHidden(true)
                        Spacer()
                        // النصّ بالحبر لا بالذهب: الذهب الفاتح دون ٤٫٥:١ على الورق؛ والإطار يبقى بلون النسك.
                        Text(badge)
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .overlay(Capsule().strokeBorder(mark, lineWidth: 1))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text(guide.title)
                            .font(Theme.display(18, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(guide.subtitle)
                            .font(Theme.display(13))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "list.bullet.rectangle.portrait")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(mark)
                        Text(loc("%1$@ خطوات", guide.steps.count.counterText))
                            .font(Theme.display(13, weight: .medium))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer()
                        Text(loc("ابدأ الدليل"))
                            .font(Theme.display(13, weight: .semibold))
                            .foregroundStyle(Theme.mark)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .pressable()
    }

    private var footer: some View {
        // بلا قوسين مزخرفين: خطّ Noto Naskh المضمَّن لا يحوي ﴿ ﴾ فتظهر نقاطًا
        // مشوّهة في ذيل الصفحة — كما في ورقة التفسير سواءً بسواء.
        Text("وَأَتِمُّوا۟ ٱلْحَجَّ وَٱلْعُمْرَةَ لِلَّهِ")
            .font(Theme.dhikrFont(size: 16))
            .foregroundStyle(Theme.inkFaint)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
    }
}

// MARK: - دليل مفصّل منظّم

struct HajjGuideView: View {
    let guide: HajjGuide
    var tint: Color = Theme.gold
    /// الذهبي والحبر يُقرآن ساكنين في الجسد؛ مراقبة المخزن تُعيد رسمهما مع تبديل الطابع.
    @EnvironmentObject private var store: AtharStore

    var body: some View {
        ZStack {
            AtharBackground(tint: tint, secondary: Theme.accent(for: "sea"))
            ScrollView {
                VStack(spacing: 14) {
                    // شريط تعريفي بعدد الخطوات
                    HStack(spacing: 8) {
                        Image(systemName: "list.bullet.rectangle.portrait")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Theme.iconTint(tint))
                        Text(loc("%1$@ خطوات · بالأدعية المأثورة", guide.steps.count.counterText))
                            .font(Theme.display(13, weight: .medium))
                    }
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.vertical, 8)
                    .padding(.top, 4)

                    ForEach(Array(guide.steps.enumerated()), id: \.element.id) { i, step in
                        stepCard(index: i + 1, step: step, isLast: i == guide.steps.count - 1)
                            .appearStagger(i)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 34)
                .readableWidth(620)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func stepCard(index: Int, step: HajjStep, isLast: Bool) -> some View {
        AtharCard(padding: 0, elevation: .e0) {
            VStack(alignment: .leading, spacing: 0) {
                // رأس الخطوة: رقمها في نجمةٍ بلون النسك على صبغةٍ خفيفة منه، ثم اسمها بالحبر.
                HStack(spacing: 12) {
                    ZStack {
                        EightPointStar().fill(Theme.chipFill(Theme.iconTint(tint)))
                        EightPointStar().stroke(Theme.iconTint(tint), lineWidth: 1)
                        // الرقم بالحبر: النجمة بلون النسك، والنصّ يحتاج تباينًا لا يضمنه الذهب الفاتح.
                        Text(index.counterText)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(width: 40, height: 40)

                    Text(step.name)
                        .font(Theme.display(17, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                }
                .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 12)

                InkDivider(inset: 16)

                // الشرح
                Text(step.detail)
                    .font(Theme.display(15))
                    .foregroundStyle(Theme.inkSoft)
                    .lineSpacing(7)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.top, 12)

                // الذكر المأثور
                if step.hasDua {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "hands.and.sparkles.fill")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Theme.iconTint(tint))
                            .accessibilityHidden(true)
                            .padding(.top, 2)
                        Text(step.dua)
                            .font(Theme.dhikrFont(size: 17))
                            .foregroundStyle(Theme.ink)
                            .lineSpacing(9)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .strokeBorder(Theme.hairline, lineWidth: 0.75)
                    )
                    .padding(.horizontal, 12).padding(.top, 12)
                }

                Spacer(minLength: 0)
            }
            .padding(.bottom, 16)
        }
    }
}
