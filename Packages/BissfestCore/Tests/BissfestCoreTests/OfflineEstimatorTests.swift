import XCTest
@testable import BissfestCore

final class OfflineEstimatorTests: XCTestCase {
    func testAllKeywordsPointToCatalog() {
        for (keyword, name) in OfflineEstimator.keywords {
            XCTAssertNotNil(FoodCatalog.all.first { $0.name == name }, "\(keyword) → \(name)")
        }
    }

    func testPizzaAndSalad() {
        let r = OfflineEstimator.estimate(labels: [.init("pizza", 0.82), .init("salad", 0.4), .init("food", 0.9)])
        XCTAssertEqual(r.items.map(\.name), ["Pizza Margherita", "Salat mit Gemüse"])
        XCTAssertEqual(r.title, "Pizza Margherita")
        XCTAssertEqual(r.items[0].confidence, .medium)
        XCTAssertEqual(r.items[1].confidence, .low)
        XCTAssertEqual(r.items[0].gramsMin, 210)
        XCTAssertEqual(r.items[0].gramsMax, 490)
        XCTAssertTrue(r.looksLikeFood)
    }

    func testIgnoresWeakAndDuplicateLabels() {
        let r = OfflineEstimator.estimate(labels: [.init("spaghetti", 0.6), .init("pasta", 0.5), .init("apple", 0.05)])
        XCTAssertEqual(r.items.map(\.name), ["Nudeln, gekocht"])
        XCTAssertEqual(r.title, "Nudeln")
    }

    func testFrenchFriesBeatPotato() {
        let r = OfflineEstimator.estimate(labels: [.init("french_fries", 0.7)])
        XCTAssertEqual(r.items.first?.name, "Pommes frites")
    }

    func testGenericFoodWithoutMatch() {
        let r = OfflineEstimator.estimate(labels: [.init("food", 0.8), .init("tableware", 0.5)])
        XCTAssertTrue(r.items.isEmpty)
        XCTAssertTrue(r.looksLikeFood)
        XCTAssertEqual(r.title, "Mahlzeit")
    }

    func testNoFood() {
        let r = OfflineEstimator.estimate(labels: [.init("dog", 0.9), .init("grass", 0.6)])
        XCTAssertFalse(r.looksLikeFood)
    }

    func testPendingFlagDefaultsAndDecodesOldData() throws {
        let meal = Meal(date: Date(timeIntervalSince1970: 0), title: "A", type: .lunch, items: [])
        XCTAssertFalse(meal.isPending)
        var data = try JSONEncoder().encode(meal)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "pendingAnalysis")
        data = try JSONSerialization.data(withJSONObject: json)
        XCTAssertFalse(try JSONDecoder().decode(Meal.self, from: data).isPending)
    }
}
