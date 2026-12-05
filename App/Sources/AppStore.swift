import BissfestCore
import Foundation
import Observation
import UIKit

/// Zustand der App: Profil und Mahlzeiten. Alles bleibt auf dem Gerät (JSON im App-Ordner).
@MainActor
@Observable
final class AppStore {
    private(set) var profile: Profile?
    private(set) var meals: [Meal] = []
    var hasAPIKey: Bool = Keychain.apiKey != nil

    let isDemo: Bool

    init(demo: Bool = false) {
        isDemo = demo
        if demo {
            profile = DemoData.profile
            meals = DemoData.meals()
            hasAPIKey = true
        } else {
            load()
        }
    }

    var targets: DailyTargets? {
        profile.map(TargetCalculator.targets(for:))
    }

    func meals(on day: Date) -> [Meal] {
        let cal = Calendar.current
        return meals.filter { cal.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
    }

    func balance(on day: Date) -> DayBalance? {
        targets.map { DayBalance(meals: meals(on: day), targets: $0) }
    }

    func setProfile(_ newValue: Profile?) {
        profile = newValue
        save()
    }

    func upsert(_ meal: Meal) {
        if let i = meals.firstIndex(where: { $0.id == meal.id }) {
            meals[i] = meal
        } else {
            meals.append(meal)
        }
        save()
    }

    func delete(_ meal: Meal) {
        meals.removeAll { $0.id == meal.id }
        if let file = meal.photoFile {
            try? FileManager.default.removeItem(at: PhotoStore.url(for: file))
        }
        save()
    }

    func deleteAll() {
        for meal in meals { delete(meal) }
        setProfile(nil)
    }

    func refreshKeyState() {
        hasAPIKey = Keychain.apiKey != nil
    }

    // MARK: Speichern

    private struct Snapshot: Codable {
        var profile: Profile?
        var meals: [Meal]
    }

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("bissfest.json")
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.fileURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        profile = snapshot.profile
        meals = snapshot.meals
    }

    private func save() {
        guard !isDemo else { return }
        let snapshot = Snapshot(profile: profile, meals: meals)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        // Verschlüsselt, solange das iPhone gesperrt ist.
        try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// Fotos der Mahlzeiten, verkleinert, nur auf dem Gerät.
enum PhotoStore {
    static var directory: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Fotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func url(for file: String) -> URL {
        directory.appendingPathComponent(file)
    }

    static func save(_ image: UIImage) -> String? {
        let file = UUID().uuidString + ".jpg"
        guard let data = image.resized(maxSide: 1024).jpegData(compressionQuality: 0.75) else { return nil }
        do {
            try data.write(to: url(for: file), options: [.atomic, .completeFileProtection])
            return file
        } catch {
            return nil
        }
    }

    static func image(for file: String?) -> UIImage? {
        guard let file else { return nil }
        if let demo = DemoData.image(named: file) { return demo }
        return UIImage(contentsOfFile: url(for: file).path)
    }
}

extension UIImage {
    func resized(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
