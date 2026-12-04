import SwiftUI

@main
struct InterviewIQApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Theme.cyan)
                .onAppear { model.start() }
                // Any use of the app restarts the two-day reminder countdown.
                .onChange(of: scenePhase) { _, _ in updateReminder() }
                .onChange(of: model.authState) { _, _ in updateReminder() }
                .onOpenURL { url in Task { await model.handle(url: url) } }
        }
    }

    private func updateReminder() {
        switch model.authState {
        case .signedIn: Task { await ReminderService.restartCountdown() }
        case .signedOut: ReminderService.cancel()
        case .loading: break
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            switch model.authState {
            case .loading:
                ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .signedOut:
                SignInView()
            case .signedIn:
                MainTabView()
            }
        }
        .screenBackground()
        .animation(.easeInOut(duration: 0.25), value: model.authState)
    }
}

struct MainTabView: View {
    enum Tab: Hashable { case dashboard, history, search, account }

    @Environment(AppModel.self) private var model
    @State private var selection: Tab = .dashboard
    @State private var nameDeferred = false

    var body: some View {
        TabView(selection: $selection) {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "bolt.fill") }
                .tag(Tab.dashboard)
            HistoryView()
                .tabItem { Label("History", systemImage: "list.bullet.rectangle") }
                .tag(Tab.history)
            SearchView()
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
                .tag(Tab.search)
            AccountView()
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
                .tag(Tab.account)
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sheet(isPresented: Binding(get: { model.needsName && !nameDeferred && model.bookingRequest == nil },
                                    set: { if !$0 { nameDeferred = true } })) {
            NameSheet().environment(model)
        }
        .sheet(item: Bindable(model).bookingRequest) { request in
            BookInterviewView(initialDraft: request.draft)
                .environment(model)
        }
    }
}
