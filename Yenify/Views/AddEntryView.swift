import SwiftData
import SwiftUI

struct AddEntryView: View {
    var initialKind: EntryKind = .expense
    var editing: LedgerEntry?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query private var rates: [FXRate]

    @State private var kind: EntryKind = .expense
    @State private var amountText = ""
    @State private var currency = Money.homeCurrency
    @State private var accountID: UUID?
    @State private var counterAccountID: UUID?
    @State private var categoryID: UUID?
    @State private var title = ""
    @State private var payee = ""
    @State private var note = ""
    @State private var date = Date()
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case amount
        case rate
        case received
        case payee
        case fee
        case note
    }
    @State private var rateText = ""
    @State private var receivedText = ""
    @State private var includeFee = false
    @State private var feeText = ""
    @State private var errorMessage: String?
    @State private var didLoad = false

    private var liveAccounts: [Account] { accounts.filter { !$0.isArchived } }
    private var liveCategories: [Category] { categories.filter { !$0.isArchived && !$0.isFeeCategory } }
    private var table: [String: Decimal] { RateTable.dictionary(from: rates) }
    private var account: Account? { liveAccounts.first(where: { $0.id == accountID }) ?? liveAccounts.first }
    private var counterAccount: Account? { liveAccounts.first(where: { $0.id == counterAccountID }) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("What is this transaction?", text: $title)
                        .focused($focusedField, equals: .title)
                        .submitLabel(.next)
                }

                Section {
                    Picker("Type", selection: $kind) {
                        Text("Expense").tag(EntryKind.expense)
                        Text("Income").tag(EntryKind.income)
                        Text("Transfer").tag(EntryKind.ownTransfer)
                        Text("Pay someone").tag(EntryKind.paySomeone)
                    }
                    .pickerStyle(.menu)
                    .disabled(editing?.kind == .fee)
                }

                Section("Amount") {
                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .focused($focusedField, equals: .amount)
                    if kind != .ownTransfer {
                        Picker("Currency", selection: $currency) {
                            ForEach(Money.supportedCurrencies, id: \.self) { code in
                                Text(code).tag(code)
                            }
                        }
                    }
                    if needsAccountRate {
                        TextField(ratePlaceholder, text: $rateText)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .rate)
                        if let preview = accountPreview {
                            Text(preview)
                                .font(.footnote)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }

                Section("Account") {
                    Picker(kind == .income ? "To" : "From", selection: $accountID) {
                        ForEach(liveAccounts, id: \.id) { item in
                            Text("\(item.name) · \(item.currencyCode)").tag(Optional(item.id))
                        }
                    }
                    if kind == .ownTransfer {
                        Picker("To", selection: $counterAccountID) {
                            Text("Choose account").tag(Optional<UUID>.none)
                            ForEach(liveAccounts.filter { $0.id != account?.id }, id: \.id) { item in
                                Text("\(item.name) · \(item.currencyCode)").tag(Optional(item.id))
                            }
                        }
                        if needsTransferRate {
                            TextField(transferRatePlaceholder, text: $rateText)
                                .keyboardType(.decimalPad)
                                .focused($focusedField, equals: .rate)
                            TextField("Amount received", text: $receivedText)
                                .keyboardType(.decimalPad)
                                .focused($focusedField, equals: .received)
                            if let preview = transferPreview {
                                Text(preview)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }

                if kind == .expense || kind == .paySomeone {
                    Section("Details") {
                        if kind == .paySomeone {
                            TextField("Payee name", text: $payee)
                                .focused($focusedField, equals: .payee)
                        }
                        Picker("Category", selection: $categoryID) {
                            Text("Choose category").tag(Optional<UUID>.none)
                            ForEach(liveCategories, id: \.id) { category in
                                Text(category.name).tag(Optional(category.id))
                            }
                        }
                    }
                }

                if kind == .ownTransfer || kind == .paySomeone {
                    Section("Fee") {
                        Toggle("Add fee", isOn: $includeFee)
                        if includeFee {
                            TextField("Fee in \(account?.currencyCode ?? "account currency")", text: $feeText)
                                .keyboardType(.decimalPad)
                                .focused($focusedField, equals: .fee)
                            if kind == .ownTransfer && isATM {
                                HStack {
                                    ForEach(["0.00", "110.00", "220.00", "330.00"], id: \.self) { chip in
                                        Button(chip) { feeText = chip }
                                            .buttonStyle(.bordered)
                                    }
                                }
                            }
                        }
                    }
                }

                Section("When") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note", text: $note)
                        .focused($focusedField, equals: .note)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(Theme.accent)
                    }
                }

                Section {
                    Button(editing == nil ? "Save" : "Update") {
                        focusedField = nil
                        save()
                    }
                        .font(.headline)
                }
            }
            .yenifyScreen()
            .listRowBackground(Theme.card)
            .keyboardDoneBar(isVisible: focusedField != nil) {
                focusedField = nil
            }
            .navigationTitle(editing == nil ? "Add" : "Edit")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(editing == nil ? "Save" : "Update") {
                        focusedField = nil
                        save()
                    }
                }
            }
            .onAppear(perform: loadIfNeeded)
            .onChange(of: kind) { _, _ in
                if kind == .ownTransfer, let account {
                    currency = account.currencyCode
                }
                applyKindDefaults()
            }
            .onChange(of: accountID) { _, _ in
                if let account, kind == .ownTransfer || editing == nil {
                    currency = account.currencyCode
                    refreshQuotedRate()
                }
            }
            .onChange(of: counterAccountID) { _, _ in refreshQuotedRate() }
            .onChange(of: currency) { _, _ in refreshQuotedRate() }
            .onChange(of: rateText) { _, _ in syncReceivedFromRate() }
        }
    }

    private var isATM: Bool {
        guard kind == .ownTransfer, let account, let counterAccount else { return false }
        return counterAccount.type == .cash && account.type != .cash
    }

    private var needsAccountRate: Bool {
        guard let account else { return false }
        return currency != account.currencyCode && kind != .ownTransfer
    }

    private var needsTransferRate: Bool {
        guard kind == .ownTransfer, let account, let counterAccount else { return false }
        return account.currencyCode != counterAccount.currencyCode
    }

    private var ratePlaceholder: String {
        guard let account else { return "Rate" }
        return "1 \(currency) = ? \(account.currencyCode)"
    }

    private var transferRatePlaceholder: String {
        guard let account, let counterAccount else { return "Rate" }
        return "1 \(account.currencyCode) = ? \(counterAccount.currencyCode)"
    }

    private var accountPreview: String? {
        guard let account, let amount = Money.parse(amountText), let rate = Money.parse(rateText) else { return nil }
        let posted = Money.convert(amount, rate: rate)
        return "Account will change by \(Money.format(posted, currency: account.currencyCode))"
    }

    private var transferPreview: String? {
        guard let account, let counterAccount else { return nil }
        let sent = postedTransferAmount()
        guard let sent else { return nil }
        let received = Money.parse(receivedText) ?? {
            guard let rate = Money.parse(rateText) else { return nil }
            return Money.convert(sent, rate: rate)
        }()
        guard let received else { return nil }
        return "Send \(Money.format(sent, currency: account.currencyCode)), receive \(Money.format(received, currency: counterAccount.currencyCode))"
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        if let editing {
            load(editing)
        } else {
            kind = initialKind == .fee ? .expense : initialKind
            accountID = liveAccounts.first?.id
            categoryID = liveCategories.first?.id
            if let account {
                currency = account.currencyCode
            }
            applyKindDefaults()
        }
    }

    private func load(_ entry: LedgerEntry) {
        kind = entry.kind == .fee ? .expense : entry.kind
        amountText = Money.format(entry.originalAmount)
        currency = entry.originalCurrency
        accountID = entry.accountID
        counterAccountID = entry.counterAccountID
        categoryID = entry.categoryID
        title = entry.displayTitle
        payee = entry.payee
        note = entry.note
        date = entry.date
        if let rate = entry.fxRate {
            rateText = "\(rate)"
        }
        if let received = entry.counterAmount {
            receivedText = Money.format(received)
        }
        let fees = ((try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? [])
            .filter { $0.parentEntryID == entry.id }
        if let fee = fees.first {
            includeFee = true
            feeText = Money.format(fee.accountAmount)
        }
    }

    private func applyKindDefaults() {
        if kind == .ownTransfer {
            if counterAccountID == nil {
                counterAccountID = liveAccounts.first(where: { $0.type == .cash && $0.id != account?.id })?.id
                    ?? liveAccounts.first(where: { $0.id != account?.id })?.id
            }
            if feeText.isEmpty {
                feeText = (account?.currencyCode == Money.homeCurrency) ? (isATM ? "0.00" : "165.00") : "0.00"
            }
        } else if kind == .paySomeone, feeText.isEmpty {
            feeText = account?.currencyCode == Money.homeCurrency ? "165.00" : "0.00"
        }
        refreshQuotedRate()
    }

    private func refreshQuotedRate() {
        if needsAccountRate, let account, rateText.isEmpty || editing == nil {
            if let quote = RateTable.quote(from: currency, to: account.currencyCode, table: table) {
                rateText = decimalString(quote)
            }
        }
        if needsTransferRate, let account, let counterAccount {
            if let quote = RateTable.quote(from: account.currencyCode, to: counterAccount.currencyCode, table: table) {
                rateText = decimalString(quote)
                syncReceivedFromRate()
            }
        }
    }

    private func syncReceivedFromRate() {
        guard needsTransferRate, let sent = postedTransferAmount(), let rate = Money.parse(rateText) else { return }
        receivedText = Money.format(Money.convert(sent, rate: rate))
    }

    private func postedTransferAmount() -> Decimal? {
        guard let account, let amount = Money.parse(amountText) else { return nil }
        if currency == account.currencyCode { return Money.round2(amount) }
        guard let rate = Money.parse(rateText) else { return nil }
        return Money.convert(amount, rate: rate)
    }

    private func save() {
        errorMessage = nil
        guard let account else {
            errorMessage = "Add an account first."
            return
        }
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = EntryWriterError.missingTitle.errorDescription
            return
        }
        guard let amount = Money.parse(amountText), amount > 0 else {
            errorMessage = EntryWriterError.invalidAmount.errorDescription
            return
        }

        var rate = Money.parse(rateText)
        if needsAccountRate && (rate == nil || rate == 0) {
            errorMessage = EntryWriterError.missingRate.errorDescription
            return
        }
        if needsTransferRate && (rate == nil || rate == 0) && Money.parse(receivedText) == nil {
            errorMessage = EntryWriterError.missingRate.errorDescription
            return
        }
        if !needsAccountRate && !needsTransferRate {
            rate = nil
        }

        let draft = EntryDraft(
            kind: kind,
            date: date,
            title: title,
            note: note,
            payee: payee,
            account: account,
            counterAccount: counterAccount,
            category: liveCategories.first(where: { $0.id == categoryID }),
            originalAmount: amount,
            originalCurrency: currency,
            fxRate: rate,
            counterAmountOverride: Money.parse(receivedText),
            includeFee: includeFee && (kind == .ownTransfer || kind == .paySomeone),
            feeAmount: Money.parse(feeText) ?? 0,
            isATM: isATM
        )

        do {
            if let editing {
                EntryWriter.delete(editing, context: context)
            }
            try EntryWriter.save(draft, context: context, table: table)
            if editing != nil {
                dismiss()
            } else {
                amountText = ""
                title = ""
                note = ""
                payee = ""
                errorMessage = nil
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func decimalString(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }
}
