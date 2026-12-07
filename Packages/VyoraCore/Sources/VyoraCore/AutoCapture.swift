import Foundation

/// Regeln für die automatische Erfassung: Foto rein, Mahlzeit gespeichert.
/// Reines Foundation, damit alles unter Linux getestet werden kann.
public enum AutoCapture {
    public enum Decision: Equatable, Sendable {
        /// Direkt ins Tagebuch, Korrektur danach optional.
        case save
        /// Zu wenig erkannt: Prüfansicht öffnen.
        case review
    }

    /// Gespeichert wird nur, was wirklich nach einer Mahlzeit aussieht: mindestens ein
    /// Bestandteil mit Menge und Energie. Alles andere geht in die Prüfansicht.
    public static func decide(_ meal: Meal) -> Decision {
        guard !meal.items.isEmpty,
              meal.items.contains(where: { $0.grams > 0 }),
              meal.nutrients.kcal > 0 else { return .review }
        return .save
    }

    /// Zeitpunkt der Mahlzeit: Aufnahmezeit des Fotos, wenn sie plausibel ist
    /// (nicht in der Zukunft, höchstens 7 Tage alt), sonst jetzt.
    public static func mealDate(photoTaken: Date?, now: Date = Date()) -> Date {
        guard let taken = photoTaken,
              taken <= now.addingTimeInterval(5 * 60),
              now.timeIntervalSince(taken) <= 7 * 24 * 3600 else { return now }
        return min(taken, now)
    }

    /// Mahlzeittyp nach Uhrzeit des Zeitpunkts (in der Zeitzone des Kalenders).
    public static func mealType(at date: Date, calendar: Calendar = .current) -> MealType {
        MealType.suggested(hour: calendar.component(.hour, from: date))
    }

    /// Kurzer Text für die Bestätigung nach dem automatischen Speichern.
    public static func savedMessage(for meal: Meal) -> String {
        let kcal = Int((meal.nutrients.kcal / 10).rounded() * 10)
        let grams = Int(meal.items.reduce(0) { $0 + $1.grams }.rounded())
        return "\(meal.type.label): \(meal.title) · ca. \(grams) g · \(kcal) kcal"
    }
}

/// Liest die Aufnahmezeit aus den EXIF-Daten eines Fotos ("2026:12:07 12:30:05", optional "+01:00").
public enum PhotoTimestamp {
    public static func parse(_ value: String?, offset: String? = nil, timeZone: TimeZone = .current) -> Date? {
        guard let value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = offset.flatMap(timeZoneFromOffset) ?? timeZone
        return formatter.date(from: String(value.prefix(19)))
    }

    /// "+01:00" / "-05:30" → Zeitzone.
    static func timeZoneFromOffset(_ offset: String) -> TimeZone? {
        let s = offset.trimmingCharacters(in: .whitespaces)
        guard s.count == 6, let sign = s.first, sign == "+" || sign == "-" else { return nil }
        let parts = s.dropFirst().split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]), h <= 14, m < 60 else { return nil }
        let seconds = (h * 3600 + m * 60) * (sign == "-" ? -1 : 1)
        return TimeZone(secondsFromGMT: seconds)
    }
}

/// Merkt sich, wie viel die Person von einem Lebensmittel üblicherweise isst.
/// Grundlage sind Bestandteile, deren Menge bestätigt oder selbst eingestellt wurde
/// (Sicherheit „Sicher erkannt“). So wird die Schätzung ohne Internet mit der Zeit persönlicher.
public enum PortionMemory {
    /// Name (ohne Groß-/Kleinschreibung und Akzente) → typische Menge in Gramm (Median der letzten Einträge).
    public static func typicalGrams(from meals: [Meal], recent: Int = 8) -> [String: Double] {
        var byName: [String: [(Date, Double)]] = [:]
        for meal in meals {
            for item in meal.items where item.confidence == .high && item.grams >= 5 && item.grams <= 3000 {
                byName[key(item.name), default: []].append((meal.date, item.grams))
            }
        }
        return byName.mapValues { entries in
            let latest = entries.sorted { $0.0 > $1.0 }.prefix(recent).map(\.1).sorted()
            let mid = latest.count / 2
            let median = latest.count % 2 == 1 ? latest[mid] : (latest[mid - 1] + latest[mid]) / 2
            return (median / 5).rounded() * 5
        }
    }

    public static func key(_ name: String) -> String {
        name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .trimmingCharacters(in: .whitespaces)
    }
}
