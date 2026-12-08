import PhotosUI
import SwiftUI
import VyoraCore

enum CaptureSource {
    case camera, library, demo
}

struct CaptureRequest: Identifiable {
    let id = UUID()
    var source: CaptureSource
}

/// Foto aufnehmen → analysieren → speichern.
/// Mit „Automatisch speichern“ (Standard) landet eine erkannte Mahlzeit sofort im Tagebuch,
/// sonst und bei unklarer Erkennung öffnet sich die Prüfansicht.
struct CaptureFlow: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var request: CaptureRequest
    /// Nach dem Speichern (z. B. zu „Heute“ wechseln). `true`, wenn ohne Prüfansicht gespeichert wurde.
    var onSaved: (Meal, Bool) -> Void = { _, _ in }

    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showLibrary = false
    @State private var analysis: FoodAnalysis?
    @State private var draft: Meal?
    @State private var errorText: String?
    @State private var hint = ""
    @State private var isAnalyzing = false
    @State private var confirmDiscard = false
    @State private var alternatives: [CatalogFood] = []
    /// Aufnahmezeit aus dem Foto (Mediathek), sonst jetzt.
    @State private var photoTaken: Date?
    /// Automatisch speichern nur nach der ersten Analyse, nie nach „Neu schätzen“.
    @State private var autoSaveChecked = false
    /// Merkmale des Fotos aus dem Essens-Modell: damit lernt VYORA aus der gespeicherten Mahlzeit.
    @State private var embedding: [Float]?

    var body: some View {
        Group {
            if let draft = Binding($draft), let image {
                NavigationStack {
                    ScrollView {
                        MealEditorContent(meal: draft, photo: image, analysis: analysis, hint: $hint,
                                          onReanalyze: { Task { await analyze(image) } },
                                          alternatives: alternatives)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 110)
                    }
                    .vyoraScreen()
                    .safeAreaInset(edge: .bottom) {
                        VStack(spacing: 6) {
                            Button("Als \(draft.wrappedValue.type.label) speichern") { save() }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(draft.wrappedValue.items.isEmpty)
                            Text("Erst nach dem Speichern landet die Mahlzeit im Tagebuch.")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(.horizontal, Theme.Space.xl)
                        .padding(.top, Theme.Space.s)
                        .padding(.bottom, Theme.Space.s)
                        .background(Theme.background)
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Verwerfen") { confirmDiscard = true }
                        }
                    }
                    .confirmationDialog("Diese Schätzung verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                        Button("Verwerfen", role: .destructive) { dismiss() }
                        Button("Weiter prüfen", role: .cancel) {}
                    } message: {
                        Text("Die Mahlzeit wird nicht gespeichert.")
                    }
                    .navigationTitle("Prüfen & bestätigen")
                    .navigationBarTitleDisplayMode(.inline)
                    .overlay {
                        if isAnalyzing { AnalyzingOverlay(image: image) }
                    }
                }
            } else if let image {
                if let errorText {
                    failure(errorText, image: image)
                } else {
                    AnalyzingOverlay(image: image)
                        .task { await analyze(image) }
                }
            } else if request.source == .camera {
                CameraPicker { picked in
                    if let picked { image = picked } else { dismiss() }
                }
                .ignoresSafeArea()
            } else {
                Theme.background.ignoresSafeArea()
            }
        }
        .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
        .onChange(of: showLibrary) { _, shown in
            if !shown && pickerItem == nil && image == nil { dismiss() }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    photoTaken = PhotoMetadata.dateTaken(data)
                    image = ui
                } else {
                    dismiss()
                }
            }
        }
        .onAppear {
            // Modelle schon laden, während die Kamera offen ist: die Analyse startet dann schneller.
            FoodModel.shared.prewarm()
            AppleIntelligenceAnalyzer.prewarm()
            switch request.source {
            case .library: showLibrary = true
            case .demo:
                let demo = DemoData.image(named: "demo-salmon")!
                image = demo
                apply(DemoData.analysis, photoFile: "demo-salmon")
            case .camera: break
            }
        }
    }

    private func failure(_ text: String, image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Spacer()
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: 120, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                .accessibilityHidden(true)
            Label("Das hat nicht geklappt", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Theme.warning)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Noch einmal versuchen") { errorText = nil }
                .buttonStyle(PrimaryButtonStyle())
            Button("Lebensmittel manuell eintragen") {
                draft = Meal(date: mealDate, title: "Mahlzeit", type: AutoCapture.mealType(at: mealDate), items: [])
            }
            .buttonStyle(SecondaryButtonStyle())
            Button("Abbrechen") { dismiss() }
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(Theme.Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .vyoraScreen()
    }

    /// Zeitpunkt der Mahlzeit: Aufnahmezeit des Fotos, wenn plausibel, sonst jetzt.
    private var mealDate: Date { AutoCapture.mealDate(photoTaken: photoTaken) }

    @MainActor
    private func analyze(_ image: UIImage) async {
        isAnalyzing = true
        defer { isAnalyzing = false }
        if AnalysisMode.current == .onDevice {
            await analyzeOnDevice(image, pending: false)
            return
        }
        do {
            let result = try await FoodAnalyzer.analyze(image, hint: hint)
            guard result.isFood else {
                errorText = result.note.isEmpty
                    ? "Auf dem Foto ist kein Essen zu erkennen. Versuche es mit dem ganzen Teller im Bild und mehr Licht."
                    : result.note
                draft = nil
                return
            }
            apply(result, photoFile: draft?.photoFile)
        } catch {
            if FoodAnalyzer.shouldFallBackOffline(error) {
                if draft == nil {
                    await analyzeOnDevice(image, pending: store.hasAPIKey)
                } else {
                    draft?.note = "Gerade kein Internet. Die bisherige Schätzung bleibt."
                }
                return
            }
            if draft == nil {
                errorText = error.localizedDescription
            } else {
                // Beim erneuten Schätzen die bisherige Fassung behalten.
                draft?.note = error.localizedDescription
            }
        }
    }

    /// Analyse ganz auf dem iPhone, nichts geht ins Internet. Reihenfolge:
    /// 1. Sieht das Foto einer früheren, bestätigten Mahlzeit sehr ähnlich: deren Bestandteile und Mengen.
    /// 2. Apple Intelligence (iOS 27, iPhone 15 Pro oder neuer), mit den Treffern des Essens-Modells als Hinweis.
    /// 3. Eingebettetes Essens-Modell (CLIP) mit der eingebauten Liste.
    /// 4. Nur falls das Modell fehlt: Apples allgemeine Bilderkennung.
    @MainActor
    private func analyzeOnDevice(_ image: UIImage, pending: Bool) async {
        let portions = PortionMemory.typicalGrams(from: store.meals)
        let modelResult = await Task.detached(priority: .userInitiated) { FoodModel.shared.features(for: image) }.value
        embedding = modelResult?.0.combined

        if let embedding, let match = PersonalFoodStore.shared.memory.bestMatch(for: embedding) {
            applyOffline(PersonalFoodMemory.estimate(from: match), pending: pending, method: .personal(match.example.date))
            return
        }

        let visionLabels = modelResult == nil ? await OfflineAnalyzer.labels(for: image) : []
        let hints = modelResult.map { ClipFoodClassifier.hints($0.0, labels: $0.1) } ?? visionLabels
        let trimmedHint = hint.trimmingCharacters(in: .whitespacesAndNewlines)
        if var result = await AppleIntelligenceAnalyzer.analyze(image, visionLabels: hints,
                                                                hint: trimmedHint.isEmpty ? nil : trimmedHint,
                                                                typicalPortions: portions),
           result.isFood {
            if pending {
                result.note += " Sobald du online bist, schätzt VYORA das Foto zusätzlich mit Claude."
            }
            apply(result, photoFile: draft?.photoFile, source: .onDevice, pending: pending)
            return
        }

        if let modelResult {
            applyOffline(ClipFoodClassifier.estimate(modelResult.0, labels: modelResult.1, typicalPortions: portions),
                         pending: pending, method: .model)
        } else {
            applyOffline(OfflineEstimator.estimate(labels: visionLabels, typicalPortions: portions),
                         pending: pending, method: .vision)
        }
    }

    enum OfflineMethod {
        case personal(Date)
        case model
        case vision
    }

    /// Schätzung auf dem iPhone übernehmen (früheres Foto, Essens-Modell oder Bilderkennung).
    @MainActor
    private func applyOffline(_ result: OfflineEstimator.Result, pending: Bool, method: OfflineMethod) {
        analysis = nil
        alternatives = result.alternatives
        var note: String
        switch method {
        case .personal(let date):
            note = "Sieht aus wie deine Mahlzeit vom \(date.formatted(.dateTime.day().month(.abbreviated))): gleiche Bestandteile und Mengen."
        case .model:
            note = "Auf dem iPhone erkannt. Falsch? Tippe an, was es ist, oder ändere die Bestandteile: VYORA merkt sich deine Korrektur für das nächste Foto."
        case .vision:
            note = "Auf dem iPhone grob geschätzt (Bilderkennung). Bitte Bestandteile und Mengen prüfen."
        }
        if pending {
            note += " Sobald du online bist, schätzt VYORA das Foto zusätzlich mit Claude."
        }
        if case .personal = method {} else if result.usesPersonalPortions {
            note += " Mengen nach deinen bisherigen Portionen."
        }
        if result.items.isEmpty {
            note += " Nichts Bestimmtes erkannt: bitte unten Lebensmittel hinzufügen."
        }
        draft = Meal(id: draft?.id ?? UUID(), date: draft?.date ?? mealDate, title: result.title,
                     type: draft?.type ?? AutoCapture.mealType(at: mealDate), items: result.items,
                     photoFile: draft?.photoFile, note: note, pendingAnalysis: pending ? true : nil)
        autoSaveIfPossible()
    }

    private func apply(_ result: FoodAnalysis, photoFile: String?, source: ValueSource = .aiPhoto, pending: Bool = false) {
        analysis = result
        alternatives = []
        var meal = result.makeMeal(date: draft?.date ?? mealDate, type: draft?.type ?? AutoCapture.mealType(at: mealDate),
                                   photoFile: photoFile, source: source)
        if let id = draft?.id { meal.id = id }
        if pending { meal.pendingAnalysis = true }
        draft = meal
        autoSaveIfPossible()
    }

    /// Erkannte Mahlzeit ohne Prüfansicht speichern (Einstellung „Automatisch speichern“).
    /// Eine offene Rückfrage wird übersprungen: die Schätzung nimmt die übliche Zubereitung an.
    private func autoSaveIfPossible() {
        guard !autoSaveChecked else { return }
        autoSaveChecked = true
        guard CaptureSettings.autoSave, request.source != .demo, var meal = draft,
              AutoCapture.decide(meal) == .save else { return }
        // Ist sich die Erkennung auf dem iPhone unsicher, lieber kurz prüfen lassen als Falsches speichern.
        if let first = meal.items.first, first.source == .onDevice, first.confidence == .low { return }
        if let analysis, !analysis.questionText.isEmpty {
            let question = "Ohne Rückfrage gespeichert („\(analysis.questionText)“). Bei Bedarf über „Ändern“ anpassen."
            meal.note = [meal.note, question].compactMap { $0 }.joined(separator: " ")
            draft = meal
        }
        save(automatically: true)
    }

    private func save(automatically: Bool = false) {
        guard var meal = draft else { return }
        if meal.photoFile == nil, let image, !store.isDemo {
            meal.photoFile = PhotoStore.save(image)
        }
        store.upsert(meal)
        if let embedding {
            // Bestätigt ist nur, was die Person gesehen hat (nicht automatisch gespeichert).
            PersonalFoodStore.shared.remember(meal, embedding: embedding, confirmed: !automatically)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onSaved(meal, automatically)
        dismiss()
    }
}

/// Ruhiger Analyse-Zustand: zeigt Schritte, behauptet keine Sicherheit.
struct AnalyzingOverlay: View {
    var image: UIImage
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let steps = ["Bildqualität prüfen", "Lebensmittel erkennen", "Gewicht schätzen", "Nährwerte berechnen"]
    private let timer = Timer.publish(every: 1.4, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
            Spacer()
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: 140, height: 140)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .opacity(reduceMotion ? 1 : (step % 2 == 0 ? 1 : 0.75))
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.2), value: step)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text("Mahlzeit wird analysiert").font(Theme.title)
                Text(CaptureSettings.autoSave
                     ? "Erkennung, Gewicht und Nährwerte werden geschätzt und automatisch gespeichert."
                     : "Das Ergebnis ist eine Schätzung, die du gleich prüfst.")
                    .foregroundStyle(Theme.textSecondary)
            }
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, title in
                        HStack(spacing: Theme.Space.m) {
                            Group {
                                if index < step {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                                } else if index == step {
                                    ProgressView().tint(Theme.accent)
                                } else {
                                    Image(systemName: "circle").foregroundStyle(Theme.textSecondary)
                                }
                            }
                            .frame(width: 22)
                            Text(title).foregroundStyle(index <= step ? Theme.textPrimary : Theme.textSecondary)
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
            Spacer()
        }
        .padding(Theme.Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.opacity(0.98).ignoresSafeArea())
        .foregroundStyle(Theme.textPrimary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Mahlzeit wird analysiert. \(steps[min(step, steps.count - 1)]).")
        .onReceive(timer) { _ in if step < steps.count - 1 { step += 1 } }
    }
}

/// Kamera über UIImagePickerController (PhotosPicker kann nicht fotografieren).
struct CameraPicker: UIViewControllerRepresentable {
    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
