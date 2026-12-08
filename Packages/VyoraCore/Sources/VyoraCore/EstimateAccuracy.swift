import Foundation

/// Wie gut schätzt VYORA Mengen vom Foto? Vergleicht die ursprüngliche Schätzung mit der Menge,
/// die die Person später bestätigt oder korrigiert hat ("Menge stimmt"). Alles auf dem Gerät.
public enum EstimateAccuracy {
    public struct Sample: Equatable, Sendable {
        public var name: String
        public var estimated: GramEstimate
        public var actual: Double

        /// Abweichung der Schätzung in Prozent der echten Menge (negativ = zu wenig geschätzt).
        public var signedError: Double { (estimated.grams - actual) / actual }
        public var withinRange: Bool { actual >= estimated.gramsMin - 0.5 && actual <= estimated.gramsMax + 0.5 }
    }

    public struct Report: Equatable, Sendable {
        public var count: Int
        /// Anteil der Fälle, in denen die echte Menge in der angezeigten Spanne lag (0…1).
        public var withinRangeShare: Double
        /// Typische Abweichung (Median des Betrags, 0…1).
        public var medianError: Double
        /// Median der Abweichung mit Vorzeichen: negativ = VYORA schätzt eher zu wenig.
        public var medianBias: Double

        /// Kurzer, wertungsfreier Satz zur Richtung.
        public var biasText: String {
            if medianBias <= -0.1 { return "Die Fotos schätzen deine Mengen eher zu klein." }
            if medianBias >= 0.1 { return "Die Fotos schätzen deine Mengen eher zu groß." }
            return "Zu groß und zu klein halten sich ungefähr die Waage."
        }
    }

    /// Ab so vielen bestätigten Mengen zeigt VYORA eine Auswertung.
    public static let minimumSamples = 5

    public static func samples(from meals: [Meal]) -> [Sample] {
        meals.flatMap { meal in
            meal.items.compactMap { item -> Sample? in
                guard let estimate = item.estimate, item.isConfirmed, item.grams > 0, estimate.grams > 0,
                      estimate.gramsMax > estimate.gramsMin else { return nil }
                return Sample(name: item.name, estimated: estimate, actual: item.grams)
            }
        }
    }

    public static func report(meals: [Meal]) -> Report? {
        let all = samples(from: meals)
        guard all.count >= minimumSamples else { return nil }
        let within = Double(all.filter(\.withinRange).count) / Double(all.count)
        return Report(count: all.count, withinRangeShare: within,
                      medianError: median(all.map { abs($0.signedError) }),
                      medianBias: median(all.map(\.signedError)))
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
}
