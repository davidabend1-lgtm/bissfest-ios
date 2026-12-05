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
            CaptureFlow(request: request) { tab = .today }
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
