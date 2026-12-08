import Foundation

/// Ergebnis der Foto-Analyse, wie es das Modell als JSON liefert.
public struct FoodAnalysis: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var name: String
        public var grams: Double
        public var gramsMin: Double
        public var gramsMax: Double
        public var kcalPer100g: Double
        public var proteinPer100g: Double
        public var carbsPer100g: Double
        public var fatPer100g: Double
        public var fiberPer100g: Double
        public var confidence: Confidence

        public init(name: String, grams: Double, gramsMin: Double, gramsMax: Double, kcalPer100g: Double,
                    proteinPer100g: Double, carbsPer100g: Double, fatPer100g: Double, fiberPer100g: Double,
                    confidence: Confidence) {
            self.name = name
            self.grams = grams
            self.gramsMin = gramsMin
            self.gramsMax = gramsMax
            self.kcalPer100g = kcalPer100g
            self.proteinPer100g = proteinPer100g
            self.carbsPer100g = carbsPer100g
            self.fatPer100g = fatPer100g
            self.fiberPer100g = fiberPer100g
            self.confidence = confidence
        }

        enum CodingKeys: String, CodingKey {
            case name, grams, confidence
            case gramsMin = "grams_min", gramsMax = "grams_max"
            case kcalPer100g = "kcal_per_100g", proteinPer100g = "protein_per_100g"
            case carbsPer100g = "carbs_per_100g", fatPer100g = "fat_per_100g", fiberPer100g = "fiber_per_100g"
        }
    }

    /// Eine Antwortmöglichkeit auf die Rückfrage, mit Änderung der Nährwerte.
    public struct Option: Codable, Equatable, Sendable {
        public var label: String
        public var kcalDelta: Double
        public var proteinDelta: Double
        public var carbsDelta: Double
        public var fatDelta: Double

        public init(label: String, kcalDelta: Double, proteinDelta: Double, carbsDelta: Double, fatDelta: Double) {
            self.label = label
            self.kcalDelta = kcalDelta
            self.proteinDelta = proteinDelta
            self.carbsDelta = carbsDelta
            self.fatDelta = fatDelta
        }

        enum CodingKeys: String, CodingKey {
            case label
            case kcalDelta = "kcal_delta", proteinDelta = "protein_delta"
            case carbsDelta = "carbs_delta", fatDelta = "fat_delta"
        }
    }

    public var isFood: Bool
    public var title: String
    public var items: [Item]
    public var note: String
    /// Eine Rückfrage, die die Schätzung am stärksten verbessert (leer, wenn keine nötig).
    public var questionText: String
    public var questionOptions: [Option]

    enum CodingKeys: String, CodingKey {
        case title, items, note
        case isFood = "is_food", questionText = "question_text", questionOptions = "question_options"
    }

    public init(isFood: Bool, title: String, items: [Item], note: String, questionText: String, questionOptions: [Option]) {
        self.isFood = isFood
        self.title = title
        self.items = items
        self.note = note
        self.questionText = questionText
        self.questionOptions = questionOptions
    }

    public static func decode(_ data: Data) throws -> FoodAnalysis {
        try JSONDecoder().decode(FoodAnalysis.self, from: data).sanitized()
    }

    /// Antworten aus dem Internet nie blind übernehmen: Anzahl, Textlänge und Zahlen begrenzen,
    /// Steuerzeichen entfernen. Schützt Anzeige und Speicher vor unsinnigen oder manipulierten Werten.
    public func sanitized() -> FoodAnalysis {
        func delta(_ v: Double, _ limit: Double) -> Double { clamp(v, -limit, limit) }
        return FoodAnalysis(
            isFood: isFood,
            title: Self.cleanText(title, max: 80),
            items: items.prefix(Self.maxItems).map { i in
                var item = i
                item.name = Self.cleanText(i.name, max: 80)
                return item
            },
            note: Self.cleanText(note, max: 400),
            questionText: Self.cleanText(questionText, max: 200),
            questionOptions: questionOptions.prefix(Self.maxOptions).map { o in
                Option(label: Self.cleanText(o.label, max: 80), kcalDelta: delta(o.kcalDelta, 2000),
                       proteinDelta: delta(o.proteinDelta, 200), carbsDelta: delta(o.carbsDelta, 300),
                       fatDelta: delta(o.fatDelta, 200))
            })
    }

    public static let maxItems = 12
    public static let maxOptions = 4

    /// Text auf eine Zeile ohne Steuerzeichen bringen und kürzen.
    public static func cleanText(_ text: String, max: Int) -> String {
        let scalars = text.unicodeScalars.map { scalar -> Character in
            CharacterSet.controlCharacters.contains(scalar) || CharacterSet.newlines.contains(scalar)
                ? " " : Character(scalar)
        }
        let flat = String(scalars).split(whereSeparator: { $0 == " " }).joined(separator: " ")
        return flat.count > max ? String(flat.prefix(max - 1)) + "…" : flat
    }

    /// In eine Mahlzeit umwandeln. Unsinnige Werte (negativ, riesig) werden begrenzt.
    public func makeMeal(date: Date, type: MealType, photoFile: String?, source: ValueSource = .aiPhoto) -> Meal {
        let foodItems = items.map { i -> FoodItem in
            let grams = clamp(i.grams, 0, 3000)
            let lo = clamp(min(i.gramsMin, grams), 0, 3000)
            let hi = clamp(max(i.gramsMax, grams), 0, 3000)
            return FoodItem(
                name: i.name, grams: grams.rounded(), gramsMin: lo.rounded(), gramsMax: hi.rounded(),
                per100g: Per100g(kcal: clamp(i.kcalPer100g, 0, 900), protein: clamp(i.proteinPer100g, 0, 100),
                                 carbs: clamp(i.carbsPer100g, 0, 100), fat: clamp(i.fatPer100g, 0, 100),
                                 fiber: clamp(i.fiberPer100g, 0, 100)),
                confidence: i.confidence, source: source).keepingEstimate()
        }
        return Meal(date: date, title: title, type: type, items: foodItems, photoFile: photoFile,
                    note: note.isEmpty ? nil : note)
    }

    /// Gewählte Antwort als eigener Posten, damit sie sichtbar und rückgängig zu machen bleibt.
    public static func adjustmentItem(for option: Option) -> FoodItem {
        let o = FoodAnalysis(isFood: true, title: "", items: [], note: "", questionText: "",
                             questionOptions: [option]).sanitized().questionOptions[0]
        return FoodItem(name: o.label, grams: 100,
                 per100g: Per100g(kcal: o.kcalDelta, protein: o.proteinDelta,
                                  carbs: o.carbsDelta, fat: o.fatDelta, fiber: 0),
                 confidence: .medium, source: .aiPhoto)
    }
}

private func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
    guard v.isFinite else { return lo }
    return min(max(v, lo), hi)
}

/// Baut die Anfrage an die Claude-API (Messages API) und liest die Antwort.
/// Reines Foundation, damit es auch unter Linux getestet werden kann.
public enum ClaudeFoodRequest {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    public static let model = "claude-opus-5-5"
    public static let apiVersion = "2026-10-21"
    /// Bei einer Ablehnung durch Sicherheitsfilter beantwortet die API die Anfrage selbst mit einem Ersatzmodell.
    public static let fallbackBeta = "server-side-fallback-2026-07-01"

    public static let systemPrompt = """
    Du bist die Nährwert-Analyse der App VYORA. Du bekommst ein Foto einer Mahlzeit \
    (manchmal mit einem Hinweis der Person) und schätzt die Bestandteile, ihre Mengen in Gramm \
    und die Nährwerte je 100 g.

    Regeln:
    - Zerlege die Mahlzeit in sichtbare Bestandteile (z. B. Nudeln, Sauce, Käse, Salat). \
    Höchstens 8 Bestandteile, Kleinkram zusammenfassen.
    - Namen auf Deutsch, kurz und mit Zubereitung, z. B. "Spaghetti, gekocht".
    - Menge: beste Schätzung in Gramm (verzehrfertig) plus eine ehrliche Spanne grams_min bis grams_max. \
    Das Gewicht ist genauso wichtig wie die Erkennung. Gehe so vor: \
    1. Größenvergleich suchen: Ein flacher Speiseteller misst meist 26–28 cm, ein Frühstücksteller 19–21 cm, \
    eine Gabel etwa 19 cm, ein Esslöffel 17 cm, eine Hand 8–9 cm breit, eine Getränkedose 12 cm hoch. \
    2. Fläche und Höhe jedes Bestandteils abschätzen (z. B. "bedeckt ein Drittel des Tellers, 2–3 cm hoch") \
    und über eine typische Dichte in Gramm umrechnen. \
    3. Zählbares zählen und mit typischem Stückgewicht rechnen (z. B. 3 Kartoffeln à 70 g, 1 Ei 60 g, \
    1 Scheibe Brot 45 g). \
    4. Bei Verpackungen mit lesbarer Angabe (Gewicht, Nährwerttabelle) diese verwenden und confidence high setzen. \
    Ohne Größenvergleich die Spanne breiter machen.
    - Nährwerte je 100 g für den zubereiteten Zustand, angelehnt an den Bundeslebensmittelschlüssel \
    bzw. übliche Nährwerttabellen.
    - Verstecktes Fett (Öl, Butter, Sahne, Dressing) ist die häufigste Fehlerquelle: Foto-Schätzungen \
    liegen bei Energie und vor allem Fett erfahrungsgemäß zu niedrig. Ist etwas gebraten, glänzt es \
    oder hat es Dressing, führe das Fett als eigenen Bestandteil auf und lass die Spanne nach oben offen. Wenn es eine Frage gibt, \
    die die Schätzung am stärksten verbessert (z. B. "Mit Öl gebraten?", "Normale oder Light-Mayo?"), \
    stelle genau eine in question_text mit 2–3 Antworten in question_options. Jede Antwort gibt an, \
    wie sich die Nährwerte der ganzen Mahlzeit gegenüber deiner Schätzung ändern (0, wenn deine Schätzung \
    schon dieser Antwort entspricht). Wenn keine Frage nötig ist: question_text leer, question_options leer.
    - confidence: high, wenn Art und Menge klar sind; medium bei üblicher Unsicherheit; low, wenn \
    vieles verdeckt ist.
    - title: kurzer Name der Mahlzeit, z. B. "Spaghetti Bolognese".
    - note: ein kurzer hilfreicher Satz (z. B. was du angenommen hast), sonst leer.
    - Ist kein Essen oder Getränk zu sehen: is_food false, items leer, und in note ein freundlicher Satz.
    - Hinweise der Person haben Vorrang vor deiner Einschätzung des Fotos.
    - Leite keine Allergene als sicher aus dem Foto ab und behaupte keine exakten Grammzahlen: \
    Mengen sind immer Schätzungen mit Spanne.
    """

    public static var outputSchema: [String: Any] {
        let number: [String: Any] = ["type": "number"]
        let item: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["name", "grams", "grams_min", "grams_max", "kcal_per_100g", "protein_per_100g",
                         "carbs_per_100g", "fat_per_100g", "fiber_per_100g", "confidence"],
            "properties": [
                "name": ["type": "string"],
                "grams": number, "grams_min": number, "grams_max": number,
                "kcal_per_100g": number, "protein_per_100g": number, "carbs_per_100g": number,
                "fat_per_100g": number, "fiber_per_100g": number,
                "confidence": ["type": "string", "enum": ["high", "medium", "low"]],
            ] as [String: Any],
        ]
        let option: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["label", "kcal_delta", "protein_delta", "carbs_delta", "fat_delta"],
            "properties": [
                "label": ["type": "string"],
                "kcal_delta": number, "protein_delta": number, "carbs_delta": number, "fat_delta": number,
            ] as [String: Any],
        ]
        return [
            "type": "object",
            "additionalProperties": false,
            "required": ["is_food", "title", "items", "note", "question_text", "question_options"],
            "properties": [
                "is_food": ["type": "boolean"],
                "title": ["type": "string"],
                "items": ["type": "array", "items": item],
                "note": ["type": "string"],
                "question_text": ["type": "string"],
                "question_options": ["type": "array", "items": option],
            ] as [String: Any],
        ]
    }

    /// Längster Hinweis, der mitgeschickt wird (begrenzt Kosten und Missbrauch).
    public static let maxHintLength = 300

    /// Nur Anfragen an diesen Rechner sind erlaubt.
    public static let allowedHost = "api.anthropic.com"

    /// Prüft, ob eine Antwort wirklich von der Claude-API über HTTPS kommt (keine Umleitung).
    public static func isTrustedResponse(url: URL?) -> Bool {
        guard let url else { return false }
        return url.scheme == "https" && url.host == allowedHost
    }

    /// Grobe Prüfung eines eingegebenen API-Schlüssels, bevor er gespeichert wird.
    /// Fängt Tippfehler und versehentlich eingefügten Text ab, ohne den Schlüssel zu übertragen.
    public static func isPlausibleAPIKey(_ key: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        return key.hasPrefix("sk-ant-") && (20...300).contains(key.count)
            && key.unicodeScalars.allSatisfy(allowed.contains)
    }

    /// JSON-Körper der Anfrage.
    public static func body(jpegBase64: String, hint: String?) throws -> Data {
        var text = "Analysiere diese Mahlzeit."
        let cleanHint = FoodAnalysis.cleanText(hint ?? "", max: maxHintLength)
        if !cleanHint.isEmpty {
            text += " Hinweis der Person: \(cleanHint)"
        }
        let payload: [String: Any] = [
            "model": model,
            "max_tokens": 8000,
            "system": systemPrompt,
            "output_config": [
                // Schnelle Antwort ist hier wichtiger als langes Nachdenken.
                "effort": "low",
                "format": ["type": "json_schema", "schema": outputSchema],
            ] as [String: Any],
            "fallbacks": "default",
            "messages": [
                [
                    "role": "user",
                    "content": [
                        ["type": "image",
                         "source": ["type": "base64", "media_type": "image/jpeg", "data": jpegBase64]],
                        ["type": "text", "text": text],
                    ] as [[String: Any]],
                ] as [String: Any],
            ],
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }

    public static func headers(apiKey: String) -> [String: String] {
        [
            "content-type": "application/json",
            "x-api-key": apiKey,
            "anthropic-version": apiVersion,
            "anthropic-beta": fallbackBeta,
        ]
    }

    public enum ParseError: Error, Equatable, LocalizedError {
        case refused
        case truncated
        case noText
        case api(status: Int, message: String)

        public var errorDescription: String? {
            switch self {
            case .refused: "Die Analyse wurde abgelehnt. Bitte ein anderes Foto versuchen."
            case .truncated: "Die Antwort war unvollständig. Bitte noch einmal versuchen."
            case .noText: "Die Antwort enthielt keine Analyse."
            case let .api(status, message):
                switch status {
                case 401: "Der API-Schlüssel stimmt nicht. Bitte in den Einstellungen prüfen."
                case 429: "Gerade zu viele Anfragen. Bitte gleich noch einmal versuchen."
                case 529, 500...599: "Der Analyse-Dienst ist gerade überlastet. Bitte gleich noch einmal versuchen."
                default: "Fehler \(status): \(FoodAnalysis.cleanText(message, max: 200))"
                }
            }
        }
    }

    /// Liest die Antwort der Messages API (HTTP-Status und Körper).
    public static func parse(status: Int, data: Data) throws -> FoodAnalysis {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(status) else {
            let message = ((json["error"] as? [String: Any])?["message"] as? String) ?? ""
            throw ParseError.api(status: status, message: message)
        }
        switch json["stop_reason"] as? String {
        case "refusal": throw ParseError.refused
        case "max_tokens": throw ParseError.truncated
        default: break
        }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks
            .filter { $0["type"] as? String == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
        guard !text.isEmpty, let textData = text.data(using: .utf8) else { throw ParseError.noText }
        return try FoodAnalysis.decode(textData)
    }
}
