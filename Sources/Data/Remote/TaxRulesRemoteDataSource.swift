import Domain
import Foundation
import Supabase

public protocol TaxRulesRemoteDataSource: Sendable {
    func latestRules(for taxYear: Int) async throws -> TaxRules?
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

    struct Row: Decodable {
        let version: Int
        let rules: TaxRules
    }

    public func latestRules(for taxYear: Int) async throws -> TaxRules? {
        let rows: [Row] = try await client
            .from("tax_rule_sets")
            .select("version, rules")
            .eq("tax_year", value: taxYear)
            .eq("is_published", value: true)
            .order("version", ascending: false)
            .limit(1)
            .execute()
            .value
        return rows.first?.rules
    }
}
