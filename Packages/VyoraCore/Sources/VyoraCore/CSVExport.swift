import Foundation

/// Mahlzeiten als Tabelle (CSV) für Excel, Numbers oder Google Tabellen.
/// Deutsches Format: Semikolon als Trenner, Komma als Dezimalzeichen, eine Zeile je Bestandteil.
public enum CSVExport {
    public static let header = ["Datum", "Uhrzeit", "Mahlzeit", "Titel", "Bestandteil", "Gramm", "kcal",
                                "Eiweiß (g)", "Kohlenhydrate (g)", "Fett (g)", "Ballaststoffe (g)", "kcal von", "kcal bis",
                                "Sicherheit", "Herkunft"]

    public static func meals(_ meals: [Meal], timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        var lines = [header.map(field).joined(separator: ";")]
        for meal in meals.sorted(by: { $0.date < $1.date }) {
            let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: meal.date)
            let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
            for item in meal.items {
                let n = item.nutrients
                let range = item.kcalRange
                let row = [date, time, meal.type.label, meal.title, item.name,
                           number(item.grams, digits: 0), number(n.kcal, digits: 0), number(n.protein), number(n.carbs),
                           number(n.fat), number(n.fiber), number(range.lowerBound, digits: 0), number(range.upperBound, digits: 0),
                           item.confidence.label, (item.source ?? meal.source).label]
                lines.append(row.map(field).joined(separator: ";"))
            }
        }
        // Zeilenende wie in Excel üblich.
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Zahl mit Komma, ohne Tausenderpunkt (Tabellen erkennen sie so als Zahl).
    static func number(_ value: Double, digits: Int = 1) -> String {
        guard value.isFinite else { return "" }
        let factor = pow(10, Double(digits))
        let rounded = (value * factor).rounded() / factor
        var text = String(format: "%.\(digits)f", rounded)
        if digits > 0 {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        if text == "-0" { text = "0" }
        return text.replacingOccurrences(of: ".", with: ",")
    }

    /// Feld in Anführungszeichen, wenn nötig. Formeln am Anfang werden entschärft (CSV-Injection).
    static func field(_ raw: String) -> String {
        var value = raw.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        if let first = value.first, "=+-@\t".contains(first), Double(value.replacingOccurrences(of: ",", with: ".")) == nil {
            value = "'" + value
        }
        if value.contains(";") || value.contains("\"") || value.contains(",") && Double(value.replacingOccurrences(of: ",", with: ".")) == nil {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
