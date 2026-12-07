import Foundation
import CoreText

/// جدول مصحف المدينة المضمَّن: يُفكّ مرّةً واحدة ويبقى في الذاكرة.
///
/// الملف `mushaf_madinah.bin` JSON مضغوط (DEFLATE): نصّ المجمع لكل سطرٍ من
/// الصفحات الـ٦٠٤ مع آية كل كلمة. نحو ٣٧٠ ك.ب في الحزمة و١٫٧ م.ب مفكوكًا.
enum MadinahMushaf {
    /// الجدول — يُحمَّل عند أول طلب (آمنٌ بين الخيوط)، و`warmUp` يسبق به القارئ.
    static let book: MadinahBook? = load()

    /// هل الخطّ مسجَّل فعلًا؟ إن غاب أعاد النظام خطًّا آخر صامتًا، فتُرسم الصفحة
    /// بغير رسم المصحف — والأمانة أن يُعرض الوضع القديم بدلها.
    static let fontReady: Bool = {
        let font = MadinahTypesetter.font(size: 20)
        return (CTFontCopyPostScriptName(font) as String) == MadinahTypesetter.fontName
    }()

    static var isAvailable: Bool { fontReady && book != nil }

    /// يفكّ الجدول في الخلفية قبل أن يُطلب، فلا يتعثّر فتح المصحف أول مرّة.
    static func warmUp() {
        Task.detached(priority: .utility) { _ = book }
    }

    private static func load() -> MadinahBook? {
        for bundle in [Bundle.main] + Bundle.allBundles {
            guard let url = bundle.url(forResource: "mushaf_madinah", withExtension: "bin"),
                  let packed = try? Data(contentsOf: url),
                  let raw = try? (packed as NSData).decompressed(using: .zlib) as Data,
                  let book = MadinahBook.decode(raw) else { continue }
            return book
        }
        return nil
    }
}

/// رصٌّ محفوظ للصفحات القريبة: الصفحة تُعاد رسمًا مع كل نقرةٍ وتظليل، ورصّها
/// (مئةٌ وخمسون كلمة تُقاس) لا يتغيّر ما دام مقاسها ثابتًا.
enum MadinahLayoutCache {
    private final class Box { let layout: MadinahPageLayout; init(_ l: MadinahPageLayout) { layout = l } }
    private static let cache: NSCache<NSString, Box> = {
        let c = NSCache<NSString, Box>()
        c.countLimit = 12
        return c
    }()

    static func layout(page: MadinahPage, book: MadinahBook, size: CGSize) -> MadinahPageLayout {
        let key = "\(page.number)-\(Int(size.width * 10))-\(Int(size.height * 10))" as NSString
        if let hit = cache.object(forKey: key) { return hit.layout }
        let made = MadinahTypesetter.layout(page: page, book: book, size: size)
        cache.setObject(Box(made), forKey: key)
        return made
    }
}
