import BissfestCore
import SwiftUI

/// Ohne Foto eintragen: aus der eingebauten Liste wählen, Mengen einstellen, speichern.
struct ManualAddView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var meal = Meal(date: Date(), title: "",
                                   type: MealType.suggested(hour: Calendar.current.component(.hour, from: Date())),
                                   items: [])
    @State private var showCatalog = true
    @State private var hint = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                MealEditorContent(meal: $meal, photo: nil, analysis: nil, hint: $hint)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 100)
            }
            .background(Theme.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                Button("Speichern") {
                    if meal.title.trimmingCharacters(in: .whitespaces).isEmpty {
                        meal.title = meal.items.map(\.name).prefix(3).joined(separator: ", ")
                    }
                    store.upsert(meal)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
                .disabled(meal.items.isEmpty)
            }
            .navigationTitle("Ohne Foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .sheet(isPresented: $showCatalog) {
                CatalogPicker { meal.items.append($0) }
            }
        }
    }
}

/// Suche in der eingebauten Lebensmittel-Liste. Mehrere Treffer nacheinander antippen.
struct CatalogPicker: View {
    @Environment(\.dismiss) private var dismiss
    var onPick: (FoodItem) -> Void
    @State private var query = ""
    @State private var added: Set<String> = []

    var body: some View {
        NavigationStack {
            List(FoodCatalog.search(query)) { food in
                Button {
                    onPick(food.item())
                    added.insert(food.name)
                } label: {
                    HStack(spacing: 14) {
                        Text(food.emoji).font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(.body.weight(.medium)).foregroundStyle(Theme.ink)
                            Text("\(food.portionLabel) · \(Int(food.portion)) g · \((food.per100g.kcal * food.portion / 100).kcalText) kcal")
                                .font(.caption)
                                .foregroundStyle(Theme.softText)
                        }
                        Spacer()
                        Image(systemName: added.contains(food.name) ? "checkmark.circle.fill" : "plus.circle")
                            .foregroundStyle(added.contains(food.name) ? Theme.basil : Theme.tomato)
                            .font(.title3)
                    }
                }
            }
            .listStyle(.plain)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Lebensmittel suchen")
            .navigationTitle("Hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}
