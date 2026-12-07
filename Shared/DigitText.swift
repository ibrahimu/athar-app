import Foundation

extension String {
    /// الأرقام الهندية (٠-٩) والفارسية (۰-۹) تُردّ إلى الغربية (0-9) عند العرض.
    /// للبيانات الوصفية وحدها (مرجع الذكر، وفاة المؤلف، المصدر) لتوافق أرقامَ
    /// سائر الواجهة — لا يُمسّ بها متنُ ذكرٍ ولا حديثٍ ولا آية.
    var westernDigits: String {
        var out = String.UnicodeScalarView()
        for u in unicodeScalars {
            switch u.value {
            case 0x0660...0x0669: out.append(Unicode.Scalar(u.value - 0x0660 + 48)!)
            case 0x06F0...0x06F9: out.append(Unicode.Scalar(u.value - 0x06F0 + 48)!)
            default: out.append(u)
            }
        }
        return String(out)
    }
}
