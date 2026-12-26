import Charts
import FirebaseAuth
import SwiftUI
import UserNotifications

struct LeaderboardView: View {
    @State private var leaders: [Leader] = []
    @State private var loading = true
    @State private var failed = false

    var body: some View {
        List {
            if failed { Button(L("action_retry")) { Task { await load() } } }
            if !loading && !failed && leaders.isEmpty { Text(L("leaderboard_empty")).foregroundStyle(.secondary) }
            ForEach(Array(leaders.enumerated()), id: \.element.id) { i, leader in
                HStack {
                    Text(i < 3 ? ["🥇", "🥈", "🥉"][i] : "\(i + 1)").frame(width: 34)
                    Text(leader.username).fontWeight(leader.id == Backend.uid ? .bold : .regular)
                    Spacer()
                    Text("\(leader.totalScore)").monospacedDigit().foregroundStyle(Theme.primary)
                }
            }
        }
        .overlay { if loading { ProgressView() } }
        .navigationTitle(L("leaderboard_title"))
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            leaders = try await Backend.leaders()
            failed = false
        } catch {
            failed = true
        }
        loading = false
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var session: Session
    @EnvironmentObject var ads: Ads
    @State private var scores: [Int] = []
    @State private var streak = (current: 0, longest: 0)
    @AppStorage("reminder") private var reminder = false
    @State private var message: String?
    @State private var confirmDelete = false

    private var xp: Int { scores.reduce(0, +) }

    private var achievements: [(String, Bool)] {
        let words = store.learned.count
        let longest = max(streak.current, streak.longest)
        return [("first_word", words >= 1), ("words_25", words >= 25), ("words_100", words >= 100),
                ("first_exam", !scores.isEmpty), ("perfect_score", scores.contains { $0 >= 100 }),
                ("streak_3", longest >= 3), ("streak_7", longest >= 7)]
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Backend.username).font(.title2.bold())
                    Text(L("gamification_level_format", 1 + xp / 200))
                    ProgressView(value: Double(xp % 200), total: 200)
                    Text(L("gamification_xp_to_next_level", xp % 200, 200)).font(.caption).foregroundStyle(.secondary)
                }
                stat(L("profile_words"), "\(store.learned.count)")
                stat(L("profile_exams"), "\(scores.count)")
                stat(L("gamification_streak_title"), L("gamification_streak_format", streak.current))
            }
            if !scores.isEmpty {
                Section(L("exam_progress")) {
                    Chart(Array(scores.suffix(20).enumerated()), id: \.offset) { i, score in
                        LineMark(x: .value("#", i + 1), y: .value("%", score))
                        PointMark(x: .value("#", i + 1), y: .value("%", score))
                    }
                    .chartYScale(domain: 0...100)
                    .frame(height: 160)
                }
            }
            Section(L("gamification_achievements_title")) {
                ForEach(achievements, id: \.0) { id, unlocked in
                    HStack {
                        Image(systemName: unlocked ? "star.circle.fill" : "lock.circle")
                            .font(.title2).foregroundStyle(unlocked ? Theme.amber : .secondary)
                        VStack(alignment: .leading) {
                            Text(L("achievement_\(id)_title")).font(.subheadline.bold())
                            Text(L("achievement_\(id)_desc")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .opacity(unlocked ? 1 : 0.6)
                }
            }
            Section {
                Picker(L("profile_target_exam"), selection: $store.targetExam) {
                    Text(L("chip_all_exams")).tag("ALL")
                    ForEach(ExamType.all) { Text($0.name).tag($0.code) }
                }
                Picker(L("profile_theme"), selection: $store.theme) {
                    Text(L("theme_system")).tag("system")
                    Text(L("theme_light")).tag("light")
                    Text(L("theme_dark")).tag("dark")
                }
                Toggle(L("notifications_reminder_title"), isOn: Binding(get: { reminder }, set: setReminder))
                if ads.privacyOptionsRequired {
                    Button(L("privacy_choices")) { ads.showPrivacyOptions() }
                }
                ShareLink(item: L("share_app_text")) { Text(L("profile_share")) }
                Link(L("profile_privacy_policy"), destination: URL(string: L("url_privacy_policy"))!)
                Link(L("profile_terms"), destination: URL(string: L("url_terms"))!)
            }
            Section {
                if let email = session.user?.email {
                    Button(L("account_change_password")) {
                        Auth.auth().sendPasswordReset(withEmail: email) { error in
                            message = error?.localizedDescription ?? L("account_change_password_sent")
                        }
                    }
                }
                Button(L("profile_logout")) { try? Auth.auth().signOut() }
                Button(L("account_delete_button"), role: .destructive) { confirmDelete = true }
            } footer: {
                Text(L("trademark_notice"))
            }
        }
        .navigationTitle(L("nav_profile"))
        .task {
            scores = await Backend.attempts().map(\.score)
            streak = await Backend.streak()
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .alert(L("account_delete_dialog_title"), isPresented: $confirmDelete) {
            Button(L("account_delete_confirm"), role: .destructive, action: delete)
            Button(L("account_delete_cancel"), role: .cancel) {}
        } message: {
            Text(L("account_delete_dialog_message"))
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).bold()
        }
    }

    private func delete() {
        Task { @MainActor in
            do { try await Backend.deleteAccount() } catch { message = error.localizedDescription }
        }
    }

    private func setReminder(_ on: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["daily"])
        guard on else { reminder = false; return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async {
                reminder = granted
                if !granted { message = L("notifications_permission_denied"); return }
                let content = UNMutableNotificationContent()
                content.title = L("notifications_reminder_title")
                content.body = L("notifications_reminder_desc")
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 19), repeats: true)
                center.add(UNNotificationRequest(identifier: "daily", content: content, trigger: trigger))
            }
        }
    }
}
