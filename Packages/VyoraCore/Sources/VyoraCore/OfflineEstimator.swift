import Foundation

/// Grobe Schätzung ohne Internet: Die Bilderkennung des iPhones (Vision) liefert englische
/// Begriffe wie "pizza" oder "salad" mit einer Wahrscheinlichkeit. Diese werden hier
/// Lebensmitteln aus der eingebauten Liste mit üblicher Portion zugeordnet.
///
/// Absichtlich vorsichtig: weite Spanne (±40 %), Sicherheit höchstens "Portion geschätzt".
public enum OfflineEstimator {
    public struct Label: Equatable, Sendable {
        public var identifier: String
        public var confidence: Double

        public init(_ identifier: String, _ confidence: Double) {
            self.identifier = identifier
            self.confidence = confidence
        }
    }

    /// Schlüsselwort im erkannten Begriff → Name in `FoodCatalog`. Reihenfolge = Vorrang.
    static let keywords: [(String, String)] = [
        ("pizza", "Pizza Margherita"),
        ("cappuccino", "Cappuccino"), ("latte", "Cappuccino"), ("coffee", "Cappuccino"),
        ("beer", "Bier"), ("wine", "Wein, trocken"), ("juice", "Apfelschorle"),
        ("eggplant", "Gemüse, gedünstet"), ("pineapple", "Beeren, gemischt"),
        ("spaghetti", "Nudeln, gekocht"), ("pasta", "Nudeln, gekocht"), ("noodle", "Nudeln, gekocht"),
        ("lasagna", "Nudeln, gekocht"), ("macaroni", "Nudeln, gekocht"),
        ("rice", "Reis, gekocht"), ("risotto", "Reis, gekocht"), ("sushi", "Reis, gekocht"),
        ("french_fries", "Pommes frites"), ("fries", "Pommes frites"),
        ("potato", "Kartoffeln, gekocht"),
        ("kebab", "Döner im Brot"), ("gyro", "Döner im Brot"), ("burrito", "Döner im Brot"),
        ("hamburger", "Döner im Brot"), ("burger", "Döner im Brot"), ("sandwich", "Brötchen, Weizen"),
        ("hotdog", "Currywurst mit Sauce"), ("hot_dog", "Currywurst mit Sauce"), ("sausage", "Currywurst mit Sauce"),
        ("schnitzel", "Schnitzel, paniert"), ("cutlet", "Schnitzel, paniert"),
        ("steak", "Rinderhack, gebraten"), ("beef", "Rinderhack, gebraten"), ("meat", "Rinderhack, gebraten"),
        ("chicken", "Hähnchenbrust, gebraten"), ("poultry", "Hähnchenbrust, gebraten"),
        ("salmon", "Lachs, gebraten"), ("fish", "Lachs, gebraten"), ("seafood", "Lachs, gebraten"),
        ("tuna", "Thunfisch im eigenen Saft"),
        ("tofu", "Tofu natur"),
        ("lentil", "Linsen, gekocht"), ("bean", "Kichererbsen, gekocht"), ("hummus", "Kichererbsen, gekocht"),
        ("chickpea", "Kichererbsen, gekocht"), ("curry", "Linsen, gekocht"),
        ("scrambled", "Rührei"), ("omelet", "Rührei"), ("egg", "Ei, gekocht"),
        ("salad", "Salat mit Gemüse"), ("lettuce", "Salat mit Gemüse"),
        ("broccoli", "Gemüse, gedünstet"), ("vegetable", "Gemüse, gedünstet"), ("carrot", "Gemüse, gedünstet"),
        ("croissant", "Croissant"), ("pastry", "Croissant"),
        ("bread", "Vollkornbrot"), ("toast", "Vollkornbrot"), ("bagel", "Brötchen, Weizen"), ("pretzel", "Brötchen, Weizen"),
        ("oatmeal", "Haferflocken"), ("porridge", "Haferflocken"), ("cereal", "Müsli ohne Zucker"), ("granola", "Müsli ohne Zucker"),
        ("yogurt", "Joghurt, 3,5 %"), ("cheese", "Gouda, 45 %"),
        ("tangerine", "Mandarine"), ("mandarin", "Mandarine"), ("clementine", "Mandarine"), ("satsuma", "Mandarine"),
        ("grapefruit", "Orange"), ("grape", "Weintrauben"), ("kiwi", "Kiwi"), ("pear", "Birne"), ("mango", "Mango"),
        ("banana", "Banane"), ("apple", "Apfel"), ("orange", "Orange"), ("citrus", "Orange"),
        ("berry", "Beeren, gemischt"), ("strawberr", "Beeren, gemischt"), ("blueberr", "Beeren, gemischt"),
        ("nut", "Nüsse, gemischt"), ("almond", "Nüsse, gemischt"),
        ("chocolate", "Zartbitterschokolade 70 %"),
        ("milk", "Milch, 1,5 %"),
    ]

    /// Begriffe, die auf Essen hindeuten, aber kein Lebensmittel bestimmen.
    static let genericFood = ["food", "meal", "dish", "dining", "plate", "bowl", "lunch", "dinner", "breakfast", "snack"]

    /// Tierische Lebensmittel, die Vision bei Obst gern verwechselt (z. B. Mandarinenspalten → Lachs).
    static let animalFoods: Set<String> = [
        "Lachs, gebraten", "Thunfisch im eigenen Saft", "Rinderhack, gebraten", "Hähnchenbrust, gebraten",
        "Schnitzel, paniert", "Currywurst mit Sauce", "Döner im Brot", "Reis, gekocht",
    ]

    /// Obst aus der Liste, als Auswahl, wenn das Foto nach Obst aussieht.
    static let fruits = ["Mandarine", "Orange", "Apfel", "Banane", "Beeren, gemischt", "Weintrauben", "Kiwi", "Birne", "Mango"]

    public struct Result: Equatable, Sendable {
        public var title: String
        public var items: [FoodItem]
        /// Vision hat Essen erkannt, aber nichts Bestimmtes.
        public var looksLikeFood: Bool
        /// Weitere mögliche Lebensmittel zum schnellen Korrigieren („Stattdessen: …“).
        public var alternatives: [CatalogFood] = []
        /// Mindestens eine Menge stammt aus den bisherigen Mahlzeiten der Person.
        public var usesPersonalPortions = false
    }

    /// Passt ein Schlüsselwort zum Vision-Begriff? Nur am Wortanfang, damit z. B. "donut" nicht "nut" ist.
    static func matches(_ identifier: String, _ keyword: String) -> Bool {
        identifier.lowercased()
            .split(whereSeparator: { $0 == "_" || $0 == " " || $0 == "-" })
            .contains { $0.hasPrefix(keyword) }
    }

    static func catalogFood(for identifier: String) -> CatalogFood? {
        guard let match = keywords.first(where: { matches(identifier, $0.0) }) else { return nil }
        return FoodCatalog.all.first { $0.name == match.1 }
    }

    /// - Parameters:
    ///   - minConfidence: schwächere Treffer werden ignoriert.
    ///   - typicalPortions: persönliche Mengen aus `PortionMemory` (Schlüssel = `PortionMemory.key`).
    ///     Gibt es eine, ersetzt sie die Standardportion, und die Spanne wird enger (±25 %).
    public static func estimate(labels: [Label], minConfidence: Double = 0.15, maxItems: Int = 3,
                                typicalPortions: [String: Double] = [:]) -> Result {
        let sorted = labels.sorted { $0.confidence > $1.confidence }
        // Sieht das Foto nach Obst aus, sind Fisch und Fleisch fast immer Verwechslungen.
        let looksLikeFruit = sorted.contains { $0.confidence >= 0.2 && matches($0.identifier, "fruit") }
            || sorted.prefix(3).contains { label in label.confidence >= minConfidence && fruits.contains(catalogFood(for: label.identifier)?.name ?? "") }
        func allowed(_ food: CatalogFood) -> Bool { !(looksLikeFruit && animalFoods.contains(food.name)) }

        var picked: [CatalogFood] = []
        var alternatives: [CatalogFood] = []
        for label in sorted where label.confidence >= 0.05 {
            guard let food = catalogFood(for: label.identifier), allowed(food),
                  !picked.contains(food), !alternatives.contains(food) else { continue }
            if label.confidence >= minConfidence && picked.count < maxItems {
                picked.append(food)
            } else {
                alternatives.append(food)
            }
        }
        if looksLikeFruit {
            for name in fruits {
                guard let food = FoodCatalog.all.first(where: { $0.name == name }),
                      !picked.contains(food), !alternatives.contains(food) else { continue }
                alternatives.append(food)
            }
        }
        let items = picked.enumerated().map { index, food in
            let personal = typicalPortions[PortionMemory.key(food.name)]
            let grams = personal ?? food.portion
            let spread = personal == nil ? 0.4 : 0.25
            return FoodItem(name: food.name, grams: grams,
                     gramsMin: (grams * (1 - spread)).rounded(), gramsMax: (grams * (1 + spread)).rounded(),
                     per100g: food.per100g,
                     // Der stärkste Treffer gilt als "Portion geschätzt", alle weiteren als "Bitte prüfen".
                     confidence: index == 0 ? .medium : .low, source: .onDevice)
        }
        let looksLikeFood = !items.isEmpty || looksLikeFruit
            || sorted.contains { l in l.confidence >= minConfidence && genericFood.contains { matches(l.identifier, $0) } }
        let title = picked.first.map { $0.name.components(separatedBy: ",").first ?? $0.name } ?? "Mahlzeit"
        let personal = picked.contains { typicalPortions[PortionMemory.key($0.name)] != nil }
        return Result(title: title, items: items, looksLikeFood: looksLikeFood, alternatives: Array(alternatives.prefix(8)),
                      usesPersonalPortions: personal)
    }
}
