import BissfestCore
import SwiftUI

/// Profil, Tagesvorgaben mit Herleitung, Einstellungen.
struct ProfileView: View {
    @Environment(AppStore.self) private var store
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("Deine Vorgaben")
                            .font(Theme.serif(32))
                        Spacer()
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape.fill").font(.title3)
                        }
                        .accessibilityLabel("Einstellungen")
                    }
                    .padding(.top, 12)
                    if let profile = store.profile {
                        ProfileEditor(profile: Binding(get: { profile }, set: { store.setProfile($0) }))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .background(Theme.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }
}

/// Eingabe der Körperdaten mit sofort sichtbaren Vorgaben.
struct ProfileEditor: View {
    @Binding var profile: Profile
    @State private var showWhy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            targetsCard

            sectionTitle("Was passt zu dir?")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Lifestyle.allCases, id: \.self) { lifestyle in
                    LifestyleTile(lifestyle: lifestyle, selected: profile.lifestyle == lifestyle) {
                        withAnimation(.snappy) { profile.lifestyle = lifestyle }
                    }
                }
            }
            if profile.age >= 65 && profile.lifestyle == .everyday {
                Label("Ab 65 empfiehlt die DGE mehr Eiweiß. Tipp: „Ab 65“ wählen.", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(Theme.tomato)
            }

            sectionTitle("Ziel")
            Picker("Ziel", selection: $profile.goal) {
                ForEach(Goal.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            sectionTitle("Körper")
            Card {
                VStack(spacing: 14) {
                    TextField("Vorname (optional)", text: $profile.name)
                        .textContentType(.givenName)
                    Divider()
                    Picker("Geschlecht", selection: $profile.sex) {
                        ForEach(Sex.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    numberRow("Alter", value: Binding(get: { Double(profile.age) }, set: { profile.age = Int($0) }),
                              range: 14...100, step: 1, unit: "Jahre")
                    numberRow("Größe", value: $profile.heightCm, range: 130...220, step: 1, unit: "cm")
                    numberRow("Gewicht", value: $profile.weightKg, range: 35...220, step: 0.5, unit: "kg")
                }
            }

            sectionTitle("Bewegung im Alltag")
            VStack(spacing: 10) {
                ForEach(ActivityLevel.allCases, id: \.self) { level in
                    Button {
                        withAnimation(.snappy) { profile.activity = level }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(level.label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                                Text(level.detail).font(.caption).foregroundStyle(Theme.softText)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: profile.activity == level ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(profile.activity == level ? Theme.tomato : Theme.softText)
                        }
                        .padding(14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var targetsCard: some View {
        let t = TargetCalculator.targets(for: profile)
        return Card(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(t.kcal.kcalText)
                        .font(Theme.number(44))
                        .contentTransition(.numericText())
                    Text("kcal pro Tag").font(.headline).foregroundStyle(Theme.softText)
                }
                HStack(spacing: 10) {
                    targetChip("Eiweiß", t.proteinG, Theme.protein)
                    targetChip("Kohlenh.", t.carbsG, Theme.carbs)
                    targetChip("Fett", t.fatG, Theme.fat)
                    targetChip("Ballast.", t.fiberG, Theme.fiber)
                }
                ForEach(t.warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.tomato)
                }
                DisclosureGroup("Warum diese Zahlen?", isExpanded: $showWhy) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(t.explanation.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.caption2.weight(.bold))
                                    .frame(width: 20, height: 20)
                                    .background(Theme.tomato.opacity(0.15), in: Circle())
                                    .foregroundStyle(Theme.tomato)
                                Text(step).font(.footnote)
                            }
                        }
                        Text("Quellen: Mifflin et al. 1990; DGE-Referenzwerte für Energie, Protein, Fett, Ballaststoffe; ISSN-Positionspapier Protein und Sport (2017); Morton et al. 2018. Keine medizinische Beratung.")
                            .font(.caption2)
                            .foregroundStyle(Theme.softText)
                            .padding(.top, 4)
                    }
                    .padding(.top, 10)
                }
                .font(.subheadline.weight(.semibold))
                .tint(Theme.tomato)
            }
        }
        .animation(.snappy, value: t.kcal)
    }

    private func targetChip(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(Int(value)) g").font(Theme.number(16, .semibold))
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Theme.softText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(Theme.serif(20)).padding(.top, 4)
    }

    private func numberRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, unit: String) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(title)
                Spacer()
                Text(step < 1 ? String(format: "%.1f", value.wrappedValue).replacingOccurrences(of: ".", with: ",")
                              : "\(Int(value.wrappedValue))")
                    .font(Theme.number(17, .semibold))
                Text(unit).foregroundStyle(Theme.softText)
            }
        }
    }
}

struct LifestyleTile: View {
    var lifestyle: Lifestyle
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: lifestyle.symbol)
                    .font(.title2)
                    .foregroundStyle(selected ? .white : Theme.tomato)
                Text(lifestyle.label)
                    .font(.headline)
                Text(lifestyle.pitch)
                    .font(.caption)
                    .opacity(0.85)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? .white : Theme.ink)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.heroGradient)
                } else {
                    RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.card)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Erster Start: Begrüßung, dann Profil.
struct OnboardingView: View {
    @Environment(AppStore.self) private var store
    @State private var page = 0
    @State private var profile = Profile(sex: .female, age: 40, heightCm: 170, weightKg: 70,
                                         activity: .moderate, lifestyle: .everyday, goal: .maintain)

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if page == 0 { welcome } else { setup }
        }
        .animation(.snappy, value: page)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()
            ZStack {
                Circle().fill(Theme.heroGradient).frame(width: 96, height: 96)
                Image(systemName: "fork.knife").font(.system(size: 40, weight: .bold)).foregroundStyle(.white)
            }
            Text("Bissfest")
                .font(Theme.serif(52))
            Text("Fotografier dein Essen. Bissfest erkennt, was auf dem Teller liegt, und sagt dir ehrlich, wie sicher die Schätzung ist.")
                .font(.title3)
                .foregroundStyle(Theme.softText)
            VStack(alignment: .leading, spacing: 14) {
                feature("camera.viewfinder", "Foto statt Tippen", "Bestandteile und Mengen in Sekunden.")
                feature("plusminus", "Ehrliche Spanne", "Statt Scheingenauigkeit: Bereich und eine gezielte Rückfrage.")
                feature("figure.walk.motion", "Vorgaben, die zu dir passen", "Alltag, Sport oder ab 65, nachvollziehbar berechnet.")
                feature("lock.fill", "Deine Daten bleiben bei dir", "Kein Konto, keine Werbung, alles auf dem iPhone.")
            }
            .padding(.top, 8)
            Spacer()
            Button("Los geht’s") { page = 1 }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(26)
    }

    private func feature(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.headline)
                .foregroundStyle(Theme.tomato)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(Theme.softText)
            }
        }
    }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Ein paar Angaben")
                    .font(Theme.serif(32))
                    .padding(.top, 20)
                Text("Daraus berechnet Bissfest deine Tagesvorgaben. Du kannst alles später ändern.")
                    .foregroundStyle(Theme.softText)
                ProfileEditor(profile: $profile)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 110)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Vorgaben übernehmen") {
                store.setProfile(profile)
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 18)
            .padding(.bottom, 8)
        }
        .onChange(of: profile.age) { old, new in
            // Beim Überschreiten der 65 die passenden Werte vorschlagen.
            if old < 65 && new >= 65 && profile.lifestyle == .everyday { profile.lifestyle = .senior }
        }
    }
}
