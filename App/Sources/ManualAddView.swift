import SwiftUI
import VyoraCore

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
                    .padding(.horizontal, Theme.Space.xl)
                    .padding(.bottom, 100)
            }
            .vyoraScreen()
            .safeAreaInset(edge: .bottom) {
                Button("Als \(meal.type.label) speichern") {
                    if meal.title.trimmingCharacters(in: .whitespaces).isEmpty {
                        meal.title = meal.items.map(\.name).prefix(3).joined(separator: ", ")
                    }
                    store.upsert(meal)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Theme.Space.xl)
                .padding(.vertical, Theme.Space.s)
                .background(Theme.background)
                .disabled(meal.items.isEmpty)
            }
            .navigationTitle("Lebensmittel eintragen")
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
        .presentationBackground(Theme.background)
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
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(.body.weight(.medium)).foregroundStyle(Theme.textPrimary)
                            Text("\(food.portionLabel) · \(Int(food.portion)) g · ≈ \(Format.kcal(food.per100g.kcal * food.portion / 100)) kcal · Datenbank")
                                .font(.footnote)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: added.contains(food.name) ? "checkmark.circle.fill" : "plus.circle")
                            .foregroundStyle(Theme.accent)
                            .font(.title3)
                            .accessibilityLabel(added.contains(food.name) ? "hinzugefügt" : "hinzufügen")
                    }
                    .frame(minHeight: 44)
                }
                .listRowBackground(Theme.background)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .overlay {
                if FoodCatalog.search(query).isEmpty {
                    ContentUnavailableView("Nichts gefunden", systemImage: "magnifyingglass",
                                           description: Text("Die eingebaute Liste enthält häufige Lebensmittel. Eine größere Datenbank folgt."))
                }
            }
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
        .presentationBackground(Theme.background)
    }
}
