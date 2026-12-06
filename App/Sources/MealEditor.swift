import SwiftUI
import VyoraCore

/// Gemeinsamer Inhalt für „Prüfen & bestätigen“ und „Mahlzeit bearbeiten“.
struct MealEditorContent: View {
    @Binding var meal: Meal
    var photo: UIImage?
    var analysis: FoodAnalysis?
    @Binding var hint: String
    var onReanalyze: (() -> Void)?
    /// Andere mögliche Lebensmittel der Schätzung auf dem iPhone, zum schnellen Korrigieren.
    var alternatives: [CatalogFood] = []

    @State private var answeredQuestion: String?
    @State private var replacedWith: String?
    @State private var showCatalog = false
    @State private var showHow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                    .padding(.top, Theme.Space.s)
                    .accessibilityLabel("Foto der Mahlzeit")
            }

            TextField("Name der Mahlzeit", text: $meal.title)
                .font(Theme.title)

            if meal.source.isEstimate {
                Text("\(meal.items.count) Bestandteile erkannt. Passe Mengen an, entferne Falsches und ergänze, was fehlt.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }

            if !alternatives.isEmpty && replacedWith == nil {
                alternativesCard
            }

            if let analysis, !analysis.questionText.isEmpty, answeredQuestion == nil {
                questionCard(analysis)
            }

            if let note = meal.note {
                Label(note, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(spacing: 0) {
                ForEach($meal.items) { $item in
                    ItemRow(item: $item) {
                        let id = item.id
                        meal.items.removeAll { $0.id == id }
                    }
                    Divider().overlay(Theme.divider)
                }
                Button {
                    showCatalog = true
                } label: {
                    Label("Fehlendes hinzufügen", systemImage: "plus")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, Theme.Space.l)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .sheet(isPresented: $showCatalog) {
                CatalogPicker { meal.items.append($0) }
            }

            if meal.source.isEstimate && !meal.items.contains(where: { HiddenFat.isFat($0.name) }) {
                hiddenFat
            }

            summary

            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionLabel("Speichern als")
                FlowLayout(spacing: 8) {
                    ForEach(MealType.allCases, id: \.self) { type in
                        Chip(title: type.label, selected: meal.type == type) { meal.type = type }
                    }
                }
            }

            if let onReanalyze {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Stimmt etwas nicht?").font(.headline)
                        TextField("z. B. mit Vollkornnudeln, ohne Käse", text: $hint, axis: .vertical)
                            .padding(12)
                            .background(Theme.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Button("Mit Beschreibung neu schätzen", systemImage: "arrow.clockwise", action: onReanalyze)
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                            .disabled(hint.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
    }

    /// Die Erkennung auf dem iPhone ist grob: ein Antippen ersetzt die Bestandteile.
    private var alternativesCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Label("Nicht richtig erkannt?", systemImage: "questionmark.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.warning)
            Text("Ohne Internet erkennt das iPhone Essen nur grob. Tippe an, was auf dem Foto ist.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            FlowLayout(spacing: 8) {
                ForEach(alternatives) { food in
                    Chip(title: food.name, selected: false) {
                        var item = food.item()
                        item.gramsMin = (food.portion * 0.6).rounded()
                        item.gramsMax = (food.portion * 1.4).rounded()
                        item.confidence = .medium
                        meal.items = [item]
                        meal.title = food.name.components(separatedBy: ",").first ?? food.name
                        replacedWith = food.name
                    }
                }
            }
            Button {
                showCatalog = true
            } label: {
                Label("Etwas anderes suchen", systemImage: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .foregroundStyle(Theme.accent)
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .stroke(Theme.warning.opacity(0.4), lineWidth: 1))
    }

    /// Fotos unterschätzen Fett am stärksten (Öl, Butter, Dressing). Ein Tipp ergänzt es.
    private var hiddenFat: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionLabel("Zubereitungsfett ergänzen?")
            Text("Öl und Butter sind auf Fotos kaum zu sehen und werden am häufigsten unterschätzt.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
            FlowLayout(spacing: 8) {
                ForEach(HiddenFat.options, id: \.label) { option in
                    Chip(title: option.label, selected: false) {
                        if let item = option.item() { meal.items.append(item) }
                    }
                }
            }
        }
    }

    private var summary: some View {
        let n = meal.nutrients
        let range = meal.kcalRange
        return Card(padding: 18) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        SectionLabel(meal.source.isEstimate ? "Summe (geschätzt)" : "Summe")
                        Text("≈ \(Format.kcal(n.kcal)) kcal")
                            .font(Theme.value(.title))
                            .contentTransition(.numericText())
                    }
                    Spacer()
                    ConfidenceBadge(confidence: meal.confidence)
                }
                if range.upperBound - range.lowerBound >= 10 {
                    Text("Wahrscheinlich \(Format.kcal(range.lowerBound))–\(Format.kcal(range.upperBound)) kcal")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                HStack {
                    macro("Protein", n.protein)
                    macro("Kohlenhydr.", n.carbs)
                    macro("Fett", n.fat)
                    macro("Ballastst.", n.fiber)
                }
                DisclosureGroup(isExpanded: $showHow) {
                    VStack(alignment: .leading, spacing: 8) {
                        explanation("Portionen", meal.source.isEstimate
                                    ? "vom Foto geschätzt. Gramm-Angaben sind Näherungen, keine Messung."
                                    : "aus Standardportionen oder deiner Eingabe.")
                        explanation("Nährwerte je 100 g", meal.source == .aiPhoto
                                    ? "von der KI nach üblichen Nährwerttabellen geschätzt."
                                    : "aus der eingebauten Lebensmittel-Liste (gerundete Richtwerte).")
                        explanation("Spanne", "ergibt sich aus der Unsicherheit jeder Portion. Bestätigte Mengen haben keine Spanne.")
                    }
                    .padding(.top, 8)
                } label: {
                    Text("Wie entsteht die Schätzung?").font(.subheadline.weight(.semibold))
                }
                .tint(Theme.accent)
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: n.kcal)
    }

    private func macro(_ title: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(Theme.textSecondary)
            Text("≈ \(Int(value.rounded())) g").font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func explanation(_ title: String, _ text: String) -> some View {
        Text("**\(title):** \(text)")
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Eine Rückfrage statt Scheingenauigkeit.
    private func questionCard(_ analysis: FoodAnalysis) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Label("Rückfrage", systemImage: "questionmark.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.warning)
            Text(analysis.questionText).font(.headline)
            FlowLayout(spacing: 8) {
                ForEach(Array(analysis.questionOptions.enumerated()), id: \.offset) { _, option in
                    Chip(title: option.label, selected: false) {
                        withAnimation(reduceMotion ? nil : .snappy) {
                            if option.kcalDelta != 0 || option.fatDelta != 0 {
                                meal.items.append(FoodAnalysis.adjustmentItem(for: option))
                            }
                            answeredQuestion = option.label
                        }
                    }
                }
            }
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).stroke(Theme.warning.opacity(0.35)))
    }
}

/// Ein Bestandteil: Sicherheit, Menge in 10-g-Schritten oder per Regler, Entfernen.
struct ItemRow: View {
    @Binding var item: FoodItem
    var onDelete: () -> Void

    private var sliderMax: Double { max(300, (item.gramsMax * 2).rounded(to: 50)) }
    private var isConfirmed: Bool { item.gramsMin == item.gramsMax }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(.headline)
                    if item.source?.isEstimate ?? false || item.confidence != .high {
                        ConfidenceBadge(confidence: item.confidence)
                    } else if let source = item.source {
                        Text(source.label).font(.caption).foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
                Text("≈ \(Format.kcal(item.nutrients.kcal)) kcal")
                    .font(.headline.monospacedDigit())
            }
            if item.per100g.kcal > 0 || item.per100g.fat > 0 {
                HStack(spacing: 4) {
                    stepButton("minus", "\(item.name): Menge verringern") { item.setGrams(max(5, item.grams - 10)) }
                    Text(gramsText)
                        .font(.subheadline.monospacedDigit())
                        .frame(minWidth: 84)
                    stepButton("plus", "\(item.name): Menge erhöhen") { item.setGrams(item.grams + 10) }
                    Spacer()
                    Button(isConfirmed ? "Bestätigt" : "Menge stimmt") { item.confirm() }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isConfirmed ? Theme.accent : Theme.textSecondary)
                        .disabled(isConfirmed)
                        .frame(minHeight: 44)
                }
                Slider(value: Binding(get: { item.grams }, set: { item.setGrams(($0 / 5).rounded() * 5) }),
                       in: 0...sliderMax)
                    .accessibilityLabel("\(item.name), Menge in Gramm")
            }
            Button(role: .destructive, action: onDelete) {
                Text("Entfernen").font(.footnote.weight(.semibold))
            }
            .foregroundStyle(Theme.textSecondary)
            .frame(minHeight: 32)
            .accessibilityLabel("\(item.name) entfernen")
        }
        .padding(.vertical, Theme.Space.m)
    }

    private func stepButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.bold))
                .frame(width: 40, height: 40)
                .background(Theme.surfaceSecondary, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var gramsText: String {
        let g = Int(item.grams.rounded())
        if item.gramsMax - item.gramsMin >= 5 { return "≈ \(g) g" }
        return "\(g) g"
    }
}

extension Double {
    func rounded(to step: Double) -> Double { (self / step).rounded(.up) * step }
}

/// Gespeicherte Mahlzeit ändern oder löschen.
struct MealEditorSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var meal: Meal
    @State private var hint = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Space.m) {
                    if meal.isPending {
                        Card {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("Wird genauer geschätzt, sobald Internet da ist.", systemImage: "icloud.slash")
                                    .font(.subheadline.weight(.semibold))
                                Button("Schätzung so lassen") { meal.pendingAnalysis = nil }
                                    .font(.subheadline)
                                    .frame(minHeight: 44)
                            }
                        }
                        .padding(.top, Theme.Space.s)
                    }
                    MealEditorContent(meal: $meal, photo: PhotoStore.image(for: meal.photoFile), analysis: nil, hint: $hint)
                    Button("Mahlzeit löschen", role: .destructive) { confirmDelete = true }
                        .foregroundStyle(Theme.error)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.bottom, Theme.Space.section)
            }
            .vyoraScreen()
            .navigationTitle(meal.date.formatted(date: .abbreviated, time: .shortened))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        store.upsert(meal)
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Diese Mahlzeit löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    store.delete(meal)
                    dismiss()
                }
            }
        }
        .presentationBackground(Theme.background)
    }
}

/// Schnell ergänzbare Fette aus der eingebauten Liste.
enum HiddenFat {
    struct Option {
        var label: String
        var food: String
        var grams: Double

        func item() -> FoodItem? {
            FoodCatalog.all.first { $0.name == food }?.item(grams: grams)
        }
    }

    static let options = [
        Option(label: "+ 1 TL Öl", food: "Olivenöl", grams: 5),
        Option(label: "+ 1 EL Öl", food: "Olivenöl", grams: 10),
        Option(label: "+ Butter", food: "Butter", grams: 10),
    ]

    static func isFat(_ name: String) -> Bool {
        let n = name.lowercased()
        return ["öl", "butter", "dressing", "mayo", "sahne"].contains { n.contains($0) }
    }
}
