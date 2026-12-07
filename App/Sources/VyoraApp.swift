import AVFoundation
import SwiftUI
import UIKit
import VyoraCore

@main
struct VyoraApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = AppStore(demo: DemoData.isActive)

    init() {
        // Tab- und Navigationsleisten im VYORA-Look (dunkel, ruhig).
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(Theme.obsidian)
        tab.shadowColor = UIColor(Theme.divider)
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(Theme.obsidian)
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: UIColor(Theme.pearl)]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor(Theme.pearl)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
                .task {
                    // Offline geschätzte Fotos nachholen, sobald wieder Internet da ist.
                    Connectivity.shared.onBecameOnline = { [store] in
                        Task { await store.processPending() }
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await store.processPending() }
            }
        }
    }
}

enum AppTab: Hashable {
    case today, nutrition, scan, planner, insights
}

/// Fünf Bereiche: Heute, Nährwerte, Scan (Mitte), Planer, Einblicke.
struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab: AppTab = RootView.initialTab
    @State private var capture: CaptureRequest?
    /// Zuletzt automatisch gespeicherte Mahlzeit (für „Ändern“ und „Rückgängig“).
    @State private var autoSaved: Meal?
    @State private var editing: Meal?

    private static var initialTab: AppTab {
        switch DemoData.screen {
        case "nutrition": .nutrition
        case "scan": .scan
        case "planner", "plannerweek": .planner
        case "insights": .insights
        default: .today
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayView(onCapture: { capture = CaptureRequest(source: $0) }, onOpenTab: { tab = $0 })
                .tabItem { Label("Heute", systemImage: "circle.circle") }
                .tag(AppTab.today)
            NutritionView()
                .tabItem { Label("Nährwerte", systemImage: "chart.bar") }
                .tag(AppTab.nutrition)
            ScanView(onCapture: { capture = CaptureRequest(source: $0) })
                .tabItem { Label("Scan", systemImage: "viewfinder") }
                .tag(AppTab.scan)
            PlannerView()
                .tabItem { Label("Planer", systemImage: "calendar") }
                .tag(AppTab.planner)
            InsightsView()
                .tabItem { Label("Einblicke", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.insights)
        }
        .fullScreenCover(item: $capture) { request in
            CaptureFlow(request: request) { meal, automatically in
                tab = .today
                if automatically { autoSaved = meal }
            }
        }
        .overlay(alignment: .bottom) {
            if let meal = autoSaved {
                AutoSavedBanner(meal: meal,
                                onEdit: {
                                    editing = store.meals.first { $0.id == meal.id }
                                    autoSaved = nil
                                },
                                onUndo: {
                                    if let current = store.meals.first(where: { $0.id == meal.id }) { store.delete(current) }
                                    autoSaved = nil
                                },
                                onClose: { autoSaved = nil })
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.bottom, 58)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(meal.id)
            }
        }
        .animation(.easeOut(duration: 0.25), value: autoSaved?.id)
        .sheet(item: $editing) { MealEditorSheet(meal: $0) }
        .onChange(of: tab) { _, newTab in
            // Schnellerfassung: Scan öffnet direkt die Kamera. Abbrechen führt zur Scan-Seite
            // mit Mediathek, Suche und Wiederholen.
            guard newTab == .scan, capture == nil, CaptureSettings.autoSave, CameraPicker.isAvailable,
                  AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }
            capture = CaptureRequest(source: .camera)
        }
        .fullScreenCover(isPresented: Binding(
            get: { store.profile == nil || DemoData.screen == "onboarding" },
            set: { _ in })) {
            OnboardingView()
        }
        .onAppear {
            if DemoData.screen == "result" {
                capture = CaptureRequest(source: .demo)
            }
        }
    }
}

/// Bestätigung nach dem automatischen Speichern. Verschwindet nach einigen Sekunden von selbst.
struct AutoSavedBanner: View {
    var meal: Meal
    var onEdit: () -> Void
    var onUndo: () -> Void
    var onClose: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            Image(systemName: meal.isPending ? "icloud.slash" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(meal.isPending ? "Gespeichert, wird online genauer" : "Gespeichert")
                    .font(.subheadline.weight(.semibold))
                Text(AutoCapture.savedMessage(for: meal))
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Button("Ändern", action: onEdit)
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            Button("Rückgängig", action: onUndo)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.vertical, Theme.Space.s)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        .accessibilityElement(children: .contain)
        .task {
            // VoiceOver-Nutzer brauchen mehr Zeit für die Knöpfe.
            let seconds: Double = UIAccessibility.isVoiceOverRunning ? 20 : 7
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { onClose() }
        }
    }
}
