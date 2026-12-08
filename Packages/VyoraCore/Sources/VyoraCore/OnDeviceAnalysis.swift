import Foundation

/// Foto-Analyse mit dem Sprachmodell auf dem iPhone (Apple Intelligence, ohne Internet).
///
/// Das Modell sieht das Foto und nennt Bestandteile und Mengen. Weil ein kleines Modell bei
/// Nährwerten öfter danebenliegt, werden die Werte je 100 g wo immer möglich aus der eingebauten
/// Liste genommen (`FoodMatcher`) und sonst auf Plausibilität geprüft. Reines Foundation, damit
/// es unter Linux getestet werden kann; der Aufruf des Modells selbst steckt in der App.
public enum OnDeviceAnalysis {
    /// Antwort des Modells, unabhängig vom Framework.
    public struct Report: Equatable, Sendable {
        public struct Item: Equatable, Sendable {
            public var name: String
            public var grams: Double
            public var kcalPer100g: Double
            public var proteinPer100g: Double
            public var carbsPer100g: Double
            public var fatPer100g: Double

            public init(name: String, grams: Double, kcalPer100g: Double, proteinPer100g: Double,
                        carbsPer100g: Double, fatPer100g: Double) {
                self.name = name
                self.grams = grams
                self.kcalPer100g = kcalPer100g
                self.proteinPer100g = proteinPer100g
                self.carbsPer100g = carbsPer100g
                self.fatPer100g = fatPer100g
            }
        }

        public var isFood: Bool
        public var title: String
        public var items: [Item]

        public init(isFood: Bool, title: String, items: [Item]) {
            self.isFood = isFood
            self.title = title
            self.items = items
        }
    }

    public static let maxItems = 6

    /// Anweisung an das Modell. Kurz halten: Das Modell auf dem iPhone hat wenig Kontext,
    /// das Foto braucht den größten Teil davon.
    public static let instructions = """
    Du schätzt Mahlzeiten auf Fotos für eine Kalorien-App. Antworte auf Deutsch. \
    Zerlege die Mahlzeit in höchstens \(maxItems) sichtbare Bestandteile mit kurzem deutschem Namen \
    (z. B. "Spaghetti", "Tomatensauce", "Parmesan"). Schätze für jeden Bestandteil das Gewicht in Gramm, \
    so wie er auf dem Foto liegt (verzehrfertig). Nutze Größenvergleiche: Ein Speiseteller misst etwa 27 cm, \
    eine Gabel 19 cm, ein Glas fasst 200–300 ml, eine Dose 330 ml. Zählbares zählen (1 Ei 60 g, \
    1 Scheibe Brot 45 g, 1 Kartoffel 70 g). Gib Nährwerte je 100 g an. Sichtbares Öl, Butter oder Sauce \
    als eigenen Bestandteil aufführen. Ist kein Essen oder Getränk zu sehen, setze isFood auf false.
    """

    /// Prompt zum Foto. Die Begriffe von Apples Bilderkennung helfen dem Modell als Hinweis.
    public static func prompt(visionLabels: [OfflineEstimator.Label], hint: String?) -> String {
        var text = "Schätze diese Mahlzeit."
        let strong = visionLabels.filter { $0.confidence >= 0.1 }.prefix(8).map {
            $0.identifier.replacingOccurrences(of: "_", with: " ")
        }
        if !strong.isEmpty {
            text += " Die Bilderkennung sieht möglicherweise: \(strong.joined(separator: ", "))."
        }
        if let hint = hint?.trimmingCharacters(in: .whitespacesAndNewlines), !hint.isEmpty {
            text += " Hinweis der Person (hat Vorrang): \(FoodAnalysis.cleanText(hint, max: 200))"
        }
        return text
    }

    /// Antwort des Modells in eine geprüfte Analyse umwandeln.
    /// - Parameter typicalPortions: persönliche Mengen aus `PortionMemory`. Gibt es eine, wird sie
    ///   mit der Schätzung des Modells gemittelt und die Spanne enger.
    public static func build(_ report: Report, typicalPortions: [String: Double] = [:]) -> FoodAnalysis {
        var items: [FoodAnalysis.Item] = []
        var seen = Set<String>()
        for raw in report.items {
            let name = FoodAnalysis.cleanText(raw.name, max: 60)
            guard !name.isEmpty, raw.grams.isFinite, raw.grams > 0, seen.insert(FoodMatcher.normalize(name)).inserted
            else { continue }
            let catalog = FoodMatcher.match(name)
            var grams = min(max(raw.grams, 3), 1500)
            if let catalog {
                // Ein kleines Modell verschätzt sich gelegentlich grob: auf ¼ bis 4 Portionen begrenzen.
                grams = min(max(grams, catalog.portion / 4), catalog.portion * 4)
            }
            var spread = catalog == nil ? 0.4 : 0.3
            let personal = typicalPortions[PortionMemory.key(name)]
                ?? catalog.flatMap { typicalPortions[PortionMemory.key($0.name)] }
            if let personal {
                grams = (grams + personal) / 2
                spread = 0.25
            }
            grams = max(1, (grams / 5).rounded() * 5)
            let values = catalog?.per100g ?? plausible(raw)
            items.append(FoodAnalysis.Item(
                name: name, grams: grams,
                gramsMin: (grams * (1 - spread)).rounded(), gramsMax: (grams * (1 + spread)).rounded(),
                kcalPer100g: values.kcal, proteinPer100g: values.protein, carbsPer100g: values.carbs,
                fatPer100g: values.fat, fiberPer100g: values.fiber,
                // Aus der Liste: Art klar, Menge geschätzt. Sonst: bitte prüfen.
                confidence: catalog == nil ? .low : .medium))
            if items.count == maxItems { break }
        }
        let title = FoodAnalysis.cleanText(report.title, max: 60)
        let hasMatches = items.contains { $0.confidence == .medium }
        return FoodAnalysis(
            isFood: report.isFood && !items.isEmpty,
            title: title.isEmpty ? (items.first?.name ?? "Mahlzeit") : title,
            items: items,
            note: items.isEmpty ? "" : (hasMatches
                ? "Auf dem iPhone geschätzt (Apple Intelligence, ohne Internet). Nährwerte aus der eingebauten Liste, Mengen bitte prüfen."
                : "Auf dem iPhone geschätzt (Apple Intelligence, ohne Internet). Bitte Mengen und Nährwerte prüfen."),
            questionText: "", questionOptions: [])
    }

    /// Nährwerte eines unbekannten Bestandteils begrenzen und Energie mit den Makros abgleichen.
    static func plausible(_ item: Report.Item) -> Per100g {
        func c(_ v: Double, _ hi: Double) -> Double { v.isFinite ? min(max(v, 0), hi) : 0 }
        var protein = c(item.proteinPer100g, 90)
        var carbs = c(item.carbsPer100g, 100)
        var fat = c(item.fatPer100g, 100)
        // Mehr als 100 g Makros je 100 g sind unmöglich: anteilig kürzen.
        let sum = protein + carbs + fat
        if sum > 100 {
            protein *= 100 / sum
            carbs *= 100 / sum
            fat *= 100 / sum
        }
        let fromMacros = protein * 4 + carbs * 4 + fat * 9
        var kcal = c(item.kcalPer100g, 900)
        // Passen Energie und Makros nicht zusammen (mehr als 25 % daneben), gelten die Makros.
        if fromMacros > 0, abs(kcal - fromMacros) > max(20, fromMacros * 0.25) {
            kcal = fromMacros
        }
        return Per100g(kcal: kcal.rounded(), protein: (protein * 10).rounded() / 10,
                       carbs: (carbs * 10).rounded() / 10, fat: (fat * 10).rounded() / 10, fiber: 0)
    }
}
