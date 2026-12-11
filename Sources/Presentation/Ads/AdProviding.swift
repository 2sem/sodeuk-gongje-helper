import SwiftUI

/// Ad hooks the screens use; the App target injects the AdMob implementation.
public protocol AdProviding: AnyObject {
    /// Shows a rewarded ad. Returns `true` when the user may continue: the reward was earned or no ad could be shown.
    @MainActor func showRewarded() async -> Bool
    /// A native ad card for one spot on screen (each placement gets its own ad); empty until it loads.
    @MainActor func nativeAdView(placement: String) -> AnyView
}

public final class NoAds: AdProviding {
    public init() {}
    @MainActor public func showRewarded() async -> Bool { true }
    @MainActor public func nativeAdView(placement: String) -> AnyView { AnyView(EmptyView()) }
}

public extension EnvironmentValues {
    @Entry var ads: any AdProviding = NoAds()
}

/// One rewarded ad opens the premium comparisons (맞벌이 공제 나누기, 누가 받을까) for 24 hours.
@MainActor
enum RewardUnlock {
    private static let key = "rewardUnlockedUntil"
    static let duration: TimeInterval = 24 * 60 * 60

    static var isUnlocked: Bool {
        UserDefaults.standard.double(forKey: key) > Date().timeIntervalSince1970
    }

    static func open(with ads: any AdProviding, _ action: @escaping @MainActor () -> Void) {
        if isUnlocked {
            action()
            return
        }
        Task {
            guard await ads.showRewarded() else { return }
            UserDefaults.standard.set(Date().addingTimeInterval(duration).timeIntervalSince1970, forKey: key)
            action()
        }
    }
}

struct AdBadge: View {
    var body: some View {
        if !RewardUnlock.isUnlocked {
            Text("광고")
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .overlay(Capsule().stroke(.secondary.opacity(0.5)))
                .foregroundStyle(.secondary)
                .accessibilityLabel("광고를 본 뒤 열려요")
        }
    }
}
