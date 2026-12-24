// SubscriptionStoreView: the paywall Apple draws for an app, with its styles (module _StoreKit_SwiftUI).
import StoreKit
import SwiftUI
import UIKit

// MARK: What the styles are given

public struct SubscriptionStoreControlStyleConfiguration {
    public struct Icon: View, Sendable {
        @usableFromInline nonisolated(unsafe) var icon: AnyView
        public var body: some View { icon }
    }
    public struct Section: Identifiable {
        public struct ID: Hashable { let number: Int }
        public struct Header: View, Sendable { nonisolated(unsafe) let view: AnyView; public var body: some View { view } }
        public struct Footer: View, Sendable { nonisolated(unsafe) let view: AnyView; public var body: some View { view } }
        public var id: ID
        public var header: Header?
        public var options: [Option]
        public var footer: Footer?
    }
    @dynamicMemberLookup public struct Option: Identifiable, Hashable {
        let product: Product
        // Apple's are coroutines, which is how apps call them.
        public var subscription: Product { _read { yield product } }
        public var activeOffer: Product.SubscriptionOffer? { _read { yield eligible ? product.subscription?.introductoryOffer : nil } }
        public let icon: Icon?
        let eligible: Bool, isCurrent: Bool
        let action: () -> Void
        public func subscribe() { action() }
        public subscript<T>(dynamicMember keyPath: KeyPath<Product, T>) -> T { subscription[keyPath: keyPath] }
        public subscript<T>(dynamicMember keyPath: KeyPath<Product.SubscriptionInfo, T>) -> T? { subscription.subscription?[keyPath: keyPath] }
        public subscript<T>(dynamicMember keyPath: KeyPath<Product.SubscriptionInfo, T?>) -> T? { subscription.subscription?[keyPath: keyPath] }
        public var id: Product.ID { subscription.id }
        public static func == (lhs: Option, rhs: Option) -> Bool { lhs.subscription == rhs.subscription && lhs.isCurrent == rhs.isCurrent }
        public func hash(into hasher: inout Hasher) { hasher.combine(subscription) }
    }
    @dynamicMemberLookup public struct PickerOption: Identifiable, Hashable {
        let option: Option
        public let isSelected: Bool
        public var subscription: Product { _read { yield option.product } }
        public var icon: Icon? { option.icon }
        public var activeOffer: Product.SubscriptionOffer? { _read { yield option.activeOffer } }
        public subscript<T>(dynamicMember keyPath: KeyPath<Product, T>) -> T { subscription[keyPath: keyPath] }
        public subscript<T>(dynamicMember keyPath: KeyPath<Product.SubscriptionInfo, T>) -> T? { subscription.subscription?[keyPath: keyPath] }
        public subscript<T>(dynamicMember keyPath: KeyPath<Product.SubscriptionInfo, T?>) -> T? { subscription.subscription?[keyPath: keyPath] }
        public var id: Product.ID { subscription.id }
        public static func == (a: PickerOption, b: PickerOption) -> Bool { a.option == b.option && a.isSelected == b.isSelected }
        public func hash(into hasher: inout Hasher) { hasher.combine(option); hasher.combine(isSelected) }
    }
    public let descriptionVisibility: Visibility
    public let groupDisplayName: String
    public let autoRenewPreference: Product?
    public let sections: [Section]
    public var options: [Option] { sections.flatMap(\.options) }
    public var allOptions: [Product] { options.map(\.subscription) }

    // What Apple's own inlined styles read.
    @usableFromInline struct MarketingContent: View, Sendable { @usableFromInline nonisolated(unsafe) var content: AnyView; @usableFromInline var body: some View { content } }
    @usableFromInline var marketingContentInternal: MarketingContent { MarketingContent(content: AnyView(EmptyView())) }
    @usableFromInline var visibleSubscriptionPlansInternal: [Product] { allOptions }
    @usableFromInline var isEligibleForIntroOfferInternal: Bool { options.contains(where: \.eligible) }
    @usableFromInline var currentPlanIDInternal: Product.ID? { options.first(where: \.isCurrent)?.id }
    @usableFromInline var hiddenCurrentPlanInternal: Product? { nil }
    @usableFromInline func actionInternal(productID: Product.ID) { options.first { $0.id == productID }?.subscribe() }
}

public struct SubscriptionStoreControlPlacementKey: Hashable, Sendable {
    let name: String
    public static var scrollView: Self { Self(name: "scrollView") }
    public static var bottomBar: Self { Self(name: "bottomBar") }
    public static var buttonsInBottomBar: Self { Self(name: "buttonsInBottomBar") }
    static var automatic: Self { Self(name: "automatic") }
}
public protocol SubscriptionStoreControlPlacement: RawRepresentable where RawValue == SubscriptionStoreControlPlacementKey { static var automatic: Self { get } }
public struct AutomaticSubscriptionStoreControlPlacement: SubscriptionStoreControlPlacement {
    public let rawValue: SubscriptionStoreControlPlacementKey
    public init(rawValue: SubscriptionStoreControlPlacementKey) { self.rawValue = rawValue }
    public static var automatic: Self { Self(rawValue: .automatic) }
    public static var scrollView: Self { Self(rawValue: .scrollView) }
    public static var bottomBar: Self { Self(rawValue: .bottomBar) }
    public static var buttonsInBottomBar: Self { Self(rawValue: .buttonsInBottomBar) }
}
@MainActor @preconcurrency public protocol SubscriptionStoreControlStyle {
    associatedtype Body: View
    associatedtype Placement: SubscriptionStoreControlPlacement = AutomaticSubscriptionStoreControlPlacement
    typealias Configuration = SubscriptionStoreControlStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

// MARK: Pieces

private struct ButtonLabelKey: EnvironmentKey { static let defaultValue = SubscriptionStoreButtonLabel.automatic }
private struct IconsKey: EnvironmentKey { static let defaultValue: ((Product, Product.SubscriptionInfo) -> AnyView)? = nil }
private struct ItemKey: EnvironmentKey { static let defaultValue: AnyShapeStyle? = nil }
private struct BarKey: EnvironmentKey { static let defaultValue: AnyShapeStyle? = nil }
private struct StyleKey: EnvironmentKey { static let defaultValue: any SubscriptionStoreControlStyle = AutomaticSubscriptionStoreControlStyle() }
private struct PoliciesKey: EnvironmentKey { static let defaultValue: [SubscriptionStorePolicyKind: Policy] = [:] }
private struct PolicyColorKey: EnvironmentKey { static let defaultValue: AnyShapeStyle? = nil }
private struct SelectionKey: EnvironmentKey { static let defaultValue: Binding<Product.ID?>? = nil }
struct Policy { var url: URL?; var view: AnyView? }
extension EnvironmentValues {
    var subscribeLabel: SubscriptionStoreButtonLabel { get { self[ButtonLabelKey.self] } set { self[ButtonLabelKey.self] = newValue } }
    var controlIcon: ((Product, Product.SubscriptionInfo) -> AnyView)? { get { self[IconsKey.self] } set { self[IconsKey.self] = newValue } }
    var itemBackground: AnyShapeStyle? { get { self[ItemKey.self] } set { self[ItemKey.self] = newValue } }
    var controlBackground: AnyShapeStyle? { get { self[BarKey.self] } set { self[BarKey.self] = newValue } }
    var controlStyle: any SubscriptionStoreControlStyle { get { self[StyleKey.self] } set { self[StyleKey.self] = newValue } }
    var policies: [SubscriptionStorePolicyKind: Policy] { get { self[PoliciesKey.self] } set { self[PoliciesKey.self] = newValue } }
    var policyStyle: AnyShapeStyle? { get { self[PolicyColorKey.self] } set { self[PolicyColorKey.self] = newValue } }
    var pickedPlan: Binding<Product.ID?>? { get { self[SelectionKey.self] } set { self[SelectionKey.self] = newValue } }
}

public struct SubscriptionStoreButtonLabel: Hashable {
    enum Text { case automatic, action, displayName, price }
    var text = Text.automatic, lines = 0
    private func with(_ text: Text) -> Self { var copy = self; copy.text = text; return copy }
    private func with(lines: Int) -> Self { var copy = self; copy.lines = lines; return copy }
    public static var automatic: Self { Self() }
    public static var singleLine: Self { Self().singleLine }
    public static var multiline: Self { Self().multiline }
    public static var action: Self { Self().action }
    public static var displayName: Self { Self().displayName }
    public static var price: Self { Self().price }
    public var singleLine: Self { with(lines: 1) }
    public var multiline: Self { with(lines: 2) }
    public var action: Self { with(.action) }
    public var displayName: Self { with(.displayName) }
    public var price: Self { with(.price) }
}

private func offerText(_ option: SubscriptionStoreControlStyleConfiguration.Option) -> String? {
    guard let offer = option.activeOffer else { return nil }
    let length: String
    switch offer.period.unit { case .day: length = "\(offer.period.value * offer.periodCount)-day"; case .week: length = "\(offer.period.value * offer.periodCount)-week"
    case .month: length = "\(offer.period.value * offer.periodCount)-month"; default: length = "\(offer.period.value * offer.periodCount)-year" }
    return offer.paymentMode == .freeTrial ? "\(length) free trial, then \(option.subscription.priceText)" : "\(offer.displayPrice) for the first \(length.replacingOccurrences(of: "-", with: " ")), then \(option.subscription.priceText)"
}

public struct SubscriptionStoreButton: View, Sendable {
    nonisolated(unsafe) private let option: SubscriptionStoreControlStyleConfiguration.Option
    @Environment(\.subscribeLabel) private var label
    public init(_ option: SubscriptionStoreControlStyleConfiguration.Option) { self.option = option }
    private var title: String {
        switch label.text {
        case .displayName: return option.subscription.displayName
        case .price: return option.subscription.priceText
        default: return option.isCurrent ? "Subscribed" : option.activeOffer?.paymentMode == .freeTrial ? "Try It Free" : "Subscribe"
        }
    }
    public var body: some View {
        VStack(spacing: 6) {
            Button { option.subscribe() } label: {
                VStack(spacing: 2) {
                    Text(title).font(.headline)
                    if label.lines == 2 { Text(offerText(option) ?? option.subscription.priceText).font(.caption) }
                }.frame(maxWidth: .infinity).padding(.vertical, 6)
            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(option.isCurrent)
            if label.lines != 2, let offer = offerText(option) { Text(offer).font(.caption).foregroundColor(.secondary) }
        }
    }
}

public struct AutomaticSubscriptionStorePickerOptionLabel: View, Sendable {
    nonisolated(unsafe) let option: SubscriptionStoreControlStyleConfiguration.PickerOption
    @Environment(\.productDescription) private var descriptionVisibility
    public var body: some View {
        HStack(spacing: 12) {
            if let icon = option.icon { icon.frame(width: 36, height: 36) }
            VStack(alignment: .leading, spacing: 2) {
                Text(option.subscription.displayName).font(.headline)
                Text(option.subscription.priceText).font(.subheadline)
                if descriptionVisibility != .hidden, !option.subscription.description.isEmpty { Text(option.subscription.description).font(.caption).foregroundColor(.secondary) }
            }
            Spacer(minLength: 8)
            if option.option.isCurrent { Text("Current Plan").font(.caption).foregroundColor(.secondary) }
            Image(systemName: option.isSelected ? "checkmark.circle.fill" : "circle").font(.title2).foregroundColor(option.isSelected ? .accentColor : .secondary)
        }
    }
}
private struct Card: ViewModifier {
    let selected: Bool, prominent: Bool
    @Environment(\.itemBackground) private var background
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        content.padding(14).frame(maxWidth: .infinity).background(background ?? AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)), in: shape)
            .overlay(shape.strokeBorder(selected && prominent ? Color.accentColor : .clear, lineWidth: 2)).contentShape(shape)
    }
}
public struct SubscriptionStorePickerOption<Label: View>: View, Sendable {
    nonisolated(unsafe) private let option: SubscriptionStoreControlStyleConfiguration.Option
    nonisolated(unsafe) private let label: (SubscriptionStoreControlStyleConfiguration.PickerOption) -> Label
    @Environment(\.pickedPlan) private var picked
    public init(_ option: SubscriptionStoreControlStyleConfiguration.Option, @ViewBuilder label: @escaping (SubscriptionStoreControlStyleConfiguration.PickerOption) -> Label) { self.option = option; self.label = label }
    public init(_ option: SubscriptionStoreControlStyleConfiguration.Option) where Label == AutomaticSubscriptionStorePickerOptionLabel {
        self.option = option; label = { AutomaticSubscriptionStorePickerOptionLabel(option: $0) }
    }
    public init(_ option: SubscriptionStoreControlStyleConfiguration.PickerOption) where Label == AutomaticSubscriptionStorePickerOptionLabel {
        self.option = option.option; label = { AutomaticSubscriptionStorePickerOptionLabel(option: $0) }
    }
    public var body: some View {
        let selected = picked?.wrappedValue == option.id
        Button { picked?.wrappedValue = option.id } label: { label(.init(option: option, isSelected: selected)).modifier(Card(selected: selected, prominent: true)) }
            .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
extension SubscriptionStoreControlStyle {
    public typealias SubscriptionPickerOption = SubscriptionStorePickerOption
    public typealias SubscribeButton = SubscriptionStoreButton
    public typealias SubscriptionPicker = SubscriptionStorePicker
}

public struct SubscriptionStorePicker<PickerContent: View, ConfirmationContent: View>: View, Sendable {
    nonisolated(unsafe) private let configuration: SubscriptionStoreControlStyleConfiguration?
    nonisolated(unsafe) private let selection: Binding<SubscriptionStoreControlStyleConfiguration.Option?>?
    nonisolated(unsafe) private let content: () -> AnyView
    nonisolated(unsafe) private let confirmation: (SubscriptionStoreControlStyleConfiguration.Option) -> ConfirmationContent
    @Environment(\.currentPlans) private var plans
    @Kept private var picked: Product.ID?

    public init(@ViewBuilder pickerContent: () -> PickerContent, @ViewBuilder confirmation: @escaping (SubscriptionStoreControlStyleConfiguration.Option) -> ConfirmationContent) {
        let made = pickerContent()
        configuration = nil; selection = nil; content = { AnyView(made) }; self.confirmation = confirmation
    }
    public init(_ configuration: SubscriptionStoreControlStyleConfiguration, @ViewBuilder pickerOptionContent: @escaping (SubscriptionStoreControlStyleConfiguration.PickerOption) -> PickerContent,
                @ViewBuilder confirmation: @escaping (SubscriptionStoreControlStyleConfiguration.Option) -> ConfirmationContent) {
        self.configuration = configuration; selection = nil; self.confirmation = confirmation
        content = { AnyView(PlanList(sections: configuration.sections) { SubscriptionStorePickerOption($0, label: pickerOptionContent) }) }
    }
    public init(selection: Binding<SubscriptionStoreControlStyleConfiguration.Option?>, @ViewBuilder pickerContent: () -> PickerContent,
                @ViewBuilder confirmation: @escaping (SubscriptionStoreControlStyleConfiguration.Option) -> ConfirmationContent) {
        let made = pickerContent()
        configuration = nil; self.selection = selection; content = { AnyView(made) }; self.confirmation = confirmation
    }
    public init(_ configuration: SubscriptionStoreControlStyleConfiguration, selection: Binding<SubscriptionStoreControlStyleConfiguration.Option?>,
                @ViewBuilder pickerOptionContent: @escaping (SubscriptionStoreControlStyleConfiguration.PickerOption) -> PickerContent,
                @ViewBuilder confirmation: @escaping (SubscriptionStoreControlStyleConfiguration.Option) -> ConfirmationContent) {
        self.configuration = configuration; self.selection = selection; self.confirmation = confirmation
        content = { AnyView(PlanList(sections: configuration.sections) { SubscriptionStorePickerOption($0, label: pickerOptionContent) }) }
    }
    public var body: some View {
        let options = configuration?.options ?? plans, first = options.first(where: \.isCurrent)?.id ?? options.first?.id
        let choice = Binding<Product.ID?>(get: { selection?.wrappedValue?.id ?? picked ?? first }, set: { id in picked = id; selection?.wrappedValue = options.first { $0.id == id } })
        VStack(spacing: 16) {
            content().environment(\.pickedPlan, choice)
            if let option = options.first(where: { $0.id == choice.wrappedValue }) { confirmation(option) }
        }
    }
}
private struct PlansKey: EnvironmentKey { static let defaultValue: [SubscriptionStoreControlStyleConfiguration.Option] = [] }
extension EnvironmentValues { var currentPlans: [SubscriptionStoreControlStyleConfiguration.Option] { get { self[PlansKey.self] } set { self[PlansKey.self] = newValue } } }
struct PlanList<Row: View>: View {
    let sections: [SubscriptionStoreControlStyleConfiguration.Section]
    @ViewBuilder let row: (SubscriptionStoreControlStyleConfiguration.Option) -> Row
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(sections) { section in
                if let header = section.header { header.font(.headline) }
                ForEach(section.options) { row($0) }
                if let footer = section.footer { footer.font(.footnote).foregroundColor(.secondary) }
            }
        }
    }
}

// MARK: Styles

private struct Picker: View {
    let configuration: SubscriptionStoreControlStyleConfiguration
    var body: some View {
        SubscriptionStorePicker(configuration) { AutomaticSubscriptionStorePickerOptionLabel(option: $0) } confirmation: { SubscriptionStoreButton($0) }
    }
}
/// Side by side, one to a page or squeezed together.
private struct Row: View {
    let configuration: SubscriptionStoreControlStyleConfiguration, paged: Bool
    @Kept private var picked: SubscriptionStoreControlStyleConfiguration.Option?
    var body: some View {
        SubscriptionStorePicker(selection: $picked) {
            let options = configuration.options
            if paged {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 12) { ForEach(options) { SubscriptionStorePickerOption($0).frame(width: 260) } } }
            } else {
                HStack(spacing: 10) {
                    ForEach(options) { option in
                        SubscriptionStorePickerOption(option) { shown in
                            VStack(spacing: 4) { Text(shown.subscription.displayName).font(.subheadline.bold()); Text(shown.subscription.priceText).font(.caption) }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        } confirmation: { SubscriptionStoreButton($0) }.environment(\.currentPlans, configuration.options)
    }
}
public struct AutomaticSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public struct Placement: SubscriptionStoreControlPlacement {
        public let rawValue: SubscriptionStoreControlPlacementKey
        public init?(rawValue: SubscriptionStoreControlPlacementKey) { self.rawValue = rawValue }
        public static var automatic: Self { Self(rawValue: .automatic)! }
    }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        if configuration.options.count > 1 { Picker(configuration: configuration) } else { ForEach(configuration.options) { SubscriptionStoreButton($0) } }
    }
}
public struct PickerSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public struct Placement: SubscriptionStoreControlPlacement {
        public let rawValue: SubscriptionStoreControlPlacementKey
        public init?(rawValue: SubscriptionStoreControlPlacementKey) { self.rawValue = rawValue }
        public static var automatic: Self { Self(rawValue: .automatic)! }
        public static var scrollView: Self { Self(rawValue: .scrollView)! }
        public static var buttonsInBottomBar: Self { Self(rawValue: .buttonsInBottomBar)! }
    }
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Picker(configuration: configuration) }
}
public struct ProminentPickerSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public typealias Placement = PickerSubscriptionStoreControlStyle.Placement
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Picker(configuration: configuration) }
}
public struct ButtonsSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public struct Placement: SubscriptionStoreControlPlacement {
        public let rawValue: SubscriptionStoreControlPlacementKey
        public init?(rawValue: SubscriptionStoreControlPlacementKey) { self.rawValue = rawValue }
        public static var automatic: Self { Self(rawValue: .automatic)! }
        public static var scrollView: Self { Self(rawValue: .scrollView)! }
        public static var bottomBar: Self { Self(rawValue: .bottomBar)! }
    }
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { PlanList(sections: configuration.sections) { SubscriptionStoreButton($0).environment(\.subscribeLabel, .displayName.multiline) } }
}
public struct PagedPickerSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public struct Placement: SubscriptionStoreControlPlacement {
        public let rawValue: SubscriptionStoreControlPlacementKey
        public init?(rawValue: SubscriptionStoreControlPlacementKey) { self.rawValue = rawValue }
        public static var automatic: Self { Self(rawValue: .automatic)! }
        public static var scrollView: Self { Self(rawValue: .scrollView)! }
        public static var bottomBar: Self { Self(rawValue: .bottomBar)! }
        public static var buttonsInBottomBar: Self { Self(rawValue: .buttonsInBottomBar)! }
    }
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration, paged: true) }
}
public struct PagedProminentPickerSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public typealias Placement = PagedPickerSubscriptionStoreControlStyle.Placement
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration, paged: true) }
}
public struct CompactPickerSubscriptionStoreControlStyle: SubscriptionStoreControlStyle, Sendable {
    public struct Placement: SubscriptionStoreControlPlacement {
        public let rawValue: SubscriptionStoreControlPlacementKey
        public init?(rawValue: SubscriptionStoreControlPlacementKey) { self.rawValue = rawValue }
        public static var automatic: Self { Self(rawValue: .automatic)! }
        public static var scrollView: Self { Self(rawValue: .scrollView)! }
        public static var bottomBar: Self { Self(rawValue: .bottomBar)! }
        public static var buttonsInBottomBar: Self { Self(rawValue: .buttonsInBottomBar)! }
    }
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration, paged: false) }
}
extension SubscriptionStoreControlStyle where Self == AutomaticSubscriptionStoreControlStyle { public static var automatic: Self { Self() } }
extension SubscriptionStoreControlStyle where Self == PickerSubscriptionStoreControlStyle { public static var picker: Self { Self() } }
extension SubscriptionStoreControlStyle where Self == ProminentPickerSubscriptionStoreControlStyle { public static var prominentPicker: Self { Self() } }
extension SubscriptionStoreControlStyle where Self == ButtonsSubscriptionStoreControlStyle { public static var buttons: Self { Self() } }
extension SubscriptionStoreControlStyle where Self == PagedPickerSubscriptionStoreControlStyle { public static var pagedPicker: Self { Self() } }
extension SubscriptionStoreControlStyle where Self == PagedProminentPickerSubscriptionStoreControlStyle { public static var pagedProminentPicker: Self { Self() } }
extension SubscriptionStoreControlStyle where Self == CompactPickerSubscriptionStoreControlStyle { public static var compactPicker: Self { Self() } }

public struct SubscriptionStoreControlBackground {
    let style: AnyShapeStyle?
    public static var automatic: Self { Self(style: nil) }
    public static var gradientMaterial: Self { Self(style: AnyShapeStyle(.thinMaterial)) }
    public static var gradientMaterialOnScroll: Self { Self(style: AnyShapeStyle(.thinMaterial)) }
}
public struct SubscriptionStorePolicyKind: Hashable {
    let name: String
    public static var termsOfService: Self { Self(name: "Terms of Service") }
    public static var privacyPolicy: Self { Self(name: "Privacy Policy") }
}
extension View {
    nonisolated public func subscriptionStoreControlStyle(_ style: some SubscriptionStoreControlStyle) -> some View { environment(\.controlStyle, style) }
    nonisolated public func subscriptionStoreControlStyle<S: SubscriptionStoreControlStyle>(_ style: S, placement: S.Placement) -> some View { environment(\.controlStyle, style) }
    nonisolated public func subscriptionStoreControlBackground(_ backgroundStyle: some ShapeStyle) -> some View { environment(\.controlBackground, AnyShapeStyle(backgroundStyle)) }
    nonisolated public func subscriptionStoreControlBackground(_ backgroundStyle: SubscriptionStoreControlBackground) -> some View { environment(\.controlBackground, backgroundStyle.style) }
    nonisolated public func subscriptionStorePickerItemBackground(_ backgroundStyle: some ShapeStyle) -> some View { environment(\.itemBackground, AnyShapeStyle(backgroundStyle)) }
    nonisolated public func subscriptionStorePickerItemBackground(_ backgroundStyle: some ShapeStyle, in shape: some Shape) -> some View { environment(\.itemBackground, AnyShapeStyle(backgroundStyle)) }
    nonisolated public func subscriptionStoreControlIcon(@ViewBuilder icon: @escaping (Product, Product.SubscriptionInfo) -> some View) -> some View { environment(\.controlIcon) { AnyView(icon($0, $1)) } }
    nonisolated public func subscriptionStoreButtonLabel(_ label: SubscriptionStoreButtonLabel) -> some View { environment(\.subscribeLabel, label) }
    nonisolated public func subscriptionStorePolicyDestination(url: URL, for button: SubscriptionStorePolicyKind) -> some View { transformEnvironment(\.policies) { $0[button] = Policy(url: url) } }
    nonisolated public func subscriptionStorePolicyDestination(for button: SubscriptionStorePolicyKind, @ViewBuilder destination: () -> some View) -> some View {
        let view = AnyView(destination())
        return transformEnvironment(\.policies) { $0[button] = Policy(view: view) }
    }
    nonisolated public func subscriptionStorePolicyForegroundStyle(_ style: some ShapeStyle) -> some View { environment(\.policyStyle, AnyShapeStyle(style)) }
    nonisolated public func subscriptionStorePolicyForegroundStyle(_ primary: some ShapeStyle, _ secondary: some ShapeStyle) -> some View { environment(\.policyStyle, AnyShapeStyle(primary)) }
    @usableFromInline func automaticSubscriptionStorePickerItemBackgroundInternal(_ style: (some ShapeStyle)?) -> some View { background(style.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.clear)) }
    @usableFromInline func subscriptionStorePickerOptionStrokeInternal(style: some ShapeStyle, lineWidth: CGFloat = 1.0) -> some View { overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(style, lineWidth: lineWidth)) }
}

// MARK: The view

/// Which plans, or how to find them.
enum Plans { case group(String, Product.SubscriptionRelationship), ids([Product.ID]), given([Product]) }

public struct AutomaticSubscriptionStoreMarketingContent: View, Sendable {
    @Environment(\.currentPlans) private var plans
    private var picture: UIImage? {
        ((Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any])?["CFBundlePrimaryIcon"] as? [String: Any])
            .flatMap { ($0["CFBundleIconFiles"] as? [String])?.last ?? $0["CFBundleIconName"] as? String }.flatMap { UIImage(named: $0) }
    }
    private var name: String { let info = Bundle.main.infoDictionary; return info?["CFBundleDisplayName"] as? String ?? info?["CFBundleName"] as? String ?? "" }
    public init() {}
    public var body: some View {
        VStack(spacing: 12) {
            if let picture { Image(uiImage: picture).resizable().frame(width: 80, height: 80).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)) }
            Text(name).font(.largeTitle.bold()).multilineTextAlignment(.center)
            if let text = plans.first?.subscription.description, plans.count == 1 { Text(text).foregroundColor(.secondary).multilineTextAlignment(.center) }
        }.padding(.vertical, 40).padding(.horizontal)
    }
}

public struct SubscriptionStoreView<Content: View>: View, Sendable {
    nonisolated(unsafe) let plans: Plans
    nonisolated(unsafe) let marketing: Content
    nonisolated(unsafe) var nodes: [StoreNode] = []

    nonisolated public init(groupID: String, visibleRelationships: Product.SubscriptionRelationship = .all, @ViewBuilder marketingContent: () -> Content) {
        plans = .group(groupID, visibleRelationships); marketing = marketingContent()
    }
    nonisolated public init(productIDs: some Collection<Product.ID>, @ViewBuilder marketingContent: () -> Content) { plans = .ids(Array(productIDs)); marketing = marketingContent() }
    nonisolated public init(subscriptions: some Collection<Product>, @ViewBuilder marketingContent: () -> Content) { plans = .given(Array(subscriptions)); marketing = marketingContent() }
    nonisolated public init(groupID: String, visibleRelationships: Product.SubscriptionRelationship = .all) where Content == AutomaticSubscriptionStoreMarketingContent {
        plans = .group(groupID, visibleRelationships); marketing = AutomaticSubscriptionStoreMarketingContent()
    }
    nonisolated public init(productIDs: some Collection<Product.ID>) where Content == AutomaticSubscriptionStoreMarketingContent { plans = .ids(Array(productIDs)); marketing = AutomaticSubscriptionStoreMarketingContent() }
    nonisolated public init(subscriptions: some Collection<Product>) where Content == AutomaticSubscriptionStoreMarketingContent { plans = .given(Array(subscriptions)); marketing = AutomaticSubscriptionStoreMarketingContent() }

    public var body: some View { Paywall(plans: plans, marketing: AnyView(marketing), nodes: nodes) }
}

struct Paywall: View {
    let plans: Plans, marketing: AnyView, nodes: [StoreNode]
    @Kept private var products: [Product]?
    @Kept private var problem: (any Error)?
    @Kept private var owned: Set<Product.ID> = []
    @Kept private var renews: Product.ID?
    @Kept private var eligible = false
    @Kept private var group = 0
    @Kept private var policy: SubscriptionStorePolicyKind?
    @Environment(\.purchasing) private var purchasing
    @Environment(\.controlStyle) private var style
    @Environment(\.controlIcon) private var icon
    @Environment(\.controlBackground) private var bar
    @Environment(\.policies) private var policies
    @Environment(\.policyStyle) private var policyStyle
    @Environment(\.storeButtons) private var buttons
    @Environment(\.productDescription) private var descriptionVisibility
    @Environment(\.openURL) private var openURL

    private var key: String {
        switch plans { case .group(let id, let which): return "\(id)/\(which.rawValue)"; case .ids(let ids): return ids.joined(separator: ","); case .given(let products): return products.map(\.id).joined(separator: ",") }
    }
    private func load() async {
        do {
            let found: [Product]
            switch plans {
            case .group(let id, _): found = try await Shelf.group(id)
            case .ids(let ids): found = try await Shelf.products(ids)
            case .given(let given): found = given
            }
            let group = found.first?.subscription?.subscriptionGroupID
            var now: Set<Product.ID> = []
            for await result in StoreKit.Transaction.currentEntitlements where result.unsafePayloadValue.subscriptionGroupID == group && group != nil { now.insert(result.unsafePayloadValue.productID) }
            owned = now
            if let group {
                eligible = await Product.SubscriptionInfo.isEligibleForIntroOffer(for: group)
                renews = (try? await Product.SubscriptionInfo.status(for: group))?.first?.renewalInfo.unsafePayloadValue.autoRenewPreference
            }
            var shown = found.filter { $0.subscription != nil }
            if case .group(_, let which) = plans, which != .all, let current = shown.first(where: { now.contains($0.id) }) {
                shown = shown.filter { which.contains(Product.SubscriptionRelationship.of($0, to: current)) }
            }
            products = shown
            problem = nil
        } catch { if !Task.isCancelled { problem = error; products = [] } }
    }
    private func option(_ product: Product) -> SubscriptionStoreControlStyleConfiguration.Option {
        .init(product: product, icon: product.subscription.flatMap { info in icon.map { .init(icon: $0(product, info)) } }, eligible: eligible, isCurrent: owned.contains(product.id)) {
            Task { @MainActor in await purchasing.buy(product); await load() }
        }
    }
    private func configuration(_ products: [Product], _ sections: [StoreNode.Section]) -> SubscriptionStoreControlStyleConfiguration {
        var left = products, made: [SubscriptionStoreControlStyleConfiguration.Section] = []
        for (number, section) in sections.enumerated() {
            let own = left.filter(section.isIncluded)
            left.removeAll { product in own.contains { $0.id == product.id } }
            if !own.isEmpty { made.append(.init(id: .init(number: number), header: section.header.map { .init(view: $0) }, options: own.map(option), footer: section.footer.map { .init(view: $0) })) }
        }
        if !left.isEmpty && sections.isEmpty { made.append(.init(id: .init(number: -1), header: nil, options: left.map(option), footer: nil)) }
        return .init(descriptionVisibility: descriptionVisibility, groupDisplayName: products.first?.displayName ?? "", autoRenewPreference: products.first { $0.id == renews }, sections: made)
    }

    var body: some View {
        let groups = nodes.flatMap { $0.groups(products ?? []) }, chosen = groups.indices.contains(group) ? groups[group] : nil
        let shown = (products ?? []).filter { chosen?.isIncluded($0) ?? true }
        let sections = chosen?.sections ?? nodes.flatMap(\.sections)
        let given = configuration(shown, sections)
        ScrollView {
            VStack(spacing: 0) {
                if groups.count > 1 {
                    SwiftUI.Picker("", selection: $group) { ForEach(groups.indices, id: \.self) { groups[$0].label.tag($0) } }.pickerStyle(.segmented).padding()
                }
                (chosen?.marketing ?? marketing).frame(maxWidth: .infinity)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 14) {
                if products == nil { ProgressView().padding() } else if shown.isEmpty { StoreProblem(error: problem) } else { AnyView(draw(style, given)) }
                if buttons[.policies] == .visible || !policies.isEmpty, buttons[.policies] != .hidden {
                    HStack(spacing: 6) {
                        ForEach([SubscriptionStorePolicyKind.termsOfService, .privacyPolicy], id: \.self) { kind in
                            if policies[kind] != nil || buttons[.policies] == .visible {
                                Button(kind.name) { if let url = policies[kind]?.url { openURL(url) } else { policy = kind } }
                                if kind == .termsOfService, policies[.privacyPolicy] != nil || buttons[.policies] == .visible { Text("and") }
                            }
                        }
                    }.font(.footnote).foregroundStyle(policyStyle ?? AnyShapeStyle(.secondary))
                }
                StoreButtons(defaults: [.cancellation])
            }
            .padding().frame(maxWidth: .infinity).background(bar ?? AnyShapeStyle(.bar), ignoresSafeAreaEdges: .bottom)
        }
        .environment(\.currentPlans, given.options)
        .sheet(isPresented: Binding(get: { policy != nil }, set: { if !$0 { policy = nil } })) { policies[policy ?? .termsOfService]?.view ?? AnyView(Text(policy?.name ?? "").padding()) }
        .task(id: key) { await load() }
        .onReceive(NotificationCenter.default.publisher(for: Shelf.changed).receive(on: DispatchQueue.main)) { _ in Task { await load() } }
    }
}
@MainActor private func draw<S: SubscriptionStoreControlStyle>(_ style: S, _ configuration: SubscriptionStoreControlStyleConfiguration) -> any View { style.makeBody(configuration: configuration) }

extension Product {
    public struct SubscriptionRelationship: OptionSet, Hashable {
        public var rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let current = Self(rawValue: 1)
        public static let downgrade = Self(rawValue: 2)
        public static let crossgrade = Self(rawValue: 4)
        public static let upgrade = Self(rawValue: 8)
        public static let all = Self(rawValue: 15)
        /// iOS 16 does not tell a product's rank in its group: a dearer month is taken for a better plan.
        static func of(_ product: Product, to current: Product) -> Self {
            if product.id == current.id { return .current }
            func monthly(_ product: Product) -> Decimal {
                guard let period = product.subscription?.subscriptionPeriod else { return product.price }
                let months: Decimal
                switch period.unit { case .day: months = Decimal(period.value) / 30; case .week: months = Decimal(period.value) * 7 / 30; case .month: months = Decimal(period.value); default: months = Decimal(period.value) * 12 }
                return months > 0 ? product.price / months : product.price
            }
            let (one, other) = (monthly(product), monthly(current))
            return one > other ? .upgrade : one < other ? .downgrade : .crossgrade
        }
    }
}
