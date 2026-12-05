import Foundation

/// Biologisches Geschlecht, nur für die Grundumsatz-Formel (Mifflin-St Jeor).
public enum Sex: String, Codable, CaseIterable, Sendable {
    case female, male

    public var label: String {
        switch self {
        case .female: "Frau"
        case .male: "Mann"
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

public struct Profile: Codable, Equatable, Sendable {
    public var name: String
    public var sex: Sex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double
    public var activity: ActivityLevel
    public var lifestyle: Lifestyle
    public var goal: Goal

    public init(
        name: String = "",
        sex: Sex,
        age: Int,
        heightCm: Double,
        weightKg: Double,
        activity: ActivityLevel,
        lifestyle: Lifestyle,
        goal: Goal
    ) {
        self.name = name
        self.sex = sex
        self.age = age
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.activity = activity
        self.lifestyle = lifestyle
        self.goal = goal
    }

    public var bmi: Double {
        let m = heightCm / 100
        return weightKg / (m * m)
    }

    public static let example = Profile(
        name: "David", sex: .male, age: 42, heightCm: 180, weightKg: 82,
        activity: .moderate, lifestyle: .everyday, goal: .maintain)
}
