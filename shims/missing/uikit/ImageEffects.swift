// Symbol effects on UIImageView and UIBarButtonItem (iOS 17). iOS 16 cannot animate the layers of a symbol, so the whole
// picture moves the way the effect is meant to look, as in ../swiftui/SymbolEffects.swift.
import Symbols
import UIKit

public typealias UISymbolEffectCompletion = (UISymbolEffectCompletionContext) -> Void
@MainActor public struct UISymbolEffectCompletionContext {
    public let isFinished: Bool
    public weak var sender: AnyObject?
    public let effect: any SymbolEffect
}

private struct Motion {
    var kind = "", variant = "", custom = 0.0, speed = 1.0, repeats: Int?, forever = false
    init(_ effect: any SymbolEffect, _ options: SymbolEffectOptions) {
        func read(_ value: Any, _ take: (String?, Any) -> Void) { for child in Mirror(reflecting: value).children { take(child.label, child.value) } }
        read(effect.configuration) { label, value in
            switch label {
            case "encoreKind": kind = value as? String ?? ""
            case "encoreVariant": variant = value as? String ?? ""
            case "encoreAngle": custom = value as? Double ?? 0
            default: break
            }
        }
        read(options) { label, value in
            switch label {
            case "encoreSpeed": speed = max(0.05, value as? Double ?? 1)
            case "encoreRepeats": repeats = value as? Int
            case "encoreForever": forever = value as? Bool ?? false
            default: break
            }
        }
    }
    /// Whether the effect stays on until it is removed.
    var isLasting: Bool { ["pulse", "variableColor", "breathe", "rotate", "wiggle"].contains(kind) }

    var animation: CAAnimation? {
        func move(_ path: String, _ values: [Any], _ duration: Double) -> CAKeyframeAnimation {
            let made = CAKeyframeAnimation(keyPath: path)
            made.values = values
            made.duration = duration / speed
            made.timingFunctions = values.dropFirst().map { _ in CAMediaTimingFunction(name: .easeInEaseOut) }
            return made
        }
        func both(_ animations: [CAAnimation]) -> CAAnimation {
            let made = CAAnimationGroup()
            made.animations = animations
            made.duration = animations.map(\.duration).max() ?? 0
            return made
        }
        switch kind {
        case "bounce": return move("transform.scale", [1, variant == "down" ? 0.85 : 1.18, 1], 0.4)
        case "pulse", "variableColor": return move("opacity", [1, 0.35, 1], 1.4)
        case "breathe": return both([move("transform.scale", [1, 1.12, 1], 2), move("opacity", [1, variant == "plain" ? 1 : 0.7, 1], 2)])
        case "rotate":
            let made = CABasicAnimation(keyPath: "transform.rotation.z")
            made.fromValue = 0
            made.toValue = variant == "counterClockwise" ? -2 * Double.pi : 2 * Double.pi
            made.duration = 1 / speed
            return made
        case "wiggle":
            switch variant {
            case "left", "right", "forward", "backward": return move("transform.translation.x", [0, -3, 3, -2, 2, 0], 0.5)
            case "up", "down": return move("transform.translation.y", [0, -3, 3, -2, 2, 0], 0.5)
            default: return move("transform.rotation.z", [0, 0.2, -0.2, 0.12, -0.12, 0], 0.5)
            }
        default: return nil
        }
    }
}
private final class Ended: NSObject, CAAnimationDelegate {
    let done: (Bool) -> Void
    init(_ done: @escaping (Bool) -> Void) { self.done = done }
    func animationDidStop(_ animation: CAAnimation, finished: Bool) { done(finished) }
}

@MainActor private func add(_ effect: any SymbolEffect, _ options: SymbolEffectOptions, _ animated: Bool, lasting: Bool, to view: UIView?, _ sender: AnyObject, _ completion: UISymbolEffectCompletion?) {
    let motion = Motion(effect, options)
    let done: (Bool) -> Void = { finished in MainActor.assumeIsolated { completion?(UISymbolEffectCompletionContext(isFinished: finished, sender: sender, effect: effect)) } }
    guard let view else { done(false); return }
    let change: () -> Void
    switch motion.kind {
    case "scale": change = { view.transform = .init(scaleX: motion.variant == "down" ? 0.8 : 1.2, y: motion.variant == "down" ? 0.8 : 1.2) }
    case "disappear": change = { view.alpha = 0 }
    case "appear": change = { view.alpha = 1; view.transform = .identity }
    default:
        guard let animation = motion.animation, animated, !UIAccessibility.isReduceMotionEnabled else { done(true); return }
        if lasting && motion.isLasting && motion.repeats == nil || motion.forever { animation.repeatCount = .infinity } else { animation.repeatCount = Float(motion.repeats ?? 1) }
        animation.delegate = Ended(done)
        view.layer.add(animation, forKey: "encore." + motion.kind)
        return
    }
    if animated { UIView.animate(withDuration: 0.3 / motion.speed, animations: change, completion: done) } else { change(); done(true) }
}
@MainActor private func remove(_ effect: (any SymbolEffect)?, _ options: SymbolEffectOptions, _ animated: Bool, from view: UIView?, _ sender: AnyObject, _ completion: UISymbolEffectCompletion?) {
    guard let view else { return }
    let kind = effect.map { Motion($0, options).kind }
    for key in view.layer.animationKeys() ?? [] where key.hasPrefix("encore.") && (kind == nil || key == "encore." + kind!) { view.layer.removeAnimation(forKey: key) }
    let back = { if kind == nil || kind == "scale" { view.transform = .identity }; if kind == nil || kind == "disappear" { view.alpha = 1 } }
    let done: (Bool) -> Void = { finished in MainActor.assumeIsolated { if let effect { completion?(UISymbolEffectCompletionContext(isFinished: finished, sender: sender, effect: effect)) } } }
    if animated { UIView.animate(withDuration: 0.25, animations: back, completion: done) } else { back(); done(true) }
}

extension UIImageView {
    @MainActor public func addSymbolEffect(_ effect: some SymbolEffect & DiscreteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true, completion: UISymbolEffectCompletion? = nil) {
        add(effect, options, animated, lasting: false, to: self, self, completion)
    }
    @MainActor public func addSymbolEffect(_ effect: some SymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true, completion: UISymbolEffectCompletion? = nil) {
        add(effect, options, animated, lasting: true, to: self, self, completion)
    }
    @MainActor public func addSymbolEffect(_ effect: some SymbolEffect & DiscreteSymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true, completion: UISymbolEffectCompletion? = nil) {
        add(effect, options, animated, lasting: true, to: self, self, completion)
    }
    @MainActor public func removeSymbolEffect(ofType effect: some SymbolEffect & DiscreteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true, completion: UISymbolEffectCompletion? = nil) {
        remove(effect, options, animated, from: self, self, completion)
    }
    @MainActor public func removeSymbolEffect(ofType effect: some SymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true, completion: UISymbolEffectCompletion? = nil) {
        remove(effect, options, animated, from: self, self, completion)
    }
    @MainActor public func removeSymbolEffect(ofType effect: some SymbolEffect & DiscreteSymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true, completion: UISymbolEffectCompletion? = nil) {
        remove(effect, options, animated, from: self, self, completion)
    }
    @MainActor public func removeAllSymbolEffects(options: SymbolEffectOptions = .default, animated: Bool = true) { remove(nil, options, animated, from: self, self, nil) }
    @MainActor public func setSymbolImage(_ image: UIImage, contentTransition: some SymbolEffect & ContentTransitionSymbolEffect, options: SymbolEffectOptions = .default, completion: UISymbolEffectCompletion? = nil) {
        UIView.transition(with: self, duration: 0.25, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.image = image } completion: { finished in
            completion?(UISymbolEffectCompletionContext(isFinished: finished, sender: self, effect: contentTransition))
        }
    }
}
extension UIBarButtonItem {
    @MainActor private var shown: UIView? {
        guard let view = value(forKey: "view") as? UIView else { return nil }
        func picture(_ view: UIView) -> UIView? { (view as? UIImageView).flatMap { $0.image != nil ? $0 : nil } ?? view.subviews.lazy.compactMap(picture).first }
        return picture(view) ?? view
    }
    @MainActor public func addSymbolEffect(_ effect: some SymbolEffect & DiscreteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true) {
        add(effect, options, animated, lasting: false, to: shown, self, nil)
    }
    @MainActor public func addSymbolEffect(_ effect: some SymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true) {
        add(effect, options, animated, lasting: true, to: shown, self, nil)
    }
    @MainActor public func addSymbolEffect(_ effect: some SymbolEffect & DiscreteSymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true) {
        add(effect, options, animated, lasting: true, to: shown, self, nil)
    }
    @MainActor public func removeSymbolEffect(ofType effect: some SymbolEffect & DiscreteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true) { remove(effect, options, animated, from: shown, self, nil) }
    @MainActor public func removeSymbolEffect(ofType effect: some SymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true) { remove(effect, options, animated, from: shown, self, nil) }
    @MainActor public func removeSymbolEffect(ofType effect: some SymbolEffect & DiscreteSymbolEffect & IndefiniteSymbolEffect, options: SymbolEffectOptions = .default, animated: Bool = true) { remove(effect, options, animated, from: shown, self, nil) }
    @MainActor public func removeAllSymbolEffects(options: SymbolEffectOptions = .default, animated: Bool = true) { remove(nil, options, animated, from: shown, self, nil) }
    @MainActor public func setSymbolImage(_ image: UIImage, contentTransition: some SymbolEffect & ContentTransitionSymbolEffect, options: SymbolEffectOptions = .default) { self.image = image }
}
