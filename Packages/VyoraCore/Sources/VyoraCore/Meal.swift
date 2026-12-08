import Foundation

/// Nährwerte je 100 g.
public struct Per100g: Codable, Equatable, Sendable {
    public var kcal: Double
    public var protein: Double
    public var carbs: Double
    public var fat: Double
    public var fiber: Double

    public init(kcal: Double, protein: Double, carbs: Double, fat: Double, fiber: Double) {
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
    }
}

/// Summe von Nährwerten (absolut).
public struct Nutrients: Codable, Equatable, Sendable {
    public var kcal: Double
    public var protein: Double
    public var carbs: Double
    public var fat: Double
    public var fiber: Double

    public init(kcal: Double = 0, protein: Double = 0, carbs: Double = 0, fat: Double = 0, fiber: Double = 0) {
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
    }

    public static let zero = Nutrients()

    public static func + (a: Nutrients, b: Nutrients) -> Nutrients {
        Nutrients(kcal: a.kcal + b.kcal, protein: a.protein + b.protein, carbs: a.carbs + b.carbs,
                  fat: a.fat + b.fat, fiber: a.fiber + b.fiber)
    }
}

/// Wie sicher die Schätzung ist.
public enum Confidence: String, Codable, CaseIterable, Sendable {
    case high, medium, low

    public var label: String {
        switch self {
        case .high: "Sicher erkannt"
        case .medium: "Portion geschätzt"
        case .low: "Bitte prüfen"
        }
    }
}

/// Woher ein Wert stammt. VYORA zeigt das bei jeder Mahlzeit, damit klar bleibt,
/// was geschätzt, nachgeschlagen oder selbst eingegeben ist.
public enum ValueSource: String, Codable, CaseIterable, Sendable {
    /// Bestandteil und Portion per KI vom Foto geschätzt (Nährwerte je 100 g ebenfalls geschätzt).
    case aiPhoto
    /// Grobe Schätzung auf dem iPhone ohne Internet (Bilderkennung + eingebaute Liste).
    case onDevice
    /// Aus der Lebensmittel-Liste mit Standardportion bzw. selbst eingestellter Menge.
    case database
    /// Aus einem Rezept von VYORA.
    case recipe
    /// Von der Nährwerttabelle einer Verpackung gelesen (Texterkennung auf dem iPhone).
    case packaging

    public var label: String {
        switch self {
        case .aiPhoto: "Foto · KI-Schätzung"
        case .onDevice: "Foto · auf dem iPhone geschätzt"
        case .database: "Datenbank"
        case .recipe: "Rezept · Datenbank"
        case .packaging: "Packung · Nährwerttabelle"
        }
    }

    public var isEstimate: Bool { self == .aiPhoto || self == .onDevice }
}

/// Die ursprüngliche Mengen-Schätzung vom Foto. Bleibt beim Korrigieren erhalten, damit VYORA
/// zeigen kann, wie gut die Schätzungen im Vergleich zu bestätigten Mengen sind.
public struct GramEstimate: Codable, Equatable, Sendable {
    public var grams: Double
    public var gramsMin: Double
    public var gramsMax: Double

    public init(grams: Double, gramsMin: Double, gramsMax: Double) {
        self.grams = grams
        self.gramsMin = gramsMin
        self.gramsMax = gramsMax
    }
}

/// Ein Bestandteil einer Mahlzeit, z. B. "Spaghetti, gekocht".
public struct FoodItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// Geschätzte bzw. eingestellte Menge.
    public var grams: Double
    /// Plausible Spanne der Menge laut Schätzung (für die Kalorien-Spanne).
    public var gramsMin: Double
    public var gramsMax: Double
    public var per100g: Per100g
    public var confidence: Confidence
    /// Herkunft (fehlt bei älteren Einträgen).
    public var source: ValueSource?
    /// Ursprüngliche Schätzung vom Foto (nur bei Foto-Schätzungen, fehlt bei älteren Einträgen).
    public var estimate: GramEstimate?

    public init(id: UUID = UUID(), name: String, grams: Double, gramsMin: Double? = nil, gramsMax: Double? = nil,
                per100g: Per100g, confidence: Confidence = .high, source: ValueSource? = nil,
                estimate: GramEstimate? = nil) {
        self.id = id
        self.name = name
        self.grams = grams
        self.gramsMin = gramsMin ?? grams
        self.gramsMax = gramsMax ?? grams
        self.per100g = per100g
        self.confidence = confidence
        self.source = source
        self.estimate = estimate
    }

    /// Dieselbe Menge als ursprüngliche Foto-Schätzung merken.
    public func keepingEstimate() -> FoodItem {
        var copy = self
        copy.estimate = GramEstimate(grams: grams, gramsMin: gramsMin, gramsMax: gramsMax)
        return copy
    }

    /// Menge wurde bestätigt oder abgewogen (keine Spanne mehr).
    public var isConfirmed: Bool { gramsMin == gramsMax }

    public var nutrients: Nutrients {
        let f = grams / 100
        return Nutrients(kcal: per100g.kcal * f, protein: per100g.protein * f, carbs: per100g.carbs * f,
                         fat: per100g.fat * f, fiber: per100g.fiber * f)
    }

    /// Kalorien-Spanne aus der Mengen-Spanne. Hat jemand die Menge selbst eingestellt,
    /// wird die Spanne um die neue Menge herum mitverschoben.
    public var kcalRange: ClosedRange<Double> {
        let lo = min(gramsMin, grams) * per100g.kcal / 100
        let hi = max(gramsMax, grams) * per100g.kcal / 100
        return lo...hi
    }

    /// Menge ändern und die Unsicherheit proportional mitnehmen.
    public mutating func setGrams(_ newValue: Double) {
        let g = max(0, newValue)
        if grams > 0 {
            let factor = g / grams
            gramsMin *= factor
            gramsMax *= factor
        } else {
            gramsMin = g
            gramsMax = g
        }
        grams = g
    }

    /// Die Menge wurde abgewogen oder bestätigt: keine Unsicherheit mehr.
    public mutating func confirm() {
        gramsMin = grams
        gramsMax = grams
        confidence = .high
    }
}

public enum MealType: String, Codable, CaseIterable, Sendable {
    case breakfast, lunch, dinner, snack

    public var label: String {
        switch self {
        case .breakfast: "Frühstück"
        case .lunch: "Mittagessen"
        case .dinner: "Abendessen"
        case .snack: "Snack"
        }
    }

    public var symbol: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .lunch: "sun.max.fill"
        case .dinner: "moon.stars.fill"
        case .snack: "carrot.fill"
        }
    }

    /// Vorschlag nach Uhrzeit.
    public static func suggested(hour: Int) -> MealType {
        switch hour {
        case 4..<11: .breakfast
        case 11..<15: .lunch
        case 17..<23: .dinner
        default: .snack
        }
    }
}

public struct Meal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var title: String
    public var type: MealType
    public var items: [FoodItem]
    /// Dateiname des Fotos im App-Ordner (nur auf dem Gerät).
    public var photoFile: String?
    /// Kurzer Hinweis aus der Analyse, z. B. "Sauce enthält vermutlich Sahne".
    public var note: String?
    /// Offline nur grob geschätzt: wird genauer analysiert, sobald Internet da ist.
    public var pendingAnalysis: Bool?

    public var isPending: Bool { pendingAnalysis ?? false }

    public init(id: UUID = UUID(), date: Date, title: String, type: MealType, items: [FoodItem],
                photoFile: String? = nil, note: String? = nil, pendingAnalysis: Bool? = nil) {
        self.id = id
        self.date = date
        self.title = title
        self.type = type
        self.items = items
        self.photoFile = photoFile
        self.note = note
        self.pendingAnalysis = pendingAnalysis
    }

    public var nutrients: Nutrients {
        items.reduce(.zero) { $0 + $1.nutrients }
    }

    public var kcalRange: ClosedRange<Double> {
        let lo = items.reduce(0) { $0 + $1.kcalRange.lowerBound }
        let hi = items.reduce(0) { $0 + $1.kcalRange.upperBound }
        return lo...hi
    }

    /// Wichtigste Herkunft der Mahlzeit: geschätzt schlägt nachgeschlagen.
    public var source: ValueSource {
        let sources = items.compactMap(\.source)
        if sources.contains(.aiPhoto) { return .aiPhoto }
        if sources.contains(.onDevice) { return .onDevice }
        if !sources.isEmpty, sources.allSatisfy({ $0 == .recipe }) { return .recipe }
        if !sources.isEmpty, sources.allSatisfy({ $0 == .packaging }) { return .packaging }
        return photoFile != nil && sources.isEmpty ? .aiPhoto : .database
    }

    /// Schwächste Sicherheit aller Bestandteile.
    public var confidence: Confidence {
        if items.contains(where: { $0.confidence == .low }) { return .low }
        if items.contains(where: { $0.confidence == .medium }) { return .medium }
        return .high
    }
}
