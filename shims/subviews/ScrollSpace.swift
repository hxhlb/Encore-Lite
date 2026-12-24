import SwiftUI
import UIKit

// The coordinate space `.scrollView`, which iOS 16's scroll views do not have. Its origin is where their content rests, below the bars
// and margins around it, and its size is what is left between them. A view only knows its own place on the screen, so the scroll
// view is the innermost one of the window whose content that place is in.
@MainActor
enum ScrollSpace {
    private struct Weak { weak var scroll: UIScrollView? }
    private static var known: [Weak] = [], looked: CFTimeInterval = 0

    /// Deeper and later ones, which are in front, come last.
    private static func look() {
        looked = CACurrentMediaTime()
        known.removeAll()
        func walk(_ view: UIView) {
            if view.isHidden { return }
            if let scroll = view as? UIScrollView, !(scroll is UITextView) { known.append(Weak(scroll: scroll)) }
            for child in view.subviews { walk(child) }
        }
        for scene in UIApplication.shared.connectedScenes { for window in (scene as? UIWindowScene)?.windows ?? [] where !window.isHidden { walk(window) } }
    }
    private static func holds(_ scroll: UIScrollView, _ point: CGPoint, _ axis: Axis?) -> Bool {
        guard let window = scroll.window else { return false }
        if let axis, !scrolls(scroll, axis) { return false }
        let content = CGRect(origin: .zero, size: scroll.contentSize).union(scroll.bounds)
        return scroll.convert(content, to: window).insetBy(dx: -1, dy: -1).contains(point)
    }
    private static func scrolls(_ scroll: UIScrollView, _ axis: Axis) -> Bool {
        let inset = scroll.adjustedContentInset
        return axis == .horizontal ? scroll.contentSize.width + inset.left + inset.right > scroll.bounds.width + 0.5 || scroll.alwaysBounceHorizontal
            : scroll.contentSize.height + inset.top + inset.bottom > scroll.bounds.height + 0.5 || scroll.alwaysBounceVertical
    }
    static func scroll(around place: CGRect, axis: Axis? = nil) -> UIScrollView? {
        let point = CGPoint(x: place.midX, y: place.midY)
        guard point.x.isFinite, point.y.isFinite else { return nil }
        func find() -> UIScrollView? { known.last { $0.scroll.map { holds($0, point, axis) } ?? false }?.scroll }
        if CACurrentMediaTime() - looked < 0.5, let found = find() { return found }
        // Not more than once for a frame, however many views ask.
        if CACurrentMediaTime() - looked > 0.008 { look() }
        return find()
    }
    /// The space's rectangle on the screen.
    static func container(_ scroll: UIScrollView) -> CGRect { scroll.convert(scroll.bounds.inset(by: scroll.adjustedContentInset), to: scroll.window) }
}

/// For the coordinate spaces, which are a module of their own. `axis` is 0 for any, 1 horizontal, 2 vertical.
@_cdecl("encore_scroll_container")
public func encoreScrollContainer(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ axis: Int32, _ result: UnsafeMutablePointer<CGRect>) -> Bool {
    guard Thread.isMainThread else { return false }
    let found = MainActor.assumeIsolatedAnyway { () -> CGRect? in
        ScrollSpace.scroll(around: CGRect(x: x, y: y, width: width, height: height), axis: axis == 0 ? nil : axis == 1 ? .horizontal : .vertical).map(ScrollSpace.container)
    }
    guard let found else { return false }
    result.pointee = found
    return true
}
extension MainActor {
    /// On the main thread already; the check of newer systems for that is not there on iOS 16.
    static func assumeIsolatedAnyway<T>(_ work: @MainActor () -> T) -> T {
        withoutActuallyEscaping(work) { unsafeBitCast($0, to: (() -> T).self)() }
    }
}
