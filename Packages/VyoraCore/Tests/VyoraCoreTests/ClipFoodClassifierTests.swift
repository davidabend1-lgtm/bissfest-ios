import XCTest
@testable import VyoraCore

final class ClipFoodClassifierTests: XCTestCase {
    /// Kleine Testwelt mit 4 Achsen: Schnitzel, Pommes, Salat, Person.
    let labels = ClipFoodClassifier.Labels(logitScale: 100, entries: [
        .init(name: "Schnitzel, paniert", kind: "food", embedding: [1, 0, 0, 0]),
        .init(name: "Pommes frites", kind: "food", embedding: [0, 1, 0, 0]),
        .init(name: "Salat mit Gemüse", kind: "food", embedding: [0, 0, 1, 0]),
        .init(name: "a person", kind: "other", embedding: [0, 0, 0, 1]),
    ])

    func testDecodesLabelFile() throws {
        let json = #"{"model":"x","dimension":2,"logitScale":100.0,"entries":[{"name":"Apfel","kind":"food","embedding":[0.6,0.8]}]}"#
        let decoded = try ClipFoodClassifier.Labels.decode(Data(json.utf8))
        XCTAssertEqual(decoded.entries.first?.name, "Apfel")
        XCTAssertEqual(decoded.logitScale, 100)
    }

    func testRankSoftmax() {
        let ranked = ClipFoodClassifier.rank([0.9, 0.1, 0, 0], labels: labels)
        XCTAssertEqual(ranked.first?.name, "Schnitzel, paniert")
        XCTAssertEqual(ranked.reduce(0) { $0 + $1.probability }, 1, accuracy: 1e-6)
    }

    func testMainDishWithSidesFromParts() {
        let features = ClipFoodClassifier.ImageFeatures(
            full: [0.95, 0.25, 0.2, 0], salient: [0.95, 0.25, 0.2, 0],
            parts: [[0.1, 1, 0, 0], [0, 1, 0.1, 0], [0, 0.1, 1, 0], [0.1, 0, 1, 0]])
        let r = ClipFoodClassifier.estimate(features, labels: labels)
        XCTAssertTrue(r.looksLikeFood)
        XCTAssertEqual(r.title, "Schnitzel")
        XCTAssertEqual(r.items.map(\.name), ["Schnitzel, paniert", "Pommes frites", "Salat mit Gemüse"])
        XCTAssertEqual(r.items[0].confidence, .medium)
        XCTAssertEqual(r.items[1].confidence, .low)
        XCTAssertEqual(r.items[0].source, .onDevice)
        XCTAssertEqual(r.items[0].grams, 150)
        XCTAssertEqual(AutoCapture.decide(Meal(date: Date(), title: r.title, type: .lunch, items: r.items)), .save)
    }

    func testSingleSidePartNeedsSupport() {
        // Nur ein Teilstück zeigt Salat, im ganzen Bild spielt er keine Rolle: nicht dazunehmen.
        let features = ClipFoodClassifier.ImageFeatures(full: [1, 0, 0, 0], parts: [[0, 0, 1, 0]])
        let r = ClipFoodClassifier.estimate(features, labels: labels)
        XCTAssertEqual(r.items.map(\.name), ["Schnitzel, paniert"])
        XCTAssertTrue(r.alternatives.contains { $0.name == "Salat mit Gemüse" })
    }

    func testNonFood() {
        let r = ClipFoodClassifier.estimate(.init(full: [0, 0, 0, 1]), labels: labels)
        XCTAssertFalse(r.looksLikeFood)
        XCTAssertTrue(r.items.isEmpty)
    }

    func testUncertainMainIsLowConfidence() {
        let r = ClipFoodClassifier.estimate(.init(full: [1, 1, 0.99, 0]), labels: labels)
        XCTAssertEqual(r.items.first?.confidence, .low)
    }

    func testPersonalPortion() {
        let r = ClipFoodClassifier.estimate(.init(full: [1, 0, 0, 0]), labels: labels,
                                            typicalPortions: [PortionMemory.key("Schnitzel, paniert"): 200])
        XCTAssertEqual(r.items.first?.grams, 200)
        XCTAssertTrue(r.usesPersonalPortions)
    }

    func testHints() {
        let hints = ClipFoodClassifier.hints(.init(full: [1, 0.2, 0, 0]), labels: labels, count: 2)
        XCTAssertEqual(hints.first?.identifier, "Schnitzel, paniert")
        XCTAssertEqual(hints.count, 2)
    }

    func testSideDishesExistInCatalog() {
        for name in ClipFoodClassifier.sideDishes {
            XCTAssertNotNil(FoodCatalog.all.first { $0.name == name }, name)
        }
    }
}

final class PersonalFoodMemoryTests: XCTestCase {
    func item(_ name: String, _ grams: Double) -> FoodItem {
        FoodItem(name: name, grams: grams, per100g: Per100g(kcal: 100, protein: 5, carbs: 10, fat: 4, fiber: 1))
    }

    func testRemembersConfirmedMealsAndMatchesSimilarPhoto() {
        var memory = PersonalFoodMemory()
        let id = UUID()
        memory.remember(.init(mealID: id, date: Date(timeIntervalSince1970: 0), embedding: [1, 0, 0],
                              title: "Mein Müsli", items: [item("Müsli", 80)], confirmed: true))
        let match = memory.bestMatch(for: [0.97, 0.2, 0])
        XCTAssertEqual(match?.example.title, "Mein Müsli")
        XCTAssertNil(memory.bestMatch(for: [0.5, 0.8, 0]))
        let r = PersonalFoodMemory.estimate(from: try! XCTUnwrap(match))
        XCTAssertEqual(r.items.first?.grams, 80)
        XCTAssertEqual(r.items.first?.gramsMax, 96)
        XCTAssertEqual(r.items.first?.confidence, .medium)
        XCTAssertEqual(r.title, "Mein Müsli")
    }

    func testUnconfirmedOnlyCountsAfterEdit() {
        var memory = PersonalFoodMemory()
        let id = UUID()
        memory.remember(.init(mealID: id, date: Date(), embedding: [1, 0], title: "Pizza", items: [item("Pizza", 350)],
                              confirmed: false))
        XCTAssertNil(memory.bestMatch(for: [1, 0]))
        // Korrektur über „Ändern“: jetzt Flammkuchen, 300 g.
        var meal = Meal(id: id, date: Date(), title: "Flammkuchen", type: .dinner, items: [item("Flammkuchen", 300)])
        memory.update(meal: meal)
        XCTAssertEqual(memory.bestMatch(for: [1, 0])?.example.title, "Flammkuchen")
        meal.items = []
        memory.update(meal: meal)
        XCTAssertTrue(memory.examples.isEmpty)
    }

    func testNewerWinsOnTieAndForget() {
        var memory = PersonalFoodMemory()
        let old = UUID(), new = UUID()
        memory.remember(.init(mealID: old, date: Date(timeIntervalSince1970: 0), embedding: [1, 0],
                              title: "Alt", items: [item("A", 100)], confirmed: true))
        memory.remember(.init(mealID: new, date: Date(timeIntervalSince1970: 100), embedding: [1, 0.001],
                              title: "Neu", items: [item("B", 100)], confirmed: true))
        XCTAssertEqual(memory.bestMatch(for: [1, 0])?.example.title, "Neu")
        memory.forget(mealID: new)
        XCTAssertEqual(memory.bestMatch(for: [1, 0])?.example.title, "Alt")
    }

    func testCapacityDropsUnconfirmedFirst() {
        var memory = PersonalFoodMemory()
        for i in 0..<PersonalFoodMemory.maxExamples {
            memory.remember(.init(mealID: UUID(), date: Date(timeIntervalSince1970: Double(i)), embedding: [1],
                                  title: "\(i)", items: [item("X", 1)], confirmed: i != 5))
        }
        memory.remember(.init(mealID: UUID(), date: Date(timeIntervalSince1970: 9999), embedding: [1],
                              title: "neu", items: [item("X", 1)], confirmed: true))
        XCTAssertEqual(memory.examples.count, PersonalFoodMemory.maxExamples)
        XCTAssertFalse(memory.examples.contains { $0.title == "5" })
        XCTAssertTrue(memory.examples.contains { $0.title == "neu" })
    }

    func testCodable() throws {
        var memory = PersonalFoodMemory()
        memory.remember(.init(mealID: UUID(), date: Date(timeIntervalSince1970: 1), embedding: [0.5, 0.5],
                              title: "T", items: [item("X", 10)], confirmed: true))
        let data = try JSONEncoder().encode(memory)
        XCTAssertEqual(try JSONDecoder().decode(PersonalFoodMemory.self, from: data), memory)
    }
}
