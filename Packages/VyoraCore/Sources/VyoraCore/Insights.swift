import Foundation

/// Summen eines Tages.
public struct DaySummary: Equatable, Identifiable, Sendable {
    public var id: Date { day }
    public var day: Date
    public var totals: Nutrients
    public var mealCount: Int
    /// Mindestens ein Wert dieses Tages ist vom Foto geschätzt.
    public var containsEstimates: Bool

    public var isLogged: Bool { mealCount > 0 }
}

/// Verlauf über mehrere Tage. Tage ohne Einträge zählen nicht in Durchschnitte.
public struct NutritionHistory: Equatable, Sendable {
    public var days: [DaySummary]

    /// Die `count` Tage, die mit `lastDay` enden (ältester zuerst).
    public init(meals: [Meal], lastDay: Date, count: Int, calendar: Calendar = .current) {
        let end = calendar.startOfDay(for: lastDay)
        days = (0..<count).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: end)!
            let dayMeals = meals.filter { calendar.isDate($0.date, inSameDayAs: day) }
            return DaySummary(day: day, totals: dayMeals.reduce(.zero) { $0 + $1.nutrients },
                              mealCount: dayMeals.count,
                              containsEstimates: dayMeals.contains { $0.source.isEstimate })
        }
    }

    public var loggedDays: [DaySummary] { days.filter(\.isLogged) }

    /// Durchschnitt pro erfasstem Tag (nil ohne Einträge).
    public func average(_ value: KeyPath<Nutrients, Double>) -> Double? {
        let logged = loggedDays
        guard !logged.isEmpty else { return nil }
        return logged.reduce(0) { $0 + $1.totals[keyPath: value] } / Double(logged.count)
    }
}

public enum InsightCategory: String, Codable, CaseIterable, Sendable {
    case nutrients, consistency, timing

    public var label: String {
        switch self {
        case .nutrients: "Nährstoffbalance"
        case .consistency: "Regelmäßigkeit"
        case .timing: "Essenszeiten"
        }
    }

    public var detail: String {
        switch self {
        case .nutrients: "Protein, Ballaststoffe, Verteilung"
        case .consistency: "Erfasste Tage, ohne Serien"
        case .timing: "Optional, nur mit deiner Zustimmung"
        }
    }

    /// Essenszeiten sind Opt-in.
    public var enabledByDefault: Bool { self != .timing }
}

/// Eine erklärbare Beobachtung. Nie wertend, nie medizinisch.
public struct Insight: Equatable, Identifiable, Sendable {
    public var id: String
    public var category: InsightCategory
    public var title: String
    public var text: String
    /// Antwort auf „Warum sehe ich das?“.
    public var why: String
}

public enum InsightEngine {
    /// Beobachtungen über die letzten 7 abgeschlossenen Tage (heute zählt noch nicht).
    public static func insights(meals: [Meal], targets: DailyTargets, today: Date,
                                enabled: Set<InsightCategory>, calendar: Calendar = .current) -> [Insight] {
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: today)),
              let weekBefore = calendar.date(byAdding: .day, value: -8, to: calendar.startOfDay(for: today)) else { return [] }
        let week = NutritionHistory(meals: meals, lastDay: yesterday, count: 7, calendar: calendar)
        let previous = NutritionHistory(meals: meals, lastDay: weekBefore, count: 7, calendar: calendar)
        let logged = week.loggedDays.count
        var result: [Insight] = []

        if enabled.contains(.consistency) {
            if logged < 3 {
                result.append(Insight(
                    id: "consistency-few", category: .consistency,
                    title: logged == 0 ? "Noch keine Woche erfasst" : "Noch wenige Tage erfasst",
                    text: "Einblicke werden ab etwa drei erfassten Tagen sinnvoll. Lücken sind völlig normal.",
                    why: "Mit sehr wenigen Tagen wären Muster eher Zufall. VYORA wartet lieber, statt etwas Falsches zu sagen."))
            } else {
                result.append(Insight(
                    id: "consistency-days", category: .consistency,
                    title: "\(logged) von 7 Tagen erfasst",
                    text: "Das reicht für erste Trends. Ein fehlender Tag verändert die Durchschnitte kaum.",
                    why: "Gezählt werden Tage mit mindestens einem Eintrag. Es gibt keine Serien und nichts zu verlieren."))
            }
        }
        guard logged >= 3 else { return result }

        if enabled.contains(.nutrients) {
            // Frühstück mit wenig Protein.
            let breakfastDays = week.days.compactMap { day -> Double? in
                let b = meals.filter { calendar.isDate($0.date, inSameDayAs: day.day) && $0.type == .breakfast }
                return b.isEmpty ? nil : b.reduce(0) { $0 + $1.nutrients.protein }
            }
            let lowBreakfasts = breakfastDays.filter { $0 < 15 }.count
            if breakfastDays.count >= 3 && Double(lowBreakfasts) >= Double(breakfastDays.count) / 2 {
                result.append(Insight(
                    id: "breakfast-protein", category: .nutrients,
                    title: "Frühstück mit wenig Protein",
                    text: "An \(lowBreakfasts) von \(breakfastDays.count) erfassten Tagen hatte dein Frühstück unter 15 g Protein. Joghurt, Ei oder Hülsenfrüchte wären einfache Ergänzungen, falls dir das wichtig ist.",
                    why: "Grundlage sind deine Frühstückseinträge der letzten 7 Tage. Protein über den Tag zu verteilen hilft vielen bei der Sättigung."))
            }

            // Protein im Vergleich zum Richtwert.
            if let avgP = week.average(\.protein) {
                let reached = week.loggedDays.filter { $0.totals.protein >= targets.proteinG * 0.95 }.count
                if avgP >= targets.proteinG * 0.95 {
                    result.append(Insight(
                        id: "protein-reached", category: .nutrients,
                        title: "Protein-Richtwert meist erreicht",
                        text: "An \(reached) von \(logged) erfassten Tagen lagst du beim Protein-Richtwert von etwa \(Int(targets.proteinG)) g oder darüber.",
                        why: "Verglichen wird die Tagessumme mit deinem Richtwert aus dem Profil. Werte vom Foto sind Schätzungen."))
                } else if avgP < targets.proteinG * 0.8 {
                    result.append(Insight(
                        id: "protein-low", category: .nutrients,
                        title: "Protein meist unter dem Richtwert",
                        text: "Im Schnitt etwa \(Int((avgP / 5).rounded() * 5)) g pro erfasstem Tag, dein Richtwert liegt bei etwa \(Int(targets.proteinG)) g. Der Planer schlägt dir passende Mahlzeiten vor.",
                        why: "Durchschnitt nur über Tage mit Einträgen. Fehlen Mahlzeiten in einem Tag, wirkt der Wert niedriger, als er ist."))
                }
            }

            // Ballaststoffe im Wochenvergleich.
            if let avgF = week.average(\.fiber) {
                var text = "Im Schnitt etwa \(Int(avgF.rounded())) g pro erfasstem Tag"
                if previous.loggedDays.count >= 3, let prev = previous.average(\.fiber) {
                    let diff = avgF - prev
                    text += abs(diff) < 2
                        ? ", ähnlich wie in der Vorwoche (etwa \(Int(prev.rounded())) g)."
                        : (diff > 0 ? ", mehr als in der Vorwoche (etwa \(Int(prev.rounded())) g)." : ", weniger als in der Vorwoche (etwa \(Int(prev.rounded())) g).")
                } else {
                    text += "."
                }
                text += " Richtwert: mindestens \(Int(targets.fiberG)) g."
                result.append(Insight(
                    id: "fiber-week", category: .nutrients, title: "Ballaststoffe diese Woche", text: text,
                    why: "Berechnet aus Datenbankwerten bzw. Schätzungen. Für manche Lebensmittel fehlen Ballaststoffangaben, der echte Wert kann höher liegen."))
            }
        }

        if enabled.contains(.timing) {
            func dinnerHours(weekend: Bool) -> [Double] {
                meals.filter { meal in
                    meal.type == .dinner && week.days.contains { calendar.isDate(meal.date, inSameDayAs: $0.day) }
                        && calendar.isDateInWeekend(meal.date) == weekend
                }.map { meal in
                    let c = calendar.dateComponents([.hour, .minute], from: meal.date)
                    return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
                }
            }
            let we = dinnerHours(weekend: true), wd = dinnerHours(weekend: false)
            if !we.isEmpty && wd.count >= 2 {
                let diff = (we.reduce(0, +) / Double(we.count) - wd.reduce(0, +) / Double(wd.count)) * 60
                if abs(diff) >= 60 {
                    result.append(Insight(
                        id: "timing-dinner", category: .timing,
                        title: diff > 0 ? "Abendessen am Wochenende später" : "Abendessen am Wochenende früher",
                        text: "Am Wochenende liegt dein Abendessen im Schnitt etwa \(Int((abs(diff) / 15).rounded() * 15)) Minuten \(diff > 0 ? "später" : "früher") als unter der Woche.",
                        why: "Nur sichtbar, weil du Essenszeiten-Einblicke aktiviert hast. Grundlage sind die Uhrzeiten deiner Abendessen-Einträge."))
                }
            }
        }
        return result
    }
}
