#if ENCORE_MOBILE
import SwiftUI
import UIKit

// Scroll targets (iOS 17): scrollTargetLayout() names the views of a stack that a scroll view stops at, scrollTargetBehavior()
// makes it stop there, and scrollPosition(id:) tells the app which one is in front. iOS 16 has none of it, so each target gets
// an invisible marker, and the scroll view that holds them is told where to come to rest.

/// The targets of one scroll view, shared by the modifiers on it and the layout inside it.
@MainActor final class ScrollTargets: ObservableObject {
    let markers = NSHashTable<TargetMarker>.weakObjects()
    weak var scroll: UIScrollView?
    /// How a target's identity reads as the type the app asks for.
    var identify: [(_VariadicView_Children.Element) -> AnyHashable?] = []
    var listeners: [ObjectIdentifier: (ScrollTargets) -> Void] = [:]
    var snap: Snap?
    /// A behaviour of the app's own (a ScrollTargetBehavior).
    var custom: Any?
    enum Snap { case few, one, free }
    private var start: CGPoint?
    private var pending = false
    private var watching: [NSKeyValueObservation] = []

    func identity(_ child: _VariadicView_Children.Element, _ lowest: Int) -> AnyHashable? {
        for ask in identify { if let id = ask(child) { return id } }
        // The rows of ForEach(3..<9) know their place only.
        guard wantsNumbers, let place = ScrollTargets.place(child.id) else { return nil }
        return AnyHashable(lowest + place)
    }
    var wantsNumbers = false
    private static func place(_ id: AnyHashable, _ depth: Int = 0) -> Int? {
        for part in Mirror(reflecting: id.base).children {
            if part.label == "first" { return part.value as? Int }
            if part.label == "explicitID", depth == 0, let inner = part.value as? AnyHashable { return place(inner, 1) }
        }
        return nil
    }

    func joined(_ marker: TargetMarker) {
        markers.add(marker)
        if scroll == nil || scroll?.window == nil {
            var node = marker.superview
            while let view = node, !(view is UIScrollView) { node = view.superview }
            if let found = node as? UIScrollView { attach(found) }
        }
        changed()
    }
    /// A behaviour of the app's own needs no targets: a header that folds away, for example.
    func found(_ view: UIScrollView) { if scroll !== view { attach(view) } }
    private func attach(_ view: UIScrollView) {
        scroll = view
        watching = [view.observe(\.contentOffset) { [weak self] _, _ in MainActor.assumeIsolated { self?.changed() } }]
        objc_setAssociatedObject(view, ScrollTargets.key, WeakTargets(self), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        if snap != nil || custom != nil { ScrollEnd.install(on: view) }
    }
    func changed() {
        guard !pending, !listeners.isEmpty else { return }
        pending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pending = false
            for listener in Array(self.listeners.values) { listener(self) }
        }
    }

    /// Where every target now is, in the coordinates of the scrolled content, in reading order.
    var frames: [(id: AnyHashable?, frame: CGRect)] {
        guard let scroll else { return [] }
        let horizontal = isHorizontal
        return markers.allObjects.filter { $0.window != nil && $0.isDescendant(of: scroll) }.map { ($0.identity, $0.convert($0.bounds, to: scroll)) }
            .sorted { horizontal ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY }
    }
    var isHorizontal: Bool { scroll.map { $0.contentSize.width > $0.bounds.width + 1 && $0.contentSize.height <= $0.bounds.height + $0.adjustedContentInset.top + $0.adjustedContentInset.bottom + 1 } ?? false }
    var visible: CGRect { scroll.map { $0.bounds.inset(by: $0.adjustedContentInset) } ?? .zero }

    /// The target in front: the one nearest to the anchor, or else the first of which at least half can be seen.
    func front(_ anchor: UnitPoint?) -> AnyHashable? {
        let area = visible, all = frames.filter { $0.id != nil }
        guard area.width > 0, area.height > 0 else { return nil }
        let horizontal = isHorizontal
        if let anchor {
            func distance(_ frame: CGRect) -> CGFloat {
                horizontal ? abs(frame.minX + frame.width * anchor.x - area.minX - area.width * anchor.x) : abs(frame.minY + frame.height * anchor.y - area.minY - area.height * anchor.y)
            }
            return all.min { distance($0.frame) < distance($1.frame) }?.id
        }
        return all.first { target in
            let seen = target.frame.intersection(area)
            guard !seen.isNull else { return false }
            return horizontal ? seen.width >= min(target.frame.width, area.width) / 2 : seen.height >= min(target.frame.height, area.height) / 2
        }?.id
    }

    // MARK: Coming to rest

    func began() { start = scroll?.contentOffset }
    /// The offset at which a target's leading edge meets the edge of what can be seen.
    func rest(_ proposed: CGPoint, _ velocity: CGPoint) -> CGPoint {
        guard let scroll else { return proposed }
        if let custom {
            let size = scroll.bounds.size, inset = scroll.adjustedContentInset
            let shift = { (point: CGPoint) in CGRect(origin: CGPoint(x: point.x + inset.left, y: point.y + inset.top), size: size) }
            let end = customTarget(custom, shift(proposed), shift(start ?? scroll.contentOffset), CGVector(dx: velocity.x * 1000, dy: velocity.y * 1000), scroll.contentSize, size, isHorizontal ? .horizontal : .vertical)
            return CGPoint(x: end.minX - inset.left, y: end.minY - inset.top)
        }
        guard let snap else { return proposed }
        let horizontal = isHorizontal, inset = scroll.adjustedContentInset
        let lead = horizontal ? inset.left : inset.top
        let stops = frames.map { (horizontal ? $0.frame.minX : $0.frame.minY) - lead }
        guard let first = stops.first else { return proposed }
        let low = -lead, high = max(low, horizontal ? scroll.contentSize.width - scroll.bounds.width + inset.right : scroll.contentSize.height - scroll.bounds.height + inset.bottom)
        var goal = horizontal ? proposed.x : proposed.y
        let from = start.map { horizontal ? $0.x : $0.y } ?? (horizontal ? scroll.contentOffset.x : scroll.contentOffset.y), speed = horizontal ? velocity.x : velocity.y
        let step = stops.count > 1 ? (stops[stops.count - 1] - first) / CGFloat(stops.count - 1) : (horizontal ? scroll.bounds.width : scroll.bounds.height)
        guard step > 1 else { return proposed }
        // Targets that are not on screen yet are not made yet either: they are taken to go on at the same distance.
        let nearest = { (point: CGFloat) -> CGFloat in
            let known = stops.min { abs($0 - point) < abs($1 - point) } ?? point
            if abs(known - point) <= step / 2 { return known }
            return known + ((point - known) / step).rounded() * step
        }
        let current = nearest(from)
        var count = ((nearest(goal) - current) / step).rounded()
        if count == 0, abs(speed) > 0.3 { count = speed > 0 ? 1 : -1 }     // a flick goes on to the next, however short
        switch snap {
        case .one: count = min(max(count, -1), 1)
        case .few:
            let few = max(1, ((horizontal ? scroll.bounds.width : scroll.bounds.height) / step).rounded(.down))
            count = min(max(count, -few), few)
        case .free: break
        }
        goal = min(max(nearest(current + count * step), low), high)
        return horizontal ? CGPoint(x: goal, y: proposed.y) : CGPoint(x: proposed.x, y: goal)
    }

    static let key = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static func of(_ scroll: UIScrollView) -> ScrollTargets? { (objc_getAssociatedObject(scroll, key) as? WeakTargets)?.targets }
}
private final class WeakTargets { weak var targets: ScrollTargets?; init(_ targets: ScrollTargets) { self.targets = targets } }

@_silgen_name("encore_custom_target")
private func customTarget(_ behavior: Any, _ proposed: CGRect, _ original: CGRect, _ velocity: CGVector, _ contentSize: CGSize, _ containerSize: CGSize, _ axes: Axis.Set) -> CGRect

/// Has a say in where a drag ends, next to the delegate SwiftUI gives its scroll views.
@MainActor private enum ScrollEnd {
    private static var done: Set<ObjectIdentifier> = []
    private final class Own: NSObject, UIScrollViewDelegate {
        static let shared = Own()
        func scrollViewWillBeginDragging(_ scroll: UIScrollView) {}
        func scrollViewWillEndDragging(_ scroll: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {}
    }
    static func install(on scroll: UIScrollView) {
        if scroll.delegate == nil { scroll.delegate = Own.shared }
        guard let delegate = scroll.delegate, let cls = object_getClass(delegate), done.insert(ObjectIdentifier(cls)).inserted else { return }
        let begin = #selector(UIScrollViewDelegate.scrollViewWillBeginDragging(_:)), end = #selector(UIScrollViewDelegate.scrollViewWillEndDragging(_:withVelocity:targetContentOffset:))
        typealias Begin = @convention(c) (AnyObject, Selector, UIScrollView) -> Void
        typealias End = @convention(c) (AnyObject, Selector, UIScrollView, CGPoint, UnsafeMutablePointer<CGPoint>) -> Void
        let oldBegin = class_getInstanceMethod(cls, begin).map { unsafeBitCast(method_getImplementation($0), to: Begin.self) }
        let oldEnd = class_getInstanceMethod(cls, end).map { unsafeBitCast(method_getImplementation($0), to: End.self) }
        let newBegin: @convention(block) (AnyObject, UIScrollView) -> Void = { own, scroll in
            oldBegin?(own, begin, scroll)
            ScrollTargets.of(scroll)?.began()
        }
        let newEnd: @convention(block) (AnyObject, UIScrollView, CGPoint, UnsafeMutablePointer<CGPoint>) -> Void = { own, scroll, velocity, target in
            oldEnd?(own, end, scroll, velocity, target)
            if let targets = ScrollTargets.of(scroll) { target.pointee = targets.rest(target.pointee, velocity) }
        }
        class_replaceMethod(cls, begin, imp_implementationWithBlock(newBegin), "v@:@")
        class_replaceMethod(cls, end, imp_implementationWithBlock(newEnd), "v@:@{CGPoint=dd}^{CGPoint=dd}")
        // UIScrollView remembers which of these its delegate has.
        scroll.delegate = nil
        scroll.delegate = delegate
    }
}

final class TargetMarker: UIView {
    var identity: AnyHashable?
    weak var targets: ScrollTargets?
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { targets?.joined(self) }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        targets?.changed()
    }
}
private struct MarkerView: UIViewRepresentable {
    let identity: AnyHashable?, targets: ScrollTargets
    func makeUIView(context: Context) -> TargetMarker {
        let marker = TargetMarker()
        marker.isUserInteractionEnabled = false
        marker.isAccessibilityElement = false
        return marker
    }
    func updateUIView(_ marker: TargetMarker, context: Context) {
        marker.identity = identity
        marker.targets = targets
        if marker.window != nil { targets.joined(marker) }
    }
}

private struct TargetsKey: EnvironmentKey { static let defaultValue: ScrollTargets? = nil }
extension EnvironmentValues { var scrollTargets: ScrollTargets? { get { self[TargetsKey.self] } set { self[TargetsKey.self] = newValue } } }

// MARK: The layout: every view of the stack gets a marker

private struct MarkedChildren: _VariadicView_MultiViewRoot {
    let targets: ScrollTargets
    let lowest: Int
    init(targets: ScrollTargets, content: Any) {
        self.targets = targets
        // ForEach's own data, when the stack holds nothing else.
        lowest = Mirror(reflecting: content).children.lazy.compactMap { $0.label == "data" ? ($0.value as? Range<Int>)?.lowerBound : nil }.first ?? 0
    }
    func body(children: _VariadicView.Children) -> some View {
        ForEach(children) { child in
            let identity = targets.identity(child, lowest)
            if let identity { child.background(MarkerView(identity: identity, targets: targets)).id(identity) } else { child.background(MarkerView(identity: nil, targets: targets)) }
        }
    }
}
/// A stack that can be made again around marked content.
@MainActor private protocol TargetStack { func marked(_ targets: ScrollTargets) -> AnyView }
private func part<T>(_ value: Any, _ label: String, _ type: T.Type = T.self, depth: Int = 0) -> T? {
    for child in Mirror(reflecting: value).children {
        if child.label == label, let found = child.value as? T { return found }
    }
    guard depth < 4 else { return nil }
    for child in Mirror(reflecting: value).children where child.label != "content" { if let found: T = part(child.value, label, type, depth: depth + 1) { return found } }
    return nil
}
private func content<T: View>(_ value: Any, _: T.Type) -> T? {
    for child in Mirror(reflecting: value).children {
        if let found = child.value as? T { return found }
        for inner in Mirror(reflecting: child.value).children where inner.label == "content" { if let found = inner.value as? T { return found } }
    }
    return nil
}

extension HStack: TargetStack {
    func marked(_ targets: ScrollTargets) -> AnyView {
        guard let inside = EncoreViews.content(self, Content.self) else { return AnyView(self) }
        return AnyView(HStack<_VariadicView.Tree<MarkedChildren, Content>>(alignment: part(self, "alignment") ?? .center, spacing: part(self, "spacing", CGFloat?.self) ?? nil) { _VariadicView.Tree(MarkedChildren(targets: targets, content: inside)) { inside } })
    }
}
extension VStack: TargetStack {
    func marked(_ targets: ScrollTargets) -> AnyView {
        guard let inside = EncoreViews.content(self, Content.self) else { return AnyView(self) }
        return AnyView(VStack<_VariadicView.Tree<MarkedChildren, Content>>(alignment: part(self, "alignment") ?? .center, spacing: part(self, "spacing", CGFloat?.self) ?? nil) { _VariadicView.Tree(MarkedChildren(targets: targets, content: inside)) { inside } })
    }
}
extension LazyHStack: TargetStack {
    func marked(_ targets: ScrollTargets) -> AnyView {
        guard let inside = EncoreViews.content(self, Content.self) else { return AnyView(self) }
        return AnyView(LazyHStack<_VariadicView.Tree<MarkedChildren, Content>>(alignment: part(self, "alignment") ?? .center, spacing: part(self, "spacing", CGFloat?.self) ?? nil, pinnedViews: part(self, "pinnedViews") ?? []) { _VariadicView.Tree(MarkedChildren(targets: targets, content: inside)) { inside } })
    }
}
extension LazyVStack: TargetStack {
    func marked(_ targets: ScrollTargets) -> AnyView {
        guard let inside = EncoreViews.content(self, Content.self) else { return AnyView(self) }
        return AnyView(LazyVStack<_VariadicView.Tree<MarkedChildren, Content>>(alignment: part(self, "alignment") ?? .center, spacing: part(self, "spacing", CGFloat?.self) ?? nil, pinnedViews: part(self, "pinnedViews") ?? []) { _VariadicView.Tree(MarkedChildren(targets: targets, content: inside)) { inside } })
    }
}
extension ModifiedContent: TargetStack where Content: View, Modifier: ViewModifier {
    func marked(_ targets: ScrollTargets) -> AnyView {
        guard let inner = content as? any TargetStack else { return AnyView(self) }
        return AnyView(inner.marked(targets).modifier(modifier))
    }
}
private struct TargetLayout<Content: View>: View {
    let content: Content, isEnabled: Bool
    @Environment(\.scrollTargets) private var targets
    var body: some View {
        if isEnabled, let targets, let stack = content as? any TargetStack { stack.marked(targets) } else { content }
    }
}

// MARK: The modifiers on the scroll view

/// Makes the scroll view's targets known, or adds to them when another modifier has.
private struct WithTargets<Content: View>: View {
    let content: Content
    let set: (ScrollTargets) -> Void
    @Environment(\.scrollTargets) private var given
    @StateObject private var own = ScrollTargets()
    var body: some View {
        let targets = given ?? own
        let _ = set(targets)
        content.environment(\.scrollTargets, targets)
    }
}
private struct TargetsFinder: View {
    struct Probe: UIViewRepresentable {
        let targets: ScrollTargets?
        func makeUIView(context: Context) -> ScrollProbe {
            let probe = ScrollProbe()
            probe.isSetting = true
            probe.isUserInteractionEnabled = false
            return probe
        }
        func updateUIView(_ probe: ScrollProbe, context: Context) {
            probe.handle = { [weak targets] scroll in targets?.found(scroll) }
            probe.requestSample()
        }
    }
    @Environment(\.scrollTargets) private var targets
    var body: some View { Probe(targets: targets) }
}
private struct FollowTargets<Content: View>: View {
    let content: Content, type: any Hashable.Type, identify: (_VariadicView_Children.Element) -> AnyHashable?, listener: (ScrollTargets) -> Void
    let kept = State(initialValue: Token())
    final class Token { var added = false }
    var body: some View {
        let token = kept.wrappedValue
        WithTargets(content: content) { targets in
            if !token.added { token.added = true; targets.identify.append(identify); if type == Int.self { targets.wantsNumbers = true } }
            targets.listeners[ObjectIdentifier(token)] = listener
        }
    }
}

extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE18scrollTargetLayout9isEnabledQrSb_tF")
    public func encoreScrollTargets(isEnabled: Bool) -> some View { TargetLayout(content: self, isEnabled: isEnabled) }

    func snapping(_ snap: ScrollTargets.Snap?, custom: Any?) -> some View { WithTargets(content: background(custom.map { _ in TargetsFinder() })) { if let snap { $0.snap = snap }; if let custom { $0.custom = custom } } }

    @_silgen_name("$s7SwiftUI4ViewPAAE14scrollPosition2id6anchorQrAA7BindingVyqd__SgG_AA9UnitPointVSgtSHRd__lF")
    public func encoreScrollID<ID: Hashable>(id: Binding<ID?>, anchor: UnitPoint?) -> some View { modifier(FollowID(id: id, anchor: anchor)) }
}
private struct FollowID<ID: Hashable>: ViewModifier {
    @Binding var id: ID?
    let anchor: UnitPoint?
    let kept = State(initialValue: Reported())
    final class Reported { var id: ID?; var isReady = false }

    func body(content: Content) -> some View {
        let reported = kept.wrappedValue
        ScrollViewReader { proxy in
            FollowTargets(content: content, type: ID.self, identify: { $0.id(as: ID.self).map { AnyHashable($0) } }) { targets in
                // Until the first scroll the app's own value stands.
                guard let scroll = targets.scroll, scroll.isTracking || scroll.isDragging || scroll.isDecelerating || reported.isReady else { return }
                reported.isReady = true
                guard let front = targets.front(anchor)?.base as? ID, front != id else { return }
                if !(scroll.isTracking || scroll.isDragging || scroll.isDecelerating) && scroll.layer.animationKeys()?.isEmpty == false { return }   // on the way to where the app sent it
                reported.id = front
                id = front
            }
            .onAppear { if let id { proxy.scrollTo(id, anchor: anchor) } }
            .onChange(of: id) { target in
                if let target, target != reported.id { proxy.scrollTo(target, anchor: anchor) }
                reported.id = nil
            }
        }
    }
}

// For ../missing/swiftui/Scrolling.swift, which is another module.
@_silgen_name("encore_follow_targets")
@MainActor public func followTargets(_ content: AnyView, _ type: any Hashable.Type, _ anchor: UnitPoint?, _ report: @escaping (AnyHashable, Bool) -> Void) -> AnyView {
    func open<ID: Hashable>(_: ID.Type) -> AnyView {
        AnyView(FollowTargets(content: content, type: ID.self, identify: { $0.id(as: ID.self).map { AnyHashable($0) } }) { targets in
            guard let scroll = targets.scroll, let front = targets.front(anchor) else { return }
            report(front, scroll.isTracking || scroll.isDragging || scroll.isDecelerating)
        })
    }
    return open(type)
}
@_silgen_name("encore_watch_targets")
@MainActor public func watchTargets(_ content: AnyView, _ type: any Hashable.Type, _ threshold: Double, _ report: @escaping ([AnyHashable]) -> Void) -> AnyView {
    func open<ID: Hashable>(_: ID.Type) -> AnyView {
        AnyView(FollowTargets(content: content, type: ID.self, identify: { $0.id(as: ID.self).map { AnyHashable($0) } }) { targets in
            let area = targets.visible
            report(targets.frames.compactMap { target in
                let seen = target.frame.intersection(area)
                guard let id = target.id, !seen.isNull, target.frame.width * target.frame.height > 0 else { return nil }
                return seen.width * seen.height >= threshold * target.frame.width * target.frame.height ? id : nil
            })
        })
    }
    return open(type)
}
#endif
