import CoreML
import Foundation
import UIKit
import Vision
import VyoraCore

/// Eingebettetes Essens-Erkennungsmodell (CLIP ViT-B/16, OpenAI, MIT-Lizenz) als Core ML.
/// Läuft auf jedem iPhone mit iOS 17 komplett offline, meist auf der Neural Engine.
/// Das Modell wird beim Bau aus dem Release "food-model-v1" geladen (siehe tools/foodmodel).
final class FoodModel: @unchecked Sendable {
    static let shared = FoodModel()

    private let lock = NSLock()
    private var didLoad = false
    private var model: VNCoreMLModel?
    private(set) var labels: ClipFoodClassifier.Labels?

    /// Liegt das Modell in der App? (Im Simulator-Bau ohne Modell: nein.)
    static var isBundled: Bool {
        Bundle.main.url(forResource: "FoodCLIP", withExtension: "mlmodelc") != nil
            && Bundle.main.url(forResource: "food_labels", withExtension: "json") != nil
    }

    private func load() -> (VNCoreMLModel, ClipFoodClassifier.Labels)? {
        lock.lock()
        defer { lock.unlock() }
        if !didLoad {
            didLoad = true
            if let modelURL = Bundle.main.url(forResource: "FoodCLIP", withExtension: "mlmodelc"),
               let labelsURL = Bundle.main.url(forResource: "food_labels", withExtension: "json"),
               let data = try? Data(contentsOf: labelsURL),
               let decoded = try? ClipFoodClassifier.Labels.decode(data) {
                let config = MLModelConfiguration()
                config.computeUnits = .all
                if let ml = try? MLModel(contentsOf: modelURL, configuration: config) {
                    model = try? VNCoreMLModel(for: ml)
                    labels = decoded
                }
            }
        }
        guard let model, let labels else { return nil }
        return (model, labels)
    }

    /// Lädt das Modell im Hintergrund vor (die erste Analyse wird schneller).
    func prewarm() {
        Task.detached(priority: .utility) { _ = FoodModel.shared.load() }
    }

    /// Merkmale des Fotos: ganzes Bild, Teller-Ausschnitt und vier Teilstücke davon.
    /// Blockiert: nur außerhalb des Hauptthreads aufrufen.
    func features(for image: UIImage) -> (ClipFoodClassifier.ImageFeatures, ClipFoodClassifier.Labels)? {
        guard let loaded = load(), let cgImage = image.resized(maxSide: 1024).cgImage else { return nil }
        let (model, labels) = loaded
        let box = OfflineAnalyzer.salientBox(cgImage)
        var regions: [CGRect] = [CGRect(x: 0, y: 0, width: 1, height: 1)]
        if let box { regions.append(box) }
        // Teilstücke (2 x 2, leicht überlappend) des Tellers bzw. des ganzen Bildes.
        let area = box ?? CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)
        if area.width >= 0.3 && area.height >= 0.3 {
            let w = area.width * 0.6, h = area.height * 0.6
            for (dx, dy) in [(0.0, 0.0), (0.4, 0.0), (0.0, 0.4), (0.4, 0.4)] {
                regions.append(CGRect(x: area.minX + area.width * dx, y: area.minY + area.height * dy, width: w, height: h))
            }
        }
        let requests = regions.map { region -> VNCoreMLRequest in
            let request = VNCoreMLRequest(model: model)
            request.imageCropAndScaleOption = .centerCrop
            request.regionOfInterest = region
            return request
        }
        do {
            try VNImageRequestHandler(cgImage: cgImage).perform(requests)
        } catch {
            return nil
        }
        let vectors = requests.map { request -> [Float]? in
            guard let array = (request.results?.first as? VNCoreMLFeatureValueObservation)?.featureValue.multiArrayValue
            else { return nil }
            return (0..<array.count).map { array[$0].floatValue }
        }
        guard let full = vectors.first ?? nil else { return nil }
        let salient = box == nil ? nil : (vectors.count > 1 ? vectors[1] : nil)
        let parts = vectors.dropFirst(box == nil ? 1 : 2).compactMap { $0 }
        return (ClipFoodClassifier.ImageFeatures(full: full, salient: salient, parts: parts), labels)
    }
}

/// Speichert, was VYORA aus den eigenen Mahlzeiten gelernt hat (`PersonalFoodMemory`).
/// Nur auf dem Gerät, verschlüsselt wie das Tagebuch.
@MainActor
final class PersonalFoodStore {
    static let shared = PersonalFoodStore()
    private(set) var memory: PersonalFoodMemory

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("vyora-gelernt.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.fileURL),
           let decoded = try? JSONDecoder().decode(PersonalFoodMemory.self, from: data) {
            memory = decoded
        } else {
            memory = PersonalFoodMemory()
        }
    }

    var count: Int { memory.examples.filter(\.confirmed).count }

    func remember(_ meal: Meal, embedding: [Float], confirmed: Bool) {
        guard !DemoData.isActive else { return }
        memory.remember(.init(mealID: meal.id, date: meal.date, embedding: embedding, title: meal.title,
                              items: meal.items, confirmed: confirmed))
        save()
    }

    func update(meal: Meal) {
        let before = memory
        memory.update(meal: meal)
        if memory != before { save() }
    }

    func forget(mealID: UUID) {
        let before = memory.examples.count
        memory.forget(mealID: mealID)
        if memory.examples.count != before { save() }
    }

    func removeAll() {
        memory.removeAll()
        try? FileManager.default.removeItem(at: Self.fileURL)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(memory) else { return }
        try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
