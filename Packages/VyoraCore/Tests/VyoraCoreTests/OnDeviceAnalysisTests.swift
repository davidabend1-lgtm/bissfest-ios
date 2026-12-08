import XCTest
@testable import VyoraCore

final class FoodMatcherTests: XCTestCase {
    func testAllRulesPointToCatalog() {
        for (keyword, name) in FoodMatcher.rules {
            XCTAssertNotNil(FoodCatalog.all.first { $0.name == name }, "\(keyword) → \(name)")
        }
    }

    func testGermanNames() {
        let cases: [(String, String)] = [
            ("Spaghetti Bolognese", "Spaghetti Bolognese"),
            ("Spaghetti mit Bolognese-Sauce", "Spaghetti Bolognese"),
            ("Vollkornnudeln", "Vollkornnudeln, gekocht"),
            ("Penne", "Nudeln, gekocht"),
            ("Rinderhack", "Rinderhack, gebraten"),
            ("2 Spiegeleier", "Spiegelei"),
            ("Eier", "Ei, gekocht"),
            ("Basmatireis", "Reis, gekocht"),
            ("Salzkartoffeln", "Kartoffeln, gekocht"),
            ("Kartoffelsalat", "Kartoffelsalat"),
            ("Gemischter Salat", "Salat mit Gemüse"),
            ("Apfelkuchen", "Kuchen"),
            ("Heidelbeeren", "Beeren, gemischt"),
            ("Erdbeeren", "Erdbeeren"),
            ("Lachs, gebraten", "Lachs, gebraten"),
            ("Gegrilltes Hähnchen", "Hähnchenbrust, gebraten"),
            ("Brötchen", "Brötchen, Weizen"),
            ("Käse", "Gouda, 45 %"),
            ("Frischkäse", "Frischkäse"),
            ("Olivenöl", "Olivenöl"),
            ("Öl", "Olivenöl"),
            ("Haselnüsse", "Nüsse, gemischt"),
            ("Weißbier", "Bier"),
            ("Vanilleeis", "Eis"),
            ("grilled chicken", "Hähnchenbrust, gebraten"),
            // Erweiterung Dezember 2026
            ("Klöße", "Kartoffelknödel"),
            ("Käsekuchen", "Käsekuchen"),
            ("Lebkuchen", "Lebkuchen"),
            ("Glühwein", "Glühwein"),
            ("Saure Sahne", "Schmand"),
            ("Erdbeeren mit Sahne", "Erdbeeren"),
            ("Gebratene Nudeln mit Huhn", "Gebratene Nudeln"),
            ("Poke Bowl", "Bowl mit Reis und Gemüse"),
            ("Granatapfelkerne", "Granatapfel"),
            ("Milchreis", "Milchreis"),
            ("Wassermelone", "Wassermelone"),
            ("Mineralwasser", "Mineralwasser"),
            ("Süßkartoffel", "Süßkartoffel, gebacken"),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(FoodMatcher.match(input)?.name, expected, input)
        }
    }

    func testNoFalseFriends() {
        // "Reis" ist kein Eis, "Brei" kein Ei, "gebraten" kein Braten.
        XCTAssertEqual(FoodMatcher.match("Reis")?.name, "Reis, gekocht")
        XCTAssertNotEqual(FoodMatcher.match("Milchreis")?.name, "Eis")
        XCTAssertEqual(FoodMatcher.match("Haferbrei")?.name, "Haferflocken")
        XCTAssertEqual(FoodMatcher.match("Zucchini, gebraten")?.name, "Gemüse, gedünstet")
        XCTAssertNil(FoodMatcher.match("Tisch"))
        XCTAssertNil(FoodMatcher.match(""))
    }
}

final class OnDeviceAnalysisTests: XCTestCase {
    typealias Item = OnDeviceAnalysis.Report.Item

    func testUsesCatalogValuesForKnownFoods() {
        // Das Modell liegt bei den Nudeln daneben: die Liste gewinnt.
        let report = OnDeviceAnalysis.Report(isFood: true, title: "Spaghetti mit Tomatensauce", items: [
            Item(name: "Spaghetti", grams: 240, kcalPer100g: 350, proteinPer100g: 12, carbsPer100g: 70, fatPer100g: 1.5),
            Item(name: "Tomatensauce", grams: 120, kcalPer100g: 60, proteinPer100g: 1.5, carbsPer100g: 8, fatPer100g: 2.5),
        ])
        let a = OnDeviceAnalysis.build(report)
        XCTAssertTrue(a.isFood)
        XCTAssertEqual(a.title, "Spaghetti mit Tomatensauce")
        XCTAssertEqual(a.items.count, 2)
        XCTAssertEqual(a.items[0].kcalPer100g, 150)
        XCTAssertEqual(a.items[0].confidence, .medium)
        XCTAssertEqual(a.items[0].grams, 240)
        XCTAssertEqual(a.items[0].gramsMin, 168)
        XCTAssertEqual(a.items[0].gramsMax, 312)
        // Unbekannt: Werte des Modells, aber "Bitte prüfen" und weite Spanne.
        XCTAssertEqual(a.items[1].kcalPer100g, 60)
        XCTAssertEqual(a.items[1].confidence, .low)
        XCTAssertEqual(a.items[1].gramsMax, 168)
        XCTAssertTrue(a.note.contains("ohne Internet"))
        XCTAssertTrue(a.questionText.isEmpty)
    }

    func testImplausibleValuesAreFixed() {
        let report = OnDeviceAnalysis.Report(isFood: true, title: "", items: [
            // Energie passt nicht zu den Makros, Makros über 100 g.
            Item(name: "Unbekannte Sauce", grams: 5000, kcalPer100g: 20, proteinPer100g: 50, carbsPer100g: 60, fatPer100g: 40),
            Item(name: "Pizza", grams: 9000, kcalPer100g: 0, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 0),
            Item(name: "Pizza", grams: 100, kcalPer100g: 0, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 0),
            Item(name: "  ", grams: 100, kcalPer100g: 0, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 0),
            Item(name: "Nichts", grams: .nan, kcalPer100g: 0, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 0),
        ])
        let a = OnDeviceAnalysis.build(report)
        XCTAssertEqual(a.items.map(\.name), ["Unbekannte Sauce", "Pizza"])
        let sauce = a.items[0]
        XCTAssertEqual(sauce.grams, 1500)
        XCTAssertLessThanOrEqual(sauce.proteinPer100g + sauce.carbsPer100g + sauce.fatPer100g, 100.5)
        let macros = sauce.proteinPer100g * 4 + sauce.carbsPer100g * 4 + sauce.fatPer100g * 9
        XCTAssertEqual(sauce.kcalPer100g, macros, accuracy: 3)
        // Pizza: höchstens 4 Portionen.
        XCTAssertEqual(a.items[1].grams, 1400)
        XCTAssertEqual(a.title, "Unbekannte Sauce")
    }

    func testPersonalPortionIsBlendedIn() {
        let report = OnDeviceAnalysis.Report(isFood: true, title: "Müsli", items: [
            Item(name: "Haferflocken", grams: 80, kcalPer100g: 370, proteinPer100g: 13, carbsPer100g: 59, fatPer100g: 7),
        ])
        let a = OnDeviceAnalysis.build(report, typicalPortions: [PortionMemory.key("Haferflocken"): 40])
        XCTAssertEqual(a.items[0].grams, 60)
        XCTAssertEqual(a.items[0].gramsMin, 45)
        XCTAssertEqual(a.items[0].gramsMax, 75)
    }

    func testNotFoodAndEmpty() {
        let none = OnDeviceAnalysis.build(.init(isFood: false, title: "Hund", items: []))
        XCTAssertFalse(none.isFood)
        let empty = OnDeviceAnalysis.build(.init(isFood: true, title: "Teller", items: []))
        XCTAssertFalse(empty.isFood)
    }

    func testMealIsSavedAutomaticallyAsOnDevice() {
        let report = OnDeviceAnalysis.Report(isFood: true, title: "Apfel", items: [
            Item(name: "Apfel", grams: 160, kcalPer100g: 52, proteinPer100g: 0.3, carbsPer100g: 12, fatPer100g: 0.2),
        ])
        let meal = OnDeviceAnalysis.build(report).makeMeal(date: Date(), type: .snack, photoFile: nil, source: .onDevice)
        XCTAssertEqual(meal.items.first?.source, .onDevice)
        XCTAssertEqual(AutoCapture.decide(meal), .save)
    }

    func testPromptContainsVisionHintsAndPersonHint() {
        let p = OnDeviceAnalysis.prompt(visionLabels: [.init("fried_rice", 0.6), .init("plate", 0.05)], hint: "mit Ei\n")
        XCTAssertTrue(p.contains("fried rice"))
        XCTAssertFalse(p.contains("plate"))
        XCTAssertTrue(p.contains("mit Ei"))
    }
}
