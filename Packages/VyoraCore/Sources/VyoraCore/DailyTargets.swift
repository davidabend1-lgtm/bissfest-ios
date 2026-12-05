import Foundation

/// Tagesvorgaben für Energie und Nährstoffe, mit nachvollziehbarer Herleitung.
public struct DailyTargets: Equatable, Sendable {
    public var kcal: Double
    public var proteinG: Double
    public var carbsG: Double
    public var fatG: Double
    public var fiberG: Double
    /// Empfohlene Spanne für Eiweiß (g), z. B. 1,6–2,2 g/kg bei Kraftsport.
    public var proteinRangeG: ClosedRange<Double>
    /// Grundumsatz (kcal) und Gesamtumsatz ohne Ziel-Anpassung.
    public var bmr: Double
    public var tdee: Double
    /// Schritte der Herleitung, zum Anzeigen unter "Warum diese Zahlen?".
    public var explanation: [String]
    /// Hinweise, die der Mensch kennen sollte (z. B. Alter unter 18).
    public var warnings: [String]

    public init(kcal: Double, proteinG: Double, carbsG: Double, fatG: Double, fiberG: Double,
                proteinRangeG: ClosedRange<Double>, bmr: Double, tdee: Double,
                explanation: [String] = [], warnings: [String] = []) {
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.fiberG = fiberG
        self.proteinRangeG = proteinRangeG
        self.bmr = bmr
        self.tdee = tdee
        self.explanation = explanation
        self.warnings = warnings
    }
}

/// Berechnet Tagesvorgaben aus einem Profil.
///
/// Grundlagen:
/// - Grundumsatz: Mifflin-St Jeor (1990), in Studien die genaueste der einfachen Formeln.
/// - Gesamtumsatz: Grundumsatz × PAL (DGE-Referenzwerte).
/// - Eiweiß: DGE 0,8 g/kg (19–64 J.), 1,0 g/kg (ab 65 J.); Sport nach ISSN-Positionspapier
///   (1,4–2,0 g/kg) und Morton et al. 2018 (1,6 g/kg als Schwelle für Muskelaufbau).
/// - Fett: 30 % der Energie (DGE), Ausdauer 25 %. Ballaststoffe: mind. 30 g (DGE).
public enum TargetCalculator {
    public static func bmr(for p: Profile) -> Double {
        let base = 10 * p.weightKg + 6.25 * p.heightCm - 5 * Double(p.age)
        return base + p.sex.bmrOffset
    }

    /// Gewicht für die Eiweiß-Berechnung. Bei starkem Übergewicht (BMI > 30) wird das
    /// Gewicht bei BMI 25 genommen, sonst wären die Eiweißwerte unrealistisch hoch.
    public static func referenceWeight(for p: Profile) -> Double {
        guard p.bmi > 30 else { return p.weightKg }
        let m = p.heightCm / 100
        return 25 * m * m
    }

    /// Eiweiß je kg Körpergewicht: (Ziel, Spanne).
    public static func proteinPerKg(lifestyle: Lifestyle, goal: Goal) -> (target: Double, range: ClosedRange<Double>) {
        switch (lifestyle, goal) {
        case (.everyday, .maintain): (0.8, 0.8...1.0)
        case (.everyday, .lose): (1.2, 1.0...1.6)
        case (.everyday, .gain): (1.2, 1.0...1.6)
        case (.senior, .maintain): (1.0, 1.0...1.2)
        case (.senior, .lose): (1.2, 1.0...1.5)
        case (.senior, .gain): (1.2, 1.0...1.5)
        case (.strength, .maintain): (1.8, 1.6...2.2)
        case (.strength, .lose): (2.0, 1.8...2.4)
        case (.strength, .gain): (1.8, 1.6...2.2)
        case (.endurance, .maintain): (1.4, 1.2...1.6)
        case (.endurance, .lose): (1.6, 1.4...1.8)
        case (.endurance, .gain): (1.5, 1.2...1.8)
        }
    }

    public static func targets(for p: Profile) -> DailyTargets {
        var steps: [String] = []
        var warnings: [String] = []

        if p.age < 18 {
            warnings.append("Für Kinder und Jugendliche gelten andere Werte. Bitte mit Kinder- oder Hausarzt besprechen.")
        }
        if p.bmi < 18.5 && p.goal == .lose {
            warnings.append("Dein BMI liegt unter 18,5. Abnehmen ist nicht empfohlen, VYORA rechnet mit „Gewicht halten“.")
        }
        if p.usesDefaultBodyData {
            steps.append("Ohne Körperdaten: Standardwerte (35 Jahre, 170 cm, 70 kg). Für genauere Ziele Angaben ergänzen.")
        }

        let bmr = bmr(for: p)
        steps.append("Grundumsatz nach Mifflin-St Jeor: \(fmt(bmr)) kcal")

        let tdee = bmr * p.activity.pal
        steps.append("× Aktivität PAL \(fmt1(p.activity.pal)) (\(p.activity.label)) = \(fmt(tdee)) kcal Gesamtumsatz")

        var goal = p.goal
        if p.bmi < 18.5 && goal == .lose { goal = .maintain }

        var kcal = tdee
        switch goal {
        case .maintain:
            steps.append("Ziel Gewicht halten: keine Anpassung")
        case .lose:
            // Senioren sanfter, damit nicht Muskeln statt Fett verloren gehen.
            let share = p.lifestyle == .senior ? 0.10 : 0.20
            let cap = p.lifestyle == .senior ? 300.0 : 500.0
            let deficit = min(tdee * share, cap)
            kcal = tdee - deficit
            steps.append("Ziel Abnehmen: −\(fmt(deficit)) kcal (\(Int(share * 100)) %, höchstens \(Int(cap)) kcal, etwa \(fmt1(deficit * 7 / 7700)) kg pro Woche)")
        case .gain:
            let surplus = min(tdee * 0.10, 300)
            kcal = tdee + surplus
            steps.append("Ziel Aufbauen: +\(fmt(surplus)) kcal (10 %, höchstens 300 kcal)")
        }

        let floor = max(bmr, p.sex.kcalFloor)
        if kcal < floor {
            kcal = floor
            steps.append("Untergrenze: nie unter Grundumsatz bzw. \(fmt(p.sex.kcalFloor)) kcal → \(fmt(kcal)) kcal")
        }
        if let custom = p.customKcal {
            // Eigenes Ziel, aber keine extremen Einschränkungen.
            let safe = max(custom, p.sex.kcalFloor)
            steps.append(safe > custom
                         ? "Eigenes Ziel \(fmt(custom)) kcal liegt unter der Untergrenze → \(fmt(safe)) kcal"
                         : "Eigenes Ziel: \(fmt(safe)) kcal")
            kcal = safe
        }
        kcal = (kcal / 10).rounded() * 10

        let refWeight = referenceWeight(for: p)
        var protein = proteinPerKg(lifestyle: p.lifestyle, goal: goal)
        if p.focus == .protein && protein.target < 1.2 {
            // Fokus Protein: moderat mehr, im Rahmen der Empfehlungen für Aktive.
            protein = (1.2, max(protein.range.lowerBound, 1.0)...max(protein.range.upperBound, 1.6))
        }
        let proteinG = (protein.target * refWeight).rounded()
        let weightNote = refWeight == p.weightKg ? "\(fmt(refWeight)) kg" : "\(fmt(refWeight)) kg Referenzgewicht (BMI 25)"
        steps.append("Eiweiß: \(fmt1(protein.target)) g × \(weightNote) = \(fmt(proteinG)) g (\(p.lifestyle.label))")

        let fatShare = p.lifestyle == .endurance ? 0.25 : 0.30
        let fatG = (kcal * fatShare / 9).rounded()
        steps.append("Fett: \(Int(fatShare * 100)) % der Energie = \(fmt(fatG)) g")

        let carbsG = max(0, ((kcal - proteinG * 4 - fatG * 9) / 4).rounded())
        steps.append("Kohlenhydrate: der Rest = \(fmt(carbsG)) g")

        let fiberG = 30.0
        steps.append("Ballaststoffe: mindestens 30 g (DGE)")

        return DailyTargets(
            kcal: kcal,
            proteinG: proteinG,
            carbsG: carbsG,
            fatG: fatG,
            fiberG: fiberG,
            proteinRangeG: (protein.range.lowerBound * refWeight).rounded()...(protein.range.upperBound * refWeight).rounded(),
            bmr: bmr,
            tdee: tdee,
            explanation: steps,
            warnings: warnings)
    }

    static func fmt(_ v: Double) -> String { String(Int(v.rounded())) }
    static func fmt1(_ v: Double) -> String {
        String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
}
