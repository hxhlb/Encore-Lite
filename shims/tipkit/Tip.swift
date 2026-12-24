import SwiftUI
import Combine

public protocol TipOption: Sendable {}

extension Tips {
    public struct MaxDisplayCount: TipOption {
        let count: Int
        public init(_ count: Int) { self.count = count }
    }
    struct OptionList: TipOption { let items: [any TipOption] }
    @resultBuilder public struct OptionsBuilder {
        public static func buildExpression<T: TipOption>(_ options: [T]) -> some TipOption { OptionList(items: options) }
        public static func buildBlock() -> [any TipOption] { [] }
        public static func buildExpression<T: TipOption>(_ option: T) -> some TipOption { option }
        public static func buildPartialBlock<T: TipOption>(first: T) -> some TipOption { first }
        public static func buildFinalResult<T: TipOption>(_ value: T) -> [any TipOption] { (value as? OptionList)?.items ?? [value] }
    }
    public struct Action: Identifiable {
        public let id: String
        public private(set) var index: Int?
        public let title: String
        public let handler: () -> Void
        public init<S: StringProtocol>(id: String? = nil, title: S, perform: @escaping () -> Void = {}) {
            self.id = id ?? String(title)
            self.title = String(title)
            handler = perform
        }
        public func with(index: Int) -> Action {
            var copy = self
            copy.index = index
            return copy
        }
    }
}

public protocol Tip: Identifiable, Sendable {
    var id: String { get }
    var title: Text { get }
    var message: Text? { get }
    var image: Image? { get }
    var actions: [Tips.Action] { get }
    var rules: [Tips.Rule] { get }
    var options: [any TipOption] { get }
}

extension Tip {
    public var id: String { String(reflecting: Self.self) }
    public var message: Text? { nil }
    public var image: Image? { nil }
    public var actions: [Tips.Action] { [] }
    public var rules: [Tips.Rule] { [] }
    public var options: [any TipOption] { [] }

    public func invalidate(reason: Tips.InvalidationReason) {
        Store.update("invalid." + id, default: false) { $0 = true }
    }

    fileprivate var valid: Bool {
        Store.locked { Store.testing } || (!Store.read("invalid." + id, default: false)
            && rules.allSatisfy { $0.isSatisfied })
    }

    public var shouldDisplay: Bool {
        if Store.locked({ Store.testing }) { return true }
        guard valid else { return false }
        let count = Store.read("count." + id, default: 0)
        if options.compactMap({ $0 as? Tips.MaxDisplayCount }).contains(where: { $0.count <= count }) { return false }
        if options.contains(where: { ($0 as? Tips.IgnoresDisplayFrequency)?.ignores == true }) { return true }
        let last = Store.read("last", default: Date.distantPast)
        return Date().timeIntervalSince(last) >= Store.locked { Store.interval }
    }

    fileprivate var currentStatus: Tips.Status {
        if Store.locked({ Store.testing }) { return .available }
        if Store.read("invalid." + id, default: false) { return .invalidated(.tipClosed) }
        let count = Store.read("count." + id, default: 0)
        if options.compactMap({ $0 as? Tips.MaxDisplayCount }).contains(where: { $0.count <= count }) { return .invalidated(.displayCountExceeded) }
        return shouldDisplay ? .available : .pending
    }
    /// The status now and whenever it changes. A tip on screen stays available until it is invalidated or its rules fail:
    /// being displayed counts against its own frequency and count.
    public var statusUpdates: AsyncStream<Tips.Status> {
        AsyncStream { continuation in
            var last: Tips.Status?
            let update = {
                let now = last == .available && valid ? .available : status
                guard now != last else { return }
                last = now
                continuation.yield(now)
            }
            let token = NotificationCenter.default.addObserver(forName: Store.changed, object: nil, queue: .main) { _ in update() }
            continuation.onTermination = { _ in NotificationCenter.default.removeObserver(token) }
            DispatchQueue.main.async(execute: update)
        }
    }
    public var shouldDisplayUpdates: AsyncMapSequence<AsyncStream<Tips.Status>, Bool> { statusUpdates.map { $0 == .available } }

    fileprivate func displayed() {
        Store.update("count." + id, default: 0) { $0 += 1 }
        Store.update("last", default: Date.distantPast) { $0 = Date() }
    }
}

extension Tip {
    public var status: Tips.Status { currentStatus }
}

public struct AnyTip: Tip {
    let base: any Tip
    public init(_ tip: some Tip) { base = (tip as? AnyTip)?.base ?? tip }
    public init(erasing tip: some Tip) { self.init(tip) }
    init?(optional tip: (any Tip)?) {
        guard let tip else { return nil }
        base = (tip as? AnyTip)?.base ?? tip
    }
    public var id: String { base.id }
    public var title: Text { base.title }
    public var message: Text? { base.message }
    public var image: Image? { base.image }
    public var actions: [Tips.Action] { base.actions }
    public var rules: [Tips.Rule] { base.rules }
    public var options: [any TipOption] { base.options }
}
extension Tips {
    public struct IgnoresDisplayFrequency: TipOption {
        let ignores: Bool
        public init(_ ignoresDisplayFrequency: Bool) { ignores = ignoresDisplayFrequency }
    }
    // Tips stay until they are closed: the time on screen is not limited.
    public struct MaxDisplayDuration: TipOption { public init(_ maxDisplayDuration: TimeInterval) {} }
}

// MARK: - The look of a tip

@MainActor @preconcurrency public protocol TipViewStyle {
    typealias Configuration = TipViewStyleConfiguration
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: TipViewStyleConfiguration) -> Body
}
public struct TipViewStyleConfiguration: @unchecked Sendable {
    public let tip: any Tip
    @MainActor public var image: Image? { tip.image }
    @MainActor public var title: Text? { tip.title }
    @MainActor public var message: Text? { tip.message }
    @MainActor public var actions: [Tips.Action] { tip.actions }
}
struct TipLook {
    var background: AnyShapeStyle?
    var radius: CGFloat = 13
    var imageSize: CGSize?
    var imageStyle: AnyShapeStyle?
    var style: (any TipViewStyle)?
}
private struct TipLookKey: EnvironmentKey { static var defaultValue: TipLook { TipLook() } }
extension EnvironmentValues {
    var tipLook: TipLook {
        get { self[TipLookKey.self] }
        set { self[TipLookKey.self] = newValue }
    }
}
extension View {
    public func tipBackground<S: ShapeStyle>(_ style: S) -> some View { transformEnvironment(\.tipLook) { $0.background = AnyShapeStyle(style) } }
    public func tipCornerRadius(_ cornerRadius: CGFloat, antialiased: Bool = true) -> some View { transformEnvironment(\.tipLook) { $0.radius = cornerRadius } }
    public func tipImageSize(_ size: CGSize) -> some View { transformEnvironment(\.tipLook) { $0.imageSize = size } }
    public func tipImageStyle<S: ShapeStyle>(_ style: S) -> some View { transformEnvironment(\.tipLook) { $0.imageStyle = AnyShapeStyle(style) } }
    public func tipImageStyle<S1: ShapeStyle, S2: ShapeStyle>(_ primary: S1, _ secondary: S2) -> some View { tipImageStyle(primary) }
    public func tipImageStyle<S1: ShapeStyle, S2: ShapeStyle, S3: ShapeStyle>(_ primary: S1, _ secondary: S2, _ tertiary: S3) -> some View { tipImageStyle(primary) }
    public func tipViewStyle<S: TipViewStyle>(_ style: S) -> some View { transformEnvironment(\.tipLook) { $0.style = style } }
}

public struct TipView<Content: Tip>: View {
    let tip: Content?
    private var look = Environment(\.tipLook)
    let action: (Tips.Action) -> Void
    var imageSize: CGSize?
    private var visibleState = SwiftUI.State(initialValue: false)
    private var visible: Bool {
        get { visibleState.wrappedValue }
        nonmutating set { visibleState.wrappedValue = newValue }
    }
    public init(_ tip: Content, arrowEdge: Edge? = nil, action: @escaping (Tips.Action) -> Void = { _ in }) {
        self.tip = tip
        self.action = action
    }
    public init(_ tip: (any Tip)?, arrowEdge: Edge? = nil, action: @escaping (Tips.Action) -> Void = { _ in }) where Content == AnyTip {
        self.tip = AnyTip(optional: tip)
        self.action = action
    }
    public init(_ tip: (any Tip)?, isPresented: Binding<Bool>? = nil, arrowEdge: Edge? = nil,
                action: @escaping (Tips.Action) -> Void = { _ in }) where Content == AnyTip {
        self.init(tip, arrowEdge: arrowEdge, action: action)
    }
    var framed = true
    @ViewBuilder private func styled(_ tip: Content, _ look: TipLook) -> some View {
        if let style = look.style { AnyView(erased(style, TipViewStyleConfiguration(tip: tip))) } else { standard(tip, look) }
    }
    private func erased<S: TipViewStyle>(_ style: S, _ configuration: TipViewStyleConfiguration) -> any View { style.makeBody(configuration: configuration) }
    private func standard(_ tip: Content, _ look: TipLook) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let image = tip.image {
                let size = imageSize ?? look.imageSize ?? CGSize(width: 32, height: 32)
                image.resizable().scaledToFit().frame(width: size.width, height: size.height).foregroundStyle(look.imageStyle ?? AnyShapeStyle(.tint))
            }
            VStack(alignment: .leading, spacing: 4) {
                tip.title.font(.headline)
                tip.message?.font(.subheadline).foregroundColor(.secondary)
                ForEach(tip.actions) { item in
                    Divider()
                    Button(item.title) {
                        item.handler()
                        action(item)
                    }
                }
            }
            Spacer(minLength: 0)
            Button { tip.invalidate(reason: .tipClosed) } label: { Image(systemName: "xmark").font(.footnote.weight(.semibold)) }
                .foregroundColor(.secondary).accessibilityLabel("Dismiss tip")
        }
        .multilineTextAlignment(.leading)
        .padding(framed ? 14 : 0)
        .background(framed ? look.background ?? AnyShapeStyle(Color(uiColor: .secondarySystemBackground)) : AnyShapeStyle(.clear),
                    in: RoundedRectangle(cornerRadius: look.radius, style: .continuous))
    }
    public var body: some View {
        VStack(alignment: .leading) { if visible, let tip { styled(tip, look.wrappedValue) } }
        .onAppear { update() }
        .onDisappear { visible = false }
        .onReceive(NotificationCenter.default.publisher(for: Store.changed)) { _ in update() }
    }
    private func update() {
        guard let tip else { visible = false; return }
        if visible { visible = tip.valid }
        else if tip.shouldDisplay {
            visible = true
            tip.displayed()
        }
    }
}

private struct TipPresentation<T: Tip>: ViewModifier {
    let tip: T?
    let edge: Edge
    let action: (Tips.Action) -> Void
    private var presentedState = SwiftUI.State(initialValue: false)
    private var presented: Bool {
        get { presentedState.wrappedValue }
        nonmutating set { presentedState.wrappedValue = newValue }
    }
    func body(content: Content) -> some View {
        content.onAppear { presented = tip?.shouldDisplay ?? false }
            .onReceive(NotificationCenter.default.publisher(for: Store.changed)) { _ in
                presented = tip.map { presented ? $0.valid : $0.shouldDisplay } ?? false
            }
            .popover(isPresented: presentedState.projectedValue, arrowEdge: edge) {
                if let tip { popover(tip) }
            }
    }
}
extension TipPresentation {
    private func popover(_ tip: T) -> some View {
        var view = TipView(tip, arrowEdge: edge, action: action)
        view.framed = false
        return view.padding().presentationDetents([.height(220), .medium])
    }
}
extension View {
    public func popoverTip(_ tip: (any Tip)?, arrowEdge: Edge = .top, action: @escaping (Tips.Action) -> Void = { _ in }) -> some View {
        modifier(TipPresentation(tip: AnyTip(optional: tip), edge: arrowEdge, action: action))
    }
    public func popoverTip(_ tip: (any Tip)?, arrowEdge: Edge? = nil, action: @escaping (Tips.Action) -> Void = { _ in }) -> some View {
        modifier(TipPresentation(tip: AnyTip(optional: tip), edge: arrowEdge ?? .top, action: action))
    }
    public func popoverTip<T: Tip>(_ tip: T, arrowEdge: Edge = .top,
                                  action: @escaping (Tips.Action) -> Void = { _ in }) -> some View {
        modifier(TipPresentation(tip: tip, edge: arrowEdge, action: action))
    }
}
