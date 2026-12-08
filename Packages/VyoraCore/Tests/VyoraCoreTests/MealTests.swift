import XCTest
@testable import VyoraCore

final class MealTests: XCTestCase {
    let pasta = Per100g(kcal: 150, protein: 5, carbs: 30, fat: 1, fiber: 2)

    func testItemNutrientsScaleWithGrams() {
        let item = FoodItem(name: "Nudeln", grams: 200, per100g: pasta)
        XCTAssertEqual(item.nutrients.kcal, 300, accuracy: 0.001)
        XCTAssertEqual(item.nutrients.protein, 10, accuracy: 0.001)
    }

    func testSetGramsMovesRange() {
        var item = FoodItem(name: "Nudeln", grams: 200, gramsMin: 150, gramsMax: 260, per100g: pasta, confidence: .medium)
        item.setGrams(100)
        XCTAssertEqual(item.gramsMin, 75, accuracy: 0.001)
        XCTAssertEqual(item.gramsMax, 130, accuracy: 0.001)
        item.confirm()
        XCTAssertEqual(item.kcalRange.lowerBound, item.kcalRange.upperBound)
        XCTAssertEqual(item.confidence, .high)
    }

    func testMealRangeAndConfidence() {
        let a = FoodItem(name: "A", grams: 100, gramsMin: 80, gramsMax: 120, per100g: pasta, confidence: .high)
        let b = FoodItem(name: "B", grams: 100, gramsMin: 50, gramsMax: 150, per100g: pasta, confidence: .medium)
        let meal = Meal(date: Date(), title: "T", type: .lunch, items: [a, b])
        XCTAssertEqual(meal.nutrients.kcal, 300, accuracy: 0.001)
        XCTAssertEqual(meal.kcalRange.lowerBound, 195, accuracy: 0.001)
        XCTAssertEqual(meal.kcalRange.upperBound, 405, accuracy: 0.001)
        XCTAssertEqual(meal.confidence, .medium)
    }

    func testMealTypeSuggestion() {
        XCTAssertEqual(MealType.suggested(hour: 7), .breakfast)
        XCTAssertEqual(MealType.suggested(hour: 12), .lunch)
        XCTAssertEqual(MealType.suggested(hour: 19), .dinner)
        XCTAssertEqual(MealType.suggested(hour: 16), .snack)
    }

    func testDayBalanceScore() {
        let targets = TargetCalculator.targets(for: .example)
        let empty = DayBalance(meals: [], targets: targets)
        XCTAssertEqual(empty.score, 0)
        XCTAssertTrue(empty.nextStep.contains("erste Mahlzeit"))

        // Genau getroffen: volle Punkte.
        let perfect = FoodItem(name: "Ideal", grams: 100,
                               per100g: Per100g(kcal: targets.kcal, protein: targets.proteinG, carbs: targets.carbsG,
                                                fat: targets.fatG, fiber: targets.fiberG))
        let full = DayBalance(meals: [Meal(date: Date(), title: "", type: .lunch, items: [perfect])], targets: targets)
        XCTAssertEqual(full.score, 100)
    }

    func testDayBalanceSuggestsProtein() {
        let targets = TargetCalculator.targets(for: .example)
        let bread = FoodItem(name: "Brot", grams: 300, per100g: Per100g(kcal: 250, protein: 8, carbs: 48, fat: 2, fiber: 6))
        let b = DayBalance(meals: [Meal(date: Date(), title: "", type: .lunch, items: [bread])], targets: targets)
        XCTAssertTrue(b.nextStep.contains("Protein"))
    }

    func testCatalogSearch() {
        XCTAssertTrue(FoodCatalog.search("brot").contains { $0.name == "Vollkornbrot" })
        XCTAssertTrue(FoodCatalog.search("BROTCHEN").contains { $0.name == "Brötchen, Weizen" })
        XCTAssertEqual(FoodCatalog.search("").count, FoodCatalog.all.count)
        // Plausibilität: Energie aus Makros ±15 % (Alkohol ausgenommen).
        for food in FoodCatalog.all where !["Bier", "Wein, trocken", "Glühwein"].contains(food.name) {
            let p = food.per100g
            let calc = p.protein * 4 + p.carbs * 4 + p.fat * 9 + p.fiber * 2
            XCTAssertEqual(calc, p.kcal, accuracy: max(12, p.kcal * 0.15), food.name)
        }
    }
}
