import Foundation
import SwiftData

@Model
final class Category {
    var id: UUID
    var name: String
    var isFeeCategory: Bool
    var isArchived: Bool
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        name: String,
        isFeeCategory: Bool = false,
        isArchived: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.isFeeCategory = isFeeCategory
        self.isArchived = isArchived
        self.sortOrder = sortOrder
    }
}
