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
        // Erweiterung für die Erkennung ohne Internet: häufige Gerichte und Zutaten.
        f("Spaghetti Bolognese", "🍝", 150, 7.5, 18, 5, 1.5, 400, "1 Teller"),
        f("Nudeln mit Tomatensauce", "🍝", 120, 4, 22, 2, 2.0, 400, "1 Teller"),
        f("Lasagne", "🍝", 165, 8.5, 14, 8.5, 1.2, 350, "1 Stück"),
        f("Käsespätzle", "🧀", 230, 10, 24, 10.5, 1.2, 350, "1 Teller"),
        f("Risotto", "🍚", 140, 3.5, 20, 5, 0.8, 300, "1 Teller"),
        f("Gebratener Reis", "🍚", 175, 5, 25, 6, 1.0, 300, "1 Teller"),
        f("Sushi", "🍣", 145, 5.5, 26, 1.8, 0.6, 200, "8 Stück"),
        f("Curry mit Reis", "🍛", 150, 6, 20, 5, 1.5, 400, "1 Teller"),
        f("Chili con Carne", "🌶️", 115, 8, 9, 5, 3.5, 350, "1 Teller"),
        f("Eintopf", "🍲", 75, 4, 8, 2.5, 2.0, 400, "1 Teller"),
        f("Suppe", "🍲", 45, 1.5, 5.5, 2, 1.0, 300, "1 Teller"),
        f("Kartoffelsalat", "🥔", 140, 2, 14, 8.5, 1.5, 200, "1 Portion"),
        f("Bratkartoffeln", "🥔", 150, 2.5, 19, 7, 2.0, 250, "1 Portion"),
        f("Kartoffelpüree", "🥔", 95, 2, 13, 4, 1.2, 250, "1 Portion"),
        f("Hamburger", "🍔", 250, 13, 24, 11, 1.5, 230, "1 Stück"),
        f("Pizza Salami", "🍕", 270, 11, 29, 12, 2.0, 380, "1 Pizza"),
        f("Belegtes Brötchen", "🥪", 250, 11, 30, 9, 2.0, 120, "1 Stück"),
        f("Wrap", "🌯", 200, 9, 22, 8, 2.0, 250, "1 Stück"),
        f("Bratwurst", "🌭", 300, 13, 1, 27, 0, 120, "1 Stück"),
        f("Frikadelle", "🍖", 240, 16, 8, 16, 0.5, 100, "1 Stück"),
        f("Schweinebraten", "🍖", 200, 26, 0, 10.5, 0, 150, "2 Scheiben"),
        f("Hähnchenschenkel", "🍗", 220, 23, 0, 14, 0, 150, "1 Stück"),
        f("Chicken Nuggets", "🍗", 270, 15, 16, 16, 1.0, 120, "6 Stück"),
        f("Fischstäbchen", "🐟", 200, 12, 18, 9, 0.8, 120, "4 Stück"),
        f("Garnelen", "🦐", 100, 21, 0.5, 1.5, 0, 100, "1 Portion"),
        f("Schinken", "🥓", 120, 20, 1, 4, 0, 30, "2 Scheiben"),
        f("Salami", "🍖", 380, 21, 0.5, 33, 0, 25, "4 Scheiben"),
        f("Speck, gebraten", "🥓", 480, 30, 1, 40, 0, 30, "3 Scheiben"),
        f("Spiegelei", "🍳", 200, 13, 0.5, 16, 0, 60, "1 Ei"),
        f("Mozzarella", "🧀", 250, 18, 1, 19, 0, 60, "½ Kugel"),
        f("Feta", "🧀", 265, 16, 0.5, 22, 0, 50, "1 Portion"),
        f("Pfannkuchen", "🥞", 220, 7, 28, 9, 1.0, 120, "1 Stück"),
        f("Waffel", "🧇", 310, 6.5, 38, 15, 1.2, 70, "1 Stück"),
        f("Toastbrot", "🍞", 260, 8, 48, 3.5, 3.0, 30, "1 Scheibe"),
        f("Brezel", "🥨", 270, 8, 55, 1.5, 2.5, 80, "1 Stück"),
        f("Marmelade", "🍓", 250, 0.3, 60, 0.1, 1.0, 20, "1 EL"),
        f("Honig", "🍯", 305, 0.4, 76, 0, 0, 20, "1 EL"),
        f("Nuss-Nougat-Creme", "🍫", 540, 6, 57, 31, 3.5, 20, "1 EL"),
        f("Erdnussbutter", "🥜", 600, 25, 14, 49, 6, 20, "1 EL"),
        f("Kuchen", "🍰", 330, 5, 42, 15.5, 1.5, 100, "1 Stück"),
        f("Torte", "🎂", 300, 5, 32, 17, 1.0, 120, "1 Stück"),
        f("Muffin", "🧁", 390, 6, 48, 19, 1.5, 90, "1 Stück"),
        f("Donut", "🍩", 420, 6, 48, 22, 1.5, 70, "1 Stück"),
        f("Kekse", "🍪", 480, 6, 65, 21, 2.5, 30, "3 Stück"),
        f("Eis", "🍨", 210, 3.5, 25, 10.5, 0.5, 100, "2 Kugeln"),
        f("Pudding", "🍮", 110, 3, 18, 3, 0.2, 150, "1 Becher"),
        f("Chips", "🥔", 540, 6, 50, 34, 4.5, 50, "1 Schale"),
        f("Popcorn, gesüßt", "🍿", 450, 6, 70, 16, 8, 50, "1 Schale"),
        f("Gummibärchen", "🍬", 340, 7, 77, 0.1, 0, 50, "1 Handvoll"),
        f("Müsliriegel", "🥜", 420, 7, 62, 15, 5, 30, "1 Riegel"),
        f("Tomate", "🍅", 18, 0.9, 2.6, 0.2, 1.2, 120, "1 Stück"),
        f("Karotte", "🥕", 36, 0.9, 7, 0.2, 3.0, 80, "1 Stück"),
        f("Mais", "🌽", 90, 3.3, 16, 1.4, 2.5, 100, "1 Portion"),
        f("Champignons, gebraten", "🍄", 60, 3.5, 1, 4.5, 2.0, 100, "1 Portion"),
        f("Ananas", "🍍", 55, 0.5, 12, 0.2, 1.4, 150, "1 Portion"),
        f("Wassermelone", "🍉", 30, 0.6, 7, 0.2, 0.4, 250, "1 Stück"),
        f("Erdbeeren", "🍓", 32, 0.8, 5.5, 0.4, 2.0, 150, "1 Schale"),
        f("Pfirsich", "🍑", 41, 0.8, 9, 0.1, 1.9, 150, "1 Stück"),
        f("Kirschen", "🍒", 63, 0.9, 13, 0.3, 1.3, 125, "1 Schale"),
        f("Smoothie", "🥤", 55, 0.7, 12, 0.3, 1.2, 250, "1 Flasche"),
        f("Orangensaft", "🧃", 45, 0.7, 9, 0.2, 0.2, 200, "1 Glas"),
        f("Cola", "🥤", 42, 0, 10.6, 0, 0, 330, "1 Dose"),
        f("Latte macchiato", "☕️", 55, 3, 4.5, 2.8, 0, 300, "1 Glas"),
        f("Kaffee, schwarz", "☕️", 2, 0.2, 0.3, 0, 0, 200, "1 Tasse"),
        f("Tee", "🍵", 1, 0, 0.2, 0, 0, 250, "1 Tasse"),
        f("Proteinshake", "🥤", 70, 10, 4, 1.5, 0, 300, "1 Shaker"),
        f("Ketchup", "🍅", 110, 1.2, 25, 0.2, 0.5, 20, "1 EL"),
        f("Mayonnaise", "🫙", 680, 1.1, 1.5, 75, 0, 20, "1 EL"),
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
