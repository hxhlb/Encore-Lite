// What symbolEffect(_:options:isActive:) and symbolEffect(_:options:value:) add to a view, compiled into apps by name.
// iOS 16 cannot animate the layers of a symbol, so the whole view moves the way the effect is meant to look.
import SwiftUI
import Symbols

@available(iOS 17.0, *)
struct EncoreSymbolMotion: Equatable {
    var scale = 1.0, angle = 0.0, opacity = 1.0, x = 0.0, y = 0.0

    /// Seconds for one move at normal speed.
    var duration = 0.3
    /// Effects that are a state rather than a movement.
    var stays = false
    /// Turns in one direction instead of going back and forth.
    var turns = false

    // The configuration belongs to frameworks/Symbols.swift; the SDK's declaration of the type has no public fields.
    init(_ configuration: SymbolEffectConfiguration) {
        var kind = "", variant = "", custom = 0.0
        for child in Mirror(reflecting: configuration).children {
            switch child.label {
            case "encoreKind": kind = child.value as? String ?? ""
            case "encoreVariant": variant = child.value as? String ?? ""
            case "encoreAngle": custom = child.value as? Double ?? 0
            default: break
            }
        }
        switch kind {
        case "bounce": scale = variant == "down" ? 0.85 : 1.18; duration = 0.18
        case "pulse", "variableColor": opacity = 0.35; duration = 0.7
        case "breathe": scale = 1.12; opacity = variant == "plain" ? 1 : 0.7; duration = 1
        case "rotate": angle = variant == "counterClockwise" ? -360 : 360; duration = 1; turns = true
        case "wiggle":
            duration = 0.12
            switch variant {
            case "left", "backward": x = -3
            case "right", "forward": x = 3
            case "up": y = -3
            case "down": y = 3
            case "counterClockwise": angle = -12
            case "custom": x = 3 * cos(custom * .pi / 180); y = 3 * sin(custom * .pi / 180)
            default: angle = 12
            }
        case "scale": scale = variant == "down" ? 0.8 : 1.2; stays = true
        case "disappear": scale = variant == "" ? 0.9 : 0.6; opacity = 0; stays = true
        case "appear": stays = true
        default: break
        }
    }
    init() {}
}

@available(iOS 17.0, *)
struct EncoreSymbolOptions {
    var speed = 1.0, repeats: Int?, delay = 0.0
    init(_ options: SymbolEffectOptions) {
        for child in Mirror(reflecting: options).children {
            switch child.label {
            case "encoreSpeed": speed = max(0.05, child.value as? Double ?? 1)
            case "encoreRepeats": repeats = child.value as? Int
            case "encoreDelay": delay = child.value as? Double ?? 0
            default: break
            }
        }
    }
}

@available(iOS 17.0, *)
private struct EncoreSymbolPose: ViewModifier {
    let motion: EncoreSymbolMotion
    func body(content: Content) -> some View {
        content.scaleEffect(motion.scale).rotationEffect(.degrees(motion.angle)).opacity(motion.opacity)
            .offset(x: motion.x, y: motion.y)
    }
}

@available(iOS 17.0, *)
private struct EncoreSymbolLoop: ViewModifier {
    let motion: EncoreSymbolMotion
    let options: EncoreSymbolOptions
    let isActive: Bool
    private var moved = State(initialValue: false)
    private var reduceMotion = Environment(\.accessibilityReduceMotion)
    init(_ configuration: SymbolEffectConfiguration, _ options: SymbolEffectOptions, _ isActive: Bool) {
        motion = EncoreSymbolMotion(configuration)
        self.options = EncoreSymbolOptions(options)
        self.isActive = isActive
    }

    private var animation: Animation {
        let once = (motion.turns ? Animation.linear(duration: motion.duration) : .easeInOut(duration: motion.duration)).speed(options.speed)
        guard !motion.stays else { return once }
        // A finite count goes there and back; it ends where it began when it is even.
        if let count = options.repeats { return once.repeatCount(max(1, motion.turns ? count : count * 2), autoreverses: !motion.turns) }
        return once.repeatForever(autoreverses: !motion.turns)
    }

    func body(content: Content) -> some View {
        content.modifier(EncoreSymbolPose(motion: moved.wrappedValue ? motion : EncoreSymbolMotion()))
            .onAppear { if isActive { start() } }
            .onChange(of: isActive) { $0 ? start() : stop() }
            .onDisappear { moved.wrappedValue = false }
    }
    private func start() {
        guard motion.stays || !reduceMotion.wrappedValue else { return }
        if motion.stays { withAnimation(animation) { moved.wrappedValue = true } }
        else { DispatchQueue.main.async { withAnimation(animation) { moved.wrappedValue = true } } }
    }
    private func stop() { withAnimation(.easeOut(duration: 0.2)) { moved.wrappedValue = false } }
}

@available(iOS 17.0, *)
private struct EncoreSymbolOnce<Value: Equatable>: ViewModifier {
    let motion: EncoreSymbolMotion
    let options: EncoreSymbolOptions
    let value: Value
    private var pose = State(initialValue: EncoreSymbolMotion())
    private var running = State<Task<Void, Never>?>(initialValue: nil)
    private var reduceMotion = Environment(\.accessibilityReduceMotion)
    init(_ configuration: SymbolEffectConfiguration, _ options: SymbolEffectOptions, _ value: Value) {
        motion = EncoreSymbolMotion(configuration)
        self.options = EncoreSymbolOptions(options)
        self.value = value
    }
    func body(content: Content) -> some View {
        content.modifier(EncoreSymbolPose(motion: pose.wrappedValue))
            .onChange(of: value) { _ in if !reduceMotion.wrappedValue { play() } }
            .onDisappear { running.wrappedValue?.cancel() }
    }
    private func play() {
        running.wrappedValue?.cancel()
        let half = motion.duration / options.speed
        running.wrappedValue = Task { @MainActor in
            for _ in 0..<min(20, max(1, options.repeats ?? 1)) {
                pose.wrappedValue = EncoreSymbolMotion()
                withAnimation(motion.turns ? .easeInOut(duration: half) : .easeOut(duration: half)) { pose.wrappedValue = motion }
                try? await Task.sleep(nanoseconds: UInt64(half * 1e9))
                if Task.isCancelled { return }
                if motion.turns { pose.wrappedValue = EncoreSymbolMotion() }        // a full turn ends where it began
                else { withAnimation(.spring(response: half * 2, dampingFraction: 0.5)) { pose.wrappedValue = EncoreSymbolMotion() } }
                try? await Task.sleep(nanoseconds: UInt64((half + options.delay) * 1e9))
                if Task.isCancelled { return }
            }
        }
    }
}

// The stored properties are Apple's: apps fill them in themselves.
@available(iOS 17.0, *)
@frozen public struct _IndefiniteSymbolEffectModifier: ViewModifier {
    @usableFromInline var config: SymbolEffectConfiguration
    @usableFromInline var options: SymbolEffectOptions
    @usableFromInline var isActive: Bool
    public func body(content: Content) -> some View { content.modifier(EncoreSymbolLoop(config, options, isActive)) }
}

@available(iOS 17.0, *)
@frozen public struct _DiscreteSymbolEffectModifier<T: Equatable>: ViewModifier {
    @usableFromInline var config: SymbolEffectConfiguration
    @usableFromInline var options: SymbolEffectOptions
    @usableFromInline var value: T
    public func body(content: Content) -> some View { content.modifier(EncoreSymbolOnce(config, options, value)) }
}

@available(iOS 17.0, *)
@frozen public struct _ConditionalSymbolEffectModifier: ViewModifier {
    @usableFromInline var config: SymbolEffectConfiguration
    @usableFromInline var options: SymbolEffectOptions
    @usableFromInline var condition: Bool
    public func body(content: Content) -> some View { content.modifier(EncoreSymbolLoop(config, options, condition)) }
}
