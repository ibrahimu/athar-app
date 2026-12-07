import XCTest
@testable import Athar

/// شبكة الشهر الهجري: الفراغات أوّلًا ثم الأيام كاملة، ولا يتكرّر معرّف
/// فيبتلع SwiftUI أوائل الشهر كما كان يحدث حين تشاركت الفراغات والأيام الأرقام.
final class HijriCalendarGridTests: XCTestCase {
    func testBlanksThenEveryDayWithUniqueIDs() {
        for lead in 0...6 {
            for count in [29, 30] {
                let cells = HijriCalendarView.gridCells(lead: lead, count: count)
                XCTAssertEqual(cells.count, lead + count)
                XCTAssertEqual(Array(cells.prefix(lead)), (0..<lead).map(HijriCalendarView.GridCell.blank))
                XCTAssertEqual(Array(cells.dropFirst(lead)), (1...count).map(HijriCalendarView.GridCell.day))
                XCTAssertEqual(Set(cells).count, cells.count, "lead \(lead) count \(count)")
            }
        }
    }
}
