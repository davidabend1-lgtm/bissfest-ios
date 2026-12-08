import Foundation

/// Lernt aus den eigenen Mahlzeiten: Zu jedem gescannten Foto merkt sich VYORA den Merkmalsvektor
/// des Bildmodells und was am Ende gespeichert wurde (inklusive aller Korrekturen). Sieht ein neues
/// Foto einem früheren sehr ähnlich (gleiches Müsli, gleicher Teller in der Kantine), übernimmt die
/// Schätzung die damaligen Bestandteile und Mengen. Alles bleibt auf dem iPhone.
public struct PersonalFoodMemory: Codable, Equatable, Sendable {
    public struct Example: Codable, Equatable, Sendable {
        public var mealID: UUID
        public var date: Date
        public var embedding: [Float]
        public var title: String
        public var items: [FoodItem]
        /// Von der Person bestätigt oder korrigiert (nicht nur automatisch gespeichert).
        public var confirmed: Bool

        public init(mealID: UUID, date: Date, embedding: [Float], title: String, items: [FoodItem], confirmed: Bool) {
            self.mealID = mealID
            self.date = date
            self.embedding = embedding
            self.title = title
            self.items = items
            self.confirmed = confirmed
        }
    }

    public struct Match: Equatable, Sendable {
        public var example: Example
        public var similarity: Float
    }

    public private(set) var examples: [Example] = []
    public static let maxExamples = 400
    /// Ab dieser Ähnlichkeit gilt ein Foto als "dieselbe Mahlzeit wie damals".
    public static let matchThreshold: Float = 0.88

    public init(examples: [Example] = []) {
        self.examples = examples
    }

    /// Neues Beispiel merken (oder das zur selben Mahlzeit ersetzen). Älteste fallen heraus.
    public mutating func remember(_ example: Example) {
        examples.removeAll { $0.mealID == example.mealID }
        guard !example.items.isEmpty, !example.embedding.isEmpty else { return }
        examples.append(example)
        if examples.count > Self.maxExamples {
            // Zuerst unbestätigte, dann die ältesten entfernen.
            let sorted = examples.sorted { ($0.confirmed ? 1 : 0, $0.date) < ($1.confirmed ? 1 : 0, $1.date) }
            examples = Array(sorted.dropFirst(examples.count - Self.maxExamples))
        }
    }

    /// Die Mahlzeit wurde geändert (z. B. über „Ändern“): neue Bestandteile übernehmen, als bestätigt merken.
    public mutating func update(meal: Meal) {
        guard let index = examples.firstIndex(where: { $0.mealID == meal.id }) else { return }
        if meal.items.isEmpty {
            examples.remove(at: index)
            return
        }
        guard examples[index].items != meal.items || examples[index].title != meal.title else { return }
        examples[index].items = meal.items
        examples[index].title = meal.title
        examples[index].confirmed = true
    }

    public mutating func forget(mealID: UUID) {
        examples.removeAll { $0.mealID == mealID }
    }

    public mutating func removeAll() {
        examples = []
    }

    /// Ähnlichstes bestätigtes Beispiel über der Schwelle. Bei fast gleicher Ähnlichkeit gewinnt das neuere.
    public func bestMatch(for embedding: [Float], threshold: Float = Self.matchThreshold) -> Match? {
        var best: Match?
        for example in examples where example.confirmed {
            let similarity = ClipFoodClassifier.cosine(embedding, example.embedding)
            guard similarity >= threshold else { continue }
            if let current = best {
                let clearlyBetter = similarity > current.similarity + 0.01
                let aboutSameButNewer = abs(similarity - current.similarity) <= 0.01 && example.date > current.example.date
                if !(clearlyBetter || aboutSameButNewer) { continue }
            }
            best = Match(example: example, similarity: similarity)
        }
        return best
    }

    /// Schätzung aus einem früheren Beispiel: gleiche Bestandteile und Mengen, enge Spanne.
    public static func estimate(from match: Match) -> OfflineEstimator.Result {
        let items = match.example.items.map { old -> FoodItem in
            let grams = old.grams
            return FoodItem(name: old.name, grams: grams, gramsMin: (grams * 0.8).rounded(),
                            gramsMax: (grams * 1.2).rounded(), per100g: old.per100g,
                            confidence: .medium, source: .onDevice)
        }
        return OfflineEstimator.Result(title: match.example.title, items: items, looksLikeFood: true,
                                       alternatives: [], usesPersonalPortions: true)
    }
}
