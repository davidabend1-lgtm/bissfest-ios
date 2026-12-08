import XCTest
@testable import VyoraCore

final class EstimateAccuracyTests: XCTestCase {
    private let per100 = Per100g(kcal: 150, protein: 5, carbs: 30, fat: 1, fiber: 2)

    private func estimated(_ grams: Double) -> FoodItem {
        FoodItem(name: "Nudeln, gekocht", grams: grams, gramsMin: grams * 0.8, gramsMax: grams * 1.2,
                 per100g: per100, confidence: .medium, source: .aiPhoto).keepingEstimate()
    }

    private func meal(_ items: [FoodItem]) -> Meal {
        Meal(date: Date(), title: "Test", type: .lunch, items: items)
    }

    func testEstimateSurvivesCorrection() {
        var item = estimated(200)
        item.setGrams(300)
        item.confirm()
        XCTAssertEqual(item.estimate?.grams, 200)
        XCTAssertEqual(item.estimate?.gramsMax, 240)
        XCTAssertTrue(item.isConfirmed)
        let sample = EstimateAccuracy.samples(from: [meal([item])]).first
        XCTAssertEqual(sample?.actual, 300)
        XCTAssertEqual(sample?.signedError ?? 0, -1.0 / 3, accuracy: 0.001)
        XCTAssertEqual(sample?.withinRange, false)
    }

    func testOnlyConfirmedEstimatesCount() {
        let open = estimated(200)  // nicht bestätigt
        let manual = FoodItem(name: "Apfel", grams: 150, per100g: per100, source: .database)  // keine Schätzung
        XCTAssertTrue(EstimateAccuracy.samples(from: [meal([open, manual])]).isEmpty)
    }

    func testReportNeedsFiveSamples() {
        func confirmed(_ est: Double, _ real: Double) -> FoodItem {
            var i = estimated(est)
            i.setGrams(real)
            i.confirm()
            return i
        }
        let four = (0..<4).map { _ in meal([confirmed(200, 200)]) }
        XCTAssertNil(EstimateAccuracy.report(meals: four))

        // 3 genau, 2 deutlich zu klein geschätzt (echte Menge 300 statt 200).
        let meals = four.prefix(3) + [meal([confirmed(200, 300)]), meal([confirmed(100, 150)])]
        let r = EstimateAccuracy.report(meals: Array(meals))
        XCTAssertEqual(r?.count, 5)
        XCTAssertEqual(r?.withinRangeShare ?? 0, 0.6, accuracy: 0.001)
        XCTAssertEqual(r?.medianError ?? 1, 0, accuracy: 0.001)
        XCTAssertEqual(r?.medianBias ?? 1, 0, accuracy: 0.001)
        XCTAssertTrue(r?.biasText.contains("Waage") ?? false)
    }

    func testPhotoAnalysisKeepsEstimate() {
        let analysis = FoodAnalysis(isFood: true, title: "Nudeln", items: [
            .init(name: "Nudeln", grams: 250, gramsMin: 200, gramsMax: 320, kcalPer100g: 150, proteinPer100g: 5,
                  carbsPer100g: 30, fatPer100g: 1, fiberPer100g: 2, confidence: .medium),
        ], note: "", questionText: "", questionOptions: [])
        let item = analysis.makeMeal(date: Date(), type: .lunch, photoFile: nil).items[0]
        XCTAssertEqual(item.estimate, GramEstimate(grams: 250, gramsMin: 200, gramsMax: 320))
    }
}
