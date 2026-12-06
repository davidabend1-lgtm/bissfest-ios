import VyoraCore
import SwiftUI
import UIKit

/// Beispieldaten für Bildschirmfotos
/// (Startargument `-demoScreen today|result|nutrition|scan|planner|plannerweek|insights|onboarding`).
/// Nur in Debug-Builds aktiv.
enum DemoData {
    static var screen: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "demoScreen")
        #else
        nil
        #endif
    }

    static var isActive: Bool { screen != nil }

    static let profile = Profile(name: "Alex", sex: .male, age: 38, heightCm: 180, weightKg: 80,
                                 activity: .moderate, lifestyle: .strength, goal: .maintain,
                                 focus: .protein)

    private static func food(_ name: String, _ g: Double, _ lo: Double, _ hi: Double,
                             _ kcal: Double, _ p: Double, _ c: Double, _ f: Double, _ fiber: Double,
                             _ conf: Confidence = .high) -> FoodItem {
        FoodItem(name: name, grams: g, gramsMin: lo, gramsMax: hi,
                 per100g: Per100g(kcal: kcal, protein: p, carbs: c, fat: f, fiber: fiber), confidence: conf, source: .aiPhoto)
    }

    static func meals(now: Date = Date()) -> [Meal] {
        let cal = Calendar.current
        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = cal.date(byAdding: .day, value: -dayOffset, to: now)!
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }
        var result: [Meal] = [
            Meal(date: at(0, 7, 40), title: "Skyr mit Beeren und Haferflocken", type: .breakfast, items: [
                food("Skyr natur", 250, 230, 270, 63, 11, 4, 0.2, 0),
                food("Beeren, gemischt", 100, 80, 130, 45, 1, 7, 0.4, 4.5),
                food("Haferflocken", 40, 30, 50, 370, 13.5, 59, 7, 10),
            ], photoFile: "demo-bowl"),
            Meal(date: at(0, 12, 30), title: "Spaghetti Bolognese", type: .lunch, items: [
                food("Spaghetti, gekocht", 250, 200, 300, 150, 5.2, 30, 0.9, 1.8),
                food("Bolognese-Sauce", 160, 120, 210, 120, 8, 5, 7.5, 1.2, .medium),
                food("Parmesan", 10, 5, 20, 390, 35, 0, 28, 0, .medium),
            ], photoFile: "demo-pasta", note: "Sauce mit Rinderhack angenommen."),
            Meal(date: at(0, 16, 10), title: "Apfel und Nüsse", type: .snack, items: [
                food("Apfel", 150, 130, 180, 54, 0.3, 12, 0.4, 2),
                food("Nüsse, gemischt", 25, 15, 35, 620, 18, 12, 54, 7.5, .medium),
            ], photoFile: "demo-snack"),
        ]
        // Vergangene Tage für die Wochenansicht.
        let pattern: [(Double, Double)] = [(1.02, 1.1), (0.92, 0.85), (1.12, 1.0), (0.97, 1.05), (0.88, 0.8), (1.0, 0.95)]
        let targets = TargetCalculator.targets(for: profile)
        for (i, (energy, protein)) in pattern.enumerated() {
            let kcal = targets.kcal * energy
            let proteinG = targets.proteinG * protein
            let item = FoodItem(name: "Tagessumme", grams: 100,
                                per100g: Per100g(kcal: kcal, protein: proteinG, carbs: (kcal - proteinG * 4 - kcal * 0.3) / 4,
                                                 fat: kcal * 0.3 / 9, fiber: 26 + Double(i)))
            result.append(Meal(date: at(i + 1, 13), title: "Tag", type: .lunch, items: [item]))
        }
        return result
    }

    /// Geplantes Abendessen für heute und zwei Einträge für morgen.
    static func plans(now: Date = Date()) -> [PlannedMeal] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
        return [
            PlannedMeal(day: today, type: .dinner, recipeID: "lachs-bowl"),
            PlannedMeal(day: tomorrow, type: .breakfast, recipeID: "skyr-bowl"),
            PlannedMeal(day: tomorrow, type: .lunch, recipeID: "linsen-curry"),
        ]
    }

    static let analysis = FoodAnalysis(
        isFood: true,
        title: "Lachs mit Ofengemüse",
        items: [
            .init(name: "Lachsfilet, gebraten", grams: 140, gramsMin: 120, gramsMax: 165, kcalPer100g: 210,
                  proteinPer100g: 22, carbsPer100g: 0, fatPer100g: 13.5, fiberPer100g: 0, confidence: .high),
            .init(name: "Ofenkartoffeln", grams: 200, gramsMin: 160, gramsMax: 240, kcalPer100g: 110,
                  proteinPer100g: 2.2, carbsPer100g: 18, fatPer100g: 3.2, fiberPer100g: 2, confidence: .medium),
            .init(name: "Brokkoli und Paprika", grams: 150, gramsMin: 110, gramsMax: 190, kcalPer100g: 45,
                  proteinPer100g: 2.8, carbsPer100g: 4.5, fatPer100g: 1.5, fiberPer100g: 2.8, confidence: .high),
            .init(name: "Kräuterquark", grams: 50, gramsMin: 30, gramsMax: 70, kcalPer100g: 140,
                  proteinPer100g: 9, carbsPer100g: 3, fatPer100g: 10, fiberPer100g: 0, confidence: .low),
        ],
        note: "Das Gemüse glänzt, ich habe etwas Öl angenommen.",
        questionText: "Wie viel Öl war auf dem Ofengemüse?",
        questionOptions: [
            .init(label: "Kaum (1 TL)", kcalDelta: -45, proteinDelta: 0, carbsDelta: 0, fatDelta: -5),
            .init(label: "Normal (1 EL)", kcalDelta: 0, proteinDelta: 0, carbsDelta: 0, fatDelta: 0),
            .init(label: "Großzügig (2 EL)", kcalDelta: 90, proteinDelta: 0, carbsDelta: 0, fatDelta: 10),
        ])

    /// Gezeichnete Teller statt echter Fotos (keine Bildrechte nötig).
    static func image(named name: String) -> UIImage? {
        let palettes: [String: [UIColor]] = [
            "demo-bowl": [UIColor(red: 0.98, green: 0.97, blue: 0.95, alpha: 1), .systemIndigo, .systemPink, UIColor(red: 0.85, green: 0.72, blue: 0.5, alpha: 1)],
            "demo-pasta": [UIColor(red: 0.98, green: 0.87, blue: 0.55, alpha: 1), UIColor(red: 0.75, green: 0.2, blue: 0.12, alpha: 1), .systemGreen, UIColor(red: 0.99, green: 0.95, blue: 0.8, alpha: 1)],
            "demo-snack": [UIColor(red: 0.55, green: 0.8, blue: 0.3, alpha: 1), UIColor(red: 0.65, green: 0.45, blue: 0.25, alpha: 1), .systemRed, UIColor(red: 0.8, green: 0.62, blue: 0.4, alpha: 1)],
            "demo-salmon": [UIColor(red: 0.98, green: 0.55, blue: 0.4, alpha: 1), UIColor(red: 0.2, green: 0.6, blue: 0.25, alpha: 1), UIColor(red: 0.9, green: 0.75, blue: 0.4, alpha: 1), .systemRed],
        ]
        guard let colors = palettes[name] else { return nil }
        let size = CGSize(width: 800, height: 800)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let c = ctx.cgContext
            UIColor(red: 0.33, green: 0.27, blue: 0.22, alpha: 1).setFill()
            c.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.97, alpha: 1).setFill()
            c.fillEllipse(in: CGRect(x: 60, y: 60, width: 680, height: 680))
            UIColor(white: 0.9, alpha: 1).setFill()
            c.fillEllipse(in: CGRect(x: 130, y: 130, width: 540, height: 540))
            var rng = SeededRandom(seed: UInt64(name.count * 7919))
            for (i, color) in colors.enumerated() {
                for _ in 0..<(i == 0 ? 1 : 14) {
                    let r: CGFloat = i == 0 ? 190 : CGFloat(rng.next(in: 24...58))
                    let cx: CGFloat = i == 0 ? 400 : CGFloat(rng.next(in: 250...550))
                    let cy: CGFloat = i == 0 ? 400 : CGFloat(rng.next(in: 250...550))
                    color.withAlphaComponent(0.95).setFill()
                    c.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
                }
            }
        }
    }
}

/// Kleiner deterministischer Zufall, damit die Demo-Bilder immer gleich aussehen.
struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
    mutating func next(in range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() >> 33) % (range.count)
    }
}
