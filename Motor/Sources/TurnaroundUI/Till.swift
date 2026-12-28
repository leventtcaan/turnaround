import Observation
import StoreKit

/// The one thing for sale: the full version, once.
@Observable @MainActor
public final class Till {
    public static let productID = "dev.leventtcaan.turnaround.full"
    public enum Problem: Sendable { case offline, failed, pending, nothing }

    public private(set) var full: Bool
    public private(set) var price: String?
    public private(set) var busy = false
    public var problem: Problem?
    private var product: Product?
    private var watcher: Task<Void, Never>?

    public init(full: Bool = false) { self.full = full }

    #if DEBUG
    /// For the on-screen test: every shop is open and the App Store is never asked. Not in a release build.
    public private(set) var pinned = false
    public static func everythingOpen() -> Till { let t = Till(full: true); t.pinned = true; return t }
    /// The purchase page as a customer sees it. The simulator has no store account, so the price comes from the test (Turnaround.storekit).
    public static func closed(price: String) -> Till { let t = Till(); t.pinned = true; t.price = price; return t }
    #endif

    /// Call once at launch: hears about purchases made elsewhere, refunds, and approvals that arrive late.
    public func open() async {
        #if DEBUG
        if pinned { return }
        #endif
        if watcher == nil {
            watcher = Task { [weak self] in
                for await u in Transaction.updates {
                    if case let .verified(t) = u { await t.finish() }
                    await self?.refresh()
                }
            }
        }
        await refresh()
        await load()
    }

    public func load() async {
        #if DEBUG
        if pinned { return }
        #endif
        guard product == nil else { return }
        product = try? await Product.products(for: [Till.productID]).first
        price = product?.displayPrice
    }

    private func refresh() async {
        var owned = false
        for await e in Transaction.currentEntitlements {
            if case let .verified(t) = e, t.productID == Till.productID, t.revocationDate == nil { owned = true }
        }
        full = owned
    }

    public func buy() async {
        busy = true; problem = nil
        defer { busy = false }
        await load()
        guard let product else { problem = .offline; return }
        do {
            switch try await product.purchase() {
            case let .success(.verified(t)): await t.finish(); await refresh()
            case .success(.unverified): problem = .failed
            case .pending: problem = .pending
            case .userCancelled: break
            @unknown default: break
            }
        } catch { problem = .failed }
    }

    public func restore() async {
        busy = true; problem = nil
        defer { busy = false }
        do { try await AppStore.sync() } catch { if case StoreKitError.userCancelled = error { return }; problem = .failed; return }
        await refresh()
        if !full { problem = .nothing }
    }
}
