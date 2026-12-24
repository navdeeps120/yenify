import Foundation

enum AccountType: String, Codable, CaseIterable, Identifiable {
    case bank
    case card
    case cash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bank: return "Bank"
        case .card: return "Card"
        case .cash: return "Cash"
        }
    }

    var symbol: String {
        switch self {
        case .bank: return "building.columns"
        case .card: return "creditcard"
        case .cash: return "banknote"
        }
    }
}

enum EntryKind: String, Codable, CaseIterable, Identifiable {
    case expense
    case income
    case ownTransfer
    case paySomeone
    case fee

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: return "Expense"
        case .income: return "Income"
        case .ownTransfer: return "Transfer"
        case .paySomeone: return "Pay someone"
        case .fee: return "Fee"
        }
    }

    var isSpending: Bool {
        switch self {
        case .expense, .paySomeone, .fee: return true
        case .income, .ownTransfer: return false
        }
    }
}
