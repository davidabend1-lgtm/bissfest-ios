import Foundation

/// Eine Zeile der Einkaufsliste.
public struct ShoppingItem: Equatable, Sendable {
    public var food: String
    /// Summe in Gramm, auf 10 g aufgerundet.
    public var grams: Double
    /// Für wie viele geplante Mahlzeiten.
    public var uses: Int
}

/// Sammelt die Zutaten geplanter Rezepte. Mengen sind verzehrfertig (z. B. Reis gekocht).
public enum ShoppingList {
    public static func items(for plans: [PlannedMeal]) -> [ShoppingItem] {
        var grams: [String: Double] = [:]
        var uses: [String: Int] = [:]
        for plan in plans {
            guard let recipe = plan.recipe else { continue }
            for ingredient in recipe.ingredients {
                grams[ingredient.food, default: 0] += ingredient.grams * plan.servings
                uses[ingredient.food, default: 0] += 1
            }
        }
        return grams
            .map { ShoppingItem(food: $0.key, grams: (($0.value / 10).rounded(.up)) * 10, uses: uses[$0.key] ?? 0) }
            .sorted { $0.food.localizedStandardCompare($1.food) == .orderedAscending }
    }

    /// Plans von `start` (Tagesbeginn) an für `days` Tage.
    public static func plans(_ plans: [PlannedMeal], from start: Date, days: Int,
                             calendar: Calendar = .current) -> [PlannedMeal] {
        let first = calendar.startOfDay(for: start)
        guard let end = calendar.date(byAdding: .day, value: days, to: first) else { return [] }
        return plans.filter { $0.day >= first && $0.day < end }
    }

    /// Text zum Teilen (Erinnerungen, Notizen, Nachrichten).
    public static func text(_ items: [ShoppingItem]) -> String {
        var lines = ["Einkaufsliste (VYORA)"]
        lines += items.map { "• \($0.food): \(Int($0.grams)) g" }
        lines.append("Mengen verzehrfertig, z. B. Reis gekocht.")
        return lines.joined(separator: "\n")
    }
}
