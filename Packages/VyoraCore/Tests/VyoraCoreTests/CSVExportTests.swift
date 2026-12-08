import XCTest
@testable import VyoraCore

final class CSVExportTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    func testOneRowPerItemGermanFormat() {
        let per100 = Per100g(kcal: 150, protein: 5.2, carbs: 30, fat: 0.9, fiber: 1.8)
        let meal = Meal(date: Date(timeIntervalSince1970: 1_765_000_000), title: "Nudeln; mit \"Sauce\"", type: .lunch, items: [
            FoodItem(name: "Nudeln, gekocht", grams: 250, gramsMin: 200, gramsMax: 300, per100g: per100,
                     confidence: .medium, source: .onDevice),
            FoodItem(name: "Olivenöl", grams: 5, per100g: Per100g(kcal: 880, protein: 0, carbs: 0, fat: 100, fiber: 0),
                     source: .database),
        ])
        let csv = CSVExport.meals([meal], timeZone: utc)
        let lines = csv.components(separatedBy: "\r\n").filter { !$0.isEmpty }
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasPrefix("Datum;Uhrzeit;Mahlzeit"))
        let first = lines[1]
        XCTAssertTrue(first.hasPrefix("2025-12-06;05:46;Mittagessen;\"Nudeln; mit \"\"Sauce\"\"\";\"Nudeln, gekocht\";250;375;13;75;"), first)
        XCTAssertTrue(first.contains(";300;450;Portion geschätzt;"), first)
        XCTAssertTrue(lines[2].contains(";Olivenöl;5;44;0;0;5;0;44;44;"), lines[2])
    }

    func testNumbersAndInjection() {
        XCTAssertEqual(CSVExport.number(12.25), "12,3")
        XCTAssertEqual(CSVExport.number(3.0), "3")
        XCTAssertEqual(CSVExport.number(-0.01), "0")
        XCTAssertEqual(CSVExport.number(.nan), "")
        XCTAssertEqual(CSVExport.field("=HYPERLINK(\"x\")"), "\"'=HYPERLINK(\"\"x\"\")\"")
        XCTAssertEqual(CSVExport.field("12,5"), "12,5")
        XCTAssertEqual(CSVExport.field("Zeile\nzwei"), "Zeile zwei")
    }
}
