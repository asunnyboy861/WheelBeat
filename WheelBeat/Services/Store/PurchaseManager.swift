import Foundation
import StoreKit
import Combine

@MainActor
final class PurchaseManager: ObservableObject {
    static let shared = PurchaseManager()

    static let monthlyID = "com.zzoutuo.WheelBeat.pro.monthly"
    static let annualID = "com.zzoutuo.WheelBeat.pro.annual"
    static let productIDs = [monthlyID, annualID]

    @Published private(set) var isPro = false
    @Published private(set) var entitlementJWS: String?
    @Published private(set) var products: [Product] = []
    @Published var isLoading = false
    @Published var loadError: String?
    @Published var purchaseInProgress = false
    @Published var statusMessage: String?

    private var updatesTask: Task<Void, Never>?
    private var started = false

    private init() {}

    func start() {
        guard !started else { return }
        started = true
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let tx) = result {
                    await tx.finish()
                    await self.refreshEntitlements()
                }
            }
        }
        Task {
            await refreshEntitlements()
            await loadProducts()
        }
    }

    func refreshEntitlements() async {
        var pro = false
        var jws: String?
        for id in Self.productIDs {
            guard let result = await Transaction.currentEntitlement(for: id) else { continue }
            if case .verified(let tx) = result {
                if tx.revocationDate != nil { continue }
                if let expiry = tx.expirationDate, expiry <= Date() { continue }
                pro = true
                jws = result.jwsRepresentation
                break
            }
        }
        if !pro {
            for await result in Transaction.currentEntitlements {
                guard case .verified(let tx) = result else { continue }
                guard Self.productIDs.contains(tx.productID) else { continue }
                guard tx.revocationDate == nil else { continue }
                if let expiry = tx.expirationDate, expiry <= Date() { continue }
                pro = true
                jws = result.jwsRepresentation
                break
            }
        }
        isPro = pro
        entitlementJWS = pro ? jws : nil
    }

    func loadProducts() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { lhs, rhs in
                if lhs.id == Self.monthlyID { return true }
                if rhs.id == Self.monthlyID { return false }
                return lhs.price < rhs.price
            }
            if products.isEmpty {
                loadError = String(localized: "Pro options are not available right now. Please try again later.")
            } else {
                loadError = nil
            }
        } catch {
            loadError = String(localized: "Could not load Pro options. Check your connection and try again.")
        }
    }

    var monthlyProduct: Product? { products.first { $0.id == Self.monthlyID } }
    var annualProduct: Product? { products.first { $0.id == Self.annualID } }

    func purchase(_ product: Product) async -> Bool {
        purchaseInProgress = true
        statusMessage = nil
        defer { purchaseInProgress = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let tx):
                    await tx.finish()
                    await refreshEntitlements()
                    if isPro {
                        statusMessage = String(localized: "Welcome to WheelBeat Pro.")
                        WBHaptics.success()
                        return true
                    } else {
                        statusMessage = String(localized: "Purchase completed, but Pro is not active yet. Tap Restore Purchases.")
                        return false
                    }
                case .unverified:
                    statusMessage = String(localized: "Purchase could not be verified. Please try Restore Purchases.")
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                statusMessage = String(localized: "Purchase is pending approval.")
                return false
            @unknown default:
                return false
            }
        } catch {
            statusMessage = String(localized: "Purchase failed. Please try again.")
            return false
        }
    }

    func restore() async {
        purchaseInProgress = true
        statusMessage = nil
        defer { purchaseInProgress = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if isPro {
                statusMessage = String(localized: "Purchases restored.")
                WBHaptics.success()
            } else {
                statusMessage = String(localized: "No active subscription was found.")
            }
        } catch {
            statusMessage = String(localized: "Restore failed. Please try again.")
        }
    }
}
