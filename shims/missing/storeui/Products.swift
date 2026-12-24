// ProductView and StoreView: a row or a list of things to buy, with a price button (module _StoreKit_SwiftUI).
import StoreKit
import SwiftUI
import UIKit

public enum ProductIconPhase { case success(Image), failure(any Error), unavailable, loading }
extension ProductIconPhase {
    public var promotionalIcon: Image? { if case .success(let image) = self { return image }; return nil }
    public var error: (any Error)? { if case .failure(let error) = self { return error }; return nil }
}

public struct ProductViewStyleConfiguration {
    public struct Icon: View, Sendable {
        nonisolated(unsafe) let view: AnyView
        public var body: some View { view }
    }
    public let state: Product.TaskState
    public let icon: Icon
    public let hasCurrentEntitlement: Bool
    public let descriptionVisibility: Visibility
    let buy: () -> Void
    public var product: Product? { state.product }
    public func purchase() { buy() }
}
@MainActor @preconcurrency public protocol ProductViewStyle {
    typealias Configuration = ProductViewStyleConfiguration
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

struct PriceButton: View {
    let configuration: ProductViewStyleConfiguration
    var body: some View {
        if configuration.hasCurrentEntitlement, configuration.product?.type != .consumable {
            Image(systemName: "checkmark").foregroundColor(.secondary).accessibilityLabel("Purchased")
        } else {
            Button { configuration.purchase() } label: {
                Text(configuration.product?.priceText ?? "$0.00").font(.subheadline.bold()).lineLimit(1).fixedSize().padding(.horizontal, 4)
            }.buttonStyle(.bordered).buttonBorderShape(.capsule).disabled(configuration.product == nil)
        }
    }
}
private struct Words: View {
    let configuration: ProductViewStyleConfiguration, title: Font, alignment: HorizontalAlignment
    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(configuration.product?.displayName ?? "Product name").font(title)
            if configuration.descriptionVisibility != .hidden { Text(configuration.product?.description ?? "What it does").font(.subheadline).foregroundColor(.secondary) }
        }.redacted(reason: configuration.product == nil ? .placeholder : [])
    }
}
struct Unavailable: View {
    let state: Product.TaskState
    var body: some View {
        Text(title).font(.subheadline).foregroundColor(.secondary).frame(maxWidth: .infinity)
    }
    private var title: String { if case .failure = state { return "The store could not be reached" }; return "Not available" }
}
private extension Product.TaskState { var isMissing: Bool { switch self { case .unavailable, .failure: return true; default: return false } } }

public struct RegularProductViewStyle: ProductViewStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        if configuration.state.isMissing { Unavailable(state: configuration.state) } else {
            HStack(spacing: 14) {
                configuration.icon.frame(maxWidth: 72, maxHeight: 72)
                VStack(alignment: .leading, spacing: 8) { Words(configuration: configuration, title: .headline, alignment: .leading); PriceButton(configuration: configuration) }
                Spacer(minLength: 0)
            }.padding(.vertical, 6)
        }
    }
}
public struct CompactProductViewStyle: ProductViewStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        if configuration.state.isMissing { Unavailable(state: configuration.state) } else {
            HStack(spacing: 12) {
                configuration.icon.frame(maxWidth: 44, maxHeight: 44)
                Words(configuration: configuration, title: .headline, alignment: .leading)
                Spacer(minLength: 8)
                PriceButton(configuration: configuration)
            }.padding(.vertical, 4)
        }
    }
}
public struct LargeProductViewStyle: ProductViewStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        if configuration.state.isMissing { Unavailable(state: configuration.state) } else {
            VStack(spacing: 14) {
                configuration.icon.frame(maxWidth: .infinity, maxHeight: 200)
                Words(configuration: configuration, title: .title2.bold(), alignment: .center).multilineTextAlignment(.center)
                PriceButton(configuration: configuration).controlSize(.large)
            }.padding()
        }
    }
}
public struct AutomaticProductViewStyle: ProductViewStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { RegularProductViewStyle().makeBody(configuration: configuration) }
}
extension ProductViewStyle where Self == AutomaticProductViewStyle { public static var automatic: AutomaticProductViewStyle { AutomaticProductViewStyle() } }
extension ProductViewStyle where Self == RegularProductViewStyle { public static var regular: RegularProductViewStyle { RegularProductViewStyle() } }
extension ProductViewStyle where Self == CompactProductViewStyle { public static var compact: CompactProductViewStyle { CompactProductViewStyle() } }
extension ProductViewStyle where Self == LargeProductViewStyle { public static var large: LargeProductViewStyle { LargeProductViewStyle() } }

private struct ProductStyleKey: EnvironmentKey { static let defaultValue: any ProductViewStyle = AutomaticProductViewStyle() }
private struct DescriptionKey: EnvironmentKey { static let defaultValue = Visibility.automatic }
extension EnvironmentValues {
    var productStyle: any ProductViewStyle { get { self[ProductStyleKey.self] } set { self[ProductStyleKey.self] = newValue } }
    var productDescription: Visibility { get { self[DescriptionKey.self] } set { self[DescriptionKey.self] = newValue } }
}
extension View {
    nonisolated public func productViewStyle(_ style: some ProductViewStyle) -> some View { environment(\.productStyle, style) }
    @usableFromInline nonisolated func _productDescription(_ visibility: Visibility) -> some View { environment(\.productDescription, visibility) }
    @usableFromInline nonisolated func _productDescriptionHidden(_ hidden: Bool = true) -> some View { environment(\.productDescription, hidden ? .hidden : .automatic) }
    nonisolated public func productIconBorder() -> some View { clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(.quaternary)) }
}

public struct AutomaticProductPlaceholderIcon: View, Sendable {
    public var body: some View { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quaternary).aspectRatio(1, contentMode: .fit) }
}

public struct ProductView<Icon: View, PlaceholderIcon: View>: View, Sendable {
    private enum Source { case id(Product.ID), product(Product), configuration(ProductViewStyleConfiguration) }
    nonisolated(unsafe) private let source: Source
    nonisolated(unsafe) private let icon: (ProductIconPhase) -> Icon
    nonisolated(unsafe) private let placeholder: PlaceholderIcon?
    @Kept private var state = Product.TaskState.loading
    @Kept private var owned = false
    @Environment(\.purchasing) private var purchasing
    @Environment(\.productStyle) private var style
    @Environment(\.productDescription) private var descriptionVisibility

    // Apple's servers have no pictures of products for iOS 16, so what the app gives is what shows.
    nonisolated public init(id productID: Product.ID, @ViewBuilder icon: @escaping (ProductIconPhase) -> Icon, @ViewBuilder placeholderIcon: () -> PlaceholderIcon) {
        source = .id(productID); self.icon = icon; placeholder = placeholderIcon()
    }
    nonisolated public init(id productID: Product.ID, prefersPromotionalIcon: Bool = false, @ViewBuilder icon: () -> Icon, @ViewBuilder placeholderIcon: () -> PlaceholderIcon) {
        let made = icon()
        source = .id(productID); self.icon = { _ in made }; placeholder = placeholderIcon()
    }
    nonisolated public init(id productID: Product.ID, prefersPromotionalIcon: Bool = false, @ViewBuilder icon: () -> Icon) where PlaceholderIcon == AutomaticProductPlaceholderIcon {
        let made = icon()
        source = .id(productID); self.icon = { _ in made }; placeholder = AutomaticProductPlaceholderIcon()
    }
    nonisolated public init(id productID: Product.ID, prefersPromotionalIcon: Bool = false) where Icon == EmptyView, PlaceholderIcon == EmptyView {
        source = .id(productID); icon = { _ in EmptyView() }; placeholder = nil
    }
    nonisolated public init(_ product: Product, @ViewBuilder icon: @escaping (ProductIconPhase) -> Icon) where PlaceholderIcon == EmptyView {
        source = .product(product); self.icon = icon; placeholder = nil
    }
    nonisolated public init(_ product: Product, prefersPromotionalIcon: Bool = false, @ViewBuilder icon: () -> Icon) where PlaceholderIcon == EmptyView {
        let made = icon()
        source = .product(product); self.icon = { _ in made }; placeholder = nil
    }
    nonisolated public init(_ product: Product, prefersPromotionalIcon: Bool = true) where Icon == EmptyView, PlaceholderIcon == EmptyView {
        source = .product(product); icon = { _ in EmptyView() }; placeholder = nil
    }
    nonisolated public init(_ configuration: ProductViewStyleConfiguration) where Icon == ProductViewStyleConfiguration.Icon, PlaceholderIcon == ProductViewStyleConfiguration.Icon {
        source = .configuration(configuration); icon = { _ in configuration.icon }; placeholder = nil
    }

    private var current: ProductViewStyleConfiguration {
        if case .configuration(let given) = source { return given }
        var now = state
        if case .product(let product) = source { now = .success(product) }
        let picture: AnyView
        if case .success = now { picture = AnyView(icon(.unavailable)) } else { picture = placeholder.map { AnyView($0) } ?? AnyView(icon(.loading)) }
        return ProductViewStyleConfiguration(state: now, icon: .init(view: picture), hasCurrentEntitlement: owned, descriptionVisibility: descriptionVisibility) {
            if let product = now.product { Task { @MainActor in await purchasing.buy(product) } }
        }
    }
    private var id: Product.ID? {
        switch source { case .id(let id): return id; case .product(let product): return product.id; case .configuration: return nil }
    }
    @ViewBuilder public var body: some View {
        let drawn = AnyView(draw(style, current))
        if let id {
            drawn.currentEntitlementTask(for: id) { state in owned = state.transaction?.unsafePayloadValue != nil }
                .modifier(LoadIfNeeded(id: { if case .id(let id) = source { return id }; return nil }(), state: $state))
        } else { drawn }
    }
}
@MainActor private func draw<S: ProductViewStyle>(_ style: S, _ configuration: ProductViewStyleConfiguration) -> any View { style.makeBody(configuration: configuration) }
private struct LoadIfNeeded: ViewModifier {
    let id: Product.ID?
    @Binding var state: Product.TaskState
    func body(content: Content) -> some View { if let id { content.storeProductTask(for: id) { state = $0 } } else { content } }
}

public struct StoreView<Icon: View, PlaceholderIcon: View>: View, Sendable {
    nonisolated(unsafe) private let ids: [Product.ID]
    nonisolated(unsafe) private let given: [Product]?
    nonisolated(unsafe) private let icon: (Product, ProductIconPhase) -> Icon
    nonisolated(unsafe) private let placeholder: PlaceholderIcon?
    @Kept private var state = Product.CollectionTaskState.loading
    @Environment(\.storeButtons) private var buttons

    nonisolated public init(ids productIDs: some Collection<Product.ID>, @ViewBuilder icon: @escaping (Product, ProductIconPhase) -> Icon, @ViewBuilder placeholderIcon: () -> PlaceholderIcon) {
        ids = Array(productIDs); given = nil; self.icon = icon; placeholder = placeholderIcon()
    }
    nonisolated public init(ids productIDs: some Collection<Product.ID>, prefersPromotionalIcon: Bool = false, @ViewBuilder icon: @escaping (Product) -> Icon, @ViewBuilder placeholderIcon: () -> PlaceholderIcon) {
        ids = Array(productIDs); given = nil; self.icon = { product, _ in icon(product) }; placeholder = placeholderIcon()
    }
    nonisolated public init(ids productIDs: some Collection<Product.ID>, prefersPromotionalIcon: Bool = false, @ViewBuilder icon: @escaping (Product) -> Icon) where PlaceholderIcon == AutomaticProductPlaceholderIcon {
        ids = Array(productIDs); given = nil; self.icon = { product, _ in icon(product) }; placeholder = AutomaticProductPlaceholderIcon()
    }
    nonisolated public init(products: some Collection<Product>, @ViewBuilder icon: @escaping (Product, ProductIconPhase) -> Icon) where PlaceholderIcon == EmptyView {
        ids = products.map(\.id); given = Array(products); self.icon = icon; placeholder = nil
    }
    nonisolated public init(products: some Collection<Product>, prefersPromotionalIcon: Bool = false, @ViewBuilder icon: @escaping (Product) -> Icon) where PlaceholderIcon == EmptyView {
        ids = products.map(\.id); given = Array(products); self.icon = { product, _ in icon(product) }; placeholder = nil
    }
    nonisolated public init(ids productIDs: some Collection<Product.ID>, prefersPromotionalIcon: Bool = false) where Icon == EmptyView, PlaceholderIcon == EmptyView {
        ids = Array(productIDs); given = nil; icon = { _, _ in EmptyView() }; placeholder = nil
    }
    nonisolated public init(products: some Collection<Product>, prefersPromotionalIcon: Bool = false) where Icon == EmptyView, PlaceholderIcon == EmptyView {
        ids = products.map(\.id); given = Array(products); icon = { _, _ in EmptyView() }; placeholder = nil
    }

    public var body: some View {
        let shown = given.map { Product.CollectionTaskState.success($0, unavailable: []) } ?? state
        ScrollView {
            VStack(spacing: 0) {
                switch shown {
                case .loading: ProgressView().padding(60)
                case .failure(let error): StoreProblem(error: error)
                case .success(let products, _):
                    if products.isEmpty { StoreProblem(error: nil) }
                    ForEach(products) { product in
                        ProductView(product) { phase in icon(product, phase) }.padding(.horizontal)
                        Divider().padding(.leading)
                    }
                }
                StoreButtons(defaults: [.cancellation]).padding()
            }
        }.modifier(Reload(ids: given == nil ? ids : nil, state: $state))
    }
}
private struct Reload: ViewModifier {
    let ids: [Product.ID]?
    @Binding var state: Product.CollectionTaskState
    func body(content: Content) -> some View { if let ids { content.storeProductsTask(for: ids) { state = $0 } } else { content } }
}
struct StoreProblem: View {
    let error: (any Error)?
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "cart").font(.largeTitle).foregroundColor(.secondary)
            Text(error == nil ? "Store Unavailable" : "Cannot Connect").font(.title3.bold())
            Text(error?.localizedDescription ?? "No in-app purchases are available in the current storefront.").font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }.padding(40)
    }
}

// MARK: Buttons around a store

public struct StoreButtonKind: Hashable {
    enum Kind { case restorePurchases, cancellation, redeemCode, signIn, policies }
    let kind: Kind
    public static var restorePurchases: StoreButtonKind { .init(kind: .restorePurchases) }
    public static var cancellation: StoreButtonKind { .init(kind: .cancellation) }
    public static var redeemCode: StoreButtonKind { .init(kind: .redeemCode) }
    public static var signIn: StoreButtonKind { .init(kind: .signIn) }
    public static var policies: StoreButtonKind { .init(kind: .policies) }
}
private struct ButtonsKey: EnvironmentKey { static let defaultValue: [StoreButtonKind: Visibility] = [:] }
private struct SignInKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
extension EnvironmentValues {
    var storeButtons: [StoreButtonKind: Visibility] { get { self[ButtonsKey.self] } set { self[ButtonsKey.self] = newValue } }
    var signInAction: (() -> Void)? { get { self[SignInKey.self] } set { self[SignInKey.self] = newValue } }
}
extension View {
    nonisolated public func storeButton(_ visibility: Visibility, for buttonKinds: StoreButtonKind...) -> some View {
        transformEnvironment(\.storeButtons) { for kind in buttonKinds { $0[kind] = visibility } }
    }
    nonisolated public func subscriptionStoreSignInAction(_ action: (() -> Void)?) -> some View { environment(\.signInAction, action) }
}
struct StoreButtons: View {
    let defaults: Set<StoreButtonKind>
    @Environment(\.storeButtons) private var chosen
    @Environment(\.signInAction) private var signIn
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss
    @Kept private var restoring = false
    private func shows(_ kind: StoreButtonKind) -> Bool {
        switch chosen[kind] ?? .automatic { case .visible: return true; case .hidden: return false; default: return defaults.contains(kind) }
    }
    var body: some View {
        VStack(spacing: 14) {
            if shows(.restorePurchases) {
                Button("Restore Purchases") {
                    restoring = true
                    Task { @MainActor in try? await AppStore.sync(); restoring = false; NotificationCenter.default.post(name: Shelf.changed, object: nil) }
                }.disabled(restoring)
            }
            if shows(.redeemCode) { Button("Redeem Code") {
                guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }) else { return }
                Task { @MainActor in try? await AppStore.presentOfferCodeRedeemSheet(in: scene) }
            } }
            if let signIn, chosen[.signIn] != .hidden { Button("Sign In", action: signIn) }
            if isPresented, shows(.cancellation) { Button("Cancel") { dismiss() } }
        }.font(.subheadline)
    }
}
