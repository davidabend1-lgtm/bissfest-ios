import SwiftUI
import VyoraCore

/// Rezept-Auswahl für das Detailblatt.
struct RecipeSelection: Identifiable {
    var id: String { recipe.id + type.rawValue }
    var recipe: Recipe
    var type: MealType
    var reason: String?
    var day: Date = Date()
}

enum RecipeText {
    static func meta(_ recipe: Recipe, showKcal: Bool) -> String {
        let n = recipe.perServing
        let kcal = showKcal ? "≈ \(Format.kcal(n.kcal)) kcal · " : ""
        return "\(kcal)≈ \(Int(n.protein.rounded())) g Protein · \(recipe.minutes) Min."
    }
}

/// Planer: nächste Mahlzeit oder den Tag leichter machen.
struct PlannerView: View {
    @Environment(AppStore.self) private var store

    enum Mode: String, CaseIterable { case today = "Heute", week = "Woche" }
    @State private var mode: Mode = DemoData.screen == "plannerweek" ? .week : .today
    @State private var selection: RecipeSelection?
    @State private var focusType: MealType = MealType.suggested(hour: Calendar.current.component(.hour, from: Date()))
    @State private var didPickFocus = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Planer")
                        .font(Theme.largeTitle)
                        .padding(.top, Theme.Space.l)
                        .accessibilityAddTraits(.isHeader)
                    Picker("Ansicht", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if let profile = store.profile, let targets = store.targets {
                        if mode == .today {
                            slots(profile: profile)
                            suggestions(profile: profile, targets: targets)
                        } else {
                            weekOverview
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.bottom, Theme.Space.section)
            }
            .vyoraScreen()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $selection) { RecipeSheet(selection: $0) }
            .onAppear(perform: pickOpenSlot)
        }
    }

    /// Vorschläge zuerst für die nächste Mahlzeit, die heute noch offen ist.
    private func pickOpenSlot() {
        guard !didPickFocus else { return }
        didPickFocus = true
        let today = Date()
        let taken = Set(store.meals(on: today).map(\.type)).union(store.plans(on: today).map(\.type))
        let all = MealType.allCases
        guard let start = all.firstIndex(of: focusType) else { return }
        let order = Array(all[start...]) + Array(all[..<start])
        if let open = order.first(where: { !taken.contains($0) }) { focusType = open }
    }

    private func slots(profile: Profile) -> some View {
        let today = Date()
        let meals = store.meals(on: today)
        let plans = store.plans(on: today)
        return VStack(spacing: 0) {
            ForEach(Array(MealType.allCases.enumerated()), id: \.element) { index, type in
                let logged = meals.filter { $0.type == type }
                let plan = plans.first { $0.type == type }
                HStack(spacing: Theme.Space.m) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.label).font(.footnote.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                        if !logged.isEmpty {
                            Text(logged.map(\.title).joined(separator: ", ")).font(.body.weight(.semibold))
                            Label("Erfasst", systemImage: "checkmark").font(.footnote).foregroundStyle(Theme.accent)
                        } else if let plan, let recipe = plan.recipe {
                            Text(recipe.title).font(.body.weight(.semibold))
                            Text("Geplant" + (profile.calorieBudgetVisible ? " · ≈ \(Format.kcal(plan.nutrients.kcal)) kcal" : ""))
                                .font(.footnote).foregroundStyle(Theme.textSecondary)
                        } else {
                            Text("Noch offen").font(.body.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    Spacer()
                    if logged.isEmpty, let plan, let recipe = plan.recipe {
                        Button("Ansehen") {
                            selection = RecipeSelection(recipe: recipe, type: type)
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                    } else if logged.isEmpty {
                        Button("Vorschläge") { focusType = type; didPickFocus = true }
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                }
                .frame(minHeight: 64)
                .accessibilityElement(children: .combine)
                if index < MealType.allCases.count - 1 { Divider().overlay(Theme.divider) }
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    @ViewBuilder
    private func suggestions(profile: Profile, targets: DailyTargets) -> some View {
        let consumed = store.meals(on: Date()).reduce(Nutrients.zero) { $0 + $1.nutrients } + store.plannedNutrients(on: Date())
        let list = MealSuggester.suggestions(for: focusType, consumed: consumed, targets: targets, profile: profile)
        VStack(alignment: .leading, spacing: 4) {
            Text("Vorschläge für \(focusType.label)").font(Theme.title).accessibilityAddTraits(.isHeader)
            Text(preferenceNote(profile)).font(.footnote).foregroundStyle(Theme.textSecondary)
        }
        FlowLayout(spacing: 8) {
            ForEach(MealType.allCases, id: \.self) { type in
                Chip(title: type.label, selected: focusType == type) { focusType = type }
            }
        }
        if list.isEmpty {
            Card {
                Text("Mit deinen Ausschlüssen gibt es hier noch keine passenden Rezepte. Du kannst sie im Profil anpassen.")
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        ForEach(list) { s in
            Card(padding: 18) {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    HStack(alignment: .top) {
                        Text(s.recipe.title).font(.title3.weight(.semibold))
                        Spacer()
                        Text(s.recipe.diet.label)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Theme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Text(RecipeText.meta(s.recipe, showKcal: profile.calorieBudgetVisible))
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    Text("**Warum:** \(s.reason)")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Ansehen & planen") {
                        selection = RecipeSelection(recipe: s.recipe, type: focusType, reason: s.reason)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
        Text("Vorschläge sind Ideen mit Datenbank-Richtwerten, keine Ernährungstherapie.")
            .font(.footnote).foregroundStyle(Theme.textSecondary)
    }

    private func preferenceNote(_ profile: Profile) -> String {
        var parts: [String] = []
        if profile.diet != .none { parts.append(profile.diet.label) }
        if !profile.exclusions.isEmpty {
            parts.append("ohne " + profile.exclusions.map(\.label).sorted().joined(separator: ", "))
        }
        parts.append(profile.calorieBudgetVisible ? "offenes Protein, Ballaststoffe und Budget"
                                                  : "offenes Protein und Ballaststoffe")
        return "Berücksichtigt: " + parts.joined(separator: ", ") + "."
    }

    private var weekOverview: some View {
        let cal = Calendar.current
        let days = (0..<7).map { cal.date(byAdding: .day, value: $0, to: cal.startOfDay(for: Date()))! }
        return VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element) { index, day in
                    let planned = Set(store.plans(on: day).map(\.type)).union(store.meals(on: day).map(\.type))
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(index == 0 ? "Heute" : index == 1 ? "Morgen" : day.formatted(.dateTime.weekday(.wide).day().locale(Format.locale)))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(index == 0 ? Theme.accent : Theme.textPrimary)
                            Text(planned.isEmpty ? "Noch nichts geplant" : "\(planned.count) von 4 Mahlzeiten geplant oder erfasst")
                                .font(.footnote).foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(MealType.allCases, id: \.self) { type in
                                Circle()
                                    .fill(planned.contains(type) ? Theme.accent : Color.clear)
                                    .overlay(Circle().stroke(planned.contains(type) ? Theme.accent : Theme.divider, lineWidth: 1.5))
                                    .frame(width: 10, height: 10)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    .frame(minHeight: 58)
                    .accessibilityElement(children: .combine)
                    if index < days.count - 1 { Divider().overlay(Theme.divider) }
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            shoppingList(days: days)
        }
    }

    /// Zutaten aller noch offenen Pläne der nächsten 7 Tage.
    private func shoppingList(days: [Date]) -> some View {
        let items = ShoppingList.items(for: days.flatMap { store.openPlans(on: $0) })
        return Card {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                HStack {
                    Text("Einkaufsliste").font(.headline)
                    Spacer()
                    if !items.isEmpty {
                        ShareLink(item: ShoppingList.text(items)) {
                            Label("Teilen", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                        }
                    }
                }
                if items.isEmpty {
                    Text("Plane Rezepte für die nächsten Tage, dann sammelt VYORA die Zutaten hier.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(items, id: \.food) { item in
                            HStack {
                                Text(item.food).font(.body)
                                Spacer()
                                Text("\(Int(item.grams)) g")
                                    .font(.body.monospacedDigit())
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .frame(minHeight: 40)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Text("Mengen verzehrfertig, z. B. Reis gekocht. Nur Pläne, die noch nicht gegessen sind.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }
}

/// Rezeptdetail: Portionen, Zutaten, Nährwerte, Begründung, planen oder erfassen.
struct RecipeSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var selection: RecipeSelection
    @State private var servings: Double = 1

    init(selection: RecipeSelection) {
        _selection = State(initialValue: selection)
    }

    private var recipe: Recipe { selection.recipe }

    var body: some View {
        let profile = store.profile
        let showKcal = profile?.calorieBudgetVisible ?? true
        let n = recipe.perServing
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(recipe.title).font(Theme.title)
                    Text("\(recipe.diet.label) · \(recipe.minutes) Min. · Werte aus der Datenbank")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)

                    Stepper(value: $servings, in: 1...6, step: 1) {
                        Text("Portionen: \(Int(servings))").font(.headline)
                    }
                    .padding(Theme.Space.m)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.primary, style: .continuous))

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Pro Portion (geschätzt)")
                        HStack(spacing: 8) {
                            if showKcal { tile("Energie", "≈ \(Format.kcal(n.kcal))") }
                            tile("Protein", "≈ \(Int(n.protein.rounded())) g")
                            tile("Kohlenhydr.", "≈ \(Int(n.carbs.rounded())) g")
                            tile("Fett", "≈ \(Int(n.fat.rounded())) g")
                            if !showKcal { tile("Ballastst.", "≈ \(Int(n.fiber.rounded())) g") }
                        }
                    }

                    if let reason = selection.reason ?? reasonFallback() {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Warum dieser Vorschlag?").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                            Text(reason).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(Theme.Space.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.surfaceSecondary, in: RoundedRectangle(cornerRadius: Theme.Radius.primary, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        SectionLabel("Zutaten für \(Int(servings)) \(servings == 1 ? "Portion" : "Portionen")")
                            .padding(.bottom, Theme.Space.s)
                        ForEach(recipe.items(servings: servings)) { item in
                            HStack {
                                Text(item.name)
                                Spacer()
                                Text("≈ \(Int(item.grams.rounded())) g").foregroundStyle(Theme.textSecondary).monospacedDigit()
                            }
                            .frame(minHeight: 44)
                            Divider().overlay(Theme.divider)
                        }
                    }

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Einplanen für")
                        FlowLayout(spacing: 8) {
                            ForEach(MealType.allCases, id: \.self) { type in
                                Chip(title: type.label, selected: selection.type == type) { selection.type = type }
                            }
                        }
                    }

                    Button("Für \(selection.type.label) planen") {
                        store.plan(recipe, type: selection.type, on: selection.day, servings: servings)
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    HStack(spacing: 8) {
                        Button("Als gegessen erfassen") {
                            store.log(recipe, type: selection.type, servings: servings)
                            dismiss()
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        Button("Anderer Vorschlag") { swap() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    if let plan = store.plans(on: selection.day).first(where: { $0.type == selection.type && $0.recipeID == recipe.id }) {
                        Button("Aus dem Plan entfernen", role: .destructive) {
                            store.removePlan(plan)
                            dismiss()
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    Text("Vorschläge sind Ideen, keine Ernährungstherapie. Bei Allergien Zutaten immer selbst prüfen.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                .padding(Theme.Space.xl)
            }
            .vyoraScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } }
            }
        }
        .presentationBackground(Theme.background)
    }

    private func tile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(Theme.textSecondary)
            Text(value).font(.subheadline.weight(.bold).monospacedDigit()).minimumScaleFactor(0.8).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func reasonFallback() -> String? {
        guard let profile = store.profile, let targets = store.targets else { return nil }
        let consumed = store.meals(on: Date()).reduce(Nutrients.zero) { $0 + $1.nutrients }
        return MealSuggester.suggestions(for: selection.type, consumed: consumed, targets: targets, profile: profile, limit: 20)
            .first { $0.recipe.id == recipe.id }?.reason
    }

    private func swap() {
        guard let profile = store.profile, let targets = store.targets else { return }
        let consumed = store.meals(on: Date()).reduce(Nutrients.zero) { $0 + $1.nutrients }
        let list = MealSuggester.suggestions(for: selection.type, consumed: consumed, targets: targets, profile: profile, limit: 20)
        guard !list.isEmpty else { return }
        let index = list.firstIndex { $0.recipe.id == recipe.id } ?? -1
        let next = list[(index + 1) % list.count]
        selection.recipe = next.recipe
        selection.reason = next.reason
        servings = 1
    }
}
