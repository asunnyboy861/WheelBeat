import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var purchase = PurchaseManager.shared
    @State private var selectedPlan: String = PurchaseManager.annualID

    private let features: [(String, String)] = [
        ("wand.and.stars", "AI Library Doctor: fix hundreds of messy tags in one go"),
        ("camera.viewfinder", "Scan a CD back cover to rebuild the tracklist"),
        ("repeat", "Unlimited saved A-B loops, Loop Trainer, and Live Activity"),
        ("key.fill", "Use the included AI, or bring your own key")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header
                    if purchase.isPro {
                        proActiveCard
                    } else {
                        featuresCard
                        plansSection
                        if let message = purchase.statusMessage {
                            Text(message)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.wbAmber)
                                .multilineTextAlignment(.center)
                        }
                        restoreAndDismiss
                        legalSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 18)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("WheelBeat Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                if purchase.products.isEmpty && !purchase.isLoading {
                    await purchase.loadProducts()
                }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(Color.wbAmber.opacity(0.15)).frame(width: 64, height: 64)
                Image(systemName: "opticaldisc.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.wbAmber)
            }
            Text("Keep the player free. Add AI when you need it.")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
            Text("Free forever: playback, 12 skins, A-B Loop, EQ, widgets. No ads. No account.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 2)
    }

    private var proActiveCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 46))
                .foregroundStyle(Color.wbSuccess)
            Text("You're on WheelBeat Pro")
                .font(.headline)
            Text("Cloud AI, CD cover scanning, and unlimited loops are unlocked.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Link("Manage Subscription", destination: WBConstants.manageSubscriptionsURL)
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 16) {
                Link("Privacy Policy", destination: WBConstants.privacyURL)
                Link("Terms of Use", destination: WBConstants.termsURL)
            }
            .font(.caption2)
            .foregroundStyle(Color.wbAmber)
            Button("Done") { dismiss() }
                .buttonStyle(WBPrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .wbCard()
    }

    private var featuresCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("WheelBeat Pro")
                .font(.subheadline.weight(.bold))
            ForEach(features, id: \.1) { icon, text in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: icon)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.wbAmber)
                        .frame(width: 20)
                    Text(LocalizedStringKey(text))
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wbCard(padding: 14)
    }

    private var plansSection: some View {
        VStack(spacing: 10) {
            if let annual = purchase.annualProduct {
                planCard(
                    product: annual,
                    title: "Annual",
                    highlight: "Best value — $1.25/mo",
                    subtitle: String(localized: "7 days free, then \(annual.displayPrice)/year"),
                    selected: selectedPlan == PurchaseManager.annualID
                )
            } else {
                fallbackPlanCard(
                    id: PurchaseManager.annualID,
                    title: "Annual",
                    highlight: "Best value — $1.25/mo",
                    subtitle: String(localized: "7 days free, then $14.99/year")
                )
            }
            if let monthly = purchase.monthlyProduct {
                planCard(
                    product: monthly,
                    title: "Monthly",
                    highlight: nil,
                    subtitle: String(localized: "7 days free, then \(monthly.displayPrice)/month"),
                    selected: selectedPlan == PurchaseManager.monthlyID
                )
            } else {
                fallbackPlanCard(
                    id: PurchaseManager.monthlyID,
                    title: "Monthly",
                    highlight: nil,
                    subtitle: String(localized: "7 days free, then $2.99/month")
                )
            }
            if let error = purchase.loadError {
                VStack(spacing: 8) {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try Again") {
                        Task { await purchase.loadProducts() }
                    }
                    .font(.caption.weight(.bold))
                }
            }
            Button {
                startPurchase()
            } label: {
                HStack(spacing: 8) {
                    if purchase.purchaseInProgress { ProgressView().tint(.white) }
                    Text(purchase.purchaseInProgress ? "Processing..." : "Start 7-Day Free Trial")
                }
            }
            .buttonStyle(WBPrimaryButtonStyle())
            .disabled(purchase.purchaseInProgress)
        }
    }

    private func planCard(product: Product, title: String, highlight: String?, subtitle: String, selected: Bool) -> some View {
        Button {
            selectedPlan = product.id
            WBHaptics.selection()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.wbAmber : Color.secondary)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(LocalizedStringKey(title))
                            .font(.subheadline.weight(.bold))
                        if let highlight {
                            Text(LocalizedStringKey(highlight))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.wbAmber, in: Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Auto-renewable subscription · cancel anytime")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wbAmber.opacity(selected ? 0.1 : 0)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(selected ? Color.wbAmber : Color(.separator).opacity(0.5), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) plan, \(subtitle)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func fallbackPlanCard(id: String, title: String, highlight: String?, subtitle: String) -> some View {
        Button {
            selectedPlan = id
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selectedPlan == id ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selectedPlan == id ? Color.wbAmber : Color.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(LocalizedStringKey(title))
                            .font(.subheadline.weight(.bold))
                        if let highlight {
                            Text(LocalizedStringKey(highlight))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.wbAmber, in: Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wbAmber.opacity(selectedPlan == id ? 0.1 : 0)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(selectedPlan == id ? Color.wbAmber : Color(.separator).opacity(0.5), lineWidth: selectedPlan == id ? 2 : 1))
        }
        .buttonStyle(.plain)
        .opacity(0.85)
    }

    private var restoreAndDismiss: some View {
        HStack(spacing: 22) {
            Button {
                Task { await purchase.restore() }
            } label: {
                Text("Restore Purchases")
                    .font(.footnote.weight(.semibold))
            }
            .disabled(purchase.purchaseInProgress)
            Button("Not now") {
                dismiss()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityLabel("Not now")
        }
    }

    private var legalSection: some View {
        VStack(spacing: 8) {
            Text("Payment charged to your Apple Account after the 7-day free trial. Subscription automatically renews unless canceled at least 24 hours before the end of the current period. Cancel anytime in Settings > Apple Account > Subscriptions.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 16) {
                Link("Privacy Policy", destination: WBConstants.privacyURL)
                Link("Terms of Use", destination: WBConstants.termsURL)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.wbAmber)
        }
        .padding(.top, 4)
    }

    private func startPurchase() {
        let product: Product?
        if selectedPlan == PurchaseManager.annualID {
            product = purchase.annualProduct ?? purchase.monthlyProduct
        } else {
            product = purchase.monthlyProduct ?? purchase.annualProduct
        }
        guard let product else {
            purchase.statusMessage = String(localized: "Pro options are not available right now. Please try again later.")
            return
        }
        Task {
            let success = await purchase.purchase(product)
            if success {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    dismiss()
                }
            }
        }
    }
}
