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
