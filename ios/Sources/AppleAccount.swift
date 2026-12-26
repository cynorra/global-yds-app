import AuthenticationServices
import CryptoKit
import FirebaseAuth
import UIKit

/// Apple asks apps to revoke its tokens when an account is deleted.
final class AppleAccount: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?

    static func isLinked(_ user: FirebaseAuth.User) -> Bool {
        user.providerData.contains { $0.providerID == "apple.com" }
    }

    static func nonce() -> (raw: String, hashed: String) {
        let raw = UUID().uuidString + UUID().uuidString
        return (raw, SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined())
    }

    @MainActor
    static func confirmAndRevoke(_ user: FirebaseAuth.User) async throws {
        let flow = AppleAccount()
        let nonce = nonce()
        let apple = try await flow.request(hashedNonce: nonce.hashed)
        guard let data = apple.identityToken, let token = String(data: data, encoding: .utf8) else { return }
        _ = try await user.reauthenticate(with: OAuthProvider.appleCredential(
            withIDToken: token, rawNonce: nonce.raw, fullName: nil))
        if let code = apple.authorizationCode.flatMap({ String(data: $0, encoding: .utf8) }) {
            // Needs the Apple key in the Firebase console; deletion goes on without it.
            try? await Auth.auth().revokeToken(withAuthorizationCode: code)
        }
    }

    @MainActor
    private func request(hashedNonce: String) async throws -> ASAuthorizationAppleIDCredential {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.nonce = hashedNonce
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }.first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        if let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
            continuation?.resume(returning: credential)
        } else {
            continuation?.resume(throwing: ASAuthorizationError(.unknown))
        }
        continuation = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}
