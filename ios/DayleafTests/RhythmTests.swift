import XCTest

@testable import Dayleaf

final class RhythmTests: XCTestCase {
    func testLineHeightFormula() {
        XCTAssertEqual(WeekStrip.lineHeight(characters: 0), 2)
        XCTAssertEqual(WeekStrip.lineHeight(characters: -5), 2)
        XCTAssertEqual(WeekStrip.lineHeight(characters: 800), 38, accuracy: 0.001)
        XCTAssertEqual(WeekStrip.lineHeight(characters: 2000), 38, accuracy: 0.001)
        XCTAssertEqual(WeekStrip.lineHeight(characters: 200), 5 + 33 * 0.5, accuracy: 0.001)
    }
}
