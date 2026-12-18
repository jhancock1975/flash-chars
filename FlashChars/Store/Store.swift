import Foundation
import Observation
import StoreKit

@MainActor @Observable
final class Store {
    static let trialID = "flashchars.trial.3day"
    static let unlockID = "flashchars.unlock"

    enum ProductsState { case loading, ready, failed(String) }

    /// nil until the purchases have been read once, so the paywall never flashes at launch.
    private(set) var entitlement: Entitlement?
    private(set) var productsState = ProductsState.loading
    private(set) var trial: Product?
    private(set) var unlock: Product?
    private(set) var now: Date
    private(set) var isWorking = false
    /// A result or error to show the user.
    private(set) var message: String?

    #if DEBUG
    /// What StoreKit returned, for UI tests to report when a device behaves differently.
    private(set) var debugLog: [String] = []
    #endif
    private func note(_ line: String) {
        #if DEBUG
        debugLog.append(line)
        #endif
    }

    private let clock: @Sendable () -> Date
    private var forced: Entitlement?

    init(clock: @escaping @Sendable () -> Date = { Date() }) {
        self.clock = clock
        self.now = clock()
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "uiTestEntitlement") {
            let end = clock().addingTimeInterval(2 * 24 * 3600)
            switch name {
            case "unlocked": forced = .unlocked
            case "trial": forced = .trial(endsAt: end)
            case "expired": forced = .expired
            case "notStarted": forced = .notStarted
            default: break
            }
        }
        #endif
        if let forced { entitlement = forced }
        start()
    }

    private func start() {
        Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self.refresh()
            }
        }
        Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(60))
                guard let self else { return }
                await self.refresh()
            }
        }
        Task {
            await refresh()
            await loadProducts()
        }
    }

    var displayPrice: String? { unlock?.displayPrice }

    func loadProducts() async {
        productsState = .loading
        do {
            let products = try await Product.products(for: [Self.trialID, Self.unlockID])
            trial = products.first { $0.id == Self.trialID }
            unlock = products.first { $0.id == Self.unlockID }
            productsState = unlock == nil
                ? .failed("The store did not return Flash Chars. Check your connection and try again.")
                : .ready
        } catch {
            productsState = .failed("Could not reach the App Store. Check your connection and try again.")
        }
    }

    /// Re-reads the purchases and the clock. Called at launch, when the app becomes active, and each minute.
    func refresh() async {
        now = clock()
        if let forced {
            entitlement = forced
            return
        }
        var unlocked = false
        var trialStart: Date?
        // Each product's latest transaction, not Transaction.currentEntitlements: on a device
        // under a StoreKit test session that list stayed empty right after a successful purchase.
        for id in [Self.unlockID, Self.trialID] {
            guard let result = await Transaction.latest(for: id) else { continue }
            switch result {
            case .verified(let t): note("latest verified \(t.productID) \(t.purchaseDate)")
            case .unverified(let t, let error): note("latest UNVERIFIED \(t.productID): \(error)")
            }
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            if id == Self.unlockID { unlocked = true } else { trialStart = transaction.originalPurchaseDate }
        }
        entitlement = Entitlement.evaluate(unlocked: unlocked, trialPurchasedAt: trialStart, now: now)
        note("refresh -> \(String(describing: entitlement)) at \(now)")
    }

    func startTrial() async {
        guard let trial else { return }
        await buy(trial)
    }

    func buyUnlock() async {
        guard let unlock else { return }
        await buy(unlock)
    }

    func restore() async {
        isWorking = true
        defer { isWorking = false }
        message = nil
        do {
            try await AppStore.sync()
        } catch {
            message = "Could not restore purchases: \(error.localizedDescription)"
            return
        }
        await refresh()
        if entitlement == .expired || entitlement == .notStarted {
            message = "No purchase to restore on this Apple Account."
        }
    }

    private func buy(_ product: Product) async {
        isWorking = true
        defer { isWorking = false }
        message = nil
        do {
            let result = try await product.purchase()
            note("purchase \(product.id) -> \(result)")
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    await refresh()
                case .unverified:
                    message = "The App Store could not verify that purchase."
                }
            case .pending:
                message = "The purchase is waiting for approval. It will unlock when it is approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "The purchase failed: \(error.localizedDescription)"
        }
    }
}
