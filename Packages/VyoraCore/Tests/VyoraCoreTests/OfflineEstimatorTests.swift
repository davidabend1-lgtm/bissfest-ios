import XCTest
@testable import VyoraCore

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

    func testMandarinsAreNotSalmon() {
        // So ähnlich liefert Vision Mandarinenspalten: Lachs vorne, Obst dahinter.
        let r = OfflineEstimator.estimate(labels: [.init("salmon", 0.45), .init("fruit", 0.4),
                                                   .init("citrus_fruit", 0.3), .init("tangerine", 0.2)])
        XCTAssertFalse(r.items.contains { $0.name == "Lachs, gebraten" })
        XCTAssertEqual(r.items.first?.name, "Orange")
        XCTAssertTrue(r.items.contains { $0.name == "Mandarine" })
        XCTAssertTrue(r.alternatives.contains { $0.name == "Apfel" })
        XCTAssertEqual(r.items.first?.source, .onDevice)
    }

    func testFishStaysFishWithoutFruit() {
        let r = OfflineEstimator.estimate(labels: [.init("salmon", 0.6), .init("potato", 0.3)])
        XCTAssertEqual(r.items.map(\.name), ["Lachs, gebraten", "Kartoffeln, gekocht"])
    }

    func testWordStartMatching() {
        // Wortanfang: "donut" ist ein Donut, keine Nuss.
        XCTAssertEqual(OfflineEstimator.catalogFood(for: "donut")?.name, "Donut")
        XCTAssertEqual(OfflineEstimator.catalogFood(for: "pineapple")?.name, "Ananas")
        XCTAssertNil(OfflineEstimator.catalogFood(for: "pineapple_juice").flatMap { $0.name == "Apfel" ? $0 : nil })
        XCTAssertEqual(OfflineEstimator.catalogFood(for: "grapefruit")?.name, "Orange")
        XCTAssertEqual(OfflineEstimator.catalogFood(for: "grape")?.name, "Weintrauben")
    }

    func testWeakMatchesBecomeAlternatives() {
        let r = OfflineEstimator.estimate(labels: [.init("pizza", 0.7), .init("salad", 0.08)])
        XCTAssertEqual(r.items.map(\.name), ["Pizza Margherita"])
        XCTAssertEqual(r.alternatives.map(\.name), ["Salat mit Gemüse"])
    }
}
