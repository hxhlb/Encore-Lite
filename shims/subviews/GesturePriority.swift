#if ENCORE_MOBILE
import SwiftUI

// A long press with priority over a button, `Button(…).highPriorityGesture(LongPressGesture(…).onEnded { … })`. Since iOS
// 18 a short tap makes the long press fail and the button gets it. On iOS 16 the button never does: Claude's "+" did
// nothing. Here the press is recognized beside the button instead, and once it has succeeded the button is shut off until
// the finger lifts, so that a long press does not also run the button's action. `forced.txt` sends apps here.
private protocol LongPressBased {}
extension LongPressGesture: LongPressBased {}
extension _EndedGesture: LongPressBased where Content: LongPressBased {}
extension _ChangedGesture: LongPressBased where Content: LongPressBased {}
extension GestureStateGesture: LongPressBased where Base: LongPressBased {}

private func longPress(in gesture: Any, depth: Int = 0) -> LongPressGesture? {
    if let press = gesture as? LongPressGesture { return press }
    guard depth < 6 else { return nil }
    for child in Mirror(reflecting: gesture).children {
        if let press = longPress(in: child.value, depth: depth + 1) { return press }
    }
    return nil
}

// The gesture is erased. With its own type in it, iOS 16's runtime would look up that type's conformance to Gesture to
// name the result of the calls below, and an app may have left the record out: Claude ended at launch.
private struct LongPressPriority: ViewModifier {
    let gesture: AnyGesture<Void>
    let mask: GestureMask
    let press: LongPressGesture
    @GestureState private var held = false

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(TapGesture(), including: held ? .gesture : .subviews)
            .simultaneousGesture(gesture, including: mask)
            .simultaneousGesture(press.sequenced(before: DragGesture(minimumDistance: 0))
                .updating($held) { value, held, _ in if case .second = value { held = true } }, including: mask)
    }
}

private struct GesturePriority: ViewModifier {
    let gesture: AnyGesture<Void>
    let mask: GestureMask
    let press: LongPressGesture?

    @ViewBuilder func body(content: Content) -> some View {
        if let press {
            content.modifier(LongPressPriority(gesture: gesture, mask: mask, press: press))
        } else {
            content.highPriorityGesture(gesture, including: mask)
        }
    }
}

extension View {
    public func encoreHighPriorityGesture<T: Gesture>(_ gesture: T, including mask: GestureMask) -> some View {
        modifier(GesturePriority(gesture: AnyGesture(gesture.map { _ in }), mask: mask,
                                 press: T.self is any LongPressBased.Type ? longPress(in: gesture) : nil))
    }
}
#endif
