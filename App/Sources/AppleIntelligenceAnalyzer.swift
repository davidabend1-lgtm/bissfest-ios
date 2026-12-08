import Foundation
import UIKit
import VyoraCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Foto-Analyse mit Apples Sprachmodell auf dem iPhone (Apple Intelligence). Läuft komplett
/// ohne Internet: Das Modell sieht das Foto, nennt Bestandteile und Gewicht, die Nährwerte
/// kommen wo möglich aus der eingebauten Liste (`OnDeviceAnalysis`).
///
/// Voraussetzungen: iOS 27, ein iPhone mit Apple Intelligence (iPhone 15 Pro oder neuer)
/// und Apple Intelligence eingeschaltet. Sonst übernimmt das Essens-Modell (`FoodModel`).
/// Gebaut wird der Teil nur mit dem iOS-27-SDK (Xcode 27, Schalter IOS27_SDK aus dem Bau-Workflow).
enum AppleIntelligenceAnalyzer {
    enum Status: Equatable {
        case available
        case needsNewerIOS
        case deviceNotEligible
        case notEnabled
        case notReady

        var label: String {
            switch self {
            case .available: "Apple Intelligence ist bereit: Fotos werden auf dem iPhone genau analysiert."
            case .needsNewerIOS: "Für die genaue Analyse auf dem iPhone braucht es iOS 27. Bis dahin erkennt die Bilderkennung Essen grob."
            case .deviceNotEligible: "Dieses iPhone unterstützt Apple Intelligence nicht. Die Bilderkennung erkennt Essen grob auf dem Gerät."
            case .notEnabled: "Schalte Apple Intelligence unter Einstellungen > Apple Intelligence & Siri ein, dann analysiert VYORA Fotos genauer."
            case .notReady: "Apple Intelligence lädt gerade noch das Modell. Bis dahin schätzt die Bilderkennung grob."
            }
        }
    }

    static var status: Status {
        #if canImport(FoundationModels) && IOS27_SDK
        if #available(iOS 27.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .available
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible: return .deviceNotEligible
                case .appleIntelligenceNotEnabled: return .notEnabled
                default: return .notReady
                }
            }
        }
        #endif
        return .needsNewerIOS
    }

    /// Lädt das Modell vorab, damit die erste Analyse schneller startet.
    static func prewarm() {
        #if canImport(FoundationModels) && IOS27_SDK
        if #available(iOS 27.0, *), status == .available {
            LanguageModelSession(instructions: OnDeviceAnalysis.instructions).prewarm()
        }
        #endif
    }

    /// `nil`, wenn das Modell nicht verfügbar ist oder keine brauchbare Antwort liefert.
    static func analyze(_ image: UIImage, visionLabels: [OfflineEstimator.Label], hint: String?,
                        typicalPortions: [String: Double]) async -> FoodAnalysis? {
        guard !DemoData.isActive, status == .available else { return nil }
        #if canImport(FoundationModels) && IOS27_SDK
        if #available(iOS 27.0, *) {
            // Aufrecht und verkleinert: Das Modell skaliert selbst, aber so bleibt der Speicher klein.
            guard let cgImage = image.resized(maxSide: 1024).cgImage else { return nil }
            let prompt = OnDeviceAnalysis.prompt(visionLabels: visionLabels, hint: hint)
            do {
                let session = LanguageModelSession(instructions: OnDeviceAnalysis.instructions)
                let response = try await session.respond(
                    generating: GeneratedMeal.self,
                    options: GenerationOptions(samplingMode: .greedy)
                ) {
                    prompt
                    Attachment(cgImage)
                }
                let meal = response.content
                let report = OnDeviceAnalysis.Report(
                    isFood: meal.isFood, title: meal.title,
                    items: meal.items.map {
                        .init(name: $0.name, grams: Double($0.grams), kcalPer100g: Double($0.kcalPer100g),
                              proteinPer100g: Double($0.proteinPer100g), carbsPer100g: Double($0.carbsPer100g),
                              fatPer100g: Double($0.fatPer100g))
                    })
                return OnDeviceAnalysis.build(report, typicalPortions: typicalPortions)
            } catch {
                return nil
            }
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels) && IOS27_SDK
@available(iOS 26.0, *)
@Generable
struct GeneratedMeal {
    @Guide(description: "true, wenn auf dem Foto Essen oder ein Getränk zu sehen ist")
    var isFood: Bool
    @Guide(description: "Kurzer deutscher Name der ganzen Mahlzeit, z. B. Spaghetti Bolognese")
    var title: String
    @Guide(description: "Sichtbare Bestandteile der Mahlzeit", .maximumCount(6))
    var items: [GeneratedFoodItem]
}

@available(iOS 26.0, *)
@Generable
struct GeneratedFoodItem {
    @Guide(description: "Kurzer deutscher Name, z. B. Reis, Hähnchenbrust, Brokkoli")
    var name: String
    @Guide(description: "Geschätztes Gewicht dieses Bestandteils auf dem Foto in Gramm", .range(1...1500))
    var grams: Int
    @Guide(description: "Kilokalorien je 100 g", .range(0...900))
    var kcalPer100g: Int
    @Guide(description: "Eiweiß in g je 100 g", .range(0...90))
    var proteinPer100g: Int
    @Guide(description: "Kohlenhydrate in g je 100 g", .range(0...100))
    var carbsPer100g: Int
    @Guide(description: "Fett in g je 100 g", .range(0...100))
    var fatPer100g: Int
}
#endif
