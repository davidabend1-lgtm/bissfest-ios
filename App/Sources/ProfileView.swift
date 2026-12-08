import SwiftUI
import VyoraCore

/// Profil & Einstellungen (aus „Heute“ oben rechts): Ziele, Ernährung, Foto-Analyse, Datenschutz.
struct ProfileSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var exportURL: URL?
    @State private var csvURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                    if let profile = store.profile {
                        ProfileEditor(profile: Binding(get: { profile }, set: { store.setProfile($0) }))
                    }

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Foto-Analyse")
                        NavigationLink {
                            AnalysisSettingsView()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Claude-API und Offline-Modus")
                                    Text(store.hasAPIKey ? "Schlüssel gespeichert" : "Kein Schlüssel: nur grobe Schätzung auf dem iPhone")
                                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
                            }
                            .padding(Theme.Space.l)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Verbindungen")
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Apple Health")
                                Text("Nicht verbunden. Optional und für eine spätere Version geplant. VYORA funktioniert vollständig ohne.")
                                    .font(.footnote).foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Datenschutz")
                        VStack(spacing: 0) {
                            if let exportURL {
                                ShareLink(item: exportURL) {
                                    row("Export teilen", detail: "VYORA-Export.json")
                                }
                            } else {
                                Button { exportURL = store.exportFile() } label: {
                                    row("Daten exportieren", detail: "JSON")
                                }
                            }
                            Divider().overlay(Theme.divider)
                            if let csvURL {
                                ShareLink(item: csvURL) {
                                    row("Tabelle teilen", detail: "VYORA-Mahlzeiten.csv")
                                }
                            } else {
                                Button { csvURL = store.exportCSVFile() } label: {
                                    row("Mahlzeiten als Tabelle", detail: "CSV")
                                }
                            }
                            Divider().overlay(Theme.divider)
                            Button(role: .destructive) { confirmDelete = true } label: {
                                Text("Alle Daten löschen")
                                    .foregroundStyle(Theme.error)
                                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, Theme.Space.l)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                        Text("Kein Konto, keine Werbung, keine Analyse-Tools. Mahlzeiten, Fotos und Profil bleiben verschlüsselt auf diesem iPhone. Gesundheitsdaten werden weder verkauft noch für KI-Training genutzt.")
                            .font(.footnote).foregroundStyle(Theme.textSecondary)
                    }

                    Text("VYORA schätzt und gibt keine medizinischen Diagnosen oder Behandlungsempfehlungen. Bei Diabetes, Nierenerkrankungen, Schwangerschaft, Essstörungen oder für Kinder bitte Ziele mit Ärztin, Arzt oder Ernährungsfachkraft absprechen.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                .padding(Theme.Space.xl)
                .foregroundStyle(Theme.textPrimary)
            }
            .vyoraScreen()
            .navigationTitle("Profil & Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .confirmationDialog("Alle Mahlzeiten, Pläne, Fotos und das Profil löschen? Das lässt sich nicht rückgängig machen.",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Endgültig löschen", role: .destructive) {
                    store.deleteAll()
                    dismiss()
                }
            }
        }
        .presentationBackground(Theme.background)
    }

    private func row(_ title: String, detail: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.textPrimary)
            Spacer()
            Text(detail).font(.footnote).foregroundStyle(Theme.textSecondary)
        }
        .frame(minHeight: 52)
    }
}

/// Ziele, Körperdaten, Ernährung. Wird auch im Onboarding genutzt.
struct ProfileEditor: View {
    @Binding var profile: Profile
    var showsBody = true
    @State private var showWhy = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
            targetsCard

            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionLabel("Was ist dir wichtig?")
                ChipFlow(items: NutritionFocus.allCases, title: \.shortLabel,
                         isSelected: { profile.focus == $0 }, onTap: { setFocus($0) })
                if profile.focus == .weight || profile.goal != .maintain {
                    Picker("Gewichtsziel", selection: $profile.goal) {
                        ForEach(Goal.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 4)
                }
            }

            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionLabel("Alltag")
                ChipFlow(items: Lifestyle.allCases, title: \.label,
                         isSelected: { profile.lifestyle == $0 }, onTap: { profile.lifestyle = $0 })
                Text(profile.lifestyle.pitch).font(.footnote).foregroundStyle(Theme.textSecondary)
            }

            if showsBody { bodyData }

            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionLabel("Ernährungsweise")
                ChipFlow(items: DietPattern.allCases, title: \.label,
                         isSelected: { profile.diet == $0 }, onTap: { profile.diet = $0 })
            }
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionLabel("Allergien & Ausschlüsse")
                ChipFlow(items: Allergen.allCases, title: \.label,
                         isSelected: { profile.exclusions.contains($0) },
                         onTap: { a in
                             if profile.exclusions.contains(a) { profile.exclusions.remove(a) } else { profile.exclusions.insert(a) }
                         })
                Text("VYORA erkennt Allergene nicht sicher auf Fotos. Ausschlüsse gelten für Rezeptvorschläge.")
                    .font(.footnote).foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private func setFocus(_ focus: NutritionFocus) {
        profile.focus = focus
        if focus != .weight { profile.goal = .maintain }
        if focus != .custom { profile.customKcal = nil }
        if focus == .custom && profile.customKcal == nil {
            profile.customKcal = TargetCalculator.targets(for: profile).kcal
        }
    }

    private var targetsCard: some View {
        let t = TargetCalculator.targets(for: profile)
        return Card(padding: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: $profile.showsCalorieBudget) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kalorienbudget anzeigen")
                        Text(profile.isMinor ? "Unter 18 nicht verfügbar"
                             : (profile.showsCalorieBudget ? "An" : "Aus: Fokus auf Nährstoffe und Gewohnheiten"))
                            .font(.footnote).foregroundStyle(Theme.textSecondary)
                    }
                }
                .disabled(profile.isMinor)

                if profile.calorieBudgetVisible {
                    HStack(alignment: .firstTextBaseline) {
                        Text("≈ \(Format.kcal(t.kcal))").font(Theme.value())
                        Text("kcal pro Tag").font(.headline).foregroundStyle(Theme.textSecondary)
                    }
                    if profile.focus == .custom {
                        Stepper(value: Binding(get: { profile.customKcal ?? t.kcal },
                                               set: { profile.customKcal = $0 }),
                                in: 1200...4500, step: 50) {
                            Text("Eigenes Tagesziel").font(.subheadline)
                        }
                    }
                }
                HStack(spacing: 8) {
                    target("Protein", t.proteinG)
                    target("Kohlenhydr.", t.carbsG)
                    target("Fett", t.fatG)
                    target("Ballastst.", t.fiberG)
                }
                ForEach(t.warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(Theme.warning)
                }
                DisclosureGroup(isExpanded: $showWhy) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(t.explanation.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .frame(width: 20, height: 20)
                                    .background(Theme.surfaceSecondary, in: Circle())
                                Text(step).font(.footnote)
                            }
                        }
                        Text("Grundlagen: Mifflin et al. 1990; DGE-Referenzwerte; ISSN-Positionspapier Protein und Sport (2017); Morton et al. 2018. Schätzungen, keine medizinische Beratung.")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(.top, 10)
                } label: {
                    Text("Wie entstehen diese Ziele?").font(.subheadline.weight(.semibold))
                }
                .tint(Theme.accent)
            }
        }
    }

    private func target(_ title: String, _ grams: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
            Text("\(Int(grams)) g").font(.subheadline.weight(.bold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var bodyData: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionLabel("Körperdaten (optional)")
            VStack(spacing: 0) {
                TextField("Vorname (optional)", text: $profile.name)
                    .textContentType(.givenName)
                    .frame(minHeight: 52)
                Divider().overlay(Theme.divider)
                stepper("Alter", value: Binding(get: { Double(profile.age) }, set: { profile.age = Int($0); profile.usesDefaultBodyData = false }),
                        range: 14...100, step: 1, unit: "Jahre")
                Divider().overlay(Theme.divider)
                stepper("Größe", value: Binding(get: { profile.heightCm }, set: { profile.heightCm = $0; profile.usesDefaultBodyData = false }),
                        range: 130...220, step: 1, unit: "cm")
                Divider().overlay(Theme.divider)
                stepper("Gewicht", value: Binding(get: { profile.weightKg }, set: { profile.weightKg = $0; profile.usesDefaultBodyData = false }),
                        range: 35...250, step: 0.5, unit: "kg")
            }
            .padding(.horizontal, Theme.Space.l)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))

            SectionLabel("Aktivität im Alltag").padding(.top, Theme.Space.s)
            ChipFlow(items: ActivityLevel.allCases, title: \.label,
                     isSelected: { profile.activity == $0 }, onTap: { profile.activity = $0 })
            Text(profile.activity.detail).font(.footnote).foregroundStyle(Theme.textSecondary)

            SectionLabel("Berechnungsgrundlage").padding(.top, Theme.Space.s)
            ChipFlow(items: Sex.allCases, title: \.label,
                     isSelected: { profile.sex == $0 }, onTap: { profile.sex = $0 })
            Text("Nur für die Formel des Grundumsatzes. „Keine Angabe“ rechnet mit dem Mittelwert.")
                .font(.footnote).foregroundStyle(Theme.textSecondary)
        }
    }

    private func stepper(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, unit: String) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(title)
                Spacer()
                Text(step < 1 ? String(format: "%.1f", value.wrappedValue).replacingOccurrences(of: ".", with: ",")
                              : "\(Int(value.wrappedValue))")
                    .font(.body.weight(.semibold).monospacedDigit())
                Text(unit).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(minHeight: 52)
    }
}

/// Erster Start: Willkommen, Nutzen, Ziel, Angaben (optional), Ernährung, Gut zu wissen.
struct OnboardingView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var profile = Profile.defaults()
    @State private var bodyEntered = false

    private let lastStep = 5

    var body: some View {
        VStack(spacing: 0) {
            if step > 0 {
                HStack {
                    Button { step -= 1 } label: {
                        Image(systemName: "chevron.left").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Zurück")
                    Spacer()
                    HStack(spacing: 6) {
                        ForEach(1...lastStep, id: \.self) { i in
                            Capsule()
                                .fill(i <= step ? Theme.accent : Theme.divider)
                                .frame(width: i == step ? 22 : 6, height: 6)
                        }
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Schritt \(step) von \(lastStep)")
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, Theme.Space.m)
            }
            ScrollView {
                Group {
                    switch step {
                    case 0: welcome
                    case 1: value
                    case 2: focus
                    case 3: bodyStep
                    case 4: diet
                    default: trust
                    }
                }
                .padding(.horizontal, Theme.Space.xxl)
                .padding(.vertical, Theme.Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: Theme.Space.s) {
                Button(step == 0 ? "Los geht’s" : step == lastStep ? "VYORA starten" : "Weiter") { next() }
                    .buttonStyle(PrimaryButtonStyle())
                if step == 3 {
                    Button("Überspringen") {
                        profile.usesDefaultBodyData = true
                        step += 1
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, Theme.Space.xxl)
            .padding(.bottom, Theme.Space.l)
        }
        .vyoraScreen()
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: step)
        .interactiveDismissDisabled()
    }

    private func next() {
        if step == 3 { profile.usesDefaultBodyData = !bodyEntered }
        if step < lastStep {
            step += 1
        } else {
            if profile.isMinor { profile.showsCalorieBudget = false }
            store.setProfile(profile)
        }
    }

    private var welcome: some View {
        VStack(spacing: Theme.Space.xxl) {
            Spacer(minLength: 120)
            VyoraMark(size: 112)
            VStack(spacing: Theme.Space.s) {
                Text("VYORA")
                    .font(.system(.largeTitle, design: .default).weight(.bold))
                    .tracking(8)
                Text("Eat Smart. Live Better.").font(.title3.weight(.medium))
                Text("Your nutrition. Your rhythm.").font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            .accessibilityElement(children: .combine)
            if store.loadProblem {
                Label("Deine gespeicherten Daten ließen sich nicht lesen. Eine Kopie liegt sicher im App-Ordner, VYORA startet neu.",
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
                    .padding(.horizontal, Theme.Space.xl)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var value: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text("So hilft dir VYORA").font(Theme.largeTitle)
            feature("viewfinder", "Erfassen", "Mahlzeit fotografieren. VYORA schätzt Bestandteile und Portionen, du prüfst und bestätigst.")
            feature("chart.bar", "Verstehen", "Energie, Protein, Kohlenhydrate, Fett und Ballaststoffe, klar und mit Quelle.")
            feature("calendar", "Planen", "Realistische Vorschläge für deine nächste Mahlzeit, passend zu deinem Tag.")
        }
    }

    private func feature(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.l) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.surface, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title3.weight(.semibold))
                Text(text).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var focus: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Was ist dir wichtig?").font(Theme.largeTitle)
                Text("Du kannst das jederzeit ändern.").foregroundStyle(Theme.textSecondary)
            }
            VStack(spacing: 10) {
                ForEach(NutritionFocus.allCases, id: \.self) { f in
                    Button {
                        profile.focus = f
                        if f != .weight { profile.goal = .maintain }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: profile.focus == f ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(profile.focus == f ? Theme.accent : Theme.textSecondary)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.label).font(.headline)
                                Text(f.detail).font(.subheadline).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, Theme.Space.l)
                        .frame(minHeight: 64)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.primary, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.primary, style: .continuous)
                            .stroke(profile.focus == f ? Theme.accent : Color.clear, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(profile.focus == f ? .isSelected : [])
                }
            }
            if profile.focus == .weight {
                Picker("Gewichtsziel", selection: $profile.goal) {
                    ForEach(Goal.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Card {
                Toggle(isOn: $profile.showsCalorieBudget) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kalorienbudget anzeigen").font(.headline)
                        Text("Aus: Fokus auf Nährstoffe und Gewohnheiten.").font(.footnote).foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
    }

    private var bodyStep: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ein paar Angaben").font(Theme.largeTitle)
                Text("Optional. Nur für die Schätzung deiner Tagesziele. Ohne Angaben rechnet VYORA mit Standardwerten.")
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ProfileEditor(profile: Binding(get: { profile }, set: { profile = $0; bodyEntered = true }))
            if profile.isMinor {
                Text("Für Personen unter 18 zeigt VYORA keine Kalorienziele. Bei Fragen zur Ernährung helfen Fachpersonen.")
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
            }
        }
    }

    private var diet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ernährung & Unverträglichkeiten").font(Theme.largeTitle)
                Text("Damit Vorschläge zu dir passen.").foregroundStyle(Theme.textSecondary)
            }
            SectionLabel("Ernährungsweise")
            ChipFlow(items: DietPattern.allCases, title: \.label,
                     isSelected: { profile.diet == $0 }, onTap: { profile.diet = $0 })
            SectionLabel("Allergien & Ausschlüsse")
            ChipFlow(items: Allergen.allCases, title: \.label,
                     isSelected: { profile.exclusions.contains($0) },
                     onTap: { a in
                         if profile.exclusions.contains(a) { profile.exclusions.remove(a) } else { profile.exclusions.insert(a) }
                     })
            Text("VYORA erkennt Allergene nicht sicher auf Fotos. Prüfe Zutaten bei Allergien immer selbst.")
                .font(.footnote).foregroundStyle(Theme.textSecondary)
        }
    }

    private var trust: some View {
        let t = TargetCalculator.targets(for: profile)
        return VStack(alignment: .leading, spacing: Theme.Space.xl) {
            Text("Gut zu wissen").font(Theme.largeTitle)
            point("Schätzungen, keine Messungen", "Werte aus Fotos sind Näherungen. Du prüfst und änderst alles, bevor es gespeichert wird.")
            point("Ziele sind Richtwerte", "Sie beruhen auf deinen Angaben und lassen sich jederzeit anpassen oder ausschalten.")
            point("Keine medizinische Beratung", "Bei Erkrankungen oder besonderen Ernährungsbedürfnissen helfen qualifizierte Fachpersonen.")
            point("Zugriffe erst bei Bedarf", "Kamera und Fotos fragt VYORA erst, wenn du sie nutzt. Deine Daten bleiben auf dem iPhone.")
            Card {
                Text(profile.calorieBudgetVisible
                     ? "Dein geschätztes Tagesziel: etwa \(Format.kcal(t.kcal)) kcal und \(Int(t.proteinG)) g Protein."
                     : "Fokus auf Nährstoffe, ohne Kalorienbudget. Protein-Richtwert etwa \(Int(t.proteinG)) g.")
                    .font(.subheadline)
            }
        }
    }

    private func point(_ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "checkmark").font(.headline).foregroundStyle(Theme.accent).padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
