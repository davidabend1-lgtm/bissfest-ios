import Foundation

/// Essens-Erkennung mit einem eingebetteten Bildmodell (CLIP), komplett auf dem iPhone.
///
/// Das Modell macht aus einem Foto einen Merkmalsvektor. Für jedes Lebensmittel der eingebauten
/// Liste liegt ein passender Vektor bereit (aus Beschreibungen wie "a breaded schnitzel"). Je ähnlicher
/// die Vektoren, desto wahrscheinlicher ist das Lebensmittel auf dem Foto. So erkennt die App alles,
/// was in der Liste steht, auch Gerichte wie Schnitzel, Brezel oder Käsespätzle.
/// Reines Foundation, damit es unter Linux getestet werden kann.
public enum ClipFoodClassifier {
    /// Vorab berechnete Text-Merkmale (food_labels.json aus tools/foodmodel).
    public struct Labels: Decodable, Sendable {
        public struct Entry: Decodable, Sendable {
            public var name: String
            /// "food" (Name in FoodCatalog) oder "other" (kein Essen, z. B. "a person").
            public var kind: String
            public var embedding: [Float]

            public init(name: String, kind: String, embedding: [Float]) {
                self.name = name
                self.kind = kind
                self.embedding = embedding
            }
        }

        public var logitScale: Float
        public var entries: [Entry]

        public init(logitScale: Float, entries: [Entry]) {
            self.logitScale = logitScale
            self.entries = entries
        }

        public static func decode(_ data: Data) throws -> Labels {
            try JSONDecoder().decode(Labels.self, from: data)
        }
    }

    /// Merkmale eines Fotos: das ganze Bild, der auffälligste Ausschnitt (meist der Teller)
    /// und Teilstücke davon (für mehrere Bestandteile auf einem Teller).
    public struct ImageFeatures: Sendable {
        public var full: [Float]
        public var salient: [Float]?
        public var parts: [[Float]]

        public init(full: [Float], salient: [Float]? = nil, parts: [[Float]] = []) {
            self.full = full
            self.salient = salient
            self.parts = parts
        }

        /// Ein Vektor für das ganze Foto (für den Vergleich mit früheren Mahlzeiten).
        public var combined: [Float] {
            guard let salient else { return normalized(full) }
            return normalized(zip(full, salient).map { $0 + $1 })
        }
    }

    public struct Ranked: Equatable, Sendable {
        public var name: String
        public var isFood: Bool
        public var probability: Double
    }

    public static func normalized(_ v: [Float]) -> [Float] {
        let norm = sqrt(v.reduce(0) { $0 + $1 * $1 })
        return norm > 0 ? v.map { $0 / norm } : v
    }

    public static func cosine(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot: Float = 0, na: Float = 0, nb: Float = 0
        for i in a.indices {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        return na > 0 && nb > 0 ? dot / (na.squareRoot() * nb.squareRoot()) : 0
    }

    /// Wahrscheinlichkeit je Eintrag (Softmax über alle Einträge), absteigend sortiert.
    public static func rank(_ image: [Float], labels: Labels) -> [Ranked] {
        let v = normalized(image)
        let logits = labels.entries.map { Double(labels.logitScale * cosine(v, $0.embedding)) }
        let maxLogit = logits.max() ?? 0
        let exps = logits.map { exp($0 - maxLogit) }
        let sum = exps.reduce(0, +)
        return zip(labels.entries, exps)
            .map { Ranked(name: $0.name, isFood: $0.kind == "food", probability: sum > 0 ? $1 / sum : 0) }
            .sorted { $0.probability > $1.probability }
    }

    /// Mittel mehrerer Ranglisten (gleiche Einträge).
    static func average(_ lists: [[Ranked]]) -> [Ranked] {
        var total: [String: (Bool, Double)] = [:]
        for list in lists {
            for r in list {
                total[r.name, default: (r.isFood, 0)].1 += r.probability / Double(lists.count)
            }
        }
        return total.map { Ranked(name: $0.key, isFood: $0.value.0, probability: $0.value.1) }
            .sorted { $0.probability > $1.probability || ($0.probability == $1.probability && $0.name < $1.name) }
    }

    /// Lebensmittel, die eher Beilage oder Zutat sind: sie kommen als weiterer Bestandteil in Frage.
    static let sideDishes: Set<String> = [
        "Pommes frites", "Salat mit Gemüse", "Gemüse, gedünstet", "Reis, gekocht", "Kartoffeln, gekocht",
        "Kartoffelpüree", "Bratkartoffeln", "Kartoffelsalat", "Nudeln, gekocht", "Spinat", "Tomate", "Gurke",
        "Karotte", "Mais", "Champignons, gebraten", "Avocado", "Brötchen, Weizen", "Vollkornbrot", "Spiegelei",
        "Ei, gekocht", "Speck, gebraten", "Ketchup", "Mayonnaise", "Salatdressing (Essig-Öl)", "Paprika, rot",
        "Edamame", "Toastbrot", "Butter", "Gouda, 45 %", "Schinken", "Salami", "Mozzarella", "Feta",
        "Erdbeeren", "Beeren, gemischt", "Banane", "Apfel", "Joghurt, 3,5 %", "Kaffee, schwarz", "Cappuccino",
    ]

    /// Schätzung aus den Merkmalen eines Fotos.
    /// - Parameters:
    ///   - typicalPortions: persönliche Mengen aus `PortionMemory`.
    public static func estimate(_ features: ImageFeatures, labels: Labels, catalog: [CatalogFood] = FoodCatalog.all,
                                typicalPortions: [String: Double] = [:]) -> OfflineEstimator.Result {
        var lists = [rank(features.full, labels: labels)]
        if let salient = features.salient { lists.append(rank(salient, labels: labels)) }
        let overall = average(lists)
        let foodOnly = overall.filter(\.isFood)
        let foodShare = foodOnly.reduce(0) { $0 + $1.probability }
        func food(_ name: String) -> CatalogFood? { catalog.first { $0.name == name } }

        // Kein Essen: Nicht-Essen-Klassen überwiegen deutlich.
        guard foodShare >= 0.35, let top = foodOnly.first, let main = food(top.name) else {
            return OfflineEstimator.Result(title: "Mahlzeit", items: [], looksLikeFood: false,
                                           alternatives: foodOnly.prefix(8).compactMap { food($0.name) })
        }
        // Wahrscheinlichkeit unter den Lebensmitteln (ohne Nicht-Essen-Anteil).
        let mainShare = top.probability / foodShare

        var picked = [main]
        // Weitere Bestandteile: Teilstücke, deren klarer Favorit eine andere Beilage ist,
        // die auch im ganzen Bild eine Rolle spielt.
        var partVotes: [String: Int] = [:]
        for part in features.parts {
            guard let best = rank(part, labels: labels).first, best.isFood, best.probability >= 0.45,
                  best.name != main.name, sideDishes.contains(best.name) else { continue }
            partVotes[best.name, default: 0] += 1
        }
        let overallShare = Dictionary(uniqueKeysWithValues: overall.map { ($0.name, $0.probability / foodShare) })
        for (name, votes) in partVotes.sorted(by: { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) })
        where picked.count < 3 && (votes >= 2 || (overallShare[name] ?? 0) >= 0.08) {
            if let extra = food(name), !picked.contains(extra) { picked.append(extra) }
        }

        let items = picked.enumerated().map { index, food -> FoodItem in
            let personal = typicalPortions[PortionMemory.key(food.name)]
            let grams = personal ?? food.portion
            let spread = personal == nil ? 0.35 : 0.25
            let confidence: Confidence = index == 0 && mainShare >= 0.5 ? .medium : .low
            return FoodItem(name: food.name, grams: grams,
                            gramsMin: (grams * (1 - spread)).rounded(), gramsMax: (grams * (1 + spread)).rounded(),
                            per100g: food.per100g, confidence: confidence, source: .onDevice)
        }
        let alternatives = foodOnly.dropFirst().prefix(12).compactMap { food($0.name) }
            .filter { !picked.contains($0) }
        let title = main.name.components(separatedBy: ",").first ?? main.name
        return OfflineEstimator.Result(
            title: title, items: items, looksLikeFood: true, alternatives: Array(alternatives.prefix(8)),
            usesPersonalPortions: picked.contains { typicalPortions[PortionMemory.key($0.name)] != nil })
    }

    /// Die wahrscheinlichsten Lebensmittel als Hinweis für andere Schätzer (z. B. Apple Intelligence).
    public static func hints(_ features: ImageFeatures, labels: Labels, count: Int = 5) -> [OfflineEstimator.Label] {
        var lists = [rank(features.full, labels: labels)]
        if let salient = features.salient { lists.append(rank(salient, labels: labels)) }
        return average(lists).filter(\.isFood).prefix(count).map { OfflineEstimator.Label($0.name, $0.probability) }
    }
}
