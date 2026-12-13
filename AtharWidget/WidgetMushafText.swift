import Foundation
import CoreText
import SwiftUI

/// نصّ الآيات بترميز المجمع لودجة «آية اليوم»، من جدول المصحف المضمَّن نفسه
/// (`mushaf_madinah.bin`) — لا يُكتب هنا حرف.
///
/// الودجة ضيّقة الذاكرة، فلا يُبنى فيها كتاب الصفحات كلّه (`MadinahBook`): يُقرأ
/// الجدول مرّةً ويُستخرج منه نصّ الآيات المطلوبة وحدها، بعلامة رأسها كما في الصفحة،
/// ثم يُترك الباقي.
enum WidgetMushafText {
    /// اسم خطّ حفص كما يسجّله النظام — هو `MadinahTypesetter.fontName`.
    static var fontName: String { MadinahTypesetter.fontName }

    /// هل سُجّل الخطّ فعلًا؟ إن غاب أعاد النظام خطًّا آخر صامتًا، ونصّ المجمع لا يُرسم بغير خطّه.
    static let fontReady: Bool = {
        let font = CTFontCreateWithName(fontName as CFString, 20, nil)
        return (CTFontCopyPostScriptName(font) as String) == fontName
    }()

    private struct Raw: Decodable {
        struct Line: Decodable { let k: Int?; let t: String?; let r: [Int]? }
        struct Page: Decodable { let l: [Line] }
        let pages: [Page]
    }

    /// نصّ كل آيةٍ مطلوبة بعلامة رأسها، أو قاموسٌ فارغ إن غاب الخطّ أو الجدول.
    static func texts(for refs: [AyahRef]) -> [AyahRef: String] {
        guard fontReady, !refs.isEmpty,
              let url = Bundle.main.url(forResource: "mushaf_madinah", withExtension: "bin"),
              let packed = try? Data(contentsOf: url),
              let data = try? (packed as NSData).decompressed(using: .zlib) as Data,
              let raw = try? JSONDecoder().decode(Raw.self, from: data) else { return [:] }
        let wanted = Set(refs)
        var words: [AyahRef: [String]] = [:]
        var done: [AyahRef: String] = [:]
        for page in raw.pages {
            for line in page.l where (line.k ?? 0) == 0 {
                guard let t = line.t, let r = line.r else { continue }
                let parts = t.split(separator: " ", omittingEmptySubsequences: true)
                var at = 0
                var j = 0
                while j + 2 < r.count {
                    let ref = AyahRef(surah: r[j], ayah: r[j + 1])
                    for _ in 0..<r[j + 2] where at < parts.count {
                        let word = String(parts[at])
                        at += 1
                        guard wanted.contains(ref), done[ref] == nil else { continue }
                        if word.unicodeScalars.first?.value == 0x06DD {
                            // مسافةٌ لا تنكسر: العلامة لا تنزل وحدها إلى سطر — كما في `MadinahBook.text`.
                            done[ref] = (words[ref] ?? []).joined(separator: " ") + "\u{00A0}" + word
                            words[ref] = nil
                        } else {
                            words[ref, default: []].append(word)
                        }
                    }
                    j += 3
                }
            }
            if done.count == wanted.count { break }
        }
        return done
    }
}

/// آيةٌ بخطّ المجمع في الودجة: العلامة بزخرفة الخطّ، وبالأرقام الغربية إن اختيرت
/// (`AyahMarker`)؛ ونصّ التطبيق بالنسخ إن لم يتح نصّ المجمع.
struct WidgetAyahText: View {
    let uthmani: String?
    let plain: String
    let size: CGFloat

    /// خطّ المجمع أصغر جِرمًا من النسخ عند الحجم نفسه — كـ`AyahTypography.uthmaniScale`.
    private static let scale: CGFloat = 1.18

    var body: some View {
        if let uthmani {
            let pointSize = size * Self.scale
            AyahMarker.text(uthmani, fontName: WidgetMushafText.fontName, size: pointSize)
                .font(.custom(WidgetMushafText.fontName, fixedSize: pointSize))
                .accessibilityLabel(plain)
        } else {
            Text(plain).font(Theme.dhikrFont(fixed: size))
        }
    }
}
