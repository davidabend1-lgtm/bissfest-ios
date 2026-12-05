import XCTest
@testable import VyoraCore

final class PlanningTests: XCTestCase {
    func testAllRecipeIngredientsExistInCatalog() {
        for recipe in RecipeBook.all {
            XCTAssertEqual(recipe.items().count, recipe.ingredients.count, recipe.id)
            XCTAssertGreaterThan(recipe.perServing.kcal, 50, recipe.id)
            XCTAssertTrue(recipe.items().allSatisfy { $0.source == .recipe }, recipe.id)
        }
    }

    func testDietAndExclusionsAreRespected() {
        var profile = Profile.example
        profile.diet = .vegan
        profile.exclusions = [.soy]
        let targets = TargetCalculator.targets(for: profile)
        for type in MealType.allCases {
            let s = MealSuggester.suggestions(for: type, consumed: .zero, targets: targets, profile: profile, limit: 10)
            for suggestion in s {
                XCTAssertEqual(suggestion.recipe.diet, .vegan)
                XCTAssertFalse(suggestion.recipe.allergens.contains(.soy))
            }
        }
        profile.diet = .pescetarian
        profile.exclusions = []
        let dinner = MealSuggester.suggestions(for: .dinner, consumed: .zero, targets: targets, profile: profile, limit: 10)
        XCTAssertFalse(dinner.contains { $0.recipe.diet == .omnivore })
        XCTAssertTrue(dinner.contains { $0.recipe.diet == .pescetarian })
    }

    func testReasonMentionsOpenProtein() {
        let profile = Profile.example
        let targets = TargetCalculator.targets(for: profile)
        let s = MealSuggester.suggestions(for: .dinner, consumed: .zero, targets: targets, profile: profile)
        XCTAssertFalse(s.isEmpty)
        XCTAssertTrue(s[0].reason.contains("Protein"), s[0].reason)
    }

    func testServingsScaleNutrients() {
        let plan = PlannedMeal(day: Date(), type: .dinner, recipeID: "linsen-curry", servings: 2)
        let one = RecipeBook.recipe(id: "linsen-curry")!.perServing
        XCTAssertEqual(plan.nutrients.kcal, one.kcal * 2, accuracy: 0.01)
    }

    func testOldProfileJSONStillDecodes() throws {
        let json = #"{"name":"","sex":"female","age":40,"heightCm":170,"weightKg":68,"activity":"moderate","lifestyle":"everyday","goal":"maintain"}"#
        let p = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        XCTAssertEqual(p.focus, .balance)
        XCTAssertTrue(p.showsCalorieBudget)
        XCTAssertEqual(p.diet, DietPattern.none)
        XCTAssertTrue(p.exclusions.isEmpty)
    }

    func testMinorNeverSeesCalorieBudget() {
        var p = Profile.example
        p.age = 16
        p.showsCalorieBudget = true
        XCTAssertFalse(p.calorieBudgetVisible)
    }

    func testCustomTargetHasFloor() {
        var p = Profile.example
        p.customKcal = 900
        XCTAssertGreaterThanOrEqual(TargetCalculator.targets(for: p).kcal, 1500)
        p.customKcal = 2400
        XCTAssertEqual(TargetCalculator.targets(for: p).kcal, 2400)
    }

    func testDefaultProfileWithoutSex() {
        let t = TargetCalculator.targets(for: .defaults())
        XCTAssertGreaterThan(t.kcal, 1800)
        XCTAssertLessThan(t.kcal, 2600)
        XCTAssertTrue(t.explanation.contains { $0.contains("Standardwerte") })
    }
}

final class InsightTests: XCTestCase {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()

    private func meal(daysAgo: Int, hour: Int, type: MealType, protein: Double, fiber: Double, now: Date) -> Meal {
        let day = cal.date(byAdding: .day, value: -daysAgo, to: now)!
        let date = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
        let item = FoodItem(name: "X", grams: 100,
                            per100g: Per100g(kcal: protein * 4 + 300, protein: protein, carbs: 60, fat: 5, fiber: fiber),
                            source: .database)
        return Meal(date: date, title: "X", type: type, items: [item])
    }

    func testFewDaysGivesOnlyGapNote() {
        let now = Date()
        let meals = [meal(daysAgo: 1, hour: 8, type: .breakfast, protein: 5, fiber: 2, now: now)]
        let i = InsightEngine.insights(meals: meals, targets: TargetCalculator.targets(for: .example), today: now,
                                       enabled: Set(InsightCategory.allCases), calendar: cal)
        XCTAssertEqual(i.map(\.id), ["consistency-few"])
    }

    func testBreakfastProteinAndConsistency() {
        let now = Date()
        var meals: [Meal] = []
        for d in 1...5 {
            meals.append(meal(daysAgo: d, hour: 8, type: .breakfast, protein: 8, fiber: 4, now: now))
            meals.append(meal(daysAgo: d, hour: 19, type: .dinner, protein: 40, fiber: 10, now: now))
        }
        let i = InsightEngine.insights(meals: meals, targets: TargetCalculator.targets(for: .example), today: now,
                                       enabled: [.nutrients, .consistency], calendar: cal)
        XCTAssertTrue(i.contains { $0.id == "consistency-days" && $0.title.hasPrefix("5 von 7") })
        XCTAssertTrue(i.contains { $0.id == "breakfast-protein" })
        XCTAssertTrue(i.contains { $0.id == "fiber-week" })
        XCTAssertFalse(i.contains { $0.category == .timing })
        // Keine wertenden Wörter.
        for insight in i {
            for word in ["schlecht", "versagt", "Sünde", "zu viel"] {
                XCTAssertFalse(insight.text.lowercased().contains(word.lowercased()), insight.text)
            }
        }
    }

    func testHistoryAveragesSkipEmptyDays() {
        let now = Date()
        let meals = [meal(daysAgo: 0, hour: 12, type: .lunch, protein: 30, fiber: 10, now: now),
                     meal(daysAgo: 2, hour: 12, type: .lunch, protein: 10, fiber: 10, now: now)]
        let h = NutritionHistory(meals: meals, lastDay: now, count: 7, calendar: cal)
        XCTAssertEqual(h.days.count, 7)
        XCTAssertEqual(h.loggedDays.count, 2)
        XCTAssertEqual(h.average(\.protein)!, 20, accuracy: 0.001)
    }
}

final class ShoppingListTests: XCTestCase {
    func testAggregatesAndRoundsUp() {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let plans = [
            PlannedMeal(day: day, type: .breakfast, recipeID: "skyr-bowl", servings: 1),
            PlannedMeal(day: day, type: .snack, recipeID: "skyr-bowl", servings: 0.5),
            PlannedMeal(day: day, type: .lunch, recipeID: "gibt-es-nicht"),
        ]
        let items = ShoppingList.items(for: plans)
        let skyr = items.first { $0.food == "Skyr natur" }
        XCTAssertEqual(skyr?.grams, 300)
        XCTAssertEqual(skyr?.uses, 2)
        XCTAssertEqual(items.map(\.food), items.map(\.food).sorted { $0.localizedStandardCompare($1) == .orderedAscending })
        XCTAssertTrue(ShoppingList.text(items).contains("• Skyr natur: 300 g"))
    }

    func testRangeFilter() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let today = cal.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let plans = (-1...8).map { offset in
            PlannedMeal(day: cal.date(byAdding: .day, value: offset, to: today)!, type: .lunch, recipeID: "lachs-bowl")
        }
        XCTAssertEqual(ShoppingList.plans(plans, from: today, days: 7, calendar: cal).count, 7)
    }
}
