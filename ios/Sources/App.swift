import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import SwiftUI

@main
struct ExamPrepApp: App {
    @StateObject private var store = Store()
    @StateObject private var session = Session()
    @StateObject private var ads = Ads()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(session)
                .environmentObject(ads)
                .tint(Theme.primary)
                .preferredColorScheme(store.colorScheme)
                .onOpenURL { GIDSignIn.sharedInstance.handle($0) }
        }
    }
}

enum Theme {
    static let primary = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.45, green: 0.62, blue: 1, alpha: 1) : UIColor(red: 0, green: 0.216, blue: 0.69, alpha: 1) })
    static let navy = Color(red: 0.06, green: 0.12, blue: 0.21)
    static let emerald = Color(red: 0.02, green: 0.59, blue: 0.41)
    static let amber = Color(red: 0.85, green: 0.47, blue: 0.02)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let background = Color(uiColor: .systemGroupedBackground)
}

extension View {
    func card() -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Signed-in state, following Firebase.
final class Session: ObservableObject {
    @Published private(set) var user: FirebaseAuth.User?
    private var listener: AuthStateDidChangeListenerHandle?

    init() {
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        Backend.configureRemote()
        user = Auth.auth().currentUser
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in self?.user = user }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var session: Session
    @EnvironmentObject var ads: Ads
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if session.user != nil {
                MainView()
            } else if store.onboarded {
                LoginView()
            } else {
                OnboardingView()
            }
        }
        .onChange(of: phase) { value in
            if value == .active {
                store.refreshDay()
                // Consent and tracking prompts only appear while the app is active.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { ads.start() }
            }
        }
    }
}

struct MainView: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView().banner() }
                .tabItem { Label(L("nav_discover"), systemImage: "safari") }
            NavigationStack { WordsView().banner() }
                .tabItem { Label(L("nav_words"), systemImage: "character.book.closed") }
            NavigationStack { ExamsView().banner() }
                .tabItem { Label(L("nav_exams"), systemImage: "checklist") }
            NavigationStack { LeaderboardView().banner() }
                .tabItem { Label(L("nav_leaderboard"), systemImage: "trophy") }
            NavigationStack { ProfileView().banner() }
                .tabItem { Label(L("nav_profile"), systemImage: "person.crop.circle") }
        }
    }
}
