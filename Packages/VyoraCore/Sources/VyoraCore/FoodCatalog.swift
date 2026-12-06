import Foundation

/// Kleine eingebaute Liste häufiger Lebensmittel (Richtwerte je 100 g, gerundet nach üblichen
/// Nährwerttabellen). Für schnelles Nachtragen ohne Foto und ohne Internet.
public struct CatalogFood: Equatable, Identifiable, Sendable {
    public var id: String { name }
    public var name: String
    public var emoji: String
    public var per100g: Per100g
    /// Übliche Portion in Gramm.
    public var portion: Double
    public var portionLabel: String

    public func item(grams: Double? = nil) -> FoodItem {
        FoodItem(name: name, grams: grams ?? portion, per100g: per100g, confidence: .high, source: .database)
    }
}

public enum FoodCatalog {
    private static func f(_ name: String, _ emoji: String, _ kcal: Double, _ p: Double, _ c: Double, _ fat: Double,
                          _ fiber: Double, _ portion: Double, _ label: String) -> CatalogFood {
        CatalogFood(name: name, emoji: emoji, per100g: Per100g(kcal: kcal, protein: p, carbs: c, fat: fat, fiber: fiber),
                    portion: portion, portionLabel: label)
    }

    public static let all: [CatalogFood] = [
        f("Apfel", "🍎", 54, 0.3, 12, 0.4, 2.0, 150, "1 mittelgroß"),
        f("Banane", "🍌", 93, 1.1, 20, 0.2, 1.8, 120, "1 Stück ohne Schale"),
        f("Beeren, gemischt", "🫐", 45, 1.0, 7, 0.4, 4.5, 125, "1 Schale"),
        f("Orange", "🍊", 47, 0.9, 9, 0.2, 2.2, 160, "1 Stück"),
        f("Mandarine", "🍊", 50, 0.7, 10, 0.3, 1.9, 75, "1 Stück ohne Schale"),
        f("Kiwi", "🥝", 61, 1.1, 11, 0.6, 3.0, 75, "1 Stück"),
        f("Weintrauben", "🍇", 70, 0.7, 16, 0.3, 1.5, 125, "1 Schale"),
        f("Birne", "🍐", 55, 0.5, 12, 0.3, 3.3, 160, "1 Stück"),
        f("Mango", "🥭", 62, 0.6, 13, 0.4, 1.7, 150, "1 Portion"),
        f("Vollkornbrot", "🍞", 220, 7.5, 39, 1.5, 7.5, 50, "1 Scheibe"),
        f("Brötchen, Weizen", "🥖", 270, 9, 53, 1.5, 3.0, 55, "1 Stück"),
        f("Haferflocken", "🥣", 370, 13.5, 59, 7, 10, 50, "5 EL"),
        f("Müsli ohne Zucker", "🥣", 360, 10, 58, 7.5, 8.5, 60, "1 Portion"),
        f("Butter", "🧈", 740, 0.7, 0.6, 83, 0, 10, "1 Portion"),
        f("Gouda, 45 %", "🧀", 360, 25, 0, 29, 0, 30, "1 Scheibe"),
        f("Frischkäse", "🧀", 260, 6, 3, 25, 0, 30, "1 Portion"),
        f("Skyr natur", "🥛", 63, 11, 4, 0.2, 0, 150, "1 Becher"),
        f("Magerquark", "🥛", 68, 12, 4, 0.3, 0, 250, "1 Packung"),
        f("Joghurt, 3,5 %", "🥛", 66, 3.5, 4.5, 3.6, 0, 150, "1 Becher"),
        f("Milch, 1,5 %", "🥛", 47, 3.4, 4.9, 1.5, 0, 200, "1 Glas"),
        f("Ei, gekocht", "🥚", 150, 12.5, 0.6, 10.5, 0, 60, "1 Ei (M)"),
        f("Rührei", "🍳", 190, 11, 1.5, 15.5, 0, 120, "aus 2 Eiern"),
        f("Hähnchenbrust, gebraten", "🍗", 165, 31, 0, 4, 0, 150, "1 Stück"),
        f("Rinderhack, gebraten", "🥩", 260, 25, 0, 17, 0, 125, "1 Portion"),
        f("Lachs, gebraten", "🐟", 210, 22, 0, 13.5, 0, 125, "1 Filet"),
        f("Thunfisch im eigenen Saft", "🐟", 110, 25, 0, 1, 0, 130, "1 Dose"),
        f("Tofu natur", "🫘", 125, 13, 2, 7.5, 1.5, 100, "½ Packung"),
        f("Linsen, gekocht", "🫘", 115, 9, 17, 0.4, 8, 200, "1 Portion"),
        f("Kichererbsen, gekocht", "🫘", 135, 7.5, 19, 2.5, 7.5, 150, "1 Portion"),
        f("Nudeln, gekocht", "🍝", 150, 5.2, 30, 0.9, 1.8, 250, "1 Teller"),
        f("Vollkornnudeln, gekocht", "🍝", 140, 5.5, 26, 1.0, 4.5, 250, "1 Teller"),
        f("Reis, gekocht", "🍚", 130, 2.7, 28, 0.3, 0.4, 200, "1 Portion"),
        f("Kartoffeln, gekocht", "🥔", 72, 2, 15, 0.1, 1.8, 250, "3–4 Stück"),
        f("Pommes frites", "🍟", 290, 3.5, 36, 14.5, 3.5, 150, "1 Portion"),
        f("Salat mit Gemüse", "🥗", 20, 1.2, 2.5, 0.3, 1.8, 150, "1 Schale"),
        f("Gemüse, gedünstet", "🥦", 35, 2.5, 4.5, 0.4, 3.0, 200, "1 Portion"),
        f("Spinat", "🥬", 23, 2.9, 1.4, 0.4, 2.2, 100, "1 Portion"),
        f("Paprika, rot", "🫑", 30, 1.0, 5, 0.3, 3.6, 120, "1 Stück"),
        f("Gurke", "🥒", 15, 0.6, 2.2, 0.1, 0.5, 100, "½ Gurke"),
        f("Avocado", "🥑", 160, 2.0, 3.6, 15, 6.7, 70, "½ Stück"),
        f("Edamame", "🫛", 120, 11, 9, 5, 5, 80, "1 Schale"),
        f("Olivenöl", "🫒", 880, 0, 0, 100, 0, 10, "1 EL"),
        f("Salatdressing (Essig-Öl)", "🫗", 330, 0.3, 5, 34, 0, 30, "2 EL"),
        f("Pizza Margherita", "🍕", 240, 10, 30, 8.5, 2.0, 350, "1 Pizza"),
        f("Döner im Brot", "🥙", 215, 11, 21, 9.5, 1.5, 400, "1 Stück"),
        f("Currywurst mit Sauce", "🌭", 230, 10, 12, 16, 0.5, 200, "1 Portion"),
        f("Schnitzel, paniert", "🍖", 230, 20, 12, 11.5, 0.5, 150, "1 Stück"),
        f("Nüsse, gemischt", "🥜", 620, 18, 12, 54, 7.5, 30, "1 Handvoll"),
        f("Zartbitterschokolade 70 %", "🍫", 570, 8, 33, 42, 11, 20, "2 Rippen"),
        f("Croissant", "🥐", 400, 8, 45, 21, 2.5, 60, "1 Stück"),
        f("Apfelschorle", "🧃", 25, 0, 6, 0, 0, 330, "1 Glas"),
        f("Cappuccino", "☕️", 45, 2.5, 3.5, 2.3, 0, 200, "1 Tasse"),
        f("Bier", "🍺", 43, 0.5, 3.1, 0, 0, 500, "1 Halbe"),
        f("Wein, trocken", "🍷", 70, 0.1, 0.5, 0, 0, 200, "1 Glas"),
    ]

    /// Suche ohne Groß-/Kleinschreibung und Akzente ("bror" findet "Brötchen" nicht, "brot" schon).
    public static func search(_ query: String) -> [CatalogFood] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        let needle = q.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
        return all.filter {
            $0.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
                .contains(needle)
        }
    }
}
