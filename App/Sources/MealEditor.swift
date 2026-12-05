import BissfestCore
import SwiftUI

/// Gemeinsamer Inhalt für "Analyse prüfen" und "Mahlzeit bearbeiten".
struct MealEditorContent: View {
    @Binding var meal: Meal
    var photo: UIImage?
    var analysis: FoodAnalysis?
    @Binding var hint: String
    var onReanalyze: (() -> Void)?

    @State private var answeredQuestion: String?
    @State private var showCatalog = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(height: 230)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .padding(.top, 8)
            }

            TextField("Name der Mahlzeit", text: $meal.title)
                .font(Theme.serif(26))

            summary

            if let analysis, !analysis.questionText.isEmpty, answeredQuestion == nil {
                questionCard(analysis)
            }

            if let note = meal.note {
                Label(note, systemImage: "lightbulb")
                    .font(.footnote)
                    .foregroundStyle(Theme.softText)
            }

            Picker("Mahlzeit", selection: $meal.type) {
                ForEach(MealType.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            Text("Bestandteile")
                .font(Theme.serif(20))
                .padding(.top, 4)
            ForEach($meal.items) { $item in
                ItemRow(item: $item) {
                    meal.items.removeAll { $0.id == item.id }
                }
            }
            Button("Lebensmittel hinzufügen", systemImage: "plus.circle.fill") { showCatalog = true }
                .font(.subheadline.weight(.semibold))
                .sheet(isPresented: $showCatalog) {
                    CatalogPicker { meal.items.append($0) }
                }

            if let onReanalyze {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Stimmt etwas nicht?")
                            .font(.headline)
                        TextField("z. B. „Vollkornnudeln, ohne Käse“", text: $hint, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                        Button("Mit Hinweis neu schätzen", systemImage: "arrow.clockwise", action: onReanalyze)
                            .font(.subheadline.weight(.semibold))
                            .disabled(hint.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
    }

    private var summary: some View {
        let n = meal.nutrients
        let range = meal.kcalRange
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("≈ \(n.kcal.kcalText)")
                        .font(Theme.number(40))
                        .contentTransition(.numericText())
                    Text("kcal").font(.headline).foregroundStyle(Theme.softText)
                    Spacer()
                    ConfidenceBadge(confidence: meal.confidence)
                }
                if range.upperBound - range.lowerBound >= 10 {
                    Text("Wahrscheinlich zwischen \(range.lowerBound.kcalText) und \(range.upperBound.kcalText) kcal")
                        .font(.footnote)
                        .foregroundStyle(Theme.softText)
                }
                HStack(spacing: 10) {
                    chip("Eiweiß", n.protein, Theme.protein)
                    chip("Kohlenh.", n.carbs, Theme.carbs)
                    chip("Fett", n.fat, Theme.fat)
                    chip("Ballast.", n.fiber, Theme.fiber)
                }
            }
        }
        .animation(.snappy, value: n.kcal)
    }

    private func chip(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(Int(value.rounded())) g").font(Theme.number(16, .semibold))
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Theme.softText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// Eine Rückfrage statt Scheingenauigkeit.
    private func questionCard(_ analysis: FoodAnalysis) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("Eine Frage macht es genauer", systemImage: "questionmark.bubble.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.tomato)
                Text(analysis.questionText)
                    .font(.headline)
                FlowButtons(options: analysis.questionOptions.map(\.label)) { index in
                    let option = analysis.questionOptions[index]
                    withAnimation(.snappy) {
                        if option.kcalDelta != 0 || option.fatDelta != 0 {
                            meal.items.append(FoodAnalysis.adjustmentItem(for: option))
                        }
                        answeredQuestion = option.label
                    }
                }
            }
        }
        .transition(.scale.combined(with: .opacity))
    }
}

/// Antwort-Knöpfe nebeneinander, bei Platzmangel untereinander.
struct FlowButtons: View {
    var options: [String]
    var onSelect: (Int) -> Void

    var body: some View {
        ViewThatFits {
            HStack(spacing: 8) { buttons }
            VStack(alignment: .leading, spacing: 8) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        ForEach(Array(options.enumerated()), id: \.offset) { index, label in
            Button(label) { onSelect(index) }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Theme.track, in: Capsule())
                .foregroundStyle(Theme.ink)
        }
    }
}

/// Ein Bestandteil mit Mengen-Regler.
struct ItemRow: View {
    @Binding var item: FoodItem
    var onDelete: () -> Void

    private var sliderMax: Double { max(300, (item.gramsMax * 2).rounded(to: 50)) }

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(.subheadline.weight(.semibold))
                        Text(gramsText)
                            .font(.caption)
                            .foregroundStyle(Theme.softText)
                    }
                    Spacer()
                    Text("\(item.nutrients.kcal.kcalText) kcal")
                        .font(Theme.number(16, .semibold))
                    Button(action: onDelete) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.softText.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.name) entfernen")
                }
                if item.per100g.kcal > 0 {
                    HStack(spacing: 10) {
                        Slider(value: Binding(get: { item.grams }, set: { item.setGrams(($0 / 5).rounded() * 5) }),
                               in: 0...sliderMax)
                            .tint(Theme.tomato)
                        Button {
                            item.confirm()
                        } label: {
                            Image(systemName: item.gramsMin == item.gramsMax ? "checkmark.seal.fill" : "scalemass")
                                .foregroundStyle(item.gramsMin == item.gramsMax ? Theme.basil : Theme.softText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Menge stimmt")
                    }
                }
            }
        }
    }

    private var gramsText: String {
        let g = Int(item.grams.rounded())
        if item.gramsMax - item.gramsMin >= 5 {
            return "≈ \(g) g (\(Int(item.gramsMin.rounded()))–\(Int(item.gramsMax.rounded())) g) · \(item.confidence.label)"
        }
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if meal.isPending {
                        Card {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("Wird genauer geschätzt, sobald Internet da ist.", systemImage: "icloud.slash")
                                    .font(.subheadline.weight(.semibold))
                                Button("Schätzung so lassen") { meal.pendingAnalysis = nil }
                                    .font(.subheadline)
                            }
                        }
                        .padding(.top, 8)
                    }
                    MealEditorContent(meal: $meal, photo: PhotoStore.image(for: meal.photoFile), analysis: nil, hint: $hint)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .background(Theme.paper.ignoresSafeArea())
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
                ToolbarItem(placement: .bottomBar) {
                    Button("Mahlzeit löschen", role: .destructive) {
                        store.delete(meal)
                        dismiss()
                    }
                    .foregroundStyle(.red)
                }
            }
        }
    }
}
