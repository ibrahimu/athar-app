import SwiftUI

/// المصادر والحقوق — اسم كل مصدر ورابطه، وفاءً بشروط تراخيصه.
struct SourcesView: View {
    private struct SourceLink: Hashable {
        let title: String
        let url: String
    }

    private struct Source: Identifiable {
        let icon: String
        let title: String
        var links: [SourceLink] = []
        /// أسطر الترخيص حيث تشترطه الرخصة نصًّا: سطرٌ قصير لكل عمل.
        var licenses: [String] = []
        let accent: String
        var id: String { title }
    }

    private let sources: [Source] = [
        Source(icon: "book.pages.fill", title: loc("نص المصحف — مشروع تنزيل"),
               links: [SourceLink(title: "tanzil.net", url: "https://tanzil.net")],
               accent: "gold"),
        Source(icon: "book.closed.fill", title: loc("خط مصحف المدينة — مجمع الملك فهد"),
               links: [SourceLink(title: "fonts.qurancomplex.gov.sa", url: "https://fonts.qurancomplex.gov.sa"),
                       SourceLink(title: "quran.com", url: "https://quran.com")],
               accent: "green"),
        Source(icon: "character.book.closed.fill", title: loc("تفسير السعدي والجلالين"),
               links: [SourceLink(title: "quran.com", url: "https://quran.com")],
               accent: "green"),
        Source(icon: "waveform", title: loc("التلاوة الصوتية"),
               links: [SourceLink(title: "mp3quran.net", url: "https://mp3quran.net"),
                       SourceLink(title: "everyayah.com", url: "https://everyayah.com")],
               accent: "dusk"),
        Source(icon: "text.book.closed.fill", title: loc("الأذكار — من الكتاب والسنة بتخريجها"),
               accent: "sea"),
        Source(icon: "text.quote", title: loc("رياض الصالحين والأربعون النووية"),
               links: [SourceLink(title: "sunnah.com", url: "https://sunnah.com")],
               accent: "dusk"),
        Source(icon: "sparkles", title: loc("شرح الأسماء الحسنى — السعدي"),
               links: [SourceLink(title: "shamela.ws", url: "https://shamela.ws/book/10090")],
               accent: "gold"),
        Source(icon: "checklist", title: loc("أحكام العبادات"),
               links: [SourceLink(title: "binbaz.org.sa", url: "https://binbaz.org.sa")],
               accent: "sea"),
        Source(icon: "speaker.wave.2.fill", title: loc("أصوات الأذان"),
               links: [SourceLink(title: "commons.wikimedia.org", url: "https://commons.wikimedia.org/wiki/Category:Adhan")],
               licenses: [loc("أذان المسجد النبوي — ejaz215 (Freesound) · CC BY 3.0"),
                          loc("أذان سعيد حاتم‌زاده — ويكيميديا كومنز · CC BY-SA 4.0"),
                          loc("أذان عاقب عزيز — ويكيميديا كومنز · CC BY-SA 4.0"),
                          loc("أذان (تسجيل مفتوح) — ويكيميديا كومنز · CC0"),
                          loc("أذان صباح فخري — ويكيميديا كومنز · ملك عام")],
               accent: "gold"),
        Source(icon: "textformat", title: loc("خط Noto Naskh Arabic وخط ثمانية"),
               links: [SourceLink(title: "notofonts.github.io", url: "https://notofonts.github.io")],
               licenses: [loc("Noto Naskh Arabic · SIL OFL 1.1"),
                          loc("خط ثمانية · © Thmanyah، مضمَّن بترخيصها")],
               accent: "calm"),
        Source(icon: "heart.circle.fill", title: loc("شعار إحسان"),
               links: [SourceLink(title: "ehsan.sa", url: "https://ehsan.sa")],
               accent: "maghrib"),
    ]

    var body: some View {
        ZStack {
            AtharBackground(tint: Theme.accent(for: "sea"))
            ScrollView {
                SettingsCard {
                    ForEach(Array(sources.enumerated()), id: \.element.id) { i, source in
                        row(source)
                        if i < sources.count - 1 { InkDivider() }
                    }
                }
                .appearStagger(0)
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 30)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("المصادر والحقوق"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - صفّ مصدر

    private func row(_ source: Source) -> some View {
        HStack(alignment: .top, spacing: 12) {
            // رقاقة الأيقونة كصفوف الإعدادات: لون القسم في «متعدّد»، ولون العلامة في «موحّد».
            IconChip(icon: source.icon, tint: Theme.accent(for: source.accent), size: .md)
            VStack(alignment: .leading, spacing: 4) {
                Text(source.title)
                    .font(Theme.display(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !source.links.isEmpty {
                    HStack(spacing: 14) {
                        ForEach(source.links, id: \.self) { link in
                            if let u = URL(string: link.url) {
                                Link(destination: u) {
                                    HStack(spacing: 4) {
                                        Text(link.title).font(Theme.display(13, weight: .semibold))
                                        Image(systemName: "arrow.up.forward").font(.system(size: Theme.scaled(10), weight: .semibold))
                                    }
                                    // الرابط كلمةٌ بلون العلامة وحدها، بلا كبسولة مصبوغة.
                                    .foregroundStyle(Theme.mark)
                                }
                                .pressable()
                            }
                        }
                    }
                }
                ForEach(source.licenses, id: \.self) { license in
                    Text(license)
                        .font(Theme.display(11))
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }
}
