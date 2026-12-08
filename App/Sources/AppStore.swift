import Foundation
import VyoraCore
import Observation
import UIKit

/// Zustand der App: Profil und Mahlzeiten. Alles bleibt auf dem Gerät (JSON im App-Ordner).
@MainActor
@Observable
final class AppStore {
    private(set) var profile: Profile?
    private(set) var meals: [Meal] = []
    private(set) var plans: [PlannedMeal] = []
    /// Per Packung erfasste Produkte (Barcode → Nährwerte), nur auf dem Gerät.
    private(set) var products: [String: SavedProduct] = [:]
    /// Ausgeblendete Einblicke (IDs) und aktivierte Kategorien.
    private(set) var dismissedInsights: Set<String> = []
    private(set) var insightCategories: Set<InsightCategory> = Set(InsightCategory.allCases.filter(\.enabledByDefault))
    var hasAPIKey: Bool = Keychain.apiKey != nil
    /// Gespeicherte Daten waren nicht lesbar (Kopie liegt im App-Ordner).
    var loadProblem = false

    let isDemo: Bool

    init(demo: Bool = false) {
        isDemo = demo
        if demo {
            profile = DemoData.profile
            meals = DemoData.meals()
            plans = DemoData.plans()
            hasAPIKey = true
        } else {
            load()
            // Alte Export-Dateien nicht herumliegen lassen.
            Self.removeExportFile()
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

    // MARK: Planer

    func plans(on day: Date) -> [PlannedMeal] {
        let cal = Calendar.current
        return plans.filter { cal.isDate($0.day, inSameDayAs: day) }
    }

    /// Geplant und noch nicht gegessen (Slot ohne Eintrag).
    func openPlans(on day: Date) -> [PlannedMeal] {
        let logged = Set(meals(on: day).map(\.type))
        return plans(on: day).filter { !logged.contains($0.type) }
    }

    func plannedNutrients(on day: Date) -> Nutrients {
        openPlans(on: day).reduce(.zero) { $0 + $1.nutrients }
    }

    func plan(_ recipe: Recipe, type: MealType, on day: Date, servings: Double) {
        let start = Calendar.current.startOfDay(for: day)
        plans.removeAll { Calendar.current.isDate($0.day, inSameDayAs: start) && $0.type == type }
        plans.append(PlannedMeal(day: start, type: type, recipeID: recipe.id, servings: servings))
        save()
    }

    func removePlan(_ plan: PlannedMeal) {
        plans.removeAll { $0.id == plan.id }
        save()
    }

    /// Rezept als gegessen eintragen (eine oder mehrere Portionen).
    func log(_ recipe: Recipe, type: MealType, servings: Double, at date: Date = Date()) {
        upsert(Meal(date: date, title: recipe.title, type: type, items: recipe.items(servings: servings)))
    }

    // MARK: Packungen

    func product(barcode: String) -> SavedProduct? {
        products[barcode]
    }

    func remember(_ product: SavedProduct) {
        guard SavedProduct.isValidBarcode(product.barcode) else { return }
        products[product.barcode] = product
        save()
    }

    // MARK: Einblicke

    func dismissInsight(_ id: String) {
        dismissedInsights.insert(id)
        save()
    }

    func restoreInsights() {
        dismissedInsights = []
        save()
    }

    func setInsightCategory(_ category: InsightCategory, enabled: Bool) {
        if enabled { insightCategories.insert(category) } else { insightCategories.remove(category) }
        save()
    }

    // MARK: Export

    /// Alle Daten als lesbares JSON (für „Daten exportieren“).
    func exportFile() -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let snapshot = Snapshot(profile: profile, meals: meals, plans: plans,
                                dismissedInsights: dismissedInsights, insightCategories: insightCategories,
                                products: Array(products.values))
        guard let data = try? encoder.encode(snapshot) else { return nil }
        let url = Self.exportURL
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            return nil
        }
    }

    /// Mahlzeiten als Tabelle (CSV, deutsches Format) für Excel, Numbers oder Google Tabellen.
    func exportCSVFile() -> URL? {
        let data = Data(CSVExport.meals(meals).utf8)
        // Mit BOM, damit Excel Umlaute richtig liest.
        let bom = Data([0xEF, 0xBB, 0xBF])
        do {
            try (bom + data).write(to: Self.csvURL, options: [.atomic, .completeFileProtection])
            return Self.csvURL
        } catch {
            return nil
        }
    }

    private static var exportURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("VYORA-Export.json")
    }

    private static var csvURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("VYORA-Mahlzeiten.csv")
    }

    static func removeExportFile() {
        try? FileManager.default.removeItem(at: exportURL)
        try? FileManager.default.removeItem(at: csvURL)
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
        // Korrekturen fließen in das, was VYORA aus Fotos gelernt hat.
        PersonalFoodStore.shared.update(meal: meal)
        save()
    }

    func delete(_ meal: Meal) {
        meals.removeAll { $0.id == meal.id }
        PersonalFoodStore.shared.forget(mealID: meal.id)
        if let file = meal.photoFile {
            try? FileManager.default.removeItem(at: PhotoStore.url(for: file))
        }
        save()
    }

    func deleteAll() {
        for meal in meals { delete(meal) }
        PersonalFoodStore.shared.removeAll()
        plans = []
        products = [:]
        dismissedInsights = []
        insightCategories = Set(InsightCategory.allCases.filter(\.enabledByDefault))
        // Auch Fotos ohne Mahlzeit (z. B. nach Abbrüchen) entfernen.
        try? FileManager.default.removeItem(at: PhotoStore.directory)
        // Export und gesicherte unlesbare Kopien gehören auch zu den Daten.
        Self.removeExportFile()
        let dir = Self.fileURL.deletingLastPathComponent()
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent.hasPrefix("vyora-unlesbar-") {
            try? FileManager.default.removeItem(at: file)
        }
        loadProblem = false
        setProfile(nil)
    }

    var pendingCount: Int { meals.filter(\.isPending).count }
    private var isProcessingPending = false

    /// Offline grob geschätzte Mahlzeiten jetzt genau analysieren (wenn Internet und Schlüssel da sind).
    func processPending() async {
        guard !isDemo, !isProcessingPending, hasAPIKey, AnalysisMode.current == .withInternet else { return }
        isProcessingPending = true
        defer { isProcessingPending = false }
        for meal in meals where meal.isPending {
            guard let image = PhotoStore.image(for: meal.photoFile) else {
                var done = meal
                done.pendingAnalysis = nil
                upsert(done)
                continue
            }
            do {
                let analysis = try await FoodAnalyzer.analyze(image, hint: nil)
                guard analysis.isFood, !analysis.items.isEmpty else {
                    var done = meal
                    done.pendingAnalysis = nil
                    upsert(done)
                    continue
                }
                var updated = analysis.makeMeal(date: meal.date, type: meal.type, photoFile: meal.photoFile)
                updated.id = meal.id
                updated.note = "Nachträglich mit Internet genauer geschätzt." + (analysis.note.isEmpty ? "" : " " + analysis.note)
                // Nur übernehmen, wenn niemand die Mahlzeit inzwischen gelöscht oder bestätigt hat.
                if let current = meals.first(where: { $0.id == meal.id }), current.isPending {
                    upsert(updated)
                }
            } catch {
                // Noch offline: beim nächsten Mal wieder versuchen.
                if FoodAnalyzer.shouldFallBackOffline(error) { return }
                // Überlastung: später erneut. Andere Fehler (z. B. Ablehnung): grobe Schätzung behalten.
                if let parseError = error as? ClaudeFoodRequest.ParseError, case let .api(status, _) = parseError,
                   status == 429 || status >= 500 { return }
                var done = meal
                done.pendingAnalysis = nil
                upsert(done)
            }
        }
    }

    func refreshKeyState() {
        hasAPIKey = Keychain.apiKey != nil
    }

    // MARK: Speichern

    private struct Snapshot: Codable {
        var profile: Profile?
        var meals: [Meal]
        var plans: [PlannedMeal]?
        var dismissedInsights: Set<String>?
        var insightCategories: Set<InsightCategory>?
        var products: [SavedProduct]?
    }

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("vyora.json")
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.fileURL) else { return }
        guard let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            // Nicht lesbar (z. B. beschädigt): Kopie sichern, bevor das nächste Speichern sie überschreibt.
            let backup = Self.fileURL.deletingLastPathComponent()
                .appendingPathComponent("vyora-unlesbar-\(Int(Date().timeIntervalSince1970)).json")
            try? data.write(to: backup, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            loadProblem = true
            return
        }
        profile = snapshot.profile
        meals = snapshot.meals
        // Alte Pläne (älter als 60 Tage) aufräumen.
        let cutoff = Calendar.current.date(byAdding: .day, value: -60, to: Calendar.current.startOfDay(for: Date())) ?? .distantPast
        plans = (snapshot.plans ?? []).filter { $0.day >= cutoff }
        dismissedInsights = snapshot.dismissedInsights ?? []
        if let categories = snapshot.insightCategories { insightCategories = categories }
        for product in snapshot.products ?? [] { products[product.barcode] = product }
    }

    private func save() {
        guard !isDemo else { return }
        let snapshot = Snapshot(profile: profile, meals: meals, plans: plans,
                                dismissedInsights: dismissedInsights, insightCategories: insightCategories,
                                products: Array(products.values))
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        // Verschlüsselt bis zum ersten Entsperren nach dem Start. So kann VYORA auch speichern,
        // wenn das iPhone während einer Nachschätzung gesperrt wird.
        try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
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
            try data.write(to: url(for: file), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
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
        // Auch kleine, gedrehte Fotos neu zeichnen: danach ist das Bild immer aufrecht (für Vision und das Modell).
        guard longest > maxSide || imageOrientation != .up else { return self }
        let scale = min(1, maxSide / longest)
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
