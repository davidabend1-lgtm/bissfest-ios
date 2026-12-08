import Foundation

/// Liest eine Nährwerttabelle von einer Verpackung, die die Texterkennung des iPhones (Vision) erkannt hat.
/// Alles passiert auf dem Gerät. Gelesen wird die Spalte "je 100 g" (die erste Zahl nach dem Begriff),
/// Unterzeilen wie "davon Zucker" werden übersprungen.
public enum NutritionLabelParser {
    /// Ein erkanntes Textstück mit Lage im Bild (0…1, Ursprung unten links wie bei Vision).
    public struct TextPiece: Equatable, Sendable {
        public var text: String
        public var x: Double
        public var y: Double
        public var height: Double

        public init(_ text: String, x: Double, y: Double, height: Double) {
            self.text = text
            self.x = x
            self.y = y
            self.height = height
        }
    }

    public struct Result: Equatable, Sendable {
        public var kcal: Double?
        public var protein: Double?
        public var carbs: Double?
        public var fat: Double?
        public var fiber: Double?
        /// Portion laut Packung ("Portion (30 g)"), falls lesbar.
        public var portionGrams: Double?

        public init(kcal: Double? = nil, protein: Double? = nil, carbs: Double? = nil, fat: Double? = nil,
                    fiber: Double? = nil, portionGrams: Double? = nil) {
            self.kcal = kcal
            self.protein = protein
            self.carbs = carbs
            self.fat = fat
            self.fiber = fiber
            self.portionGrams = portionGrams
        }

        /// Wie viele der vier Hauptwerte gefunden wurden (Energie, Eiweiß, Kohlenhydrate, Fett).
        public var foundMainValues: Int { [kcal, protein, carbs, fat].compactMap { $0 }.count }
        public var isUsable: Bool { kcal != nil && foundMainValues >= 3 }

        /// Fehlende Werte als 0; Energie notfalls aus den Makros.
        public var per100g: Per100g {
            let p = protein ?? 0, c = carbs ?? 0, f = fat ?? 0, fi = fiber ?? 0
            let energy = kcal ?? (p * 4 + c * 4 + f * 9 + fi * 2)
            return Per100g(kcal: energy, protein: p, carbs: c, fat: f, fiber: fi)
        }
    }

    /// Textstücke zu Zeilen zusammenfassen (gleiche Höhe im Bild), jede Zeile von links nach rechts.
    public static func rows(from pieces: [TextPiece]) -> [String] {
        let sorted = pieces.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }.sorted { $0.y > $1.y }
        var rows: [[TextPiece]] = []
        for piece in sorted {
            if let last = rows.last, let ref = last.first,
               abs(ref.y - piece.y) < max(ref.height, piece.height) * 0.6 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { $0.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
    }

    private enum Field { case energy, fat, carbs, fiber, protein }

    /// Reihenfolge wichtig: "Kohlenhydrate" vor "hydrat", "Eiweiß" und "Protein" gleichwertig.
    private static let keywords: [(String, Field)] = [
        ("brennwert", .energy), ("energie", .energy), ("energy", .energy), ("kcal", .energy),
        ("fett", .fat), ("fat", .fat), ("lipide", .fat),
        ("kohlenhydrat", .carbs), ("carbohydrate", .carbs), ("glucides", .carbs),
        ("ballaststoff", .fiber), ("fibre", .fiber), ("fiber", .fiber), ("fibres", .fiber),
        ("eiweiss", .protein), ("protein", .protein), ("proteine", .protein),
    ]

    public static func parse(rows: [String]) -> Result {
        var result = Result()
        var kilojoules: Double?
        let lines = rows.map(normalize)
        // Die Tabelle beginnt mit Energie bzw. Brennwert. Zeilen davor (Produktname wie "Proteinriegel 35 g")
        // zählen nicht für die Nährwerte.
        let energyKeys = ["brennwert", "energie", "energy", "kcal", "kj"]
        let tableStart = lines.firstIndex { line in energyKeys.contains { line.contains($0) } } ?? 0
        for (index, line) in lines.enumerated() {
            if line.isEmpty { continue }
            if result.portionGrams == nil, let portion = portionGrams(in: line) { result.portionGrams = portion }
            // Unterzeilen ("davon gesättigte Fettsäuren", "davon Zucker", "of which sugars") überspringen.
            if line.hasPrefix("davon") || line.hasPrefix("of which") || line.hasPrefix("dont") { continue }
            if line.contains("gesattigt") || line.contains("saturat") || line.contains("zucker") && !line.contains("kohlenhydrat") {
                continue
            }
            guard index >= tableStart, let field = keywords.first(where: { line.contains($0.0) })?.1 else { continue }
            switch field {
            case .energy:
                if result.kcal == nil, let kcal = number(before: "kcal", in: line) { result.kcal = kcal }
                if kilojoules == nil, let kj = number(before: "kj", in: line) { kilojoules = kj }
            case .fat:
                if result.fat == nil { result.fat = firstGrams(after: ["fett", "fat", "lipide"], in: line) }
            case .carbs:
                if result.carbs == nil { result.carbs = firstGrams(after: ["kohlenhydrate", "kohlenhydrat", "carbohydrate", "glucides"], in: line) }
            case .fiber:
                if result.fiber == nil { result.fiber = firstGrams(after: ["ballaststoffe", "ballaststoff", "fibres", "fibre", "fiber"], in: line) }
            case .protein:
                if result.protein == nil { result.protein = firstGrams(after: ["eiweiss", "proteine", "protein"], in: line) }
            }
        }
        if result.kcal == nil, let kj = kilojoules { result.kcal = (kj / 4.184).rounded() }
        return sanitized(result)
    }

    /// Unmögliche Werte verwerfen (Lesefehler wie "80" statt "8,0").
    static func sanitized(_ r: Result) -> Result {
        var r = r
        func ok(_ v: Double?, max: Double) -> Double? { v.flatMap { $0 >= 0 && $0 <= max ? $0 : nil } }
        r.kcal = ok(r.kcal, max: 900)
        r.protein = ok(r.protein, max: 100)
        r.carbs = ok(r.carbs, max: 100)
        r.fat = ok(r.fat, max: 100)
        r.fiber = ok(r.fiber, max: 100)
        r.portionGrams = ok(r.portionGrams, max: 2000).flatMap { $0 > 0 ? $0 : nil }
        // Summe der Makros kann nicht über 100 g je 100 g liegen: dann ist ein Wert falsch gelesen.
        let sum = (r.protein ?? 0) + (r.carbs ?? 0) + (r.fat ?? 0)
        if sum > 105 {
            r.protein = nil
            r.carbs = nil
            r.fat = nil
        }
        return r
    }

    /// Klein, ohne Umlaute, "ß" → "ss", Dezimalkomma bleibt erhalten.
    static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .lowercased()
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    /// Alle Zahlen einer Zeile mit Position ("8,0" → 8.0, "<0,5" → 0.5).
    static func numbers(in line: String) -> [(value: Double, end: String.Index, start: String.Index)] {
        var found: [(Double, String.Index, String.Index)] = []
        var i = line.startIndex
        while i < line.endIndex {
            if line[i].isNumber {
                let start = i
                var text = ""
                var seenSeparator = false
                while i < line.endIndex {
                    let c = line[i]
                    if c.isNumber {
                        text.append(c)
                    } else if (c == "," || c == "."), !seenSeparator, line.index(after: i) < line.endIndex,
                              line[line.index(after: i)].isNumber {
                        seenSeparator = true
                        text.append(".")
                    } else {
                        break
                    }
                    i = line.index(after: i)
                }
                if let v = Double(text) { found.append((v, i, start)) }
            } else {
                i = line.index(after: i)
            }
        }
        return found
    }

    /// Zahl direkt vor einer Einheit ("375 kcal", "375kcal", "(375 kcal)").
    static func number(before unit: String, in line: String) -> Double? {
        for n in numbers(in: line) {
            let rest = line[n.end...].drop(while: { $0 == " " })
            if rest.hasPrefix(unit) { return n.value }
        }
        return nil
    }

    /// Erste Zahl nach dem Begriff (Spalte je 100 g).
    static func firstGrams(after words: [String], in line: String) -> Double? {
        guard let word = words.first(where: { line.contains($0) }), let range = line.range(of: word) else { return nil }
        return numbers(in: line).first { $0.start >= range.upperBound }?.value
    }

    /// "Portion (30 g)", "1 Portion = 40 g", "per serving 25g", "pro Stück 35 g".
    static func portionGrams(in line: String) -> Double? {
        guard ["portion", "serving", "pro stuck", "je stuck"].contains(where: { line.contains($0) })
        else { return nil }
        for n in numbers(in: line) {
            let rest = line[n.end...].drop(while: { $0 == " " })
            // "je 100 g" ist die Bezugsgröße der Tabelle, keine Portion.
            if rest.hasPrefix("g") && !rest.hasPrefix("ge") && n.value != 100 { return n.value }
        }
        return nil
    }
}

/// Eigene Produkte, die man einmal per Packung erfasst hat. Beim nächsten Scan desselben
/// Barcodes sind die Werte sofort da, ganz ohne Internet.
public struct SavedProduct: Codable, Equatable, Identifiable, Sendable {
    public var id: String { barcode }
    public var barcode: String
    public var name: String
    public var per100g: Per100g
    public var portionGrams: Double?
    public var updated: Date

    public init(barcode: String, name: String, per100g: Per100g, portionGrams: Double?, updated: Date = Date()) {
        self.barcode = barcode
        self.name = name
        self.per100g = per100g
        self.portionGrams = portionGrams
        self.updated = updated
    }

    /// Nur gültige EAN-8, EAN-13, UPC-A (Prüfziffer stimmt).
    public static func isValidBarcode(_ code: String) -> Bool {
        let digits = code.compactMap(\.wholeNumberValue)
        guard digits.count == code.count, [8, 12, 13].contains(digits.count) else { return false }
        let body = digits.dropLast()
        var sum = 0
        for (offset, d) in body.reversed().enumerated() {
            sum += d * (offset % 2 == 0 ? 3 : 1)
        }
        return (10 - sum % 10) % 10 == digits.last
    }
}
