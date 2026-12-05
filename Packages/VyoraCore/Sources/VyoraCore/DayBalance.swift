import Foundation

/// Tagesbilanz: Summe, Fortschritt und eine freundliche Bewertung.
///
/// VYORA bewertet nicht "zu viel gegessen", sondern ob der Tag gut versorgt:
/// genug Eiweiß, genug Ballaststoffe, Energie nah am Ziel.
public struct DayBalance: Equatable, Sendable {
    public var totals: Nutrients
    public var kcalRange: ClosedRange<Double>
    public var targets: DailyTargets

    public init(meals: [Meal], targets: DailyTargets) {
        totals = meals.reduce(.zero) { $0 + $1.nutrients }
        let lo = meals.reduce(0) { $0 + $1.kcalRange.lowerBound }
        let hi = meals.reduce(0) { $0 + $1.kcalRange.upperBound }
        kcalRange = lo...hi
        self.targets = targets
    }

    public var kcalRemaining: Double { targets.kcal - totals.kcal }

    public func progress(_ value: Double, of target: Double) -> Double {
        target > 0 ? value / target : 0
    }

    public var kcalProgress: Double { progress(totals.kcal, of: targets.kcal) }
    public var proteinProgress: Double { progress(totals.protein, of: targets.proteinG) }
    public var carbsProgress: Double { progress(totals.carbs, of: targets.carbsG) }
    public var fatProgress: Double { progress(totals.fat, of: targets.fatG) }
    public var fiberProgress: Double { progress(totals.fiber, of: targets.fiberG) }

    /// 0–100. Eiweiß 40, Ballaststoffe 30, Energie im Zielbereich 30 Punkte.
    public var score: Int {
        let protein = min(1, proteinProgress) * 40
        let fiber = min(1, fiberProgress) * 30
        // Volle Punkte bei 90–110 % des Ziels, darunter und darüber linear weniger.
        let deviation = abs(kcalProgress - 1)
        let energy = max(0, 1 - max(0, deviation - 0.1) / 0.4) * 30
        let raw = protein + fiber + (totals.kcal > 0 ? energy : 0)
        return Int(raw.rounded())
    }

    /// Ein konkreter, freundlicher nächster Schritt statt Schuldgefühl.
    public var nextStep: String {
        if totals.kcal == 0 {
            return "Fotografiere deine erste Mahlzeit oder suche ein Lebensmittel."
        }
        let proteinGap = targets.proteinG - totals.protein
        let fiberGap = targets.fiberG - totals.fiber
        if kcalProgress > 1.15 {
            return "Heute etwas mehr als geplant. Kein Problem, morgen geht es normal weiter."
        }
        if proteinGap > 20 {
            return "Noch etwa \(Int((proteinGap / 5).rounded() * 5)) g Protein offen, z. B. Skyr, Linsen, Fisch oder Eier."
        }
        if fiberGap > 8 {
            return "Noch etwa \(Int(fiberGap.rounded())) g Ballaststoffe offen, z. B. Vollkornbrot, Beeren, Gemüse."
        }
        if kcalRemaining > 300 {
            return "Gut versorgt. Noch etwa \(Int((kcalRemaining / 10).rounded() * 10)) kcal im Tagesbudget."
        }
        return "Gut versorgt heute."
    }
}
