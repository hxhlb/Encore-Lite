// Charts one scrolls through (iOS 17): so much of the x axis is on screen, the rest beside it, and the y axis stays where it is.
// iOS 16 draws a chart whole. Here it is drawn as wide as all of its values need, inside a scroll view that covers the plot, over
// an ordinary copy of which only the axis shows. Module Charts.
import Charts
import SwiftUI
import UIKit

struct EncoreChartScroll: Equatable {
    var isHorizontal: Bool?
    var length: Double?
    var start: Double?                                      // where it begins, for the initial position or the app's binding
    var locate: ((ChartProxy) -> CGFloat?)?
    var report: ((ChartProxy, CGFloat) -> Void)?
    static func == (a: Self, b: Self) -> Bool { a.isHorizontal == b.isHorizontal && a.length == b.length && a.start == b.start && (a.locate == nil) == (b.locate == nil) }
    func filled(from other: Self) -> Self {
        Self(isHorizontal: isHorizontal ?? other.isHorizontal, length: length ?? other.length, start: start ?? other.start, locate: locate ?? other.locate, report: report ?? other.report)
    }
}
// The modifiers come in any order: those outside of chartScrollableAxes reach it through the environment, those inside as a preference.
private struct ScrollKey: EnvironmentKey, PreferenceKey {
    static let defaultValue = EncoreChartScroll()
    static func reduce(value: inout EncoreChartScroll, nextValue: () -> EncoreChartScroll) { value = value.filled(from: nextValue()) }
}
extension EnvironmentValues { fileprivate var chartScroll: EncoreChartScroll { get { self[ScrollKey.self] } set { self[ScrollKey.self] = newValue } } }
private struct Part: ViewModifier {
    let part: EncoreChartScroll
    func body(content: Content) -> some View {
        content.transformEnvironment(\.chartScroll) { $0 = part.filled(from: $0) }.transformPreference(ScrollKey.self) { $0 = $0.filled(from: part) }
    }
}

/// A value as a number: dates in seconds, as the visible length of a time axis is given.
private func number(_ value: Any) -> Double? {
    if let date = value as? Date { return date.timeIntervalSinceReferenceDate }
    if let value = value as? any BinaryFloatingPoint { return Double(value) }
    if let value = value as? any BinaryInteger { return Double(value) }
    return (value as? NSNumber)?.doubleValue
}

private struct Host<Chart: View>: View {
    let chart: Chart, axes: Axis.Set
    @Environment(\.chartScroll) private var outside
    @Environment(\.self) private var everything
    private var inside = State(initialValue: EncoreChartScroll())
    private var measured = State<Measure?>(initialValue: nil)
    private var box = State(initialValue: Box())
    struct Measure: Equatable { var plot: CGRect; var size: CGSize; var length: Double }
    final class Box { var proxy: ChartProxy?; weak var scroll: UIScrollView?; var watch: NSKeyValueObservation?; var placed = false; var reported: Double?; var ownAxis: Bool?; var touched = false }
    init(chart: Chart, axes: Axis.Set) { self.chart = chart; self.axes = axes }

    var body: some View {
        let settings = inside.wrappedValue.filled(from: outside)
        let wide = measured.wrappedValue.flatMap { m -> CGFloat? in
            guard axes.contains(.horizontal), let length = settings.length, length > 0, m.length > length * 1.001, m.plot.width > 20 else { return nil }
            return m.plot.width * min(m.length / length, 200)
        }
        ZStack(alignment: .topLeading) {
            chart.chartOverlay { proxy in measure(proxy) { measured.wrappedValue = $0 } }
                .mask(alignment: .topLeading) { if let m = measured.wrappedValue, wide != nil { axisArea(m) } else { Rectangle() } }
            if let wide, let m = measured.wrappedValue {
                ScrollView(.horizontal, showsIndicators: false) {
                    chart.chartOverlay { proxy in measure(proxy) { _ in
                        // The axis settles in a second pass: until the user scrolls, stay with the value, not the place.
                        box.wrappedValue.proxy = proxy
                        if !box.wrappedValue.touched { box.wrappedValue.placed = false }
                        place(settings)
                    } }
                        .modifier(MoreMarks(count: hasOwnAxis ? nil : Int(4 * wide / m.plot.width)))
                        .frame(width: wide + m.size.width - m.plot.width, height: m.size.height)
                        .offset(x: -m.plot.minX)
                        .frame(width: wide, height: m.size.height, alignment: .leading)
                        .background(Finder { found($0, settings) })
                }
                .frame(width: m.plot.width, height: m.size.height)
                .offset(x: m.plot.minX)
            }
        }
        .onPreferenceChange(ScrollKey.self) { inside.wrappedValue = $0 }
        .onChange(of: settings.start) { start in
            if let start, start != box.wrappedValue.reported { box.wrappedValue.placed = false; place(settings) }
        }
    }
    /// Whether the app says itself what the x axis shows. Only the environment's description tells.
    private var hasOwnAxis: Bool {
        if let known = box.wrappedValue.ownAxis { return known }
        let all = Mirror(reflecting: everything).children.map { "\($0.value)" }.joined()
        let axes = all.range(of: "ChartAxisConfigurationsKey").map { all[$0.upperBound...].prefix { $0 != "\n" } }.map(String.init)?.components(separatedBy: "EnvironmentPropertyKey<").first ?? ""
        let x = axes.components(separatedBy: "EncodableProperty.").first { $0.hasPrefix("x") } ?? ""       // up to the next axis
        let own = x.contains("marks: Optional") || x.contains("visibility: Optional")
        box.wrappedValue.ownAxis = own
        return own
    }
    /// Left and right of the plot, where a vertical axis is.
    private func axisArea(_ m: Measure) -> some View {
        HStack(spacing: 0) { Rectangle().frame(width: max(0, m.plot.minX)); Color.clear.frame(width: m.plot.width); Rectangle() }
            .frame(height: m.size.height + 40).offset(y: -20)       // the outermost labels stand half outside
    }
    private func measure(_ proxy: ChartProxy, _ done: @escaping (Measure) -> Void) -> some View {
        GeometryReader { geometry in
            let plot = geometry[proxy.plotAreaFrame]
            let now = Measure(plot: plot, size: geometry.size, length: span(proxy, plot.width))
            Color.clear.onAppear { done(now) }.onChange(of: now) { done($0) }
        }.allowsHitTesting(false)
    }
    private func span(_ proxy: ChartProxy, _ width: CGFloat) -> Double {
        if let a = proxy.value(atX: 0, as: Date.self), let b = proxy.value(atX: width, as: Date.self) { return abs(b.timeIntervalSince(a)) }
        if let a = proxy.value(atX: 0, as: Double.self), let b = proxy.value(atX: width, as: Double.self) { return abs(b - a) }
        if let a = proxy.value(atX: 0, as: Int.self), let b = proxy.value(atX: width, as: Int.self) { return Double(abs(b - a)) }
        return 0
    }
    private func found(_ scroll: UIScrollView, _ settings: EncoreChartScroll) {
        let box = box.wrappedValue
        guard box.scroll !== scroll else {
            if !box.touched { box.placed = false; place(settings) }      // laid out again
            return
        }
        box.scroll = scroll
        box.watch = scroll.observe(\.contentOffset) { scroll, _ in
            MainActor.assumeIsolated {
                guard scroll.isTracking || scroll.isDragging || scroll.isDecelerating, let proxy = box.proxy else { return }
                box.touched = true
                DispatchQueue.main.async { settings.report?(proxy, max(0, scroll.contentOffset.x) * proxy.plotAreaSize.width / max(1, scroll.contentSize.width)) }
            }
        }
        place(settings)
    }
    private func place(_ settings: EncoreChartScroll) {
        let box = box.wrappedValue
        guard !box.placed, let scroll = box.scroll, let proxy = box.proxy, scroll.contentSize.width > scroll.bounds.width, proxy.plotAreaSize.width > 0,
              let place = settings.locate?(proxy) else { return }
        box.placed = true
        let x = place * scroll.contentSize.width / proxy.plotAreaSize.width        // the proxy can be of the layout before
        scroll.contentOffset.x = min(max(0, x), scroll.contentSize.width - scroll.bounds.width)
    }
}
/// Marks for each part that is on screen, instead of as many for the whole width.
private struct MoreMarks: ViewModifier {
    let count: Int?
    func body(content: Content) -> some View { if let count { content.chartXAxis { AxisMarks(values: .automatic(desiredCount: max(4, count))) } } else { content } }
}
private struct Finder: UIViewRepresentable {
    let found: (UIScrollView) -> Void
    final class Probe: UIView {
        var found: ((UIScrollView) -> Void)?
        override func didMoveToWindow() { super.didMoveToWindow(); look() }
        override func layoutSubviews() { super.layoutSubviews(); look() }
        func look() {
            DispatchQueue.main.async { [weak self] in
                var node = self?.superview
                while let view = node, !(view is UIScrollView) { node = view.superview }
                if let scroll = node as? UIScrollView { self?.found?(scroll) }
            }
        }
    }
    func makeUIView(context: Context) -> Probe { let probe = Probe(); probe.isUserInteractionEnabled = false; return probe }
    func updateUIView(_ probe: Probe, context: Context) { probe.found = found; probe.look() }
}

extension View {
    nonisolated public func chartScrollableAxes(_ axes: Axis.Set) -> some View { Host(chart: self, axes: axes) }
    nonisolated public func chartXVisibleDomain<P: Plottable & Numeric>(length: P) -> some View { modifier(Part(part: .init(length: number(length)))) }
    nonisolated public func chartScrollPosition(initialX: some Plottable) -> some View {
        modifier(Part(part: .init(start: number(initialX), locate: { $0.position(forX: initialX) })))
    }
    nonisolated public func chartScrollPosition(x: Binding<some Plottable>) -> some View { modifier(Following(value: x)) }
    // Values that go up scroll with the page around the chart: these are shown whole.
    nonisolated public func chartYVisibleDomain<P: Plottable & Numeric>(length: P) -> some View { self }
    nonisolated public func chartScrollPosition(initialY: some Plottable) -> some View { self }
    nonisolated public func chartScrollPosition(y: Binding<some Plottable>) -> some View { self }
    nonisolated public func chartScrollTargetBehavior(_ behavior: some EncoreChartsScroll::ChartScrollTargetBehavior) -> some View { self }
}
private struct Following<P: Plottable>: ViewModifier {
    @Binding var value: P
    func body(content: Content) -> some View {
        content.modifier(Part(part: .init(start: number(value), locate: { $0.position(forX: value) }, report: { proxy, x in
            if let now: P = proxy.value(atX: x) { value = now }
        })))
    }
}

// MARK: Where a chart comes to rest: kept, but iOS 16's charts stop anywhere

@available(iOS 17.0, *)
@dynamicMemberLookup public struct ChartScrollTargetBehaviorContext {
    public let chartProxy: ChartProxy
    let context: ScrollTargetBehaviorContext
    public subscript<T>(dynamicMember keyPath: KeyPath<ScrollTargetBehaviorContext, T>) -> T { context[keyPath: keyPath] }
}
@available(iOS 17.0, *)
public protocol ChartScrollTargetBehavior: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: EncoreChartsScroll::ChartScrollTargetBehaviorContext)
}
@available(iOS 17.0, *)
extension EncoreChartsScroll::ChartScrollTargetBehavior { public func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) {} }
@available(iOS 17.0, *)
public struct ValueAlignedLimitBehavior {
    public static var automatic: Self { Self() }
    public static var always: Self { Self() }
    public static var never: Self { Self() }
}
@available(iOS 17.0, *)
public struct MajorValueAlignment<Value: Plottable> {
    public static func unit(_ unit: Value) -> Self where Value: Numeric { Self() }
    public static func matching(_ components: DateComponents) -> Self where Value == Date { Self() }
    public static var page: Self { Self() }
}
@available(iOS 17.0, *)
public struct ValueAlignedChartScrollTargetBehavior: EncoreChartsScroll::ChartScrollTargetBehavior {
    public typealias Limit = EncoreChartsScroll::ValueAlignedLimitBehavior
    nonisolated public init<T: Plottable & Numeric>(unit: T, majorAlignment: EncoreChartsScroll::MajorValueAlignment<T>? = nil, limitBehavior: EncoreChartsScroll::ValueAlignedLimitBehavior = .automatic) {}
    nonisolated public init(matching components: DateComponents, majorAlignment: EncoreChartsScroll::MajorValueAlignment<Date>? = nil, limitBehavior: EncoreChartsScroll::ValueAlignedLimitBehavior = .automatic) {}
    nonisolated public init<X: Plottable & Numeric, Y: Plottable & Numeric>(xUnit: X, yUnit: Y, xMajorAlignment: EncoreChartsScroll::MajorValueAlignment<X>? = nil, yMajorAlignment: EncoreChartsScroll::MajorValueAlignment<Y>? = nil, limitBehavior: EncoreChartsScroll::ValueAlignedLimitBehavior = .automatic) {}
    nonisolated public init(xMatching xComponents: DateComponents, yMatching yComponents: DateComponents, xMajorAlignment: EncoreChartsScroll::MajorValueAlignment<Date>? = nil, yMajorAlignment: EncoreChartsScroll::MajorValueAlignment<Date>? = nil, limitBehavior: EncoreChartsScroll::ValueAlignedLimitBehavior = .automatic) {}
    nonisolated public init<Y: Plottable & Numeric>(xMatching xComponents: DateComponents, yUnit: Y, xMajorAlignment: EncoreChartsScroll::MajorValueAlignment<Date>? = nil, yMajorAlignment: EncoreChartsScroll::MajorValueAlignment<Y>? = nil, limitBehavior: EncoreChartsScroll::ValueAlignedLimitBehavior = .automatic) {}
    nonisolated public init<X: Plottable & Numeric>(xUnit: X, yMatching yComponents: DateComponents, xMajorAlignment: EncoreChartsScroll::MajorValueAlignment<X>? = nil, yMajorAlignment: EncoreChartsScroll::MajorValueAlignment<Date>? = nil, limitBehavior: EncoreChartsScroll::ValueAlignedLimitBehavior = .automatic) {}
    public func updateTarget(_ target: inout ScrollTarget, context: EncoreChartsScroll::ChartScrollTargetBehaviorContext) {}
}
@available(iOS 17.0, *)
extension PagingScrollTargetBehavior: EncoreChartsScroll::ChartScrollTargetBehavior {
    public func updateTarget(_ target: inout ScrollTarget, context: EncoreChartsScroll::ChartScrollTargetBehaviorContext) {}
}
