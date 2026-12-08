import SwiftUI
import VyoraCore

/// Einblicke: wenige, erklärbare Beobachtungen. Ausblendbar, ohne Wertung, ohne Diagnose.
struct InsightsView: View {
    @Environment(AppStore.self) private var store
    @State private var whyOpen: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Einblicke").font(Theme.largeTitle).accessibilityAddTraits(.isHeader)
                        Text("Beobachtungen aus deinen Einträgen. Keine medizinische Bewertung.")
                            .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    }
                    .padding(.top, Theme.Space.l)

                    if let profile = store.profile, let targets = store.targets {
                        comparison(profile: profile)
                        accuracy
                        let all = InsightEngine.insights(meals: store.meals, targets: targets, today: Date(),
                                                         enabled: store.insightCategories)
                        let visible = all.filter { !store.dismissedInsights.contains($0.id) }
                        ForEach(visible) { insight in card(insight) }
                        if visible.isEmpty {
                            Card {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Keine Einblicke sichtbar").font(.headline)
                                    Text("Du hast alle ausgeblendet oder Kategorien deaktiviert.")
                                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                                    if !store.dismissedInsights.isEmpty {
                                        Button("Ausgeblendete wieder zeigen") { store.restoreInsights() }
                                            .font(.subheadline.weight(.semibold))
                                            .frame(minHeight: 44)
                                    }
                                }
                            }
                        }
                        categories
                    }
                }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.bottom, Theme.Space.section)
            }
            .vyoraScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// Wie gut passen die Foto-Schätzungen zu den bestätigten Mengen?
    @ViewBuilder
    private var accuracy: some View {
        let samples = EstimateAccuracy.samples(from: store.meals)
        if let report = EstimateAccuracy.report(meals: store.meals) {
            Card(padding: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("Wie gut schätzt VYORA?")
                    Text("In \(percent(report.withinRangeShare)) der Fälle lag deine bestätigte Menge in der angezeigten Spanne.")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Typische Abweichung beim Gewicht: etwa \(percent(report.medianError)). \(report.biasText)")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Grundlage: \(report.count) Mengen vom Foto, die du mit „Menge stimmt“ bestätigt oder korrigiert hast. Am genauesten wird es, wenn du ab und zu nachwiegst.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        } else if !samples.isEmpty {
            Card(padding: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Wie gut schätzt VYORA?")
                    Text("Noch \(EstimateAccuracy.minimumSamples - samples.count) bestätigte Mengen, dann siehst du hier, wie gut die Foto-Schätzung zu dir passt.")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded())) %"
    }

    private func comparison(profile: Profile) -> some View {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let thisWeek = NutritionHistory(meals: store.meals, lastDay: cal.date(byAdding: .day, value: -1, to: start)!, count: 7)
        let lastWeek = NutritionHistory(meals: store.meals, lastDay: cal.date(byAdding: .day, value: -8, to: start)!, count: 7)
        func avg(_ h: NutritionHistory, _ kp: KeyPath<Nutrients, Double>, unit: String) -> String {
            h.average(kp).map { "≈ \(Format.amount($0, unit: unit))" } ?? "–"
        }
        return Card(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel(lastWeek.loggedDays.isEmpty ? "Letzte 7 Tage" : "Letzte 7 Tage · Woche davor")
                if profile.calorieBudgetVisible {
                    row("Ø Energie", avg(thisWeek, \.kcal, unit: "kcal"), avg(lastWeek, \.kcal, unit: "kcal"))
                }
                row("Ø Protein", avg(thisWeek, \.protein, unit: "g"), avg(lastWeek, \.protein, unit: "g"))
                row("Ø Ballaststoffe", avg(thisWeek, \.fiber, unit: "g"), avg(lastWeek, \.fiber, unit: "g"))
                row("Erfasste Tage", "\(thisWeek.loggedDays.count) von 7",
                    lastWeek.loggedDays.isEmpty ? "–" : "\(lastWeek.loggedDays.count) von 7")
                if lastWeek.loggedDays.isEmpty {
                    Text("Für die Woche davor gibt es noch keine Einträge, daher noch kein Vergleich.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }

    private func row(_ title: String, _ now: String, _ before: String) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            Text(now).font(.subheadline.weight(.semibold).monospacedDigit())
            if before != "–" {
                Text("· \(before)").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(now), Woche davor \(before)")
    }

    private func card(_ insight: Insight) -> some View {
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(insight.category.label, color: Theme.accent)
                Text(insight.title).font(.headline)
                Text(insight.text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                if whyOpen == insight.id {
                    Text(insight.why)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .padding(Theme.Space.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                HStack {
                    Button(whyOpen == insight.id ? "Erklärung ausblenden" : "Warum sehe ich das?") {
                        withAnimation(reduceMotion ? nil : .snappy) { whyOpen = whyOpen == insight.id ? nil : insight.id }
                    }
                    Spacer()
                    Button("Ausblenden") { store.dismissInsight(insight.id) }
                        .foregroundStyle(Theme.textSecondary)
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            }
        }
    }

    private var categories: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Text("Kategorien").font(Theme.title).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(InsightCategory.allCases, id: \.self) { category in
                    Toggle(isOn: Binding(get: { store.insightCategories.contains(category) },
                                         set: { store.setInsightCategory(category, enabled: $0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(category.label)
                            Text(category.detail).font(.footnote).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .frame(minHeight: 60)
                    if category != InsightCategory.allCases.last { Divider().overlay(Theme.divider) }
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
    }
}
