// ScrollPosition, ScrollTarget and custom ScrollTargetBehavior conformances on iOS 16.
// Programmatic scrolling drives the backing UIScrollView; custom snapping behaviours are never consulted.
import SwiftUI
import UIKit

@available(iOS 17.0, *)
public struct ScrollPosition: Equatable, @unchecked Sendable {
    var edgeValue: Edge?
    var pointValue: CGPoint?
    var xValue: CGFloat?
    var yValue: CGFloat?
    var identifier: (any Hashable & Sendable)?      // reached through a ScrollViewReader
    var idAnchor: UnitPoint?
    var request: UInt

    public init<ID: Hashable & Sendable>(idType: ID.Type = Never.self, edge: Edge) {
        edgeValue = edge
        pointValue = nil
        request = 0
    }

    public init<ID: Hashable & Sendable>(idType: ID.Type = Never.self) { request = 0 }

    public var viewID: (any Hashable & Sendable)? { identifier }
    public func viewID<T: Hashable & Sendable>(type: T.Type) -> T? { identifier as? T }
    public mutating func scrollTo<ID: Hashable & Sendable>(id: ID, anchor: UnitPoint? = nil) {
        self = Self(request: request &+ 1)
        identifier = id
        idAnchor = anchor
    }
    public init<ID: Hashable & Sendable>(idType: ID.Type = Never.self, x: CGFloat, y: CGFloat) { request = 0; pointValue = CGPoint(x: x, y: y) }
    public init<ID: Hashable & Sendable>(idType: ID.Type = Never.self, point: CGPoint) { request = 0; pointValue = point }
    public init<ID: Hashable & Sendable>(idType: ID.Type = Never.self, x: CGFloat) { request = 0; xValue = x }
    public init<ID: Hashable & Sendable>(idType: ID.Type = Never.self, y: CGFloat) { request = 0; yValue = y }
    public init<ID: Hashable & Sendable>(id: ID, anchor: UnitPoint? = nil) { request = 0; identifier = id; idAnchor = anchor }
    public mutating func scrollTo(x: CGFloat, y: CGFloat) { scrollTo(point: CGPoint(x: x, y: y)) }
    public mutating func scrollTo(x: CGFloat) {
        self = Self(request: request &+ 1)
        xValue = x
    }
    public var x: CGFloat? { xValue ?? pointValue?.x }
    public var y: CGFloat? { yValue ?? pointValue?.y }
    // The app's position is never written to here, so it is always the last one the app asked for.
    public var isPositionedByUser: Bool { false }
    public mutating func scrollTo(point: CGPoint) {
        self = Self(request: request &+ 1)
        pointValue = point
    }
    public mutating func scrollTo(y: CGFloat) {
        self = Self(request: request &+ 1)
        yValue = y
    }
    private init(request: UInt) { self.request = request }

    public var edge: Edge? { edgeValue }
    public var point: CGPoint? { pointValue }

    public mutating func scrollTo(edge: Edge) {
        self = Self(request: request &+ 1)
        edgeValue = edge
    }

    public static func == (lhs: ScrollPosition, rhs: ScrollPosition) -> Bool {
        lhs.edgeValue == rhs.edgeValue && lhs.pointValue == rhs.pointValue && lhs.request == rhs.request
    }
}

@available(iOS 17.0, *)
public struct ScrollTarget {
    public var rect: CGRect
    public var anchor: UnitPoint?
}

@available(iOS 17.0, *)
@dynamicMemberLookup
public struct ScrollTargetBehaviorContext {
    public subscript<T>(dynamicMember keyPath: KeyPath<EnvironmentValues, T>) -> T { EnvironmentValues()[keyPath: keyPath] }
    public var originalTarget: ScrollTarget
    public var velocity: CGVector
    public var contentSize: CGSize
    public var containerSize: CGSize
    public var axes: Axis.Set
}

@available(iOS 17.0, *)
public struct _ScrollTargetBehaviorEnvironmentContext {}

@available(iOS 17.0, *)
public protocol ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext)
    static func _makeInputs(_ behavior: _GraphValue<Self>, inputs: inout _ViewInputs)
    func _updateEnvironment(_ env: inout EnvironmentValues, context: _ScrollTargetBehaviorEnvironmentContext)
}

@available(iOS 17.0, *)
extension ScrollTargetBehavior {
    public static func _makeInputs(_ behavior: _GraphValue<Self>, inputs: inout _ViewInputs) {}
    public func _updateEnvironment(_ env: inout EnvironmentValues, context: _ScrollTargetBehaviorEnvironmentContext) {}
}

@available(iOS 17.0, *)
private final class EncorePositionView: UIView {
    var position: ScrollPosition?
    private var applied: ScrollPosition?

    func apply(_ next: ScrollPosition, animated: Bool) {
        position = next
        DispatchQueue.main.async { [weak self] in self?.scroll(animated: animated) }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { DispatchQueue.main.async { [weak self] in self?.scroll(animated: false) } }
    }

    // The modifier sits behind the scroll view it describes: take the nearest one that overlaps.
    private func findScrollView() -> UIScrollView? {
        let region = convert(bounds, to: nil)
        var node: UIView? = superview
        while let view = node {
            if let scroll = view as? UIScrollView { return scroll }
            var queue = view.subviews
            var best: (UIScrollView, CGFloat)?
            while !queue.isEmpty {
                let child = queue.removeFirst()
                if let scroll = child as? UIScrollView, !(child is UITextView) {
                    let overlap = region.intersection(scroll.convert(scroll.bounds, to: nil))
                    let area = overlap.width * overlap.height
                    if area > (best?.1 ?? 0) { best = (scroll, area) }
                } else {
                    queue.append(contentsOf: child.subviews)
                }
            }
            if let best { return best.0 }
            node = view.superview
        }
        return nil
    }

    private func scroll(animated: Bool) {
        guard window != nil, let position, position != applied, let scroll = findScrollView() else { return }
        let first = applied == nil
        applied = position
        let inset = scroll.adjustedContentInset
        var offset = scroll.contentOffset
        let low = CGPoint(x: -inset.left, y: -inset.top)
        let high = CGPoint(x: max(low.x, scroll.contentSize.width - scroll.bounds.width + inset.right),
                           y: max(low.y, scroll.contentSize.height - scroll.bounds.height + inset.bottom))
        let rtl = scroll.effectiveUserInterfaceLayoutDirection == .rightToLeft
        if let point = position.pointValue {
            offset = CGPoint(x: min(max(point.x, low.x), high.x), y: min(max(point.y, low.y), high.y))
        } else if position.identifier != nil {
            return
        } else if let y = position.yValue {
            offset.y = min(max(y, low.y), high.y)
        } else if let x = position.xValue {
            offset.x = min(max(x, low.x), high.x)
        } else if let edge = position.edgeValue {
            switch edge {
            case .top: offset.y = low.y
            case .bottom: offset.y = high.y
            case .leading: offset.x = rtl ? high.x : low.x
            case .trailing: offset.x = rtl ? low.x : high.x
            }
        }
        scroll.setContentOffset(offset, animated: animated && !first)
    }
}

@available(iOS 17.0, *)
private struct EncorePositionProbe: UIViewRepresentable {
    let position: ScrollPosition
    func makeUIView(context: Context) -> EncorePositionView {
        let view = EncorePositionView()
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: EncorePositionView, context: Context) {
        view.apply(position, animated: context.transaction.animation != nil)
    }
}

@available(iOS 17.0, *)
private struct EncorePositionModifier: ViewModifier {
    let source: Binding<ScrollPosition>     // a property, so that SwiftUI sees the app change it
    let anchor: UnitPoint?
    private var position: ScrollPosition { source.wrappedValue }
    init(source: Binding<ScrollPosition>, anchor: UnitPoint?) {
        self.source = source
        self.anchor = anchor
    }
    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content.background(EncorePositionProbe(position: position))
                .onAppear { go(proxy) }
                .onChange(of: position) { _ in go(proxy) }
        }
    }
    private func go(_ proxy: ScrollViewProxy) {
        guard let id = position.identifier else { return }
        func open<ID: Hashable>(_ id: ID) { proxy.scrollTo(id, anchor: position.idAnchor ?? anchor) }
        open(id)
    }
}

extension View {
    // Which targets are on screen is not known on iOS 16.
    @available(iOS 18.0, *)
    public func onScrollTargetVisibilityChange<ID: Hashable>(idType: ID.Type, threshold: Double = 0.5,
                                                             _ action: @escaping ([ID]) -> Void) -> some View { self }

    @available(iOS 17.0, *)
    public func scrollPosition(_ position: Binding<ScrollPosition>, anchor: UnitPoint? = nil) -> some View {
        modifier(EncorePositionModifier(source: position, anchor: anchor))
    }
}

@available(iOS 17.0, *)
@frozen public struct AnyScrollTargetBehavior: ScrollTargetBehavior {
    public var base: any ScrollTargetBehavior
    public init(_ base: some ScrollTargetBehavior) { self.base = base }
    public func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) { base.updateTarget(&target, context: context) }
}

@available(iOS 17.0, *)
public struct ScrollContentOffsetAdjustmentBehavior {
    let isDisabled: Bool
    public static var automatic: Self { Self(isDisabled: false) }
    public static var disabled: Self { Self(isDisabled: true) }
}
@available(iOS 17.0, *)
extension Transaction {
    public var scrollTargetAnchor: UnitPoint? { get { nil } set {} }
    public var scrollPositionUpdatePreservesVelocity: Bool { get { false } set {} }
    public var scrollContentOffsetAdjustmentBehavior: EncoreSwiftUIMissing::ScrollContentOffsetAdjustmentBehavior {
        get { .automatic } set {}
    }
}

// ScrollGeometry's public memberwise initializer. The type lives in shims/subviews/ScrollGeometry.swift and is
// resilient, so clients take it indirectly: this struct repeats its stored properties in order.
public struct EncoreScrollGeometryStorage {
    let contentOffset: CGPoint
    let contentSize: CGSize
    let insets: EdgeInsets
    let containerSize: CGSize
}

@_silgen_name("$s7SwiftUI14ScrollGeometryV13contentOffset0E4Size0E6Insets09containerG0ACSo7CGPointV_So6CGSizeVAA04EdgeH0VAKtcfC")
public func encoreScrollGeometryMake(_ contentOffset: CGPoint, _ contentSize: CGSize, _ contentInsets: EdgeInsets,
                                     _ containerSize: CGSize) -> EncoreScrollGeometryStorage {
    EncoreScrollGeometryStorage(contentOffset: contentOffset, contentSize: contentSize, insets: contentInsets,
                                containerSize: containerSize)
}
