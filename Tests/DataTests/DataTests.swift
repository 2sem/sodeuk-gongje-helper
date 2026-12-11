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
        var list: [TaxRules]
        init(rules: TaxRules?) { list = rules.map { [$0] } ?? [] }
        init(list: [TaxRules]) { self.list = list }
        func publishedRules(for taxYear: Int) async throws -> [TaxRules] { list }
    }

    func testInvalidRemoteRulesAreSkipped() async {
        var broken = TaxRules.year2026
        broken.version = 3
        broken.medical.rate = 15
        var good = TaxRules.year2026
        good.version = 2
        let repo = DefaultTaxRulesRepository(remote: StubRemote(list: [broken, good]), defaults: defaults)
        let refreshed = await repo.refreshRules(for: 2026)
        XCTAssertEqual(refreshed, good)
        XCTAssertEqual(repo.cachedRules(for: 2026), good)
    }

    func testOnlyInvalidRemoteRulesKeepCurrentRules() async {
        var broken = TaxRules.year2026
        broken.version = 3
        broken.schemaVersion = TaxRules.supportedSchemaVersion + 1
        let repo = DefaultTaxRulesRepository(remote: StubRemote(rules: broken), defaults: defaults)
        let refreshed = await repo.refreshRules(for: 2026)
        XCTAssertNil(refreshed)
        XCTAssertEqual(repo.cachedRules(for: 2026), .year2026)
    }

    func testInvalidCachedRulesAreIgnored() throws {
        var broken = TaxRules.year2026
        broken.version = 5
        broken.card.creditRate = -0.1
        defaults.set(try JSONEncoder().encode(broken), forKey: "taxRules.2026")
        let repo = DefaultTaxRulesRepository(remote: nil, defaults: defaults)
        XCTAssertEqual(repo.cachedRules(for: 2026), .year2026)
    }

    func testRowWithUnknownRulesFormatDecodesAsNil() throws {
        let good = String(data: try JSONEncoder().encode(TaxRules.year2026), encoding: .utf8)!
        let json = #"[{"version":3,"rules":{"taxYear":2026}},{"version":1,"rules":\#(good)}]"#
        let rows = try JSONDecoder().decode([SupabaseTaxRulesDataSource.Row].self, from: Data(json.utf8))
        XCTAssertEqual(rows.map(\.version), [3, 1])
        XCTAssertNil(rows[0].rules)
        XCTAssertEqual(rows[1].rules, .year2026)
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

    func testPreviousYearProfileIsAvailableToNextYear() {
        var profile = TaxProfile()
        profile.salary = 60_000_000
        UserDefaultsTaxProfileRepository(defaults: defaults, taxYear: 2026).save(profile)
        let next = UserDefaultsTaxProfileRepository(defaults: defaults, taxYear: 2027)
        XCTAssertNil(next.load())
        XCTAssertEqual(next.loadPreviousYear(), profile)
    }

    func testMissingYearFallsBackToBundledRulesWithFlag() {
        let repo = DefaultTaxRulesRepository(remote: nil, defaults: defaults)
        let rules = repo.cachedRules(for: 2027)
        XCTAssertEqual(rules.taxYear, 2027)
        XCTAssertEqual(rules.version, TaxRules.year2026.version)
        XCTAssertEqual(repo.source(of: rules), .bundledFallback(year: 2026))
        XCTAssertEqual(repo.source(of: repo.cachedRules(for: 2026)), .bundled)
    }

    func testRemoteRulesForNewYearReplaceFallback() async {
        var rules2027 = TaxRules.year2026
        rules2027.taxYear = 2027
        rules2027.version = 1
        rules2027.standardCredit = 140_000
        let repo = DefaultTaxRulesRepository(remote: StubRemote(rules: rules2027), defaults: defaults)
        let refreshed = await repo.refreshRules(for: 2027)
        XCTAssertEqual(refreshed, rules2027)
        XCTAssertEqual(repo.cachedRules(for: 2027), rules2027)
        XCTAssertEqual(repo.source(of: rules2027), .downloaded)
        let again = await repo.refreshRules(for: 2027)
        XCTAssertNil(again)
    }

    func testRulesJSONRoundTrip() throws {
        let data = try JSONEncoder().encode(TaxRules.year2026)
        XCTAssertEqual(try JSONDecoder().decode(TaxRules.self, from: data), .year2026)
    }
}
