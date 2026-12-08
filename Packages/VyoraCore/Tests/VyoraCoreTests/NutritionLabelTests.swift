import XCTest
@testable import VyoraCore

final class NutritionLabelTests: XCTestCase {
    func testGermanLabel() {
        let rows = [
            "Knusper Müsli Proteinriegel 35 g",
            "Nährwerte je 100 g je Portion (30 g)",
            "Brennwert 1569 kJ / 375 kcal 471 kJ / 113 kcal",
            "Fett 8,0 g 2,4 g",
            "davon gesättigte Fettsäuren 1,2 g 0,4 g",
            "Kohlenhydrate 60 g 18 g",
            "davon Zucker 12 g 3,6 g",
            "Ballaststoffe 9,5 g 2,9 g",
            "Eiweiß 12 g 3,6 g",
            "Salz 0,10 g 0,03 g",
        ]
        let r = NutritionLabelParser.parse(rows: rows)
        XCTAssertEqual(r.kcal, 375)
        XCTAssertEqual(r.fat, 8)
        XCTAssertEqual(r.carbs, 60)
        XCTAssertEqual(r.fiber, 9.5)
        XCTAssertEqual(r.protein, 12)
        XCTAssertEqual(r.portionGrams, 30)
        XCTAssertTrue(r.isUsable)
    }

    func testEnglishLabelWithKilojoulesOnly() {
        let rows = ["Nutrition information per 100g", "Energy 1046kJ", "Fat 3.5g", "of which saturates 2.1g",
                    "Carbohydrate 30.2g", "of which sugars 5g", "Fibre <0.5g", "Protein 7g"]
        let r = NutritionLabelParser.parse(rows: rows)
        XCTAssertEqual(r.kcal, 250)
        XCTAssertEqual(r.fat, 3.5)
        XCTAssertEqual(r.carbs, 30.2)
        XCTAssertEqual(r.fiber, 0.5)
        XCTAssertEqual(r.protein, 7)
    }

    func testImplausibleValuesAreDropped() {
        // "8,0" als "80" gelesen: Summe der Makros über 100 g.
        let r = NutritionLabelParser.parse(rows: ["Energie 375 kcal", "Fett 80 g", "Kohlenhydrate 60 g", "Eiweiß 12 g"])
        XCTAssertEqual(r.kcal, 375)
        XCTAssertNil(r.fat)
        XCTAssertFalse(r.isUsable)
        XCTAssertNil(NutritionLabelParser.parse(rows: ["Energie 1200 kcal"]).kcal)
    }

    func testRowsFromPieces() {
        typealias P = NutritionLabelParser.TextPiece
        let pieces = [
            P("8,0 g", x: 0.6, y: 0.50, height: 0.03),
            P("Fett", x: 0.1, y: 0.505, height: 0.03),
            P("Eiweiß", x: 0.1, y: 0.40, height: 0.03),
            P("12 g", x: 0.6, y: 0.398, height: 0.03),
        ]
        XCTAssertEqual(NutritionLabelParser.rows(from: pieces), ["Fett 8,0 g", "Eiweiß 12 g"])
    }

    func testPer100gFallsBackToMacros() {
        let r = NutritionLabelParser.Result(protein: 10, carbs: 50, fat: 5)
        XCTAssertEqual(r.per100g.kcal, 285)
    }

    func testBarcodeChecksum() {
        XCTAssertTrue(SavedProduct.isValidBarcode("4006381333931"))
        XCTAssertFalse(SavedProduct.isValidBarcode("4006381333932"))
        XCTAssertTrue(SavedProduct.isValidBarcode("96385074"))
        XCTAssertFalse(SavedProduct.isValidBarcode("abc"))
    }
}

final class PackagingSourceTests: XCTestCase {
    func testMealFromPackageShowsPackageSource() {
        let item = FoodItem(name: "Haferdrink", grams: 200, per100g: Per100g(kcal: 45, protein: 1, carbs: 6.5, fat: 1.5, fiber: 0.8),
                            source: .packaging)
        let meal = Meal(date: Date(), title: "Haferdrink", type: .breakfast, items: [item])
        XCTAssertEqual(meal.source, .packaging)
        XCTAssertFalse(meal.source.isEstimate)
        XCTAssertEqual(meal.source.label, "Packung · Nährwerttabelle")
    }
}
