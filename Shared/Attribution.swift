import Foundation

/// العزوُ بين قوسين بعد المتن — «(متفق عليه)»، «(رواه مسلم)»، «(البقرة: 255)» — لا بعد
/// شرطة. طلبُ صاحب التطبيق: «بدل الشرطة يصير (متفق عليه) أو غيره». موضعٌ واحدٌ يكتب
/// الشكل، فتستوي عليه الشاشاتُ والتنبيهاتُ وبطاقاتُ المشاركة.
enum Attribution {

    /// «رواه مسلم» ← «(رواه مسلم)». وما في البيانات من عزوٍ يتلوه بيانٌ بعد شرطة
    /// («رواه البخاري — سيد الاستغفار») يتقدّم بيانُه ويُقوَّس العزو وحده:
    /// «سيد الاستغفار (رواه البخاري)». وما فيه قوسان من أصله تُبدَّل إلى «» فلا يتداخل قوسان.
    static func wrapped(_ raw: String) -> String {
        var source = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return "" }
        if source.hasPrefix("("), source.hasSuffix(")"),
           !source.dropFirst().dropLast().contains("(") { return Digits.string(source) }
        var note = ""
        if let dash = source.range(of: " — ") {
            note = source[dash.upperBound...].trimmingCharacters(in: .whitespaces)
            source = source[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
        }
        source = source.replacingOccurrences(of: "(", with: "«").replacingOccurrences(of: ")", with: "»")
        // العزو بياناتٌ وصفية لا متن: أرقامه بالصيغة المختارة كسائر الواجهة.
        return Digits.string(note.isEmpty ? "(\(source))" : "\(note) (\(source))")
    }

    /// المتنُ يتلوه عزوُه بين قوسين. وإن غاب العزو خرج المتنُ وحده — ولا يُخترع له عزو.
    static func cited(_ text: String, _ source: String) -> String {
        let tail = wrapped(source)
        return tail.isEmpty ? text : "\(text) \(tail)"
    }
}
