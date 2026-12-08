import Observation
import PhotosUI
import SwiftUI
import Vision
import VyoraCore

/// Woher das Packungsfoto kommt.
enum PackageSource: String, Identifiable {
    case camera, library
    var id: String { rawValue }
}

/// Packung scannen: Nährwerttabelle und Barcode per Texterkennung auf dem iPhone lesen (ohne Internet).
/// Die Werte sind danach frei änderbar; mit Barcode merkt sich VYORA das Produkt für den nächsten Scan.
struct PackageScanView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let source: PackageSource

    @State private var image: UIImage?
    @State private var showLibrary = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var form: PackageForm?

    var body: some View {
        Group {
            if let form {
                PackageFormView(form: form, onDone: { dismiss() })
            } else if image != nil {
                VStack(spacing: Theme.Space.l) {
                    ProgressView()
                    Text("Nährwerttabelle wird gelesen …")
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .vyoraScreen()
                .accessibilityElement(children: .combine)
            } else if source == .camera {
                CameraPicker { picked in
                    if let picked { read(picked) } else { dismiss() }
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
                    read(ui)
                } else {
                    dismiss()
                }
            }
        }
        .onAppear {
            if source == .library { showLibrary = true }
        }
    }

    private func read(_ picked: UIImage) {
        image = picked
        Task {
            let scan = await PackageReader.read(picked)
            let known = scan.barcode.flatMap { store.product(barcode: $0) }
            form = PackageForm(scan: scan, known: known)
        }
    }
}

/// Ergebnis der Texterkennung.
struct PackageScan {
    var label: NutritionLabelParser.Result
    var barcode: String?
}

enum PackageReader {
    static func read(_ image: UIImage) async -> PackageScan {
        guard let cgImage = image.resized(maxSide: 2048).cgImage else {
            return PackageScan(label: .init(), barcode: nil)
        }
        return await Task.detached(priority: .userInitiated) {
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.recognitionLanguages = ["de-DE", "en-US", "fr-FR"]
            text.usesLanguageCorrection = false
            let codes = VNDetectBarcodesRequest()
            codes.symbologies = [.ean13, .ean8, .upce]
            try? VNImageRequestHandler(cgImage: cgImage).perform([text, codes])
            let pieces = (text.results ?? []).compactMap { observation -> NutritionLabelParser.TextPiece? in
                guard let candidate = observation.topCandidates(1).first else { return nil }
                let box = observation.boundingBox
                return .init(candidate.string, x: Double(box.minX), y: Double(box.midY), height: Double(box.height))
            }
            let label = NutritionLabelParser.parse(rows: NutritionLabelParser.rows(from: pieces))
            let barcode = (codes.results ?? []).compactMap(\.payloadStringValue)
                .first { SavedProduct.isValidBarcode($0) }
            return PackageScan(label: label, barcode: barcode)
        }.value
    }
}

/// Bearbeitbare Werte der Packung.
@Observable
final class PackageForm {
    var name: String
    var barcode: String?
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double
    var grams: Double
    var portionGrams: Double?
    var type: MealType = AutoCapture.mealType(at: Date())
    /// Was gefunden wurde, für den Hinweis oben.
    let status: Status

    enum Status { case read, known, partial, nothing }

    init(scan: PackageScan, known: SavedProduct?) {
        // Erst alles in lokale Werte, dann zuweisen (bei @Observable darf init keine Eigenschaft lesen).
        let label = scan.label
        let values: Per100g
        let portion: Double?
        let productName: String
        let found: Status
        if label.isUsable || known == nil {
            values = label.per100g
            portion = label.portionGrams ?? known?.portionGrams
            productName = known?.name ?? ""
            found = label.isUsable ? .read : (label.foundMainValues > 0 ? .partial : .nothing)
        } else {
            let saved = known!
            values = saved.per100g
            portion = saved.portionGrams
            productName = saved.name
            found = .known
        }
        barcode = scan.barcode
        name = productName
        kcal = values.kcal
        protein = values.protein
        carbs = values.carbs
        fat = values.fat
        fiber = values.fiber
        portionGrams = portion
        grams = portion ?? 100
        status = found
    }

    var per100g: Per100g { Per100g(kcal: kcal, protein: protein, carbs: carbs, fat: fat, fiber: fiber) }
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Packung" : String(trimmed.prefix(60))
    }
    var item: FoodItem {
        FoodItem(name: displayName, grams: grams, per100g: per100g, confidence: .high, source: .packaging)
    }
    var isValid: Bool {
        grams > 0 && kcal >= 0 && kcal <= 900 && [protein, carbs, fat, fiber].allSatisfy { $0 >= 0 && $0 <= 100 }
    }
}

struct PackageFormView: View {
    @Environment(AppStore.self) private var store
    @Bindable var form: PackageForm
    var onDone: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    statusCard

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Produkt")
                        TextField("Name, z. B. Haferdrink", text: $form.name)
                            .textInputAutocapitalization(.sentences)
                            .padding(Theme.Space.l)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                        if let barcode = form.barcode {
                            Label("Barcode \(barcode) · wird für den nächsten Scan gemerkt", systemImage: "barcode")
                                .font(.footnote).foregroundStyle(Theme.textSecondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Je 100 g laut Packung")
                        VStack(spacing: 0) {
                            valueRow("Energie", unit: "kcal", value: $form.kcal)
                            Divider().overlay(Theme.divider)
                            valueRow("Eiweiß", unit: "g", value: $form.protein)
                            Divider().overlay(Theme.divider)
                            valueRow("Kohlenhydrate", unit: "g", value: $form.carbs)
                            Divider().overlay(Theme.divider)
                            valueRow("Fett", unit: "g", value: $form.fat)
                            Divider().overlay(Theme.divider)
                            valueRow("Ballaststoffe", unit: "g", value: $form.fiber)
                        }
                        .padding(.horizontal, Theme.Space.l)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Gegessen")
                        HStack(spacing: Theme.Space.s) {
                            if let portion = form.portionGrams {
                                preset("1 Portion (\(Int(portion)) g)", portion)
                            }
                            preset("100 g", 100)
                        }
                        valueRow("Menge", unit: "g", value: $form.grams)
                            .padding(.horizontal, Theme.Space.l)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                        Picker("Mahlzeit", selection: $form.type) {
                            ForEach(MealType.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }

                    Text("\(Format.kcal(form.item.nutrients.kcal)) kcal · \(Format.amount(form.item.nutrients.protein, unit: "g", approx: false)) Eiweiß")
                        .font(.title3.weight(.semibold).monospacedDigit())

                    Button("Als \(form.type.label) speichern") { save() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!form.isValid)
                    Button("Abbrechen", action: onDone)
                        .buttonStyle(SecondaryButtonStyle())

                    Text("Werte von der Packung sind keine Schätzung. Prüfe sie kurz: Die Texterkennung kann sich bei kleiner Schrift verlesen.")
                        .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                .padding(Theme.Space.xl)
                .foregroundStyle(Theme.textPrimary)
            }
            .vyoraScreen()
            .navigationTitle("Packung")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    @ViewBuilder
    private var statusCard: some View {
        let (icon, text): (String, String) = switch form.status {
        case .read: ("checkmark.circle.fill", "Nährwerttabelle gelesen. Bitte kurz prüfen.")
        case .known: ("shippingbox.fill", "Bekanntes Produkt: Werte vom letzten Mal.")
        case .partial: ("exclamationmark.triangle.fill", "Nur ein Teil der Tabelle war lesbar. Fehlende Werte bitte eintragen.")
        case .nothing: ("text.viewfinder", "Keine Nährwerttabelle erkannt. Du kannst die Werte von der Packung eintippen oder ein schärferes Foto machen.")
        }
        Card {
            Label(text, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(form.status == .read || form.status == .known ? Theme.textPrimary : Theme.warning)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func valueRow(_ title: String, unit: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit())
                .frame(maxWidth: 110)
                .accessibilityLabel("\(title) in \(unit)")
            Text(unit).foregroundStyle(Theme.textSecondary).frame(width: 36, alignment: .leading)
        }
        .frame(minHeight: 52)
    }

    private func preset(_ title: String, _ grams: Double) -> some View {
        Button(title) { form.grams = grams }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, Theme.Space.m)
            .frame(minHeight: 44)
            .background(form.grams == grams ? Theme.accent.opacity(0.25) : Theme.surface, in: Capsule())
            .buttonStyle(.plain)
    }

    private func save() {
        let meal = Meal(date: Date(), title: form.displayName, type: form.type, items: [form.item])
        store.upsert(meal)
        if let barcode = form.barcode {
            store.remember(SavedProduct(barcode: barcode, name: form.displayName, per100g: form.per100g,
                                        portionGrams: form.portionGrams))
        }
        onDone()
    }
}
