import XCTest
@testable import Yenify

final class MoneyTests: XCTestCase {
    func testRoundAndFormatKeepTwoDecimals() {
        XCTAssertEqual(Money.round2(Decimal(string: "6.666")!), Decimal(string: "6.67")!)
        XCTAssertEqual(Money.format(Decimal(string: "10000")!), "10,000.00")
        XCTAssertEqual(Money.formatJPY(Decimal(string: "12.5")!), "12.50 JPY")
    }

    func testConvertUSDExpenseOnJPYAccount() {
        let table = Money.defaultRates()
        let posted = LedgerMath.postedAmount(
            originalAmount: Decimal(string: "10.00")!,
            originalCurrency: "USD",
            accountCurrency: "JPY",
            rateFromOriginalToAccount: Decimal(string: "150")!
        )
        XCTAssertEqual(posted, Decimal(string: "1500.00")!)
        XCTAssertEqual(Money.toJPY(Decimal(string: "10.00")!, currency: "USD", jpyPerUnit: table), Decimal(string: "1500.00")!)
    }

    func testJPYExpenseOnUSDCard() {
        let posted = LedgerMath.postedAmount(
            originalAmount: Decimal(string: "1000.00")!,
            originalCurrency: "JPY",
            accountCurrency: "USD",
            rateFromOriginalToAccount: Decimal(string: "0.006666")!
        )
        XCTAssertEqual(posted, Decimal(string: "6.67")!)
        let jpy = LedgerMath.jpyAmount(
            originalAmount: Decimal(string: "1000.00")!,
            originalCurrency: "JPY",
            accountAmount: posted!,
            accountCurrency: "USD",
            table: Money.defaultRates()
        )
        XCTAssertEqual(jpy, Decimal(string: "1000.00")!)
    }
}
