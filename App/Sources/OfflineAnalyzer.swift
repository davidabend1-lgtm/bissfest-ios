import VyoraCore
import Foundation
import ImageIO
import Network
import Observation
import UIKit
import Vision

/// Schätzung ganz ohne Internet: Apples Bilderkennung auf dem iPhone (Vision) erkennt,
/// was auf dem Foto ist, die eingebaute Nährwert-Liste liefert die Werte.
/// Rückfall, wenn Apple Intelligence nicht verfügbar ist, und Hinweisgeber für das Sprachmodell.
enum OfflineAnalyzer {
    static func estimate(_ image: UIImage, typicalPortions: [String: Double] = [:]) async -> OfflineEstimator.Result {
        OfflineEstimator.estimate(labels: await labels(for: image), typicalPortions: typicalPortions)
    }

    /// Begriffe der Bilderkennung. Klassifiziert das ganze Foto und zusätzlich den auffälligsten
    /// Bildausschnitt (meist der Teller): So zählt das Essen mehr als Tisch und Hintergrund.
    static func labels(for image: UIImage) async -> [OfflineEstimator.Label] {
        if DemoData.isActive {
            return [.init("salmon", 0.7), .init("potato", 0.5), .init("broccoli", 0.4)]
        }
        guard let cgImage = image.resized(maxSide: 1024).cgImage else { return [] }
        return await Task.detached(priority: .userInitiated) {
            var best: [String: Double] = [:]
            func classify(_ handler: VNImageRequestHandler) {
                let request = VNClassifyImageRequest()
                guard (try? handler.perform([request])) != nil else { return }
                for observation in (request.results ?? []).prefix(40) {
                    best[observation.identifier] = max(best[observation.identifier] ?? 0, Double(observation.confidence))
                }
            }
            // Das Bild ist durch das Verkleinern schon aufrecht gedreht.
            classify(VNImageRequestHandler(cgImage: cgImage))
            if let crop = salientCrop(cgImage) {
                classify(VNImageRequestHandler(cgImage: crop))
            }
            return best.map { OfflineEstimator.Label($0.key, $0.value) }
                .sorted { $0.confidence > $1.confidence }
        }.value
    }

    /// Auffälligster Bereich (meist der Teller) in Vision-Koordinaten (0...1, Ursprung unten links),
    /// wenn er deutlich kleiner als das ganze Foto ist.
    static func salientBox(_ cgImage: CGImage) -> CGRect? {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        guard (try? VNImageRequestHandler(cgImage: cgImage).perform([request])) != nil,
              let box = request.results?.first?.salientObjects?.first?.boundingBox,
              box.width * box.height < 0.7, box.width * box.height > 0.05 else { return nil }
        // 10 % Rand dazu.
        return box.insetBy(dx: -box.width * 0.1, dy: -box.height * 0.1)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    /// Ausschnitt um den auffälligsten Bereich als eigenes Bild.
    private static func salientCrop(_ cgImage: CGImage) -> CGImage? {
        guard let box = salientBox(cgImage) else { return nil }
        let width = CGFloat(cgImage.width), height = CGFloat(cgImage.height)
        // Vision misst von unten links, CGImage von oben links.
        let rect = CGRect(x: box.minX * width, y: (1 - box.maxY) * height, width: box.width * width, height: box.height * height)
        return cgImage.cropping(to: rect.integral)
    }
}

/// Aufnahmezeit aus den EXIF-Daten eines Fotos (Mediathek). Nichts davon verlässt das Gerät.
enum PhotoMetadata {
    static func dateTaken(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let value = exif?[kCGImagePropertyExifDateTimeOriginal] as? String
            ?? tiff?[kCGImagePropertyTIFFDateTime] as? String
        let offset = exif?[kCGImagePropertyExifOffsetTimeOriginal] as? String
        return PhotoTimestamp.parse(value, offset: offset)
    }
}

/// Wie Mahlzeiten erfasst werden. Einstellbar unter Profil > Foto-Analyse.
enum CaptureSettings {
    /// Erkannte Mahlzeiten ohne Prüfansicht speichern (Standard: an).
    static var autoSave: Bool {
        get { UserDefaults.standard.object(forKey: "autoSave") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoSave") }
    }
}

/// Wie Fotos analysiert werden. Einstellbar unter Ich > Einstellungen.
enum AnalysisMode: String, CaseIterable {
    /// Standard: Nie ins Internet. Apple Intelligence auf dem iPhone, sonst die Bilderkennung.
    case onDevice
    /// Freiwillig: Fotos mit eigenem Schlüssel an Claude schicken; ohne Internet auf dem iPhone und später genauer.
    case withInternet = "automatic"

    /// Neuer Schlüssel: Seit der Offline-Umstellung ist "Nur auf dem iPhone" für alle der Standard,
    /// auch wenn früher der Internet-Modus gewählt war.
    private static let key = "analysisMode.v2"

    static var current: AnalysisMode {
        get { AnalysisMode(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .onDevice }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    var label: String {
        switch self {
        case .onDevice: "Nur auf dem iPhone (ohne Internet)"
        case .withInternet: "Zusätzlich mit Claude (Internet, eigener Schlüssel)"
        }
    }
}

/// Beobachtet, ob das iPhone online ist, um wartende Fotos nachzuholen.
@MainActor
@Observable
final class Connectivity {
    static let shared = Connectivity()
    private(set) var isOnline = true
    private let monitor = NWPathMonitor()
    var onBecameOnline: (() -> Void)?

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard let self else { return }
                let wasOffline = !self.isOnline
                self.isOnline = online
                if online && wasOffline { self.onBecameOnline?() }
            }
        }
        monitor.start(queue: DispatchQueue(label: "VYORA.Connectivity"))
    }
}
