import Foundation
import SwiftData

enum RateTable {
    static func dictionary(from rates: [FXRate]) -> [String: Decimal] {
        var table = Money.defaultRates()
        for rate in rates {
            table[rate.currencyCode] = rate.jpyPerUnit
        }
        table[Money.homeCurrency] = 1
        return table
    }

    static func ensureDefaults(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<FXRate>())) ?? []
        let have = Set(existing.map(\.currencyCode))
        for (code, value) in Money.defaultRates() where !have.contains(code) {
            context.insert(FXRate(currencyCode: code, jpyPerUnit: value))
        }
    }

    /// Quote `1 from = rate to` using the JPY table.
    static func quote(from: String, to: String, table: [String: Decimal]) -> Decimal? {
        guard let fromRate = Money.rate(for: from, in: table),
              let toRate = Money.rate(for: to, in: table),
              fromRate != 0 else { return nil }
        return fromRate / toRate
    }
}
