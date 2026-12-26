import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var page = 0
    private let icons = ["graduationcap.fill", "rectangle.on.rectangle.angled", "timer"]

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button(L("onboarding_skip")) { store.onboarded = true }
            }
            TabView(selection: $page) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(spacing: 20) {
                        Image(systemName: icons[i]).font(.system(size: 90)).foregroundStyle(Theme.primary)
                        Text(L("onboarding_\(i + 1)_title")).font(.title.bold())
                        Text(L("onboarding_\(i + 1)_desc")).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .padding()
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button {
                if page < 2 { withAnimation { page += 1 } } else { store.onboarded = true }
            } label: {
                Text(page < 2 ? L("exam_next") : L("onboarding_done")).bold().frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding(24)
    }
}

struct LoginView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var registering = false
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "graduationcap.fill").font(.system(size: 56)).foregroundStyle(Theme.primary)
                    .padding(.top, 40)
                Text(registering ? L("register_title") : L("login_welcome")).font(.largeTitle.bold())
                Text(registering ? L("register_desc") : L("login_desc"))
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                TextField(L("login_email_hint"), text: $email)
                    .keyboardType(.emailAddress).textContentType(.emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField(L("login_password_hint"), text: $password)
                    .textContentType(registering ? .newPassword : .password)
                if registering {
                    SecureField(L("register_confirm_password_hint"), text: $confirm).textContentType(.newPassword)
                }
                if let message { Text(message).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center) }
                Button(action: submit) {
                    Group {
                        if busy { ProgressView() } else { Text(registering ? L("register_button") : L("login_button")).bold() }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large).disabled(busy)
                if !registering {
                    Button(L("forgot_password"), action: reset).font(.footnote)
                }
                Button(registering ? L("register_have_account") : L("login_no_account")) {
                    registering.toggle()
                    message = nil
                }
                .font(.footnote)
                Divider()
                Button(action: google) {
                    Label(L("login_google_button"), systemImage: "g.circle.fill").bold().frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).controlSize(.large).disabled(busy)
                Button(L("login_guest_button"), action: guest).disabled(busy)
            }
            .textFieldStyle(.roundedBorder)
            .padding(24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
    }

    private func submit() {
        message = nil
        let mail = email.trimmingCharacters(in: .whitespaces)
        if mail.isEmpty || password.isEmpty { message = L("auth_error_empty_fields"); return }
        if !mail.contains("@") { message = L("auth_error_invalid_email"); return }
        if registering && password.count < 6 { message = L("auth_error_weak_password"); return }
        if registering && password != confirm { message = L("auth_error_password_mismatch"); return }
        run {
            if registering {
                _ = try await Auth.auth().createUser(withEmail: mail, password: password)
            } else {
                _ = try await Auth.auth().signIn(withEmail: mail, password: password)
            }
        }
    }

    private func google() {
        guard let clientID = FirebaseApp.app()?.options.clientID, let root = Ads.root else { return }
        message = nil
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.signIn(withPresenting: root) { result, error in
            guard let user = result?.user, let idToken = user.idToken?.tokenString else {
                // Closing the Google sheet is not an error worth showing.
                if let error, (error as NSError).code != GIDSignInError.canceled.rawValue {
                    message = error.localizedDescription
                }
                return
            }
            let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: user.accessToken.tokenString)
            run { _ = try await Auth.auth().signIn(with: credential) }
        }
    }

    private func guest() {
        run { _ = try await Auth.auth().signInAnonymously() }
    }

    private func reset() {
        let mail = email.trimmingCharacters(in: .whitespaces)
        if !mail.contains("@") { message = L("auth_error_invalid_email"); return }
        run {
            try await Auth.auth().sendPasswordReset(withEmail: mail)
            message = L("reset_sent")
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        Task { @MainActor in
            do { try await work() } catch { message = error.localizedDescription }
            busy = false
        }
    }
}
