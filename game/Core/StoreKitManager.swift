import Foundation
import StoreKit
import SwiftUI
import UIKit

enum ProProductID: String, CaseIterable, Identifiable {
    case weekly   = "com.craosn.partyclub.pro.weekly"
    case yearly   = "com.craosn.partyclub.pro.yearly"
    case lifetime = "com.craosn.partyclub.pro.lifetime"

    var id: String { rawValue }

    var displayOrder: Int {
        switch self {
        case .yearly:   return 0
        case .weekly:   return 1
        case .lifetime: return 2
        }
    }

    var isSubscription: Bool {
        self != .lifetime
    }

    func fallbackTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .weekly:   return L10n.t("Weekly Pass", "周卡会员", lang: lang)
        case .yearly:   return L10n.t("Annual Pro", "年度会员", lang: lang)
        case .lifetime: return L10n.t("Lifetime Unlock", "终身买断", lang: lang)
        }
    }

    func periodLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .weekly:   return L10n.t("/ week", "/ 周", lang: lang)
        case .yearly:   return L10n.t("/ year", "/ 年", lang: lang)
        case .lifetime: return L10n.t("One-time", "一次买断", lang: lang)
        }
    }

    func subtitle(_ lang: AppLanguage) -> String {
        switch self {
        case .weekly:
            return L10n.t("Renews weekly", "按周自动续订", lang: lang)
        case .yearly:
            return L10n.t("Renews yearly", "按年自动续订", lang: lang)
        case .lifetime:
            return L10n.t("No recurring charge", "一次付款，无需续订", lang: lang)
        }
    }

    func activePlanName(_ lang: AppLanguage) -> String {
        switch self {
        case .weekly:   return L10n.t("Weekly Pro Active", "周卡专业版生效中", lang: lang)
        case .yearly:   return L10n.t("Annual Pro Active", "年度专业版生效中", lang: lang)
        case .lifetime: return L10n.t("Lifetime Pro Unlocked", "终身专业版已永久解锁", lang: lang)
        }
    }
}

enum LegalConfig {
    /// Apple's Standard EULA — accepted out-of-the-box by App Store Review for subscriptions.
    static let appleStandardEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let appleSubscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!
    static let siteRoot = URL(string: "https://tablepop-support-rto2ewqw.edgeone.dev/")
    static func webURL(_ document: LegalDocumentType, _ language: AppLanguage) -> URL? {
        let prefix = language.usesChineseArtwork ? "zh-" : ""
        return siteRoot?.appendingPathComponent(prefix + document.rawValue + ".html")
    }
    /// Official TablePop support & legal contact email.
    static let supportEmail = "carsonstudio.apps@gmail.com"
}

@MainActor
final class StoreKitManager: ObservableObject {
    @Published private(set) var productsByID: [String: Product] = [:]
    @Published private(set) var purchasedProductIDs: Set<String> = []
    @Published private(set) var isLoadingProducts: Bool = false
    @Published private(set) var isPurchasing: Bool = false
    @Published private(set) var isRestoring: Bool = false
    @Published private(set) var isManagingSubscriptions: Bool = false
    @Published var errorMessage: String?
    @Published var statusMessage: String?

    private var updatesTask: Task<Void, Never>?
    @Published private var eligibleTrialProductIDs: Set<String> = []

    var orderedProducts: [Product] {
        ProProductID.allCases
            .sorted { $0.displayOrder < $1.displayOrder }
            .compactMap { productsByID[$0.rawValue] }
    }

    var hasActivePro: Bool {
        !purchasedProductIDs.isEmpty
    }

    var activePlan: ProProductID? {
        if purchasedProductIDs.contains(ProProductID.lifetime.rawValue) { return .lifetime }
        if purchasedProductIDs.contains(ProProductID.yearly.rawValue) { return .yearly }
        if purchasedProductIDs.contains(ProProductID.weekly.rawValue) { return .weekly }
        return nil
    }

    var hasActiveSubscription: Bool {
        purchasedProductIDs.contains(ProProductID.weekly.rawValue)
            || purchasedProductIDs.contains(ProProductID.yearly.rawValue)
    }

    init() {}

    deinit {
        updatesTask?.cancel()
    }

    func bootstrap() async {
        if updatesTask == nil {
            updatesTask = listenForTransactionUpdates()
        }
        await refreshEntitlements()
        await loadProducts()
    }

    func product(for id: ProProductID) -> Product? {
        productsByID[id.rawValue]
    }

    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let ids = ProProductID.allCases.map(\.rawValue)
            let fetched = try await Product.products(for: ids)
            eligibleTrialProductIDs = []
            var map: [String: Product] = [:]
            for item in fetched {
                map[item.id] = item
            }
            productsByID = map
            errorMessage = nil
            await refreshTrialEligibility()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    func purchase(plan: ProProductID, lang: AppLanguage) async -> Bool {
        guard !isPurchasing && !isRestoring else { return false }
        isPurchasing = true
        defer { isPurchasing = false }
        errorMessage = nil
        statusMessage = nil

        if productsByID[plan.rawValue] == nil {
            await loadProducts()
        }
        guard let product = productsByID[plan.rawValue] else {
            errorMessage = L10n.t(
                "Unable to connect to the App Store right now. Please check your network and try again.",
                "暂时无法连接到 App Store，请检查网络后重试。",
                lang: lang
            )
            return false
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try verify(verification)
                await transaction.finish()
                await refreshEntitlements()
                guard hasActivePro else {
                    statusMessage = L10n.t(
                        "Your purchase is verified. Waiting for App Store access to update.",
                        "购买已通过验证，正在等待 App Store 同步访问权限。",
                        lang: lang
                    )
                    return false
                }
                SoundHapticsManager.shared.success()
                statusMessage = L10n.t("Welcome to TablePop Pro!", "已成功解锁 TablePop 专业版！", lang: lang)
                return true

            case .userCancelled:
                return false

            case .pending:
                statusMessage = L10n.t(
                    "Your purchase is pending approval and will unlock automatically once approved.",
                    "购买正在等待审批，通过后将自动解锁专业版。",
                    lang: lang
                )
                return false

            @unknown default:
                return false
            }
        } catch {
            errorMessage = L10n.t(
                "Purchase could not be completed: \(error.localizedDescription)",
                "购买未能完成：\(error.localizedDescription)",
                lang: lang
            )
            return false
        }
    }

    @discardableResult
    func restorePurchases(lang: AppLanguage) async -> Bool {
        guard !isPurchasing && !isRestoring else { return false }
        errorMessage = nil
        statusMessage = nil
        isRestoring = true
        defer { isRestoring = false }

        do {
            try await StoreKit.AppStore.sync()
            await refreshEntitlements()
            if hasActivePro {
                SoundHapticsManager.shared.success()
                statusMessage = L10n.t("Purchases restored!", "已成功恢复购买记录！", lang: lang)
                return true
            } else {
                statusMessage = L10n.t(
                    "No active TablePop Pro purchase was found on this Apple Account.",
                    "当前 Apple 账号下未找到生效中的专业版购买记录。",
                    lang: lang
                )
                return false
            }
        } catch {
            errorMessage = L10n.t(
                "Could not restore purchases: \(error.localizedDescription)",
                "恢复购买失败：\(error.localizedDescription)",
                lang: lang
            )
            return false
        }
    }

    func showManageSubscriptions(lang: AppLanguage) async {
        guard !isManagingSubscriptions else { return }
        isManagingSubscriptions = true
        defer { isManagingSubscriptions = false }
        errorMessage = nil
        statusMessage = nil

        if !(await UIApplication.shared.open(LegalConfig.appleSubscriptions)) {
            errorMessage = L10n.t(
                "Unable to open subscription settings right now.",
                "暂时无法打开系统订阅管理页面。",
                lang: lang
            )
        }
    }

    func refreshEntitlements() async {
        var validIDs: Set<String> = []

        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement else { continue }
            guard ProProductID(rawValue: transaction.productID) != nil else { continue }
            guard transaction.revocationDate == nil, !transaction.isUpgraded else { continue }
            validIDs.insert(transaction.productID)
        }

        if purchasedProductIDs != validIDs {
            eligibleTrialProductIDs = []
            purchasedProductIDs = validIDs
            await refreshTrialEligibility()
        }
    }

    /// Calculates percentage saved by annual plan vs 52 weeks of weekly plan.
    func yearlySavingsPercent() -> Int? {
        guard let weekly = productsByID[ProProductID.weekly.rawValue],
              let yearly = productsByID[ProProductID.yearly.rawValue] else {
            return nil
        }
        let weeklyAnnualized = NSDecimalNumber(decimal: weekly.price).doubleValue * 52.0
        let yearlyPrice = NSDecimalNumber(decimal: yearly.price).doubleValue
        guard weeklyAnnualized > 0, yearlyPrice < weeklyAnnualized else { return nil }
        return Int(((1.0 - yearlyPrice / weeklyAnnualized) * 100.0).rounded())
    }

    /// Formats the annual plan's equivalent weekly price using StoreKit's native currency style.
    func yearlyPerWeekDisplay(lang: AppLanguage) -> String? {
        guard let yearly = productsByID[ProProductID.yearly.rawValue] else { return nil }
        let weeklyDecimal = yearly.price / Decimal(52)
        let formatted = weeklyDecimal.formatted(yearly.priceFormatStyle)
        return L10n.t("\(formatted)/wk", "\(formatted)/周", lang: lang)
    }

    /// Formats a zero charge ("$0.00" / "¥0.00") using the StoreKit product's locale currency.
    func zeroPriceDisplay(for plan: ProProductID) -> String {
        guard let product = productsByID[plan.rawValue] else { return "$0.00" }
        return Decimal.zero.formatted(product.priceFormatStyle)
    }

    func introOfferBadge(for plan: ProProductID, lang: AppLanguage) -> String? {
        guard eligibleTrialProductIDs.contains(plan.rawValue),
              let product = productsByID[plan.rawValue],
              let intro = product.subscription?.introductoryOffer,
              intro.paymentMode == .freeTrial else {
            return nil
        }
        let value = intro.period.value * intro.periodCount
        switch intro.period.unit {
        case .day:
            return L10n.t("\(value)-Day Free Trial", "\(value) 天免费试用", lang: lang)
        case .week:
            return L10n.t("\(value)-Week Free Trial", "\(value) 周免费试用", lang: lang)
        case .month:
            return L10n.t("\(value)-Month Free Trial", "\(value) 个月免费试用", lang: lang)
        case .year:
            return L10n.t("\(value)-Year Free Trial", "\(value) 年免费试用", lang: lang)
        @unknown default:
            return L10n.t("Free Trial", "免费试用", lang: lang)
        }
    }

    // MARK: - Private Helpers

    private func refreshTrialEligibility() async {
        var eligible: Set<String> = []
        for product in productsByID.values {
            guard let subscription = product.subscription,
                  subscription.introductoryOffer?.paymentMode == .freeTrial else { continue }
            if await subscription.isEligibleForIntroOffer {
                eligible.insert(product.id)
            }
        }
        eligibleTrialProductIDs = eligible
    }

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task.detached(priority: .background) { [weak self] in
            for await update in Transaction.updates {
                guard let self else { break }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
    }

    private func verify<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }
}
