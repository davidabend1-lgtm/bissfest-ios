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

/// Foto aufnehmen → analysieren → prüfen und anpassen → speichern.
struct CaptureFlow: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var request: CaptureRequest
    /// Nach dem Speichern (z. B. zu „Heute“ wechseln).
    var onSaved: () -> Void = {}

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
                    image = ui
                } else {
                    dismiss()
                }
            }
        }
        .onAppear {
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
                draft = Meal(date: Date(), title: "Mahlzeit", type: MealType.suggested(hour: hour), items: [])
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

    private var hour: Int { Calendar.current.component(.hour, from: Date()) }

    @MainActor
    private func analyze(_ image: UIImage) async {
        isAnalyzing = true
        defer { isAnalyzing = false }
        if AnalysisMode.current == .onDeviceOnly {
            await applyOffline(image, pending: false)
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
                    await applyOffline(image, pending: store.hasAPIKey)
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

    /// Grobe Schätzung auf dem iPhone (Vision + eingebaute Liste).
    @MainActor
    private func applyOffline(_ image: UIImage, pending: Bool) async {
        let result = await OfflineAnalyzer.estimate(image)
        analysis = nil
        alternatives = result.alternatives
        var note: String
        if pending {
            note = "Ohne Internet grob auf dem iPhone geschätzt. Sobald du online bist, schätzt VYORA das Foto automatisch genauer."
        } else if AnalysisMode.current == .onDeviceOnly {
            note = "Auf dem iPhone grob geschätzt. Bitte Bestandteile und Mengen prüfen."
        } else {
            note = "Auf dem iPhone grob geschätzt. Mit einem API-Schlüssel (Profil > Foto-Analyse) wird die Analyse genauer."
        }
        if result.items.isEmpty {
            note += " Nichts Bestimmtes erkannt: bitte unten Lebensmittel hinzufügen."
        }
        draft = Meal(id: draft?.id ?? UUID(), date: draft?.date ?? Date(), title: result.title,
                     type: draft?.type ?? MealType.suggested(hour: hour), items: result.items,
                     photoFile: draft?.photoFile, note: note, pendingAnalysis: pending ? true : nil)
    }

    private func apply(_ result: FoodAnalysis, photoFile: String?) {
        analysis = result
        alternatives = []
        var meal = result.makeMeal(date: draft?.date ?? Date(), type: draft?.type ?? MealType.suggested(hour: hour),
                                   photoFile: photoFile)
        if let id = draft?.id { meal.id = id }
        draft = meal
    }

    private func save() {
        guard var meal = draft else { return }
        if meal.photoFile == nil, let image, !store.isDemo {
            meal.photoFile = PhotoStore.save(image)
        }
        store.upsert(meal)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onSaved()
        dismiss()
    }
}

/// Ruhiger Analyse-Zustand: zeigt Schritte, behauptet keine Sicherheit.
struct AnalyzingOverlay: View {
    var image: UIImage
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let steps = ["Bildqualität prüfen", "Lebensmittel erkennen", "Portionen schätzen", "Nährwerte berechnen"]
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
                Text("Das Ergebnis ist eine Schätzung, die du gleich prüfst.")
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
