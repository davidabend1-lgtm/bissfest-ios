import Foundation

/// Berechnungsgrundlage für die Grundumsatz-Formel (Mifflin-St Jeor). Optional:
/// ohne Angabe rechnet VYORA mit dem Mittelwert beider Formeln.
public enum Sex: String, Codable, CaseIterable, Sendable {
    case female, male, unspecified

    public var label: String {
        switch self {
        case .female: "Weiblich"
        case .male: "Männlich"
        case .unspecified: "Keine Angabe"
        }
    }

    /// Konstante der Mifflin-St-Jeor-Formel.
    public var bmrOffset: Double {
        switch self {
        case .female: -161
        case .male: 5
        case .unspecified: -78
        }
    }

    /// Untergrenze für Tagesziele (kcal).
    public var kcalFloor: Double {
        switch self {
        case .female: 1200
        case .male: 1500
        case .unspecified: 1350
        }
    }
}

/// Körperliche Aktivität als PAL-Wert (Physical Activity Level, wie bei der DGE).
/// Gesamtumsatz = Grundumsatz × PAL.
public enum ActivityLevel: String, Codable, CaseIterable, Sendable {
    case low, moderate, high, veryHigh

    public var pal: Double {
        switch self {
        case .low: 1.4
        case .moderate: 1.6
        case .high: 1.8
        case .veryHigh: 2.0
        }
    }

    public var label: String {
        switch self {
        case .low: "Wenig Bewegung"
        case .moderate: "Etwas Bewegung"
        case .high: "Aktiv"
        case .veryHigh: "Sehr aktiv"
        }
    }

    public var detail: String {
        switch self {
        case .low: "Bürojob, kaum Sport"
        case .moderate: "Bürojob plus 2–3× Sport pro Woche, oder viel auf den Beinen"
        case .high: "Körperliche Arbeit oder 4–5× Training pro Woche"
        case .veryHigh: "Leistungssport oder harte körperliche Arbeit plus Training"
        }
    }
}

/// Lebensphase bzw. Art der Belastung. Bestimmt vor allem den Eiweißbedarf und die Verteilung.
public enum Lifestyle: String, Codable, CaseIterable, Sendable {
    /// Erwachsene ohne besonderen Sport (DGE: 0,8 g Eiweiß je kg).
    case everyday
    /// Ab 65 Jahren (DGE: 1,0 g Eiweiß je kg, gegen Muskelabbau).
    case senior
    /// Kraftsport, Muskelaufbau (ISSN: 1,4–2,0 g/kg, Ziel 1,8).
    case strength
    /// Ausdauersport (1,2–1,6 g/kg, mehr Kohlenhydrate).
    case endurance

    public var label: String {
        switch self {
        case .everyday: "Alltag"
        case .senior: "Ab 65"
        case .strength: "Kraftsport"
        case .endurance: "Ausdauersport"
        }
    }

    public var symbol: String {
        switch self {
        case .everyday: "figure.walk"
        case .senior: "figure.walk.motion"
        case .strength: "dumbbell.fill"
        case .endurance: "figure.run"
        }
    }

    public var pitch: String {
        switch self {
        case .everyday: "Ausgewogen satt werden, ohne Zählzwang."
        case .senior: "Mehr Eiweiß, damit Muskeln und Kraft bleiben."
        case .strength: "Genug Eiweiß und Energie für Muskelaufbau."
        case .endurance: "Kohlenhydrate als Treibstoff, Eiweiß für die Erholung."
        }
    }

    /// Vorschlag nach Alter: ab 65 die Senioren-Werte.
    public static func suggested(forAge age: Int) -> Lifestyle {
        age >= 65 ? .senior : .everyday
    }
}

public enum Goal: String, Codable, CaseIterable, Sendable {
    case lose, maintain, gain

    public var label: String {
        switch self {
        case .lose: "Abnehmen"
        case .maintain: "Gewicht halten"
        case .gain: "Aufbauen"
        }
    }
}

/// Was der Person wichtig ist (Onboarding). Neutral formuliert, nicht nur Gewicht.
public enum NutritionFocus: String, Codable, CaseIterable, Sendable {
    case balance, energy, protein, weight, custom

    public var label: String {
        switch self {
        case .balance: "Ausgewogen essen"
        case .energy: "Energiezufuhr im Blick"
        case .protein: "Mehr Protein"
        case .weight: "Gewichtsziel"
        case .custom: "Eigenes Ziel"
        }
    }

    public var shortLabel: String {
        switch self {
        case .balance: "Ausgewogen"
        case .energy: "Energie"
        case .protein: "Protein"
        case .weight: "Gewicht"
        case .custom: "Eigenes"
        }
    }

    public var detail: String {
        switch self {
        case .balance: "Gute Balance im Alltag"
        case .energy: "Verstehen, wie viel du isst"
        case .protein: "Für Aktivität und Sättigung"
        case .weight: "Moderat und nachhaltig"
        case .custom: "Du legst die Werte selbst fest"
        }
    }
}

/// Ernährungsweise für Vorschläge.
public enum DietPattern: String, Codable, CaseIterable, Sendable {
    case none, vegetarian, vegan, pescetarian

    public var label: String {
        switch self {
        case .none: "Keine Vorgabe"
        case .vegetarian: "Vegetarisch"
        case .vegan: "Vegan"
        case .pescetarian: "Pescetarisch"
        }
    }
}

/// Allergien und Ausschlüsse. VYORA leitet sie nie sicher aus Fotos ab, sondern nutzt sie nur
/// für Rezeptvorschläge mit bekannter Zutatenliste.
public enum Allergen: String, Codable, CaseIterable, Sendable {
    case nuts, gluten, lactose, egg, fish, soy

    public var label: String {
        switch self {
        case .nuts: "Nüsse"
        case .gluten: "Gluten"
        case .lactose: "Laktose"
        case .egg: "Ei"
        case .fish: "Fisch"
        case .soy: "Soja"
        }
    }
}

public struct Profile: Codable, Equatable, Sendable {
    public var name: String
    public var sex: Sex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double
    public var activity: ActivityLevel
    public var lifestyle: Lifestyle
    public var goal: Goal
    public var focus: NutritionFocus
    /// Kalorienbudget anzeigen. Aus: Fokus auf Nährstoffe und Gewohnheiten.
    public var showsCalorieBudget: Bool
    public var diet: DietPattern
    public var exclusions: Set<Allergen>
    /// Eigenes Tagesziel in kcal (überschreibt die Berechnung, mit Untergrenze).
    public var customKcal: Double?
    /// Körperdaten übersprungen: Ziele beruhen auf Standardwerten.
    public var usesDefaultBodyData: Bool

    public init(
        name: String = "",
        sex: Sex,
        age: Int,
        heightCm: Double,
        weightKg: Double,
        activity: ActivityLevel,
        lifestyle: Lifestyle,
        goal: Goal,
        focus: NutritionFocus = .balance,
        showsCalorieBudget: Bool = true,
        diet: DietPattern = .none,
        exclusions: Set<Allergen> = [],
        customKcal: Double? = nil,
        usesDefaultBodyData: Bool = false
    ) {
        self.name = name
        self.sex = sex
        self.age = age
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.activity = activity
        self.lifestyle = lifestyle
        self.goal = goal
        self.focus = focus
        self.showsCalorieBudget = showsCalorieBudget
        self.diet = diet
        self.exclusions = exclusions
        self.customKcal = customKcal
        self.usesDefaultBodyData = usesDefaultBodyData
    }

    enum CodingKeys: String, CodingKey {
        case name, sex, age, heightCm, weightKg, activity, lifestyle, goal
        case focus, showsCalorieBudget, diet, exclusions, customKcal, usesDefaultBodyData
    }

    /// Ältere gespeicherte Profile (ohne die VYORA-Felder) bleiben lesbar.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        sex = try c.decode(Sex.self, forKey: .sex)
        age = try c.decode(Int.self, forKey: .age)
        heightCm = try c.decode(Double.self, forKey: .heightCm)
        weightKg = try c.decode(Double.self, forKey: .weightKg)
        activity = try c.decode(ActivityLevel.self, forKey: .activity)
        lifestyle = try c.decode(Lifestyle.self, forKey: .lifestyle)
        goal = try c.decode(Goal.self, forKey: .goal)
        focus = try c.decodeIfPresent(NutritionFocus.self, forKey: .focus) ?? .balance
        showsCalorieBudget = try c.decodeIfPresent(Bool.self, forKey: .showsCalorieBudget) ?? true
        diet = try c.decodeIfPresent(DietPattern.self, forKey: .diet) ?? .none
        exclusions = try c.decodeIfPresent(Set<Allergen>.self, forKey: .exclusions) ?? []
        customKcal = try c.decodeIfPresent(Double.self, forKey: .customKcal)
        usesDefaultBodyData = try c.decodeIfPresent(Bool.self, forKey: .usesDefaultBodyData) ?? false
    }

    /// Unter 18 zeigt VYORA kein Kalorienbudget, unabhängig von der Einstellung.
    public var isMinor: Bool { age < 18 }

    /// Ob das Kalorienbudget tatsächlich gezeigt wird.
    public var calorieBudgetVisible: Bool { showsCalorieBudget && !isMinor }

    /// Standardprofil, wenn jemand die Körperdaten überspringt.
    public static func defaults(focus: NutritionFocus = .balance) -> Profile {
        Profile(sex: .unspecified, age: 35, heightCm: 170, weightKg: 70, activity: .moderate,
                lifestyle: .everyday, goal: .maintain, focus: focus, usesDefaultBodyData: true)
    }

    public var bmi: Double {
        let m = heightCm / 100
        return weightKg / (m * m)
    }

    public static let example = Profile(
        name: "Alex", sex: .male, age: 42, heightCm: 180, weightKg: 82,
        activity: .moderate, lifestyle: .everyday, goal: .maintain)
}
