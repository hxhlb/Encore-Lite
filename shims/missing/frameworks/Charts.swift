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

// iOS 16's charts have no polar coordinates. Each slice is a mark over the whole plot, cut to shape: that keeps the styles, the
// legend and the order of the chart. A slice's place depends on all of them, and a chart lays out every mark before it draws
// the first, so the values are collected in the one pass and used in the other.
final class EncorePie {
    var values: [Double] = []
    var drawn = 0
    static var current = EncorePie()
}
struct EncoreSlice: Shape {
    let pie: EncorePie
    let index: Int
    let inner, outer: MarkDimension
    let inset: CGFloat

    private static func length(_ dimension: MarkDimension, of radius: CGFloat, otherwise: CGFloat) -> CGFloat {
        for child in Mirror(reflecting: dimension).children {
            for part in [child] + Array(Mirror(reflecting: child.value).children) {
                guard let number = (part.value as? CGFloat) ?? (part.value as? Double).map({ CGFloat($0) }) else { continue }
                switch part.label {
                case "ratio": return radius * number
                case "inset": return radius - number
                default: return number
                }
            }
        }
        return otherwise
    }
    func path(in rect: CGRect) -> Path {
        let total = pie.values.reduce(0, +), radius = min(rect.width, rect.height) / 2
        guard index < pie.values.count, total > 0, radius > 0 else { return Path() }
        let from = pie.values[..<index].reduce(0, +) / total * 2 * .pi - .pi / 2, to = from + pie.values[index] / total * 2 * .pi
        let far = max(1, Self.length(outer, of: radius, otherwise: radius)), near = max(0, min(far, Self.length(inner, of: radius, otherwise: 0)))
        let center = CGPoint(x: rect.midX, y: rect.midY)
        func cut(_ r: CGFloat) -> Double { r > inset ? min((to - from) / 2, asin(Double(inset / r))) : (to - from) / 2 }
        var path = Path()
        path.addArc(center: center, radius: far, startAngle: .radians(from + cut(far)), endAngle: .radians(to - cut(far)), clockwise: false)
        if near > 0 {
            path.addArc(center: center, radius: near, startAngle: .radians(to - cut(near)), endAngle: .radians(from + cut(near)), clockwise: true)
        } else {
            let middle = (from + to) / 2, away = to - from < 2 * .pi - 0.001 && inset > 0 ? Double(inset) / max(0.2, sin((to - from) / 2)) : 0
            path.addLine(to: CGPoint(x: center.x + cos(middle) * away, y: center.y + sin(middle) * away))
        }
        path.closeSubpath()
        return path
    }
}
public struct SectorMark: ChartContent {
    let value: Double
    let inner, outer: MarkDimension
    let inset: CGFloat
    public init(angle: PlottableValue<some Plottable>, innerRadius: MarkDimension = .automatic, outerRadius: MarkDimension = .automatic,
                angularInset: CGFloat? = nil) {
        func number(_ value: Any, _ depth: Int) -> Double? {
            switch value {
            case let v as Double: return v
            case let v as any BinaryInteger: return Double(v)
            case let v as any BinaryFloatingPoint: return Double(v)
            case let v as Decimal: return NSDecimalNumber(decimal: v).doubleValue
            default: break
            }
            guard depth < 5 else { return nil }
            for child in Mirror(reflecting: value).children where child.label != "label" { if let found = number(child.value, depth + 1) { return found } }
            return nil
        }
        value = max(0, number(angle, 0) ?? 0)
        (inner, outer, inset) = (innerRadius, outerRadius, angularInset ?? 0)
    }
    public var body: Never { fatalError() }
    private func slice(_ pie: EncorePie, _ index: Int) -> some ChartContent {
        RectangleMark().clipShape(EncoreSlice(pie: pie, index: index, inner: inner, outer: outer, inset: inset))
    }
    private static func layout<C: ChartContent>(_ content: C, _ inputs: _ChartContentLayoutInputs) { C._layoutChartContent(content, inputs) }
    private static func render<C: ChartContent>(_ content: C, _ inputs: _ChartContentRenderInputs) -> _ChartContentRenderOutputs {
        C._renderChartContent(content, inputs)
    }
    public static func _layoutChartContent(_ content: SectorMark, _ inputs: _ChartContentLayoutInputs) {
        if EncorePie.current.drawn > 0 { EncorePie.current = EncorePie() }
        let pie = EncorePie.current
        pie.values.append(content.value)
        layout(content.slice(pie, pie.values.count - 1), inputs)
    }
    public static func _renderChartContent(_ content: SectorMark, _ inputs: _ChartContentRenderInputs) -> _ChartContentRenderOutputs {
        let pie = EncorePie.current
        defer { pie.drawn += 1 }
        return render(content.slice(pie, pie.values.isEmpty ? 0 : pie.drawn % pie.values.count), inputs)
    }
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
