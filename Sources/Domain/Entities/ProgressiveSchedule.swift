import Foundation

/// A piecewise-linear schedule: each tier applies `rate` to the slice of the amount up to `upTo`.
/// Used for tax brackets, 근로소득공제, 기부금 공제율 구간, 국민성장펀드 공제 구간 등.
public struct ProgressiveSchedule: Codable, Equatable, Sendable {
    public struct Tier: Codable, Equatable, Sendable {
        /// Upper bound (inclusive) of this tier. `nil` means unbounded.
        public var upTo: Int?
        public var rate: Double

        public init(upTo: Int?, rate: Double) {
            self.upTo = upTo
            self.rate = rate
        }
    }

    public var tiers: [Tier]

    public init(_ tiers: [Tier]) {
        self.tiers = tiers
    }

    public func apply(to amount: Int) -> Int {
        guard amount > 0 else { return 0 }
        var total = 0.0
        var lower = 0
        for tier in tiers {
            let upper = tier.upTo ?? Int.max
            if amount <= lower { break }
            let slice = min(amount, upper) - lower
            total += Double(slice) * tier.rate
            lower = upper
        }
        return Int(total.rounded(.down))
    }

    /// Marginal rate applied to the next won above `amount`.
    public func marginalRate(at amount: Int) -> Double {
        for tier in tiers where amount < (tier.upTo ?? Int.max) {
            return tier.rate
        }
        return tiers.last?.rate ?? 0
    }
}
