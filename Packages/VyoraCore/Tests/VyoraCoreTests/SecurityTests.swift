import XCTest
@testable import VyoraCore

/// Eingabe- und Antwortprüfung (Schutz vor unsinnigen oder manipulierten Daten).
final class SecurityTests: XCTestCase {
    func testAPIKeyPlausibility() {
        XCTAssertTrue(ClaudeFoodRequest.isPlausibleAPIKey("sk-ant-api03-" + String(repeating: "aB3_-", count: 10)))
        XCTAssertFalse(ClaudeFoodRequest.isPlausibleAPIKey(""))
        XCTAssertFalse(ClaudeFoodRequest.isPlausibleAPIKey("sk-ant-kurz"))
        XCTAssertFalse(ClaudeFoodRequest.isPlausibleAPIKey("hallo das ist kein schluessel sk-ant-12345678"))
        XCTAssertFalse(ClaudeFoodRequest.isPlausibleAPIKey("sk-ant-api03-abc def ghi jkl mno pqr"))
        XCTAssertFalse(ClaudeFoodRequest.isPlausibleAPIKey("sk-ant-api03-abcdefghijkl\nmnopqrstuv"))
        XCTAssertFalse(ClaudeFoodRequest.isPlausibleAPIKey("sk-ant-" + String(repeating: "a", count: 400)))
    }

    func testTrustedResponseOnlyFromAnthropicOverHTTPS() {
        XCTAssertTrue(ClaudeFoodRequest.isTrustedResponse(url: URL(string: "https://api.anthropic.com/v1/messages")))
        XCTAssertFalse(ClaudeFoodRequest.isTrustedResponse(url: URL(string: "http://api.anthropic.com/v1/messages")))
        XCTAssertFalse(ClaudeFoodRequest.isTrustedResponse(url: URL(string: "https://api.anthropic.com.evil.example/v1")))
        XCTAssertFalse(ClaudeFoodRequest.isTrustedResponse(url: URL(string: "https://evil.example/v1/messages")))
        XCTAssertFalse(ClaudeFoodRequest.isTrustedResponse(url: nil))
    }

    func testHintIsCappedAndFlattened() throws {
        let long = String(repeating: "x", count: 5000)
        let data = try ClaudeFoodRequest.body(jpegBase64: "QUJD", hint: "Zeile1\n\u{0007}Zeile2 " + long)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages.first?["content"] as? [[String: Any]])
        let text = try XCTUnwrap(content.last?["text"] as? String)
        XCTAssertTrue(text.contains("Zeile1 Zeile2"))
        XCTAssertFalse(text.contains("\n"))
        XCTAssertLessThan(text.count, ClaudeFoodRequest.maxHintLength + 60)
    }

    func testBlankHintIsLeftOut() throws {
        let data = try ClaudeFoodRequest.body(jpegBase64: "QUJD", hint: " \n\t ")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages.first?["content"] as? [[String: Any]])
        XCTAssertEqual(content.last?["text"] as? String, "Analysiere diese Mahlzeit.")
    }

    func testAnalysisIsSanitized() throws {
        let item = """
        {"name":"\(String(repeating: "N", count: 500))\\nX","grams":-5,"grams_min":-10,"grams_max":1e9,
         "kcal_per_100g":99999,"protein_per_100g":-1,"carbs_per_100g":50,"fat_per_100g":5,
         "fiber_per_100g":1,"confidence":"low"}
        """
        let option = """
        {"label":"Opt","kcal_delta":-999999,"protein_delta":5,"carbs_delta":0,"fat_delta":1e12}
        """
        let json = """
        {"is_food":true,"title":"T\\u0000itel","note":"ok","question_text":"Frage?",
         "items":[\(Array(repeating: item, count: 30).joined(separator: ","))],
         "question_options":[\(Array(repeating: option, count: 10).joined(separator: ","))]}
        """
        let a = try FoodAnalysis.decode(Data(json.utf8))
        XCTAssertEqual(a.items.count, FoodAnalysis.maxItems)
        XCTAssertEqual(a.questionOptions.count, FoodAnalysis.maxOptions)
        XCTAssertLessThanOrEqual(a.items[0].name.count, 80)
        XCTAssertFalse(a.items[0].name.contains("\n"))
        XCTAssertEqual(a.title, "T itel")
        XCTAssertEqual(a.questionOptions[0].kcalDelta, -2000)
        XCTAssertEqual(a.questionOptions[0].fatDelta, 200)

        let meal = a.makeMeal(date: Date(), type: .lunch, photoFile: nil)
        XCTAssertEqual(meal.items[0].grams, 0)
        XCTAssertEqual(meal.items[0].gramsMax, 3000)
        XCTAssertEqual(meal.items[0].per100g.kcal, 900)
        XCTAssertEqual(meal.items[0].per100g.protein, 0)
    }

    func testAdjustmentItemIsClamped() {
        let item = FoodAnalysis.adjustmentItem(for: .init(label: "Viel Öl", kcalDelta: .infinity,
                                                          proteinDelta: 0, carbsDelta: 0, fatDelta: .nan))
        XCTAssertEqual(item.per100g.kcal, -2000)
        XCTAssertEqual(item.per100g.fat, -200)
    }

    func testAPIErrorMessageIsShortened() {
        let body = try! JSONSerialization.data(withJSONObject: ["error": ["message": String(repeating: "m", count: 2000)]])
        XCTAssertThrowsError(try ClaudeFoodRequest.parse(status: 400, data: body)) { error in
            XCTAssertLessThan(error.localizedDescription.count, 260)
        }
    }
}
