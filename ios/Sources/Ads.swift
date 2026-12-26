import AppTrackingTransparency
import GoogleMobileAds
import SwiftUI
import UserMessagingPlatform

/// Consent first, then tracking permission, then the ad SDK.
@MainActor
final class Ads: NSObject, ObservableObject, GADFullScreenContentDelegate {
    static let bannerUnit = "ca-app-pub-4674211063760769/2692113374"
    private static let interstitialUnit = "ca-app-pub-4674211063760769/8638216804"

    @Published private(set) var ready = false
    private var interstitial: GADInterstitialAd?
    private var started = false
    private var onDismiss: (() -> Void)?

    static var root: UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }

    func start() {
        guard !started else { return }
        started = true
        let params = UMPRequestParameters()
        UMPConsentInformation.sharedInstance.requestConsentInfoUpdate(with: params) { [weak self] _ in
            Task { @MainActor in
                if let root = Ads.root {
                    try? await UMPConsentForm.loadAndPresentIfRequired(from: root)
                }
                _ = await ATTrackingManager.requestTrackingAuthorization()
                guard UMPConsentInformation.sharedInstance.canRequestAds else { return }
                GADMobileAds.sharedInstance().start(completionHandler: nil)
                self?.ready = true
                self?.preload()
            }
        }
    }

    var privacyOptionsRequired: Bool {
        UMPConsentInformation.sharedInstance.privacyOptionsRequirementStatus == .required
    }

    func showPrivacyOptions() {
        guard let root = Ads.root else { return }
        UMPConsentForm.presentPrivacyOptionsForm(from: root) { _ in }
    }

    func preload() {
        guard ready, interstitial == nil, Backend.interstitialEnabled else { return }
        GADInterstitialAd.load(withAdUnitID: Self.interstitialUnit, request: GADRequest()) { [weak self] ad, _ in
            Task { @MainActor in
                self?.interstitial = ad
                ad?.fullScreenContentDelegate = self
            }
        }
    }

    /// Calls `done` exactly once, whether or not an ad was shown.
    func showInterstitial(then done: @escaping () -> Void) {
        guard let ad = interstitial, let root = Ads.root, Backend.interstitialEnabled else { return done() }
        onDismiss = done
        ad.present(fromRootViewController: root)
    }

    private func finish() {
        interstitial = nil
        let done = onDismiss
        onDismiss = nil
        done?()
        preload()
    }

    nonisolated func adDidDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        Task { @MainActor in self.finish() }
    }

    nonisolated func ad(_ ad: GADFullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in self.finish() }
    }
}

private struct BannerView: UIViewRepresentable {
    func makeUIView(context: Context) -> GADBannerView {
        let banner = GADBannerView(adSize: GADAdSizeBanner)
        banner.adUnitID = Ads.bannerUnit
        banner.rootViewController = Ads.root
        banner.load(GADRequest())
        return banner
    }

    func updateUIView(_ view: GADBannerView, context: Context) {}
}

private struct BannerSlot: ViewModifier {
    @EnvironmentObject var ads: Ads

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if ads.ready {
                VStack(spacing: 0) {
                    Divider()
                    // Space below keeps taps on the tab bar from landing on the ad.
                    BannerView().frame(width: 320, height: 50).padding(.vertical, 8)
                }
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
        }
    }
}

extension View {
    func banner() -> some View { modifier(BannerSlot()) }
}
