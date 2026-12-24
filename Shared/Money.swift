import Foundation

enum Money {
    static let homeCurrency = "JPY"
    static let supportedCurrencies = [
        "JPY", "USD", "INR", "EUR", "GBP", "AUD", "CAD", "CNY", "KRW",
        "SGD", "HKD", "THB", "PHP", "MYR", "IDR", "VND", "CHF", "NZD", "TWD"
    ]

    static func round2(_ value: Decimal) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, 2, .plain)
        return output
    }

    static func parse(_ text: String) -> Decimal? {
        let cleaned = text
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func format(_ value: Decimal, currency: String? = nil) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        let number = NSDecimalNumber(decimal: round2(value))
        let amount = formatter.string(from: number) ?? "0.00"
        if let currency, !currency.isEmpty {
            return "\(amount) \(currency)"
        }
        return amount
    }

    static func formatJPY(_ value: Decimal) -> String {
        format(value, currency: homeCurrency)
    }

    /// Convert `amount` from `from` into `to` using a table of JPY per 1 unit of each currency.
    static func convert(
        _ amount: Decimal,
        from: String,
        to: String,
        jpyPerUnit: [String: Decimal]
    ) -> Decimal? {
        if from == to { return round2(amount) }
        guard let fromRate = rate(for: from, in: jpyPerUnit),
              let toRate = rate(for: to, in: jpyPerUnit),
              toRate != 0 else { return nil }
        return round2(amount * fromRate / toRate)
    }

    static func toJPY(_ amount: Decimal, currency: String, jpyPerUnit: [String: Decimal]) -> Decimal? {
        convert(amount, from: currency, to: homeCurrency, jpyPerUnit: jpyPerUnit)
    }

    /// Convert using an explicit quote: `1 fromCurrency = rate toCurrency`.
    static func convert(_ amount: Decimal, rate: Decimal) -> Decimal {
        round2(amount * rate)
    }

    static func rate(for currency: String, in table: [String: Decimal]) -> Decimal? {
        if currency == homeCurrency { return 1 }
        return table[currency]
    }

    static func defaultRates() -> [String: Decimal] {
        [
            "USD": Decimal(string: "150.00")!,
            "INR": Decimal(string: "1.70")!,
            "EUR": Decimal(string: "160.00")!,
            "GBP": Decimal(string: "190.00")!,
            "AUD": Decimal(string: "98.00")!,
            "CAD": Decimal(string: "108.00")!,
            "CNY": Decimal(string: "21.00")!,
            "KRW": Decimal(string: "0.11")!,
            "SGD": Decimal(string: "112.00")!,
            "HKD": Decimal(string: "19.20")!,
            "THB": Decimal(string: "4.30")!,
            "PHP": Decimal(string: "2.60")!,
            "MYR": Decimal(string: "34.00")!,
            "IDR": Decimal(string: "0.0095")!,
            "VND": Decimal(string: "0.0059")!,
            "CHF": Decimal(string: "170.00")!,
            "NZD": Decimal(string: "90.00")!,
            "TWD": Decimal(string: "4.70")!
        ]
    }
}
