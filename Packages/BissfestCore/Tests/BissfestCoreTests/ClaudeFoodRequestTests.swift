import XCTest
@testable import BissfestCore

final class ClaudeFoodRequestTests: XCTestCase {
    func testBodyContainsImageSchemaAndHint() throws {
        let data = try ClaudeFoodRequest.body(jpegBase64: "QUJD", hint: "ohne Parmesan")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["model"] as? String, "claude-opus-5-5")
        XCTAssertEqual(json["fallbacks"] as? String, "default")
        let config = try XCTUnwrap(json["output_config"] as? [String: Any])
        let format = try XCTUnwrap(config["format"] as? [String: Any])
        XCTAssertEqual(format["type"] as? String, "json_schema")
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages.first?["content"] as? [[String: Any]])
        XCTAssertEqual(content.first?["type"] as? String, "image")
        XCTAssertTrue((content.last?["text"] as? String)?.contains("ohne Parmesan") ?? false)
    }

    func testHeaders() {
        let h = ClaudeFoodRequest.headers(apiKey: "k")
        XCTAssertEqual(h["x-api-key"], "k")
        XCTAssertEqual(h["anthropic-beta"], "server-side-fallback-2026-07-01")
    }

    let sample = """
    {"is_food":true,"title":"Spaghetti Bolognese","note":"Parmesan angenommen.",
     "items":[
      {"name":"Spaghetti, gekocht","grams":250,"grams_min":200,"grams_max":300,"kcal_per_100g":150,
       "protein_per_100g":5.2,"carbs_per_100g":30,"fat_per_100g":0.9,"fiber_per_100g":1.8,"confidence":"high"},
      {"name":"Bolognese-Sauce","grams":150,"grams_min":110,"grams_max":200,"kcal_per_100g":120,
       "protein_per_100g":8,"carbs_per_100g":5,"fat_per_100g":7.5,"fiber_per_100g":1.2,"confidence":"medium"}],
     "question_text":"Mit Parmesan?",
     "question_options":[{"label":"Ja, ordentlich","kcal_delta":80,"protein_delta":7,"carbs_delta":0,"fat_delta":6},
                         {"label":"Nein","kcal_delta":0,"protein_delta":0,"carbs_delta":0,"fat_delta":0}]}
    """

    func testParseSuccess() throws {
        let response: [String: Any] = [
            "type": "message", "stop_reason": "end_turn",
            "content": [["type": "thinking", "thinking": ""], ["type": "text", "text": sample]],
        ]
        let data = try JSONSerialization.data(withJSONObject: response)
        let analysis = try ClaudeFoodRequest.parse(status: 200, data: data)
        XCTAssertEqual(analysis.items.count, 2)
        XCTAssertEqual(analysis.questionOptions.first?.kcalDelta, 80)

        let meal = analysis.makeMeal(date: Date(), type: .dinner, photoFile: nil)
        XCTAssertEqual(meal.title, "Spaghetti Bolognese")
        XCTAssertEqual(meal.nutrients.kcal, 375 + 180, accuracy: 0.01)
        XCTAssertEqual(meal.confidence, .medium)
        XCTAssertEqual(meal.note, "Parmesan angenommen.")

        let extra = FoodAnalysis.adjustmentItem(for: analysis.questionOptions[0])
        XCTAssertEqual(extra.nutrients.kcal, 80, accuracy: 0.01)
    }

    func testParseClampsNonsense() throws {
        let a = FoodAnalysis(isFood: true, title: "X", items: [
            .init(name: "Y", grams: -5, gramsMin: -10, gramsMax: 99999, kcalPer100g: 5000, proteinPer100g: 1,
                  carbsPer100g: 1, fatPer100g: 1, fiberPer100g: 1, confidence: .low),
        ], note: "", questionText: "", questionOptions: [])
        let meal = a.makeMeal(date: Date(), type: .snack, photoFile: nil)
        XCTAssertEqual(meal.items[0].grams, 0)
        XCTAssertEqual(meal.items[0].gramsMax, 3000)
        XCTAssertEqual(meal.items[0].per100g.kcal, 900)
        XCTAssertNil(meal.note)
    }

    func testParseErrors() throws {
        let err = try JSONSerialization.data(withJSONObject: ["error": ["message": "invalid x-api-key"]])
        XCTAssertThrowsError(try ClaudeFoodRequest.parse(status: 401, data: err)) {
            XCTAssertEqual($0 as? ClaudeFoodRequest.ParseError, .api(status: 401, message: "invalid x-api-key"))
        }
        let refusal = try JSONSerialization.data(withJSONObject: ["stop_reason": "refusal", "content": []])
        XCTAssertThrowsError(try ClaudeFoodRequest.parse(status: 200, data: refusal)) {
            XCTAssertEqual($0 as? ClaudeFoodRequest.ParseError, .refused)
        }
    }
}
