import AppTrackingTransparency
import GADManager
import GoogleMobileAds
import Presentation
import SwiftUI
import UIKit

enum AdUnit: String {
    case native
    case rewarded
    case opening
}

/// AdMob through GADManager: a native card in lists, a rewarded ad for premium comparisons,
/// and an app open ad when returning to the app (at most every 4 hours, never on first launch).
@MainActor
@Observable
public final class GoogleAdService: NSObject, AdProviding, GADManagerDelegate, NativeAdLoaderDelegate {
    public static let openingInterval: TimeInterval = 4 * 60 * 60
    static let rewardLoadTimeout: Duration = .seconds(10)

    private(set) var nativeAds: [String: NativeAd] = [:]
    @ObservationIgnored private var nativeLoaders: [String: AdLoader] = [:]
    @ObservationIgnored private var requestedPlacements: Set<String> = []
    @ObservationIgnored private var manager: GADManager<AdUnit>?
    @ObservationIgnored private var rewardedPresented = false
    @ObservationIgnored private let defaults = UserDefaults.standard
    #if DEBUG
    @ObservationIgnored let isTesting = true
    #else
    @ObservationIgnored let isTesting = false
    #endif

    override public init() {
        super.init()
    }

    /// Call once onboarding is done: asks for tracking permission, then starts the SDK and preloads ads.
    public func start() async {
        guard manager == nil, let window = Self.keyWindow else { return }
        let manager = GADManager<AdUnit>(window)
        manager.delegate = self
        manager.canShowFirstTime = false
        self.manager = manager
        if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        MobileAds.shared.start(completionHandler: nil)
        manager.prepare(rewardUnit: .rewarded, isTesting: isTesting)
        manager.prepare(openingUnit: .opening, isTesting: isTesting, interval: Self.openingInterval)
        requestedPlacements.forEach(loadNativeAd)
    }

    public func showOpeningIfAvailable() {
        guard let manager else { return }
        // Loads a new ad if the last load failed (no-op while one is cached); GADManager only reloads existing ads.
        manager.prepare(openingUnit: .opening, isTesting: isTesting, interval: Self.openingInterval)
        manager.show(unit: .opening, isTesting: isTesting, viewController: Self.topViewController)
    }

    /// Retries native ads whose last load failed (e.g. offline at launch).
    public func reloadFailedNativeAds() {
        requestedPlacements.filter { nativeAds[$0] == nil }.forEach(loadNativeAd)
    }

    public func showRewarded() async -> Bool {
        guard let manager else { return true }
        rewardedPresented = false
        return await withCheckedContinuation { continuation in
            let once = Once(continuation)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: Self.rewardLoadTimeout)
                if self?.rewardedPresented != true { once.resume(true) }
            }
            manager.show(
                rewardUnit: .rewarded,
                force: true,
                needToWait: true,
                isTesting: isTesting,
                viewController: Self.topViewController
            ) { [weak self] _, _, rewarded in
                once.resume(rewarded || self?.rewardedPresented != true)
            }
        }
    }

    public func nativeAdView(placement: String) -> AnyView {
        if requestedPlacements.insert(placement).inserted, manager != nil {
            Task { self.loadNativeAd(for: placement) }
        }
        return AnyView(NativeAdCard(service: self, placement: placement))
    }

    private func loadNativeAd(for placement: String) {
        guard nativeLoaders[placement] == nil,
              let loader = manager?.createNativeLoader(forAd: .native, isTesting: isTesting) else { return }
        nativeLoaders[placement] = loader
        loader.delegate = self
        loader.load(Request())
    }

    // MARK: NativeAdLoaderDelegate

    nonisolated public func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) {
        MainActor.assumeIsolated {
            guard let placement = nativeLoaders.first(where: { $0.value === adLoader })?.key else { return }
            nativeAds[placement] = nativeAd
        }
    }

    nonisolated public func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: Error) {
        print("Native ad failed: \(error.localizedDescription)")
        MainActor.assumeIsolated {
            guard let placement = nativeLoaders.first(where: { $0.value === adLoader })?.key else { return }
            nativeLoaders[placement] = nil
        }
    }

    // MARK: GADManagerDelegate

    nonisolated public func GAD<E>(manager: GADManager<E>, lastPreparedTimeForUnit unit: E) -> Date {
        date(forKey: "ad.prepared.\(unit)")
    }

    nonisolated public func GAD<E>(manager: GADManager<E>, updateLastPreparedTimeForUnit unit: E, preparedTime time: Date) {
        UserDefaults.standard.set(time, forKey: "ad.prepared.\(unit)")
    }

    nonisolated public func GAD<E>(manager: GADManager<E>, lastShownTimeForUnit unit: E) -> Date {
        date(forKey: "ad.shown.\(unit)")
    }

    nonisolated public func GAD<E>(manager: GADManager<E>, updatShownTimeForUnit unit: E, showTime time: Date) {
        UserDefaults.standard.set(time, forKey: "ad.shown.\(unit)")
    }

    nonisolated public func GAD<E>(manager: GADManager<E>, willPresentADForUnit unit: E) {
        guard "\(unit)" == AdUnit.rewarded.rawValue else { return }
        MainActor.assumeIsolated { rewardedPresented = true }
    }

    nonisolated private func date(forKey key: String) -> Date {
        UserDefaults.standard.object(forKey: key) as? Date ?? Date(timeIntervalSince1970: 0)
    }

    // MARK: Windows

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
    }

    private static var topViewController: UIViewController? {
        var top = keyWindow?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}

/// Resumes a continuation at most once (the ad callback and the load timeout race).
@MainActor
private final class Once {
    private var continuation: CheckedContinuation<Bool, Never>?

    init(_ continuation: CheckedContinuation<Bool, Never>) {
        self.continuation = continuation
    }

    func resume(_ value: Bool) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}
