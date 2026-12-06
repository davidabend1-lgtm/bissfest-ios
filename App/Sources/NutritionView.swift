import Charts
import SwiftUI
import VyoraCore

/// Nährwerte: Details hinter Tag, Woche und Monat, mit Quellen und Datenlücken.
struct NutritionView: View {
    @Environment(AppStore.self) private var store

    enum Period: String, CaseIterable { case day = "Tag", week = "Woche", month = "Monat" }
    enum Metric: String, CaseIterable, Identifiable {
        case energy = "Energie", protein = "Protein", fiber = "Ballaststoffe"
        var id: String { rawValue }
    }

    @State private var period: Period = .day
    @State private var metric: Metric = .energy
    /// Filter für die Tagesansicht: nil = alle Mahlzeiten.
    @State private var mealFilter: MealType?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Nährwerte")
                        .font(Theme.largeTitle)
                        .padding(.top, Theme.Space.l)
                        .accessibilityAddTraits(.isHeader)
                    Picker("Zeitraum", selection: $period) {
                        ForEach(Period.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if let profile = store.profile, let targets = store.targets {
                        switch period {
                        case .day: day(profile: profile, targets: targets)
                        case .week: week(profile: profile, targets: targets)
                        case .month: month(profile: profile, targets: targets)
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.bottom, Theme.Space.section)
            }
            .vyoraScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Tag

    @ViewBuilder
    private func day(profile: Profile, targets: DailyTargets) -> some View {
        let allMeals = store.meals(on: Date())
        let meals = allMeals.filter { mealFilter == nil || $0.type == mealFilter }
        let totals = meals.reduce(Nutrients.zero) { $0 + $1.nutrients }
        let hasEstimates = meals.contains { $0.source.isEstimate }
        if allMeals.isEmpty {
            Card {
                Text("Heute noch keine Einträge. Sobald du etwas erfasst, siehst du hier die Details mit Quelle.")
                    .foregroundStyle(Theme.textSecondary)
            }
        } else {
            let types = MealType.allCases.filter { type in allMeals.contains { $0.type == type } }
            if types.count > 1 {
                FlowLayout(spacing: 8) {
                    Chip(title: "Alle", selected: mealFilter == nil) { mealFilter = nil }
                    ForEach(types, id: \.self) { type in
                        Chip(title: type.label, selected: mealFilter == type) { mealFilter = type }
                    }
                }
            }
        }
        Card(padding: 18) {
            VStack(spacing: Theme.Space.l) {
                if profile.calorieBudgetVisible {
                    NutrientBar(title: "Energie", value: totals.kcal, target: targets.kcal, unit: "kcal",
                                note: hasEstimates ? "Enthält Foto-Schätzungen · gerundet" : "Aus Datenbankwerten · gerundet")
                }
                NutrientBar(title: "Protein", value: totals.protein, target: targets.proteinG,
                            note: "Sinnvoller Bereich etwa \(Int(targets.proteinRangeG.lowerBound))–\(Int(targets.proteinRangeG.upperBound)) g")
                NutrientBar(title: "Kohlenhydrate", value: totals.carbs, target: targets.carbsG, note: "Richtwert aus deinem Tagesziel")
                NutrientBar(title: "Fett", value: totals.fat, target: targets.fatG,
                            note: hasEstimates ? "Fotos unterschätzen Fett oft · Öl und Butter prüfen"
                                               : "Richtwert etwa 30 % der Energie")
                NutrientBar(title: "Ballaststoffe", value: totals.fiber, target: targets.fiberG,
                            note: "Für manche Lebensmittel fehlen Angaben")
            }
        }
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Mikronährstoffe").font(.headline)
                Text("VYORA zeigt Vitamine und Mineralstoffe erst, wenn eine Lebensmitteldatenbank mit verlässlicher Abdeckung angebunden ist. Bis dahin lieber keine Zahl als eine falsche.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if !meals.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text("Quellen").font(Theme.title).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(meals) { meal in
                        ForEach(meal.items) { item in
                            HStack(spacing: Theme.Space.m) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).font(.subheadline.weight(.semibold))
                                    Text("\(meal.type.label) · ≈ \(Int(item.grams.rounded())) g · ≈ \(Format.kcal(item.nutrients.kcal)) kcal")
                                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                                }
                                Spacer()
                                SourceBadge(source: item.source ?? meal.source)
                            }
                            .padding(.vertical, 10)
                            .accessibilityElement(children: .combine)
                            Divider().overlay(Theme.divider)
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.l)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            }
        }
    }

    // MARK: Woche

    private struct BarPoint: Identifiable {
        var id: Date { day }
        var day: Date
        var value: Double?
        var isToday: Bool
    }

    private func value(_ n: Nutrients, _ metric: Metric) -> Double {
        switch metric {
        case .energy: n.kcal
        case .protein: n.protein
        case .fiber: n.fiber
        }
    }

    private func target(_ t: DailyTargets, _ metric: Metric) -> Double {
        switch metric {
        case .energy: t.kcal
        case .protein: t.proteinG
        case .fiber: t.fiberG
        }
    }

    @ViewBuilder
    private func week(profile: Profile, targets: DailyTargets) -> some View {
        let metrics = Metric.allCases.filter { $0 != .energy || profile.calorieBudgetVisible }
        let current = metrics.contains(metric) ? metric : .protein
        let history = NutritionHistory(meals: store.meals, lastDay: Date(), count: 7)
        let points = history.days.map {
            BarPoint(day: $0.day, value: $0.isLogged ? value($0.totals, current) : nil,
                     isToday: Calendar.current.isDateInToday($0.day))
        }
        let completed = points.filter { !$0.isToday }
        let loggedValues = completed.compactMap(\.value)
        let avg = loggedValues.isEmpty ? nil : loggedValues.reduce(0, +) / Double(loggedValues.count)
        let unit = current == .energy ? "kcal" : "g"
        let missing = completed.filter { $0.value == nil }
            .map { $0.day.formatted(.dateTime.weekday(.wide).locale(Format.locale)) }

        FlowLayout(spacing: 8) {
            ForEach(metrics) { m in
                Chip(title: m.rawValue, selected: current == m) { metric = m }
            }
        }
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel("Ø pro erfasstem Tag")
                    Text(avg.map { "≈ \(Format.amount($0, unit: unit))" } ?? "Noch keine Daten")
                        .font(Theme.value(.title))
                    Text("Richtwert \(Format.amount(target(targets, current), unit: unit, approx: false)) · heute zählt noch nicht mit")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                Chart {
                    ForEach(points) { p in
                        if let v = p.value {
                            BarMark(x: .value("Tag", p.day, unit: .day), y: .value(current.rawValue, v))
                                .foregroundStyle(p.isToday ? Theme.accent : Theme.planned)
                                .cornerRadius(6)
                        }
                    }
                    RuleMark(y: .value("Richtwert", target(targets, current)))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Theme.textSecondary)
                }
                .chartXAxis {
                    AxisMarks(values: points.map(\.day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .chartYAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(Theme.divider)
                        AxisValueLabel().foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(height: 180)
                .accessibilityHidden(true)
                Text(weekSummary(current: current, logged: loggedValues.count, avg: avg, unit: unit, missing: missing))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func weekSummary(current: Metric, logged: Int, avg: Double?, unit: String, missing: [String]) -> String {
        guard let avg else { return "In den letzten 6 Tagen gibt es noch keine Einträge. Lücken sind völlig normal." }
        var text = "\(current.rawValue): an \(logged) von 6 abgeschlossenen Tagen erfasst, im Schnitt etwa \(Format.amount(avg, unit: unit))."
        if !missing.isEmpty {
            text += " Ohne Einträge: \(missing.joined(separator: ", "))."
        }
        return text
    }

    // MARK: Monat

    @ViewBuilder
    private func month(profile: Profile, targets: DailyTargets) -> some View {
        let cal = Calendar.current
        let weeks: [(String, NutritionHistory)] = (0..<4).reversed().map { w in
            let last = cal.date(byAdding: .day, value: -7 * w, to: Date())!
            let label = w == 0 ? "Letzte 7 Tage" : "Vor \(w) \(w == 1 ? "Woche" : "Wochen")"
            return (label, NutritionHistory(meals: store.meals, lastDay: last, count: 7))
        }
        let useEnergy = profile.calorieBudgetVisible
        let maxValue = weeks.compactMap { $0.1.average(useEnergy ? \.kcal : \.protein) }.max() ?? 1
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                SectionLabel(useEnergy ? "Wochenmittel Energie" : "Wochenmittel Protein")
                ForEach(weeks, id: \.0) { week in
                    let label = week.0
                    let history = week.1
                    let avg = history.average(useEnergy ? \.kcal : \.protein)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(label).font(.subheadline)
                            Spacer()
                            Text(avg.map { "≈ \(Format.amount($0, unit: useEnergy ? "kcal" : "g"))" } ?? "keine Daten")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.surfaceSecondary)
                                Capsule().fill(Theme.accent).frame(width: geo.size.width * min((avg ?? 0) / max(maxValue, 1), 1))
                            }
                        }
                        .frame(height: 8)
                        Text("\(history.loggedDays.count) von 7 Tagen erfasst")
                            .font(.footnote).foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        Text("Monatsansichten werden mit mehr erfassten Tagen aussagekräftiger. Durchschnitte zählen nur Tage mit Einträgen.")
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
    }
}
