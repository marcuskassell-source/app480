import SwiftUI

@main
struct App480App: App {
    @StateObject private var store = Store()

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
    var body: some View {
        TabView {
            OverviewView()
                .tabItem { Label("Översikt", systemImage: "chart.pie") }
            PlanView()
                .tabItem { Label("Plan", systemImage: "calendar") }
            EconomyView()
                .tabItem { Label("Ekonomi", systemImage: "chart.bar") }
            ImportView()
                .tabItem { Label("Importera", systemImage: "square.and.arrow.down") }
        }
    }
}
