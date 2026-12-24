// Charts members of iOS 17. An annotation that would run over the edge of the chart is drawn where it falls, as on iOS 16:
// moving it back in ("fit") or making room ("padScale") is not done.
import Charts
import SwiftUI

public struct AnnotationOverflowResolution {
    public struct Strategy {
        let kind: UInt8
        public static var automatic: Strategy { Strategy(kind: 0) }
        public static var fit: Strategy { Strategy(kind: 1) }
        public static var padScale: Strategy { Strategy(kind: 2) }
        public static var disabled: Strategy { Strategy(kind: 3) }
        public static func fit(to boundary: Boundary) -> Strategy { fit }
    }
    public struct Boundary {
        let kind: UInt8
        public static var automatic: Boundary { Boundary(kind: 0) }
        public static var plot: Boundary { Boundary(kind: 1) }
        public static var chart: Boundary { Boundary(kind: 2) }
    }
    let x, y: Strategy
    public init(x: Strategy = .automatic, y: Strategy = .automatic) { self.x = x; self.y = y }
    public static var automatic: AnnotationOverflowResolution { AnnotationOverflowResolution() }
}

extension ChartContent {
    public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil,
                                    overflowResolution: AnnotationOverflowResolution, @ViewBuilder content: () -> C) -> some ChartContent {
        annotation(position: position, alignment: alignment, spacing: spacing, content: content)
    }
    public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil,
                                    overflowResolution: AnnotationOverflowResolution,
                                    @ViewBuilder content: @escaping (AnnotationContext) -> C) -> some ChartContent {
        annotation(position: position, alignment: alignment, spacing: spacing, content: content)
    }
}

extension ChartProxy {
    public var plotFrame: Anchor<CGRect>? { plotAreaFrame }
}

// MARK: - Several marks in one block

// Newer builders put the pieces of a block into one variadic tuple. Its layout is Apple's; it is shown as iOS 16's builders
// would have built it, a pair at a time.
@frozen public struct BuilderTuple<each T> {
    @usableFromInline let elements: (repeat each T)
    @usableFromInline init(elements: (repeat each T)) { self.elements = elements }
}
extension BuilderTuple: ChartContent where repeat each T: ChartContent {
    public var body: Never { fatalError() }
    public static func _layoutChartContent(_ content: Self, _ inputs: _ChartContentLayoutInputs) {
        AnyChartContent._layoutChartContent(content.encoreChartContent, inputs)
    }
    public static func _renderChartContent(_ content: Self, _ inputs: _ChartContentRenderInputs) -> _ChartContentRenderOutputs {
        AnyChartContent._renderChartContent(content.encoreChartContent, inputs)
    }
    var encoreChartContent: AnyChartContent {
        var all: AnyChartContent?
        func add(_ next: some ChartContent) {
            all = all.map { AnyChartContent(ChartContentBuilder.buildPartialBlock(accumulated: $0, next: next)) } ?? AnyChartContent(next)
        }
        repeat add(each elements)
        return all ?? AnyChartContent(Optional<AnyChartContent>.none)
    }
}
extension BuilderTuple: AxisContent where repeat each T: AxisContent {
    public static func _makeAxisContent(_ content: Self, _ inputs: _AxisContentInputs) -> _AxisContentOutputs {
        AnyAxisContent._makeAxisContent(content.encoreAxisContent, inputs)
    }
    var encoreAxisContent: AnyAxisContent {
        var all: AnyAxisContent?
        func add(_ next: some AxisContent) {
            all = all.map { AnyAxisContent(AxisContentBuilder.buildPartialBlock(accumulated: $0, next: next)) } ?? AnyAxisContent(next)
        }
        repeat add(each elements)
        return all!
    }
}
extension BuilderTuple: AxisMark where repeat each T: AxisMark {
    public static func _layoutAxisMark(_ content: Self, _ inputs: _AxisMarkLayoutInputs) {
        AnyAxisMark._layoutAxisMark(content.encoreAxisMark, inputs)
    }
    public static func _renderAxisMark(_ content: Self, _ inputs: _AxisMarkRenderInputs) -> _AxisMarkRenderOutputs {
        AnyAxisMark._renderAxisMark(content.encoreAxisMark, inputs)
    }
    // Asked for by iOS 26's Charts only.
    public static func _collectAxisMark(_ content: Self, _ inputs: _AxisMarkCollectInputs) -> _AxisMarkCollectOutputs { fatalError() }
    var encoreAxisMark: AnyAxisMark {
        var all: AnyAxisMark?
        func add(_ next: some AxisMark) {
            all = all.map { AnyAxisMark(AxisMarkBuilder.buildPartialBlock(accumulated: $0, next: next)) } ?? AnyAxisMark(next)
        }
        repeat add(each elements)
        return all!
    }
}

// MARK: - Pie charts

// iOS 16's charts have no polar coordinates. The mark takes part in the chart's legend and is not drawn.
public struct SectorMark: ChartContent {
    public init(angle: PlottableValue<some Plottable>, innerRadius: MarkDimension = .automatic, outerRadius: MarkDimension = .automatic,
                angularInset: CGFloat? = nil) {}
    public var body: some ChartContent { RectangleMark().opacity(0) }
}
extension ChartProxy {
    public var plotSize: CGSize { plotAreaSize }
    public var plotContainerFrame: Anchor<CGRect>? { plotAreaFrame }
    public func angle(at position: CGPoint) -> Angle {
        .radians(atan2(Double(position.x - plotAreaSize.width / 2), Double(plotAreaSize.height / 2 - position.y)))
    }
    public func value<P: Plottable>(atAngle angle: Angle, as: P.Type = P.self) -> P? { nil }
    public func selectXValue(at xPosition: CGFloat) {}
    public func selectYValue(at yPosition: CGFloat) {}
    public func selectXRange(from: CGFloat, to: CGFloat) {}
    public func selectYRange(from: CGFloat, to: CGFloat) {}
    public func selectAngleValue(at angle: Angle) {}
}
extension ChartContent {
    public func zIndex(_ value: Double) -> some ChartContent { self }       // marks are drawn in their order
}

// MARK: - Selection and scrolling

/// Holding a finger on the plot, then moving it, selects the value under it. A plain drag still scrolls what is around.
private struct EncoreSelection: ViewModifier {
    let change: (ChartProxy, CGPoint, CGPoint) -> Void
    let end: () -> Void
    func body(content: Content) -> some View {
        content.chartOverlay { proxy in
            GeometryReader { space in
                let plot = space[proxy.plotAreaFrame].origin
                Rectangle().fill(Color.clear).contentShape(Rectangle())
                    .gesture(LongPressGesture(minimumDuration: 0.15).sequenced(before: DragGesture(minimumDistance: 0)).onChanged { value in
                        guard case .second(true, let drag?) = value else { return }
                        change(proxy, CGPoint(x: drag.startLocation.x - plot.x, y: drag.startLocation.y - plot.y),
                               CGPoint(x: drag.location.x - plot.x, y: drag.location.y - plot.y))
                    }.onEnded { _ in end() })
            }
        }
    }
}
extension View {
    public func chartXSelection<P: Plottable>(value: Binding<P?>) -> some View {
        modifier(EncoreSelection(change: { value.wrappedValue = $0.value(atX: $2.x) }, end: { value.wrappedValue = nil }))
    }
    public func chartYSelection<P: Plottable>(value: Binding<P?>) -> some View {
        modifier(EncoreSelection(change: { value.wrappedValue = $0.value(atY: $2.y) }, end: { value.wrappedValue = nil }))
    }
    public func chartXSelection<P: Plottable & Comparable>(range: Binding<ClosedRange<P>?>) -> some View {
        modifier(EncoreSelection(change: { proxy, from, to in
            if let a: P = proxy.value(atX: from.x), let b: P = proxy.value(atX: to.x) { range.wrappedValue = min(a, b)...max(a, b) }
        }, end: {}))
    }
    public func chartYSelection<P: Plottable & Comparable>(range: Binding<ClosedRange<P>?>) -> some View {
        modifier(EncoreSelection(change: { proxy, from, to in
            if let a: P = proxy.value(atY: from.y), let b: P = proxy.value(atY: to.y) { range.wrappedValue = min(a, b)...max(a, b) }
        }, end: {}))
    }
    public func chartAngleSelection<P: Plottable>(value: Binding<P?>) -> some View { self }
    public func chartGesture<G: Gesture>(_ gesture: @escaping (ChartProxy) -> G) -> some View {
        chartOverlay { proxy in Rectangle().fill(Color.clear).contentShape(Rectangle()).gesture(gesture(proxy)) }
    }

    // A chart shows all of its values at once here instead of a part one scrolls through.
    public func chartScrollableAxes(_ axes: Axis.Set) -> some View { self }
    public func chartXVisibleDomain<P: Plottable & Numeric>(length: P) -> some View { self }
    public func chartYVisibleDomain<P: Plottable & Numeric>(length: P) -> some View { self }
    public func chartScrollPosition<P: Plottable>(x: Binding<P>) -> some View { self }
    public func chartScrollPosition<P: Plottable>(y: Binding<P>) -> some View { self }
    public func chartScrollPosition<P: Plottable>(initialX: P) -> some View { self }
    public func chartScrollPosition<P: Plottable>(initialY: P) -> some View { self }
}
