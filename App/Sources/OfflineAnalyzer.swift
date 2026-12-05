import BissfestCore
import Foundation
import Network
import Observation
import UIKit
import Vision

/// Schätzung ganz ohne Internet: Apples Bilderkennung auf dem iPhone (Vision) erkennt,
/// was auf dem Foto ist, die eingebaute Nährwert-Liste liefert die Werte.
enum OfflineAnalyzer {
    static func estimate(_ image: UIImage) async -> OfflineEstimator.Result {
        if DemoData.isActive {
            return OfflineEstimator.estimate(labels: [.init("salmon", 0.7), .init("potato", 0.5), .init("broccoli", 0.4)])
        }
        guard let cgImage = image.resized(maxSide: 1024).cgImage else {
            return OfflineEstimator.estimate(labels: [])
        }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let labels: [OfflineEstimator.Label] = await Task.detached(priority: .userInitiated) {
            let request = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            do {
                try handler.perform([request])
            } catch {
                return []
            }
            return (request.results ?? []).prefix(40).map { .init($0.identifier, Double($0.confidence)) }
        }.value
        return OfflineEstimator.estimate(labels: labels)
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

/// Wie Fotos analysiert werden. Einstellbar unter Ich > Einstellungen.
enum AnalysisMode: String, CaseIterable {
    /// Mit Internet genau (Claude), ohne Internet grob auf dem iPhone und später genauer.
    case automatic
    /// Nie ins Internet: immer die grobe Schätzung auf dem iPhone.
    case onDeviceOnly

    static var current: AnalysisMode {
        get { AnalysisMode(rawValue: UserDefaults.standard.string(forKey: "analysisMode") ?? "") ?? .automatic }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "analysisMode") }
    }

    var label: String {
        switch self {
        case .automatic: "Genau mit Internet, sonst auf dem iPhone"
        case .onDeviceOnly: "Nur auf dem iPhone (grob)"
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
        monitor.start(queue: DispatchQueue(label: "Bissfest.Connectivity"))
    }
}
