import BissfestCore
import Foundation
import UIKit

/// Schickt das Foto an die Claude-API und liefert die geschätzten Bestandteile.
/// Das Foto geht nur für diese eine Anfrage an Anthropic, nicht an uns.
enum FoodAnalyzer {
    enum Failure: LocalizedError {
        case noKey
        case imageEncoding
        case offline

        var errorDescription: String? {
            switch self {
            case .noKey: "Für die Foto-Analyse fehlt der API-Schlüssel. Du kannst ihn unter Profil > Einstellungen eintragen."
            case .imageEncoding: "Das Foto konnte nicht gelesen werden."
            case .offline: "Keine Internetverbindung. Du kannst die Mahlzeit auch ohne Foto eintragen."
            }
        }
    }

    static let offlineCodes: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost,
        .cannotConnectToHost, .dataNotAllowed, .internationalRoamingOff, .dnsLookupFailed,
    ]

    /// Fehler, bei denen die grobe Schätzung auf dem iPhone einspringt.
    static func shouldFallBackOffline(_ error: Error) -> Bool {
        if let failure = error as? Failure { return failure == .offline || failure == .noKey }
        if let urlError = error as? URLError { return offlineCodes.contains(urlError.code) }
        return false
    }

    static func analyze(_ image: UIImage, hint: String?) async throws -> FoodAnalysis {
        if DemoData.isActive {
            try await Task.sleep(for: .seconds(1.5))
            return DemoData.analysis
        }
        guard let key = Keychain.apiKey else { throw Failure.noKey }
        // 1024 px reichen für die Erkennung und halten Upload und Kosten klein.
        guard let jpeg = image.resized(maxSide: 1024).jpegData(compressionQuality: 0.7) else {
            throw Failure.imageEncoding
        }
        var request = URLRequest(url: ClaudeFoodRequest.endpoint, timeoutInterval: 90)
        request.httpMethod = "POST"
        for (field, value) in ClaudeFoodRequest.headers(apiKey: key) {
            request.setValue(value, forHTTPHeaderField: field)
        }
        request.httpBody = try ClaudeFoodRequest.body(jpegBase64: jpeg.base64EncodedString(), hint: hint)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error as URLError where Self.offlineCodes.contains(error.code) {
            throw Failure.offline
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return try ClaudeFoodRequest.parse(status: status, data: data)
    }
}
