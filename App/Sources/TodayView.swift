import SwiftUI
import VyoraCore

/// Heute: Wo stehe ich, und was hilft als Nächstes?
struct TodayView: View {
    @Environment(AppStore.self) private var store
    var onCapture: (CaptureSource) -> Void
    var onOpenTab: (AppTab) -> Void

    @State private var editing: Meal?
    @State private var showManual = false
    @State private var showRepeat = false
    @State private var showProfile = false
    @State private var recipe: RecipeSelection?

    private var today: Date { Date() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    header
                    notices
                    if let profile = store.profile, let targets = store.targets {
                        let meals = store.meals(on: today)
                        if meals.isEmpty && store.openPlans(on: today).isEmpty {
                            emptyState(profile: profile, targets: targets)
                        } else {
                            OverviewCard(balance: DayBalance(meals: meals, targets: targets),
                                         planned: store.plannedNutrients(on: today), profile: profile,
                                         onAdjust: { showProfile = true })
                        }
                        quickActions
                        if !meals.isEmpty { timeline(meals) }
                        suggestion(profile: profile, targets: targets, meals: meals)
                    }
                }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.bottom, Theme.Space.section)
            }
            .vyoraScreen()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editing) { MealEditorSheet(meal: $0) }
            .sheet(isPresented: $showManual) { ManualAddView() }
            .sheet(isPresented: $showRepeat) { RepeatMealSheet() }
            .sheet(isPresented: $showProfile) { ProfileSheet() }
            .sheet(item: $recipe) { RecipeSheet(selection: $0) }
        }
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(today.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Format.locale)))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                Text(greeting)
                    .font(Theme.largeTitle)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            IconCircleButton(systemImage: "person.crop.circle", label: "Profil und Einstellungen") { showProfile = true }
        }
        .padding(.top, Theme.Space.l)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: today)
        let base = switch hour {
        case 4..<11: "Guten Morgen"
        case 11..<18: "Guten Tag"
        default: "Guten Abend"
        }
        let name = store.profile?.name ?? ""
        return name.isEmpty ? base : "\(base), \(name)"
    }

    @ViewBuilder private var notices: some View {
        if store.pendingCount > 0 {
            Card {
                Label(store.pendingCount == 1
                      ? "1 Foto wurde ohne Internet grob geschätzt und wird genauer, sobald du online bist."
                      : "\(store.pendingCount) Fotos wurden ohne Internet grob geschätzt und werden genauer, sobald du online bist.",
                      systemImage: "icloud.slash")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        if !store.hasAPIKey && AnalysisMode.current == .withInternet && !store.isDemo {
            Card {
                Label("Ohne API-Schlüssel schätzt VYORA Fotos nur grob auf dem iPhone. Einen Claude-API-Schlüssel trägst du unter Profil > Foto-Analyse ein.",
                      systemImage: "key")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private func emptyState(profile: Profile, targets: DailyTargets) -> some View {
        Card(padding: Theme.Space.xxl) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Image(systemName: "viewfinder")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Theme.surfaceSecondary, in: Circle())
                    .accessibilityHidden(true)
                Text("Dein Tag beginnt hier")
                    .font(Theme.title)
                Text(profile.calorieBudgetVisible
                     ? "Fotografiere deine erste Mahlzeit oder suche ein Lebensmittel. Dein geschätztes Budget heute: \(Format.kcal(targets.kcal)) kcal."
                     : "Fotografiere deine erste Mahlzeit oder suche ein Lebensmittel. Heute im Fokus: Protein und Ballaststoffe.")
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Mahlzeit scannen") { onOpenTab(.scan) }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, Theme.Space.xs)
                Button("Lebensmittel suchen") { showManual = true }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var quickActions: some View {
        HStack(spacing: Theme.Space.m) {
            quickAction("Scannen", "viewfinder") { onOpenTab(.scan) }
            quickAction("Suchen", "magnifyingglass") { showManual = true }
            quickAction("Wiederholen", "arrow.counterclockwise") { showRepeat = true }
        }
    }

    private func quickAction(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Image(systemName: symbol).font(.title3).foregroundStyle(Theme.accent)
                Text(title).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
            .padding(.horizontal, 14)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func timeline(_ meals: [Meal]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Text("Mahlzeiten").font(Theme.title).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(meals.enumerated()), id: \.element.id) { index, meal in
                    Button { editing = meal } label: {
                        MealRow(meal: meal, showKcal: store.profile?.calorieBudgetVisible ?? true)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Bearbeiten", systemImage: "pencil") { editing = meal }
                        Button("Löschen", systemImage: "trash", role: .destructive) { store.delete(meal) }
                    }
                    if index < meals.count - 1 { Divider().overlay(Theme.divider) }
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
    }

    @ViewBuilder
    private func suggestion(profile: Profile, targets: DailyTargets, meals: [Meal]) -> some View {
        let logged = Set(meals.map(\.type))
        let planned = Set(store.plans(on: today).map(\.type))
        let hour = Calendar.current.component(.hour, from: today)
        let order: [MealType] = [.breakfast, .lunch, .dinner]
        let next = order.first { !logged.contains($0) && !planned.contains($0) && slotIsAhead($0, hour: hour) }
        if let next,
           let s = MealSuggester.suggestions(for: next, consumed: DayBalance(meals: meals, targets: targets).totals,
                                             targets: targets, profile: profile, limit: 1).first {
            Card(padding: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("Vorschlag für dein \(next.label)", color: Theme.accent)
                    Text(s.recipe.title).font(.title3.weight(.semibold))
                    Text(RecipeText.meta(s.recipe, showKcal: profile.calorieBudgetVisible))
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    Text(s.reason).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    Button("Rezept ansehen") { recipe = RecipeSelection(recipe: s.recipe, type: next, reason: s.reason) }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }

    private func slotIsAhead(_ type: MealType, hour: Int) -> Bool {
        switch type {
        case .breakfast: hour < 11
        case .lunch: hour < 15
        case .dinner: hour < 22
        case .snack: true
        }
    }
}

/// Tagesüberblick: verbleibend, gegessen, geplant, Makros.
struct OverviewCard: View {
    var balance: DayBalance
    var planned: Nutrients
    var profile: Profile
    var onAdjust: () -> Void

    var body: some View {
        let t = balance.targets
        let eaten = balance.totals
        Card(padding: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: Theme.Space.xl) {
                    if profile.calorieBudgetVisible {
                        let remaining = t.kcal - eaten.kcal
                        ProgressRing(progress: eaten.kcal / t.kcal, planned: planned.kcal / t.kcal,
                                     accessibilityText: "Energie: etwa \(Format.kcal(eaten.kcal)) von \(Format.kcal(t.kcal)) Kilokalorien gegessen, etwa \(Format.kcal(planned.kcal)) geplant.")
                            .frame(width: 120, height: 120)
                        VStack(alignment: .leading, spacing: 4) {
                            SectionLabel(remaining >= 0 ? "Verbleibend" : "Über dem Budget")
                            Text("≈ \(Format.kcal(abs(remaining)))")
                                .font(Theme.value())
                                .minimumScaleFactor(0.7)
                                .lineLimit(1)
                            Text(remaining >= 0 ? "kcal im Tagesbudget" : "kcal über dem Tagesbudget")
                                .font(.subheadline).foregroundStyle(Theme.textSecondary)
                            if planned.kcal > 0 && remaining >= 0 {
                                Text("Nach Plan noch ≈ \(Format.kcal(max(0, remaining - planned.kcal))) kcal")
                                    .font(.footnote.monospacedDigit())
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    } else {
                        ProgressRing(progress: eaten.protein / max(t.proteinG, 1),
                                     accessibilityText: "Protein: etwa \(Int(eaten.protein.rounded())) von \(Int(t.proteinG)) Gramm.")
                            .frame(width: 120, height: 120)
                        VStack(alignment: .leading, spacing: 4) {
                            SectionLabel("Protein heute")
                            Text("≈ \(Int(eaten.protein.rounded())) g").font(Theme.value()).lineLimit(1)
                            Text("von etwa \(Int(t.proteinG)) g · ohne Kalorienbudget")
                                .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                if profile.calorieBudgetVisible {
                    HStack {
                        stat("Gegessen", "≈ \(Format.kcal(eaten.kcal))", Theme.accent)
                        stat("Geplant", "≈ \(Format.kcal(planned.kcal))", Theme.planned)
                        stat("Budget", Format.kcal(t.kcal), Theme.surfaceSecondary)
                    }
                }
                Divider().overlay(Theme.divider)
                VStack(spacing: Theme.Space.m) {
                    if profile.calorieBudgetVisible {
                        NutrientBar(title: "Protein", value: eaten.protein, target: t.proteinG)
                    }
                    NutrientBar(title: "Kohlenhydrate", value: eaten.carbs, target: t.carbsG)
                    NutrientBar(title: "Fett", value: eaten.fat, target: t.fatG)
                    NutrientBar(title: "Ballaststoffe", value: eaten.fiber, target: t.fiberG)
                }
                Text(balance.nextStep)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: onAdjust) {
                    Label("Ziele sind Schätzungen aus deinen Angaben · Anpassen", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func stat(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(title).font(.footnote).foregroundStyle(Theme.textSecondary)
            }
            Text(value).font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct MealRow: View {
    var meal: Meal
    var showKcal = true

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.m) {
            MealThumbnail(meal: meal).frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(meal.type.label) · \(meal.date.formatted(date: .omitted, time: .shortened))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                Text(meal.title).font(.headline).lineLimit(2)
                Text(meta).font(.subheadline).foregroundStyle(Theme.textSecondary)
                HStack(spacing: 6) {
                    SourceBadge(source: meal.source)
                    if meal.isPending {
                        Label("wartet auf Internet", systemImage: "icloud.slash")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.warning)
                    }
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .padding(.top, 4)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.Space.m)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Bearbeiten")
    }

    private var meta: String {
        let n = meal.nutrients
        let protein = "≈ \(Int(n.protein.rounded())) g Protein"
        return showKcal ? "≈ \(Format.kcal(n.kcal)) kcal · \(protein)" : protein
    }
}

struct MealThumbnail: View {
    var meal: Meal

    var body: some View {
        Group {
            if let image = PhotoStore.image(for: meal.photoFile) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.surfaceSecondary
                    Image(systemName: meal.type.symbol)
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Frühere Mahlzeiten mit einem Tipp erneut eintragen.
struct RepeatMealSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var recent: [Meal] {
        var seen = Set<String>()
        return store.meals.sorted { $0.date > $1.date }.filter { meal in
            guard !Calendar.current.isDateInToday(meal.date), !seen.contains(meal.title) else { return false }
            seen.insert(meal.title)
            return true
        }.prefix(12).map { $0 }
    }

    var body: some View {
        NavigationStack {
            List {
                if recent.isEmpty {
                    Text("Hier erscheinen Mahlzeiten der letzten Tage, die du mit einem Tipp erneut eintragen kannst.")
                        .foregroundStyle(Theme.textSecondary)
                        .listRowBackground(Theme.surface)
                }
                ForEach(recent) { meal in
                    Button {
                        var copy = meal
                        copy.id = UUID()
                        copy.date = Date()
                        copy.type = MealType.suggested(hour: Calendar.current.component(.hour, from: Date()))
                        copy.photoFile = nil
                        copy.pendingAnalysis = nil
                        store.upsert(copy)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meal.title).font(.body.weight(.medium))
                                Text("≈ \(Format.kcal(meal.nutrients.kcal)) kcal · ≈ \(Int(meal.nutrients.protein.rounded())) g Protein")
                                    .font(.footnote).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill").foregroundStyle(Theme.accent).font(.title3)
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .vyoraScreen()
            .navigationTitle("Wiederholen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } }
            }
        }
        .presentationBackground(Theme.background)
    }
}
