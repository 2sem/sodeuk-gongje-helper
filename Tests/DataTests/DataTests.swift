import Domain
import XCTest
@testable import Data

final class DataTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "DataTests.\(UUID().uuidString)")
    }

    func testProfileRoundTrip() {
        let repo = UserDefaultsTaxProfileRepository(defaults: defaults, taxYear: 2026)
        XCTAssertNil(repo.load())
        var profile = TaxProfile()
        profile.salary = 50_000_000
        profile.children = [ChildInfo(birthYear: 2015)]
        repo.save(profile)
        XCTAssertEqual(repo.load(), profile)
        repo.reset()
        XCTAssertNil(repo.load())
    }

    struct StubRemote: TaxRulesRemoteDataSource {
        var rules: TaxRules?
        func latestRules(for taxYear: Int) async throws -> TaxRules? { rules }
    }

    func testFallsBackToBundledRules() async {
        let repo = DefaultTaxRulesRepository(remote: nil, defaults: defaults)
        XCTAssertEqual(repo.cachedRules(for: 2026), .year2026)
        let refreshed = await repo.refreshRules(for: 2026)
        XCTAssertNil(refreshed)
    }

    func testNewerRemoteRulesAreCached() async {
        var newer = TaxRules.year2026
        newer.version = 2
        newer.standardCredit = 150_000
        let repo = DefaultTaxRulesRepository(remote: StubRemote(rules: newer), defaults: defaults)
        let refreshed = await repo.refreshRules(for: 2026)
        XCTAssertEqual(refreshed, newer)
        XCTAssertEqual(repo.cachedRules(for: 2026), newer)
    }

    func testOlderRemoteRulesAreIgnored() async {
        var older = TaxRules.year2026
        older.version = 0
        let repo = DefaultTaxRulesRepository(remote: StubRemote(rules: older), defaults: defaults)
        let refreshed = await repo.refreshRules(for: 2026)
        XCTAssertNil(refreshed)
        XCTAssertEqual(repo.cachedRules(for: 2026), .year2026)
    }

    func testSourceAndLastChecked() async {
        var newer = TaxRules.year2026
        newer.version = 2
        let repo = DefaultTaxRulesRepository(remote: StubRemote(rules: newer), defaults: defaults)
        XCTAssertEqual(repo.source(of: repo.cachedRules(for: 2026)), .bundled)
        XCTAssertNil(repo.lastChecked(for: 2026))
        _ = await repo.refreshRules(for: 2026)
        XCTAssertEqual(repo.source(of: repo.cachedRules(for: 2026)), .downloaded)
        XCTAssertNotNil(repo.lastChecked(for: 2026))
        let again = await repo.refreshRules(for: 2026)
        XCTAssertNil(again, "같은 규칙을 다시 받으면 알리지 않아요")
    }

    func testRulesJSONRoundTrip() throws {
        let data = try JSONEncoder().encode(TaxRules.year2026)
        XCTAssertEqual(try JSONDecoder().decode(TaxRules.self, from: data), .year2026)
    }
}
