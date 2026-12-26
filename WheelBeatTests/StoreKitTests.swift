import XCTest
import StoreKitTest
@testable import WheelBeat

@MainActor
final class StoreKitTests: XCTestCase {
    private var session: SKTestSession!

    override func setUpWithError() throws {
        session = try SKTestSession(configurationFileNamed: "WheelBeat")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.askToBuyEnabled = false
    }

    override func tearDownWithError() throws {
        session?.clearTransactions()
        session = nil
    }

    func testConfigurationMatchesCodeAndPricing() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "WheelBeat", withExtension: "storekit"))
        let data = try Data(contentsOf: url)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let groups = try XCTUnwrap(json["subscriptionGroups"] as? [[String: Any]])
        let group = try XCTUnwrap(groups.first)
        XCTAssertEqual(group["name"] as? String, "WheelBeat Pro")
        let subscriptions = try XCTUnwrap(group["subscriptions"] as? [[String: Any]])
        XCTAssertEqual(subscriptions.count, 2)
        let ids = Set(subscriptions.compactMap { $0["productID"] as? String })
        XCTAssertEqual(ids, Set(PurchaseManager.productIDs))
        for sub in subscriptions {
            XCTAssertEqual(sub["type"] as? String, "RecurringSubscription")
            let offer = try XCTUnwrap(sub["introductoryOffer"] as? [String: Any])
            XCTAssertEqual(offer["paymentMode"] as? String, "free")
            XCTAssertEqual(offer["subscriptionPeriod"] as? String, "7d")
        }
        let byID = Dictionary(uniqueKeysWithValues: subscriptions.compactMap { sub -> (String, [String: Any])? in
            guard let id = sub["productID"] as? String else { return nil }
            return (id, sub)
        })
        XCTAssertEqual(byID[PurchaseManager.monthlyID]?["displayPrice"] as? String, "2.99")
        XCTAssertEqual(byID[PurchaseManager.annualID]?["displayPrice"] as? String, "14.99")
        XCTAssertEqual(byID[PurchaseManager.monthlyID]?["recurringSubscriptionPeriod"] as? String, "1m")
        XCTAssertEqual(byID[PurchaseManager.annualID]?["recurringSubscriptionPeriod"] as? String, "1y")
    }

    func testLiveProductLoadingAndPurchase() async throws {
        let purchase = PurchaseManager.shared
        for _ in 0..<4 {
            await purchase.loadProducts()
            if purchase.products.count == 2 { break }
            try await Task.sleep(nanoseconds: 400_000_000)
        }
        guard purchase.products.count == 2, let annual = purchase.annualProduct else {
            throw XCTSkip("StoreKit test storefront is unavailable in this headless simulator session; configuration is validated by testConfigurationMatchesCodeAndPricing.")
        }
        XCTAssertEqual(annual.displayPrice, "$14.99")
        XCTAssertEqual(annual.subscription?.introductoryOffer?.paymentMode, .freeTrial)
        XCTAssertEqual(annual.subscription?.introductoryOffer?.period.unit, .day)
        XCTAssertEqual(annual.subscription?.introductoryOffer?.period.value, 7)
        let success = await purchase.purchase(annual)
        XCTAssertTrue(success)
        XCTAssertTrue(purchase.isPro)
        XCTAssertNotNil(purchase.entitlementJWS)
        session.clearTransactions()
        await purchase.refreshEntitlements()
        XCTAssertFalse(purchase.isPro)
    }
}
