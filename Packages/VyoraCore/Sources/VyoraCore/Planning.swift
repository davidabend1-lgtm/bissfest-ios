import Foundation

/// Ernährungsform eines Rezepts.
public enum RecipeDiet: String, Codable, Sendable {
    case vegan, vegetarian, pescetarian, omnivore

    /// Passt das Rezept zur gewählten Ernährungsweise?
    public func fits(_ pattern: DietPattern) -> Bool {
        switch pattern {
        case .none: true
        case .pescetarian: self != .omnivore
        case .vegetarian: self == .vegan || self == .vegetarian
        case .vegan: self == .vegan
        }
    }

    public var label: String {
        switch self {
        case .vegan: "Vegan"
        case .vegetarian: "Vegetarisch"
        case .pescetarian: "Pescetarisch"
        case .omnivore: "Mit Fleisch"
        }
    }
}

/// Ein einfaches Rezept aus Lebensmitteln der eingebauten Liste. Nährwerte werden daraus
/// berechnet (Datenbank-Richtwerte), nicht von Hand eingetragen.
public struct Recipe: Identifiable, Equatable, Sendable {
    public struct Ingredient: Equatable, Sendable {
        /// Name in `FoodCatalog`.
        public var food: String
        /// Gramm für eine Portion.
        public var grams: Double
    }

    public var id: String
    public var title: String
    public var minutes: Int
    public var diet: RecipeDiet
    public var allergens: Set<Allergen>
    public var mealTypes: Set<MealType>
    public var ingredients: [Ingredient]

    /// Bestandteile für `servings` Portionen.
    public func items(servings: Double = 1) -> [FoodItem] {
        ingredients.compactMap { ing in
            guard let food = FoodCatalog.all.first(where: { $0.name == ing.food }) else { return nil }
            var item = food.item(grams: ing.grams * servings)
            item.source = .recipe
            return item
        }
    }

    /// Nährwerte einer Portion.
    public var perServing: Nutrients {
        items().reduce(.zero) { $0 + $1.nutrients }
    }

    /// Passt zu Ernährungsweise und Ausschlüssen?
    public func isAllowed(for profile: Profile) -> Bool {
        diet.fits(profile.diet) && allergens.isDisjoint(with: profile.exclusions)
    }
}

public enum RecipeBook {
    private static func r(_ id: String, _ title: String, _ minutes: Int, _ diet: RecipeDiet, _ allergens: Set<Allergen>,
                          _ types: Set<MealType>, _ ingredients: [(String, Double)]) -> Recipe {
        Recipe(id: id, title: title, minutes: minutes, diet: diet, allergens: allergens, mealTypes: types,
               ingredients: ingredients.map { Recipe.Ingredient(food: $0.0, grams: $0.1) })
    }

    public static let all: [Recipe] = [
        r("skyr-bowl", "Skyr mit Beeren und Haferflocken", 5, .vegetarian, [.lactose, .gluten], [.breakfast, .snack],
          [("Skyr natur", 200), ("Beeren, gemischt", 100), ("Haferflocken", 40)]),
        r("brot-ei", "Vollkornbrot mit Ei und Paprika", 10, .vegetarian, [.gluten, .egg], [.breakfast],
          [("Vollkornbrot", 100), ("Ei, gekocht", 120), ("Paprika, rot", 80)]),
        r("lachs-bowl", "Lachs-Reis-Bowl mit Edamame", 20, .pescetarian, [.fish, .soy], [.lunch, .dinner],
          [("Lachs, gebraten", 120), ("Reis, gekocht", 150), ("Edamame", 50), ("Gurke", 60), ("Avocado", 40)]),
        r("linsen-curry", "Linsen-Spinat-Curry mit Reis", 30, .vegan, [], [.lunch, .dinner],
          [("Linsen, gekocht", 220), ("Spinat", 100), ("Reis, gekocht", 120)]),
        r("haehnchen-pasta", "Hähnchen-Vollkornpasta mit Spinat", 25, .omnivore, [.gluten], [.lunch, .dinner],
          [("Hähnchenbrust, gebraten", 120), ("Vollkornnudeln, gekocht", 200), ("Spinat", 80)]),
        r("tofu-pfanne", "Tofu-Gemüsepfanne mit Reis", 20, .vegan, [.soy], [.lunch, .dinner],
          [("Tofu natur", 150), ("Reis, gekocht", 150), ("Gemüse, gedünstet", 150)]),
        r("kichererbsen-salat", "Kichererbsen-Salat mit Gurke", 15, .vegan, [], [.lunch, .dinner],
          [("Kichererbsen, gekocht", 150), ("Salat mit Gemüse", 150), ("Gurke", 60), ("Olivenöl", 10)]),
        r("thunfisch-salat", "Thunfisch-Salat mit Vollkornbrot", 10, .pescetarian, [.fish, .gluten], [.lunch, .dinner],
          [("Thunfisch im eigenen Saft", 130), ("Salat mit Gemüse", 150), ("Vollkornbrot", 50)]),
        r("apfel-nuesse", "Apfel mit Nüssen", 2, .vegan, [.nuts], [.snack],
          [("Apfel", 150), ("Nüsse, gemischt", 25)]),
    ]

    public static func recipe(id: String) -> Recipe? { all.first { $0.id == id } }
}

/// Eine geplante Mahlzeit im Planer.
public struct PlannedMeal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    /// Tag (Beginn des Tages).
    public var day: Date
    public var type: MealType
    public var recipeID: String
    public var servings: Double

    public init(id: UUID = UUID(), day: Date, type: MealType, recipeID: String, servings: Double = 1) {
        self.id = id
        self.day = day
        self.type = type
        self.recipeID = recipeID
        self.servings = servings
    }

    public var recipe: Recipe? { RecipeBook.recipe(id: recipeID) }

    public var nutrients: Nutrients {
        recipe.map { r in r.items(servings: servings).reduce(.zero) { $0 + $1.nutrients } } ?? .zero
    }
}

/// Ein Vorschlag mit nachvollziehbarer Begründung.
public struct MealSuggestion: Equatable, Identifiable, Sendable {
    public var id: String { recipe.id }
    public var recipe: Recipe
    public var reason: String
}

/// Wählt Rezepte passend zu Mahlzeit, Vorlieben und dem, was heute noch offen ist.
/// Bewusst einfach und erklärbar, keine Ernährungstherapie.
public enum MealSuggester {
    /// - Parameters:
    ///   - consumed: heute schon gegessen (plus bereits Geplantes, falls gewünscht).
    public static func suggestions(for type: MealType, consumed: Nutrients, targets: DailyTargets,
                                   profile: Profile, limit: Int = 3) -> [MealSuggestion] {
        let proteinGap = max(0, targets.proteinG - consumed.protein)
        let fiberGap = max(0, targets.fiberG - consumed.fiber)
        let kcalLeft = targets.kcal - consumed.kcal

        let candidates = RecipeBook.all.filter { $0.mealTypes.contains(type) && $0.isAllowed(for: profile) }
        let scored = candidates.map { recipe -> (Recipe, Double) in
            let n = recipe.perServing
            var score = 0.0
            score += min(n.protein, proteinGap) / max(targets.proteinG, 1) * 3
            score += min(n.fiber, fiberGap) / max(targets.fiberG, 1) * 2
            if profile.calorieBudgetVisible {
                // Über dem verbleibenden Budget: weniger passend, aber nicht ausgeschlossen.
                let over = max(0, n.kcal - max(kcalLeft, 0) - 100)
                score -= over / max(targets.kcal, 1) * 4
            }
            if profile.focus == .protein { score += n.protein / 100 }
            return (recipe, score)
        }
        return scored
            .sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }
            .prefix(limit)
            .map { MealSuggestion(recipe: $0.0, reason: reason(for: $0.0, proteinGap: proteinGap, fiberGap: fiberGap,
                                                               consumedFiber: consumed.fiber, targets: targets,
                                                               kcalLeft: kcalLeft, profile: profile)) }
    }

    static func reason(for recipe: Recipe, proteinGap: Double, fiberGap: Double, consumedFiber: Double,
                       targets: DailyTargets, kcalLeft: Double, profile: Profile) -> String {
        let n = recipe.perServing
        if proteinGap > 20 && n.protein >= 20 {
            return "Bringt etwa \(round5(n.protein)) g Protein. Heute sind noch etwa \(round5(proteinGap)) g offen."
        }
        if fiberGap > 8 && n.fiber >= 7 {
            return "Ballaststoffreich mit etwa \(Int(n.fiber.rounded())) g. Heute bisher etwa \(Int(consumedFiber.rounded())) von \(Int(targets.fiberG)) g."
        }
        if profile.calorieBudgetVisible && kcalLeft > 0 && n.kcal <= kcalLeft + 50 {
            return "Passt mit etwa \(round10(n.kcal)) kcal in dein verbleibendes Tagesbudget."
        }
        return "Ausgewogen aus Protein, Kohlenhydraten und Gemüse, in \(recipe.minutes) Minuten fertig."
    }

    static func round5(_ v: Double) -> Int { Int((v / 5).rounded() * 5) }
    static func round10(_ v: Double) -> Int { Int((v / 10).rounded() * 10) }
}
