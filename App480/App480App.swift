import SwiftUI

@main
struct App480App: App {
    @StateObject private var store = Store(demo: DemoMode.isOn)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.ink)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if store.household.onboarded {
            MainTabs()
        } else {
            OnboardingView()
        }
    }
}

struct MainTabs: View {
    @State private var tab = DemoMode.initialTab

    var body: some View {
        TabView(selection: $tab) {
            OverviewView()
                .tabItem { Label("Översikt", systemImage: "chart.pie") }
                .tag(0)
            PlanView()
                .tabItem { Label("Plan", systemImage: "calendar") }
                .tag(1)
            EconomyView()
                .tabItem { Label("Ekonomi", systemImage: "chart.bar") }
                .tag(2)
            ImportView()
                .tabItem { Label("Importera", systemImage: "square.and.arrow.down") }
                .tag(3)
        }
        .task {
            guard DemoMode.autoplay, !DemoMode.openCalendar else { return }
            for next in [1, 2, 3, 0] {
                try? await Task.sleep(for: .seconds(3))
                withAnimation { tab = next }
            }
        }
    }
}
