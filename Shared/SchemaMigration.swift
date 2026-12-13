import Foundation
import os

/// رقمُ مخطّط البيانات المحفوظة في مخزن المجموعة (`athar.schema`) ومُرحِّلُها.
///
/// يجري مرّةً عند الإقلاع قبل أن تقرأ أيُّ شاشةٍ حالَها، في التطبيق وحده لا في
/// الودجات (تقرأ المخزن نفسه وقد يُقلع أحدها قبل التطبيق — فلا تكتب فيه ترحيلًا).
/// كل خطوةٍ تُختم برقمها فور تمامها، فإن انقطع الإقلاع في وسطها استُؤنف من حيث وقف،
/// وإعادةُ التشغيل بعد التمام لا تفعل شيئًا.
///
/// لإضافة خطوة: ارفع `current`، وأضف في `step(from:in:)` حالةً لرقم البدء
/// (`case 1:` تنقل من 1 إلى 2 …). الخطوة تعمل على المفاتيح بأسمائها ولا تمسّ غيرها.
enum SchemaMigration {
    static let key = "athar.schema"

    /// 1 خطُّ الأساس: لا تغيير في البيانات، يُختم الرقم وحده للتنصيب الجديد والقديم.
    static let current = 1

    private static let log = Logger(subsystem: "com.ibrahim.athar", category: "schema")

    /// أهذه العملية هي التطبيق لا امتدادٌ له (ودجة، نشاط حيّ، نيّات…)؟
    static var runsInThisProcess: Bool {
        Bundle.main.bundleURL.pathExtension != "appex"
    }

    /// الرقم المحفوظ؛ غيابُه = 0 (تنصيبٌ جديد أو سابقٌ على الترقيم).
    static func storedVersion(in defaults: UserDefaults) -> Int {
        defaults.object(forKey: key) as? Int ?? 0
    }

    /// يرحّل المخزن حتى `target` ويعيد الرقم الذي كان عليه قبل الترحيل.
    /// لا يخفض رقمًا أعلى من الهدف (نسخةٌ أحدث كتبته ثم عاد صاحبه إلى أقدم).
    @discardableResult
    static func migrate(_ defaults: UserDefaults, to target: Int = current) -> Int {
        let start = storedVersion(in: defaults)
        guard start < target else { return start }
        for version in start..<target {
            step(from: version, in: defaults)
            defaults.set(version + 1, forKey: key)
        }
        log.info("schema \(start, privacy: .public) -> \(target, privacy: .public)")
        return start
    }

    /// خطوةٌ واحدة من `version` إلى `version + 1`.
    private static func step(from version: Int, in defaults: UserDefaults) {
        switch version {
        case 0:
            // خطّ الأساس: البيانات كما هي، والختمُ في `migrate`.
            break
        // case 1: // 1 → 2
        default:
            break
        }
    }
}
