import Foundation
import SwiftUI

/// صيغة الأرقام في الواجهة كلها: غربية (0123456789) أو هندية (٠١٢٣٤٥٦٧٨٩).
/// قيمةٌ واحدة في مخزن المجموعة يقرؤها التطبيق والودجات والساعة، فلا تختلط الصيغتان
/// في شاشةٍ واحدة. لا تمسّ نصَّ آيةٍ ولا ذكرٍ ولا حديث: الأرقام وحدها تُبدَّل.
enum DigitStyle: String, CaseIterable, Identifiable {
    case latn, arab
    var id: String { rawValue }
    /// العيّنة هي الاسم: ما تراه هو ما ستختاره.
    var sample: String { self == .latn ? "0123456789" : "٠١٢٣٤٥٦٧٨٩" }
}

enum Digits {
    static let key = "athar.digits"
    /// مجموعة التطبيقات نفسها (AtharStore.appGroup) — مكتوبةً هنا لأن التلفاز يحمل الملف بلا المخزن.
    private static let defaults = UserDefaults(suiteName: "group.com.ibrahim.athar") ?? .standard

    /// الصيغة الحاضرة — تُقرأ من المخزن في كل نداء (القراءة من ذاكرة UserDefaults)،
    /// فتلحق الودجاتُ والساعة بما اختير في التطبيق بلا إعادة تشغيل.
    static var style: DigitStyle {
        get { DigitStyle(rawValue: defaults.string(forKey: key) ?? "") ?? .latn }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }

    static var isArabic: Bool { style == .arab }

    /// اللغة المحقونة في الجذور: تتبعها Text والتواريخ وأرقام LocalizedStringKey.
    static var locale: Locale { locale(for: style) }
    static func locale(for style: DigitStyle) -> Locale {
        Locale(identifier: style == .arab ? "ar_SA@numbers=arab" : "ar_SA@numbers=latn")
    }

    static func string(_ n: Int) -> String { apply(String(n), style: style) }
    static func string(_ s: String) -> String { apply(s, style: style) }

    /// يحوّل كل رقمٍ في النص إلى الصيغة المختارة (والفارسية ۰-۹ تُعدّ هندية).
    /// مواصفاتُ القوالب (%1$@، %.0f، %02d) تبقى كما هي حتى لا تنكسر القوالب.
    static func apply(_ s: String, style: DigitStyle) -> String {
        let scalars = s.unicodeScalars
        guard scalars.contains(where: { needsChange($0, style) }) else { return s }
        var out = String.UnicodeScalarView()
        var inSpec = false
        let list = Array(scalars)
        for (i, u) in list.enumerated() {
            if inSpec {
                out.append(u)
                // داخل مواصفة: الأرقام والنقطة و$ والطول تُنسخ؛ وأول ما سواها يُنهيها.
                if !("0"..."9" ~= u || u == "." || u == "$" || u == "l" || u == "h" || u == "q") { inSpec = false }
                continue
            }
            if u == "%" { inSpec = true; out.append(u); continue }
            // فاصل الآلاف والعشري بين رقمين يتبع الصيغة: «١٬٢٣٤» و«١٫٥» لا «١,٢٣٤» و«١.٥».
            if i > 0, i + 1 < list.count, isDigit(list[i - 1]), isDigit(list[i + 1]),
               let sep = separator(u, style) {
                out.append(sep)
                continue
            }
            out.append(convert(u, style))
        }
        return String(out)
    }

    private static func isDigit(_ u: Unicode.Scalar) -> Bool {
        (0x30...0x39).contains(u.value) || (0x0660...0x0669).contains(u.value) || (0x06F0...0x06F9).contains(u.value)
    }

    private static func separator(_ u: Unicode.Scalar, _ style: DigitStyle) -> Unicode.Scalar? {
        switch (style, u.value) {
        case (.arab, 0x2C):     return Unicode.Scalar(0x066C)
        case (.arab, 0x2E):     return Unicode.Scalar(0x066B)
        case (.latn, 0x066C):   return ","
        case (.latn, 0x066B):   return "."
        default:                return nil
        }
    }

    private static func needsChange(_ u: Unicode.Scalar, _ style: DigitStyle) -> Bool {
        switch style {
        case .latn: return (0x0660...0x0669).contains(u.value) || (0x06F0...0x06F9).contains(u.value)
            || u.value == 0x066B || u.value == 0x066C
        case .arab: return (0x30...0x39).contains(u.value) || (0x06F0...0x06F9).contains(u.value)
        }
    }

    private static func convert(_ u: Unicode.Scalar, _ style: DigitStyle) -> Unicode.Scalar {
        let v = u.value
        let d: UInt32
        switch v {
        case 0x30...0x39: d = v - 0x30
        case 0x0660...0x0669: d = v - 0x0660
        case 0x06F0...0x06F9: d = v - 0x06F0
        default: return u
        }
        return Unicode.Scalar((style == .arab ? 0x0660 : 0x30) + d)!
    }
}

extension Int {
    /// العدد بصيغة الأرقام المختارة.
    var digits: String { Digits.string(self) }

    /// النسبة بعلامتها من صيغة الأرقام: «40%» مع الغربية و«٤٠٪» مع الهندية — علامةٌ واحدة
    /// في كل شاشة. لا تُمرَّر بعدها إلى `Digits.apply` (علامة % تبدأ عنده مواصفة قالب).
    /// مع الهندية تُسبق بعلامة اتجاهٍ يمنى (RLM) فيأخذ الموضعَ نفسه وحدَه وداخل جملةٍ عربية.
    var percentText: String { Digits.isArabic ? "\u{200F}" + counterText + "\u{066A}" : counterText + "%" }
}

extension String {
    /// النص وأرقامه بالصيغة المختارة.
    var localizedDigits: String { Digits.string(self) }
}

extension Digits {
    /// تصميم خطّ العدّادات الكبيرة: المدوَّر مع الأرقام الغربية، والعادي مع الهندية —
    /// المدوَّر لا يحمل الهندية فيستعير لها وجهًا أنحف، فيبدو «١٠٠٠» أخفّ من «1000».
    static var design: Font.Design { isArabic ? .default : .rounded }
}

extension View {
    /// يحقن لغة الأرقام المختارة: Text والتواريخ وأرقام القوالب تتبعها.
    func atharDigits() -> some View { environment(\.locale, Digits.locale) }
}
