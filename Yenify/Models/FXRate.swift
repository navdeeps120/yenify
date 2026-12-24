import Foundation
import SwiftData

@Model
final class FXRate {
    var currencyCode: String
    var jpyPerUnit: Decimal
    var updatedAt: Date

    init(currencyCode: String, jpyPerUnit: Decimal, updatedAt: Date = Date()) {
        self.currencyCode = currencyCode
        self.jpyPerUnit = jpyPerUnit
        self.updatedAt = updatedAt
    }
}
