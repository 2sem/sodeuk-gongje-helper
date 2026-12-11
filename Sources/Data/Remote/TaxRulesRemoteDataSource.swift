import Domain
import Foundation
import Supabase

public protocol TaxRulesRemoteDataSource: Sendable {
    /// Published rule sets for the year, newest version first. Rows this app can't decode are left out.
    func publishedRules(for taxYear: Int) async throws -> [TaxRules]
}

/// Reads published rule sets from the `tax_rule_sets` table (Supabase free tier, anon read-only).
public struct SupabaseTaxRulesDataSource: TaxRulesRemoteDataSource {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    public init?(url: String?, anonKey: String?) {
        guard let url, let anonKey, !anonKey.isEmpty, let supabaseURL = URL(string: url), supabaseURL.host != nil else {
            return nil
        }
        self.client = SupabaseClient(supabaseURL: supabaseURL, supabaseKey: anonKey)
    }

    /// A row whose `rules` JSON doesn't fit this app's `TaxRules` decodes with `rules == nil` instead of failing the whole response.
    struct Row: Decodable {
        let version: Int
        let rules: TaxRules?

        enum CodingKeys: String, CodingKey { case version, rules }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            version = try container.decode(Int.self, forKey: .version)
            rules = try? container.decode(TaxRules.self, forKey: .rules)
        }
    }

    public func publishedRules(for taxYear: Int) async throws -> [TaxRules] {
        let rows: [Row] = try await client
            .from("tax_rule_sets")
            .select("version, rules")
            .eq("tax_year", value: taxYear)
            .eq("is_published", value: true)
            .order("version", ascending: false)
            .limit(5)
            .execute()
            .value
        return rows.compactMap(\.rules)
    }
}
