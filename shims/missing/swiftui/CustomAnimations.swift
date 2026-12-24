// Animations an app computes itself (iOS 17). iOS 16 only runs its own curves, so the custom one is tried out once from 0 to 1
// and replaced by the timing curve or spring that comes closest.
import SwiftUI

@available(iOS 17.0, *)
@preconcurrency public protocol CustomAnimation: Hashable, Sendable {
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout EncoreSwiftUIMissing::AnimationContext<V>) -> V?
    func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: EncoreSwiftUIMissing::AnimationContext<V>) -> V?
    func shouldMerge<V: VectorArithmetic>(previous: Animation, value: V, time: TimeInterval,
                                          context: inout EncoreSwiftUIMissing::AnimationContext<V>) -> Bool
}
@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::CustomAnimation {
    public func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: EncoreSwiftUIMissing::AnimationContext<V>) -> V? { nil }
    public func shouldMerge<V: VectorArithmetic>(previous: Animation, value: V, time: TimeInterval,
                                                 context: inout EncoreSwiftUIMissing::AnimationContext<V>) -> Bool { false }
}

@available(iOS 17.0, *)
public protocol AnimationStateKey {
    associatedtype Value
    static var defaultValue: Value { get }
}
@available(iOS 17.0, *)
public struct AnimationState<Value: VectorArithmetic> {
    var storage: [ObjectIdentifier: Any] = [:]
    public init() {}
    public subscript<K: EncoreSwiftUIMissing::AnimationStateKey>(key: K.Type) -> K.Value {
        get { storage[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
        set { storage[ObjectIdentifier(key)] = newValue }
    }
}
@available(iOS 17.0, *)
public struct AnimationContext<Value: VectorArithmetic> {
    public var state: EncoreSwiftUIMissing::AnimationState<Value>
    public var isLogicallyComplete = false
    public var environment: EnvironmentValues { EnvironmentValues() }
    public func withState<T: VectorArithmetic>(_ state: EncoreSwiftUIMissing::AnimationState<T>) -> EncoreSwiftUIMissing::AnimationContext<T> {
        .init(state: state, isLogicallyComplete: isLogicallyComplete)
    }
}

extension Animation {
    /// The bezier curve through a function's values at a third and two thirds of its way, from (0, 0) to (1, 1).
    static func encoreCurve(duration: Double, _ value: (Double) -> Double) -> Animation {
        let (a, b) = (value(1 / 3.0), value(2 / 3.0))
        // With x-coordinates 1/3 and 2/3 a cubic's x is its parameter.
        let y1 = (18 * a - 9 * b + 2) / 6, y2 = (18 * b - 9 * a - 5) / 6
        guard y1.isFinite, y2.isFinite else { return .easeInOut(duration: duration) }
        return .timingCurve(1 / 3.0, y1, 2 / 3.0, y2, duration: duration)
    }

    @available(iOS 17.0, *)
    public init<A: EncoreSwiftUIMissing::CustomAnimation>(_ base: A) {
        var context = EncoreSwiftUIMissing::AnimationContext<Double>(state: .init())
        var values: [Double] = []
        let step = 1 / 60.0
        while values.count < 600, let value = base.animate(value: 1.0, time: Double(values.count) * step, context: &context) { values.append(value) }
        guard values.count > 1 else { self = .linear(duration: 0.01); return }
        let duration = Double(values.count) * step
        let peak = values.indices.max { values[$0] < values[$1] }!
        if values[peak] > 1.01, peak > 0 {
            // An overshoot of a damped spring tells its damping, the time of the first peak its period.
            let o = log(min(values[peak] - 1, 0.99))
            let damping = -o / sqrt(.pi * .pi + o * o)
            self = .spring(response: 2 * Double(peak) * step * sqrt(1 - damping * damping), dampingFraction: damping)
        } else {
            self = Animation.encoreCurve(duration: duration) { values[min(values.count - 1, Int($0 * Double(values.count)))] }
        }
    }

    @available(iOS 17.0, *)
    public static func timingCurve(_ curve: UnitCurve, duration: TimeInterval) -> Animation {
        encoreCurve(duration: duration) { curve.value(at: $0) }
    }

    @available(iOS 17.0, *)
    public func hash(into hasher: inout Hasher) { hasher.combine(description) }

    /// About how long it takes: iOS 16 has no public property for it, but the animation describes itself.
    var encoreDuration: Double {
        var speed = 1.0, delay = 0.0, found: Double?
        func look(_ value: Any, _ depth: Int) {
            for child in Mirror(reflecting: value).children {
                let number = (child.value as? Double) ?? (child.value as? CGFloat).map(Double.init)
                switch (child.label, number) {
                case ("duration", let n?), ("response", let n?), ("_duration", let n?): found = found ?? n
                case ("speed", let n?): speed *= n
                case ("delay", let n?): delay += n
                case ("stiffness", let n?) where found == nil && n > 0: found = 2 * .pi / sqrt(n)
                default: break
                }
                if depth < 6, number == nil { look(child.value, depth + 1) }
            }
        }
        look(self, 0)
        return min(30, max(0.02, delay + (found ?? 0.35) / max(0.05, speed)))
    }
}

@available(iOS 17.0, *)
extension UnitCurve {
    public func velocity(at progress: Double) -> Double {
        let (a, b) = (max(0, progress - 0.001), min(1, progress + 0.001))
        return (value(at: b) - value(at: a)) / (b - a)
    }
}

extension UIView {
    @available(iOS 18.0, *)
    @MainActor public static func animate(_ animation: Animation, changes: () -> Void, completion: (() -> Void)? = nil) {
        withoutActuallyEscaping(changes) { changes in
            UIView.animate(withDuration: animation.encoreDuration, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState],
                           animations: changes, completion: { _ in completion?() })
        }
    }
}
