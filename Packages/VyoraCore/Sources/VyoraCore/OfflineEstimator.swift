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
        ("banana", "Banane"), ("apple", "Apfel"), ("orange", "Orange"), ("citrus", "Orange"),
        ("berry", "Beeren, gemischt"), ("strawberr", "Beeren, gemischt"), ("blueberr", "Beeren, gemischt"),
        ("nut", "Nüsse, gemischt"), ("almond", "Nüsse, gemischt"),
        ("chocolate", "Zartbitterschokolade 70 %"),
        ("milk", "Milch, 1,5 %"),
    ]

    /// Begriffe, die auf Essen hindeuten, aber kein Lebensmittel bestimmen.
    static let genericFood = ["food", "meal", "dish", "dining", "plate", "bowl", "lunch", "dinner", "breakfast", "snack"]

    public struct Result: Equatable, Sendable {
        public var title: String
        public var items: [FoodItem]
        /// Vision hat Essen erkannt, aber nichts Bestimmtes.
        public var looksLikeFood: Bool
    }

    /// - Parameter minConfidence: schwächere Treffer werden ignoriert.
    public static func estimate(labels: [Label], minConfidence: Double = 0.15, maxItems: Int = 3) -> Result {
        var picked: [CatalogFood] = []
        let sorted = labels.filter { $0.confidence >= minConfidence }.sorted { $0.confidence > $1.confidence }
        for label in sorted {
            let id = label.identifier.lowercased()
            guard let match = keywords.first(where: { id.contains($0.0) }),
                  let food = FoodCatalog.all.first(where: { $0.name == match.1 }),
                  !picked.contains(food) else { continue }
            picked.append(food)
            if picked.count == maxItems { break }
        }
        let items = picked.enumerated().map { index, food in
            FoodItem(name: food.name, grams: food.portion,
                     gramsMin: (food.portion * 0.6).rounded(), gramsMax: (food.portion * 1.4).rounded(),
                     per100g: food.per100g,
                     // Der stärkste Treffer gilt als "Portion geschätzt", alle weiteren als "Bitte prüfen".
                     confidence: index == 0 ? .medium : .low, source: .onDevice)
        }
        let looksLikeFood = !items.isEmpty || sorted.contains { l in genericFood.contains { l.identifier.lowercased().contains($0) } }
        let title = picked.first.map { $0.name.components(separatedBy: ",").first ?? $0.name } ?? "Mahlzeit"
        return Result(title: title, items: items, looksLikeFood: looksLikeFood)
    }
}
