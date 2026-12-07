import XCTest
@testable import VyoraCore

final class AutoCaptureTests: XCTestCase {
    private let per100 = Per100g(kcal: 150, protein: 5, carbs: 30, fat: 1, fiber: 2)

    private func meal(_ items: [FoodItem], date: Date = Date(timeIntervalSince1970: 1_800_000_000)) -> Meal {
        Meal(date: date, title: "Nudeln", type: .lunch, items: items)
    }

    // MARK: Entscheidung

    func testSavesRecognizedMeal() {
        let m = meal([FoodItem(name: "Nudeln, gekocht", grams: 250, per100g: per100, confidence: .medium)])
        XCTAssertEqual(AutoCapture.decide(m), .save)
    }

    func testReviewsEmptyMeal() {
        XCTAssertEqual(AutoCapture.decide(meal([])), .review)
    }

    func testReviewsZeroGramsOrEnergy() {
        XCTAssertEqual(AutoCapture.decide(meal([FoodItem(name: "x", grams: 0, per100g: per100)])), .review)
        let water = Per100g(kcal: 0, protein: 0, carbs: 0, fat: 0, fiber: 0)
        XCTAssertEqual(AutoCapture.decide(meal([FoodItem(name: "Wasser", grams: 300, per100g: water)])), .review)
    }

    func testOnlineAnalysisWithQuestionIsStillSaved() throws {
        let analysis = FoodAnalysis(
            isFood: true, title: "Salat", items: [
                .init(name: "Salat", grams: 150, gramsMin: 120, gramsMax: 180, kcalPer100g: 20, proteinPer100g: 1,
                      carbsPer100g: 2, fatPer100g: 0.3, fiberPer100g: 1.5, confidence: .high),
            ], note: "", questionText: "Mit Dressing?", questionOptions: [])
        let m = analysis.makeMeal(date: Date(), type: .lunch, photoFile: nil)
        XCTAssertEqual(AutoCapture.decide(m), .save)
    }

    // MARK: Zeitpunkt und Mahlzeittyp

    func testMealDateUsesRecentPhotoTime() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let taken = now.addingTimeInterval(-3 * 3600)
        XCTAssertEqual(AutoCapture.mealDate(photoTaken: taken, now: now), taken)
    }

    func testMealDateIgnoresOldFutureOrMissingPhotoTime() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(AutoCapture.mealDate(photoTaken: nil, now: now), now)
        XCTAssertEqual(AutoCapture.mealDate(photoTaken: now.addingTimeInterval(-8 * 24 * 3600), now: now), now)
        XCTAssertEqual(AutoCapture.mealDate(photoTaken: now.addingTimeInterval(3600), now: now), now)
        // Kleine Uhrabweichung der Kamera: nicht in der Zukunft speichern.
        XCTAssertEqual(AutoCapture.mealDate(photoTaken: now.addingTimeInterval(60), now: now), now)
    }

    func testMealTypeFromTime() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        func at(_ hour: Int) -> Date {
            cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hour, minute: 15))!
        }
        XCTAssertEqual(AutoCapture.mealType(at: at(7), calendar: cal), .breakfast)
        XCTAssertEqual(AutoCapture.mealType(at: at(12), calendar: cal), .lunch)
        XCTAssertEqual(AutoCapture.mealType(at: at(16), calendar: cal), .snack)
        XCTAssertEqual(AutoCapture.mealType(at: at(19), calendar: cal), .dinner)
        XCTAssertEqual(AutoCapture.mealType(at: at(23), calendar: cal), .snack)
    }

    func testSavedMessage() {
        let m = meal([FoodItem(name: "Nudeln, gekocht", grams: 250, per100g: per100)])
        XCTAssertEqual(AutoCapture.savedMessage(for: m), "Mittagessen: Nudeln · ca. 250 g · 380 kcal")
    }

    // MARK: EXIF-Zeit

    func testParsesExifWithOffset() {
        let d = PhotoTimestamp.parse("2026:12:07 12:30:05", offset: "+01:00")
        XCTAssertEqual(d, ISO8601DateFormatter().date(from: "2026-12-07T11:30:05Z"))
    }

    func testParsesExifInGivenTimeZone() {
        let d = PhotoTimestamp.parse("2026:07:01 08:00:00", timeZone: TimeZone(secondsFromGMT: 7200)!)
        XCTAssertEqual(d, ISO8601DateFormatter().date(from: "2026-07-01T06:00:00Z"))
    }

    func testRejectsBrokenExif() {
        XCTAssertNil(PhotoTimestamp.parse(nil))
        XCTAssertNil(PhotoTimestamp.parse(""))
        XCTAssertNil(PhotoTimestamp.parse("gestern mittag"))
        // Unsinniger Versatz: Zeitzone des Geräts statt Absturz.
        XCTAssertNotNil(PhotoTimestamp.parse("2026:12:07 12:30:05", offset: "+99:00"))
        XCTAssertNil(PhotoTimestamp.timeZoneFromOffset("0100"))
    }

    // MARK: Persönliche Portionen

    func testPortionMemoryUsesConfirmedItemsMedian() {
        func day(_ n: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + n * 86400) }
        func pasta(_ g: Double, _ c: Confidence = .high) -> FoodItem {
            FoodItem(name: "Nudeln, gekocht", grams: g, per100g: per100, confidence: c)
        }
        let meals = [
            meal([pasta(300)], date: day(1)),
            meal([pasta(320)], date: day(2)),
            meal([pasta(280)], date: day(3)),
            meal([pasta(900, .low)], date: day(4)),   // unbestätigt: zählt nicht
        ]
        let memory = PortionMemory.typicalGrams(from: meals)
        XCTAssertEqual(memory[PortionMemory.key("NUDELN, gekocht")], 300)
        XCTAssertEqual(memory.count, 1)
    }

    func testPortionMemoryPrefersRecentEntries() {
        func day(_ n: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + n * 86400) }
        let old = (0..<5).map { meal([FoodItem(name: "Apfel", grams: 100, per100g: per100)], date: day(Double($0))) }
        let recent = (10..<13).map { meal([FoodItem(name: "Apfel", grams: 200, per100g: per100)], date: day(Double($0))) }
        let memory = PortionMemory.typicalGrams(from: old + recent, recent: 3)
        XCTAssertEqual(memory["apfel"], 200)
    }

    func testOfflineEstimateUsesPersonalPortion() {
        let personal = [PortionMemory.key("Nudeln, gekocht"): 320.0]
        let r = OfflineEstimator.estimate(labels: [.init("spaghetti", 0.7)], typicalPortions: personal)
        XCTAssertEqual(r.items.first?.grams, 320)
        XCTAssertEqual(r.items.first?.gramsMin, 240)
        XCTAssertEqual(r.items.first?.gramsMax, 400)
        XCTAssertTrue(r.usesPersonalPortions)

        let standard = OfflineEstimator.estimate(labels: [.init("spaghetti", 0.7)])
        XCTAssertEqual(standard.items.first?.grams, 250)
        XCTAssertFalse(standard.usesPersonalPortions)
    }

    func testPromptAsksForWeightReasoning() {
        XCTAssertTrue(ClaudeFoodRequest.systemPrompt.contains("26–28 cm"))
        XCTAssertTrue(ClaudeFoodRequest.systemPrompt.contains("Zählbares zählen"))
    }
}
