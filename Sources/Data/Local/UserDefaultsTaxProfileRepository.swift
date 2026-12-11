import Domain
import Foundation

/// Keeps the profile on-device only. Personal tax data never leaves the phone.
public final class UserDefaultsTaxProfileRepository: TaxProfileRepository, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String
    private let previousKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(defaults: UserDefaults = .standard, taxYear: Int) {
        self.defaults = defaults
        self.key = "taxProfile.\(taxYear)"
        self.previousKey = "taxProfile.\(taxYear - 1)"
    }

    public func load() -> TaxProfile? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? decoder.decode(TaxProfile.self, from: data)
    }

    public func loadPreviousYear() -> TaxProfile? {
        guard let data = defaults.data(forKey: previousKey) else { return nil }
        return try? decoder.decode(TaxProfile.self, from: data)
    }

    public func save(_ profile: TaxProfile) {
        guard let data = try? encoder.encode(profile) else { return }
        defaults.set(data, forKey: key)
    }

    public func reset() {
        defaults.removeObject(forKey: key)
    }
}
