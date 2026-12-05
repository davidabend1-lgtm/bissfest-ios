import BissfestCore
import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    var onCapture: (CaptureSource) -> Void

    @State private var showSourceDialog = false
    @State private var editing: Meal?
    @State private var showManual = false

    private var today: Date { Date() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    if store.pendingCount > 0 {
                        Card {
                            Label(store.pendingCount == 1
                                  ? "1 Foto ist offline grob geschätzt und wird genauer, sobald Internet da ist."
                                  : "\(store.pendingCount) Fotos sind offline grob geschätzt und werden genauer, sobald Internet da ist.",
                                  systemImage: "icloud.slash")
                                .font(.footnote)
                                .foregroundStyle(Theme.softText)
                        }
                    }
                    if !store.hasAPIKey && AnalysisMode.current == .automatic {
                        Card {
                            Label("Ohne API-Schlüssel schätzt Bissfest Fotos grob auf dem iPhone. Für genaue Analysen unter „Ich“ > Einstellungen einen Claude-API-Schlüssel eintragen.",
                                  systemImage: "key.fill")
                                .font(.footnote)
                                .foregroundStyle(Theme.softText)
                        }
                    }
                    if let balance = store.balance(on: today) {
                        EnergyCard(balance: balance)
                        MacroCard(balance: balance)
                        BalanceCard(balance: balance)
                    }
                    mealsSection
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .background(Theme.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { captureBar }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Mahlzeit eintragen", isPresented: $showSourceDialog) {
                if CameraPicker.isAvailable {
                    Button("Foto aufnehmen") { onCapture(.camera) }
                }
                Button("Foto aus der Mediathek") { onCapture(.library) }
                Button("Ohne Foto eintragen") { showManual = true }
            }
            .sheet(item: $editing) { meal in
                MealEditorSheet(meal: meal)
            }
            .sheet(isPresented: $showManual) {
                ManualAddView()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(today.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE"))))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.tomato)
                .textCase(.uppercase)
            Text(greeting)
                .font(Theme.serif(32))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 12)
    }

    private var greeting: String {
        let name = store.profile?.name ?? ""
        let hour = Calendar.current.component(.hour, from: today)
        let base = switch hour {
        case 4..<11: "Guten Morgen"
        case 11..<17: "Mahlzeit"
        default: "Guten Abend"
        }
        return name.isEmpty ? base : "\(base), \(name)"
    }

    private var mealsSection: some View {
        let meals = store.meals(on: today)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Mahlzeiten")
                .font(Theme.serif(22))
                .padding(.top, 6)
            if meals.isEmpty {
                Card {
                    HStack(spacing: 14) {
                        Image(systemName: "camera.macro")
                            .font(.title)
                            .foregroundStyle(Theme.tomato)
                        Text("Noch nichts eingetragen. Ein Foto genügt, Bissfest erkennt Bestandteile und Mengen.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.softText)
                    }
                }
            }
            ForEach(meals) { meal in
                Button { editing = meal } label: { MealRow(meal: meal) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Bearbeiten", systemImage: "pencil") { editing = meal }
                        Button("Löschen", systemImage: "trash", role: .destructive) { store.delete(meal) }
                    }
            }
        }
    }

    private var captureBar: some View {
        HStack(spacing: 12) {
            Button {
                showManual = true
            } label: {
                Image(systemName: "text.badge.plus")
                    .font(.title3.weight(.semibold))
                    .frame(width: 58, height: 58)
                    .background(Theme.card, in: Circle())
                    .shadow(color: .black.opacity(0.1), radius: 10, y: 4)
            }
            .accessibilityLabel("Ohne Foto eintragen")

            Button {
                showSourceDialog = true
            } label: {
                Label("Essen fotografieren", systemImage: "camera.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(Theme.heroGradient, in: Capsule())
                    .shadow(color: Theme.tomato.opacity(0.35), radius: 14, y: 6)
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 8)
    }
}

/// Großer Energie-Ring mit ehrlicher Spanne.
struct EnergyCard: View {
    var balance: DayBalance

    var body: some View {
        Card(padding: 22) {
            HStack(spacing: 22) {
                ZStack {
                    ProgressRing(progress: balance.kcalProgress, lineWidth: 20)
                    VStack(spacing: 0) {
                        Text(balance.totals.kcal.kcalText)
                            .font(Theme.number(34))
                            .contentTransition(.numericText())
                        Text("von \(balance.targets.kcal.kcalText)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.softText)
                        Text("kcal")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Theme.softText)
                    }
                }
                .frame(width: 150, height: 150)

                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(balance.kcalRemaining >= 0 ? "Noch frei" : "Darüber")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.softText)
                        Text("\(abs(balance.kcalRemaining).kcalText) kcal")
                            .font(Theme.number(24))
                            .foregroundStyle(balance.kcalRemaining >= 0 ? Theme.ink : Theme.plum)
                    }
                    if balance.totals.kcal > 0 {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ehrliche Spanne")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.softText)
                            Text("\(balance.kcalRange.lowerBound.kcalText)–\(balance.kcalRange.upperBound.kcalText)")
                                .font(Theme.number(17, .semibold))
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct MacroCard: View {
    var balance: DayBalance

    var body: some View {
        Card {
            Grid(horizontalSpacing: 18, verticalSpacing: 16) {
                GridRow {
                    MacroBar(title: "Eiweiß", value: balance.totals.protein, target: balance.targets.proteinG, color: Theme.protein)
                    MacroBar(title: "Kohlenhydrate", value: balance.totals.carbs, target: balance.targets.carbsG, color: Theme.carbs)
                }
                GridRow {
                    MacroBar(title: "Fett", value: balance.totals.fat, target: balance.targets.fatG, color: Theme.fat)
                    MacroBar(title: "Ballaststoffe", value: balance.totals.fiber, target: balance.targets.fiberG, color: Theme.fiber)
                }
            }
        }
    }
}

/// Tagesbalance: Punkte für gute Versorgung und ein konkreter nächster Schritt.
struct BalanceCard: View {
    var balance: DayBalance

    var body: some View {
        Card {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    Circle().fill(Theme.basil.opacity(0.14))
                    Text("\(balance.score)")
                        .font(Theme.number(22))
                        .foregroundStyle(Theme.basil)
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tagesbalance")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.softText)
                    Text(balance.nextStep)
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct MealRow: View {
    var meal: Meal

    var body: some View {
        Card(padding: 12) {
            HStack(spacing: 14) {
                MealThumbnail(meal: meal)
                    .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: meal.type.symbol)
                        Text("\(meal.type.label) · \(meal.date.formatted(date: .omitted, time: .shortened))")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.softText)
                    Text(meal.title)
                        .font(.headline)
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        Text("E \(Int(meal.nutrients.protein.rounded())) g").foregroundStyle(Theme.protein)
                        Text("K \(Int(meal.nutrients.carbs.rounded())) g").foregroundStyle(Theme.carbs)
                        Text("F \(Int(meal.nutrients.fat.rounded())) g").foregroundStyle(Theme.fat)
                    }
                    .font(.caption2.weight(.bold))
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 6) {
                    Text(meal.nutrients.kcal.kcalText)
                        .font(Theme.number(20))
                    Text("kcal")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.softText)
                    if meal.isPending {
                        Image(systemName: "icloud.slash")
                            .font(.caption)
                            .foregroundStyle(Theme.saffron)
                            .accessibilityLabel("Wird mit Internet genauer geschätzt")
                    } else {
                        Circle().fill(Theme.color(for: meal.confidence)).frame(width: 8, height: 8)
                            .accessibilityLabel(meal.confidence.label)
                    }
                }
            }
        }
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
                    Theme.track
                    Image(systemName: meal.type.symbol)
                        .font(.title2)
                        .foregroundStyle(Theme.tomato)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
