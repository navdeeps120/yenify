import Foundation
import SwiftData

@Model
final class Budget {
    var id: UUID
    var categoryID: UUID
    var year: Int
    var month: Int
    var amountJPY: Decimal

    init(
        id: UUID = UUID(),
        categoryID: UUID,
        year: Int,
        month: Int,
        amountJPY: Decimal
    ) {
        self.id = id
        self.categoryID = categoryID
        self.year = year
        self.month = month
        self.amountJPY = Money.round2(amountJPY)
    }
}
