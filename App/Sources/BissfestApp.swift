import BissfestCore
import SwiftUI

@main
struct BissfestApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = AppStore(demo: DemoData.isActive)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Theme.tomato)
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

struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab = RootView.initialTab
    @State private var capture: CaptureRequest?

    private static var initialTab: Int {
        switch DemoData.screen {
        case "week": 1
        case "profile": 2
        default: 0
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayView(onCapture: { capture = CaptureRequest(source: $0) })
                .tabItem { Label("Heute", systemImage: "fork.knife") }
                .tag(0)
            WeekView()
                .tabItem { Label("Woche", systemImage: "chart.bar.xaxis") }
                .tag(1)
            ProfileView()
                .tabItem { Label("Ich", systemImage: "person.crop.circle") }
                .tag(2)
        }
        .fullScreenCover(item: $capture) { request in
            CaptureFlow(request: request)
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
