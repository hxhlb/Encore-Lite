import SwiftUI
import Observation

/// Tips of which one is shown at a time (iOS 18).
public final class TipGroup: Observation.Observable, @unchecked Sendable {
    public enum Priority: Hashable, Sendable { case firstAvailable, ordered }
    private let priority: Priority, tips: [any Tip]
    private let registrar = Observation.ObservationRegistrar()
    private let lock = NSLock()
    private var current: (any Tip)?, isKnown = false
    private var token: NSObjectProtocol?

    public init(_ priority: Priority = .firstAvailable, @Tips.GroupBuilder _ builder: () -> [any Tip]) {
        self.priority = priority
        tips = builder()
        token = NotificationCenter.default.addObserver(forName: Store.changed, object: nil, queue: .main) { [weak self] _ in self?.look() }
    }
    deinit { token.map(NotificationCenter.default.removeObserver) }

    /// The tip on screen stays until it is invalidated: to have been shown counts against its own limits.
    private func next() -> (any Tip)? {
        if let current, current.valid { return current }
        switch priority {
        case .firstAvailable: return tips.first { $0.shouldDisplay }
        case .ordered: return tips.first { if case .invalidated = $0.status { false } else { true } }.flatMap { $0.shouldDisplay ? $0 : nil }
        }
    }
    private func look() {
        let found = next(), old = lock.withLock { current }
        guard found?.id != old?.id || !lock.withLock({ isKnown }) else { return }
        // No key path: `any Tip` is not Hashable, and the registrar asks for the object's own property only.
        registrar.withMutation(of: self, keyPath: \.version) { lock.withLock { current = found; isKnown = true; changes += 1 } }
    }
    private var changes = 0
    private var version: Int { lock.withLock { changes } }

    @MainActor public var currentTip: (any Tip)? {
        registrar.access(self, keyPath: \.version)
        if !lock.withLock({ isKnown }) {
            let found = next()
            lock.withLock { current = found; isKnown = true }
        }
        return lock.withLock { current }
    }
    public var currentTipUpdates: some AsyncSequence<any Tip, Never> {
        AsyncStream<any Tip> { continuation in
            var last: String?
            let report = { [weak self] in
                guard let self else { return continuation.finish() }
                self.look()
                let now = self.lock.withLock { self.current }
                guard let now, now.id != last else { last = now?.id; return }
                last = now.id
                continuation.yield(now)
            }
            let token = NotificationCenter.default.addObserver(forName: Store.changed, object: nil, queue: .main) { _ in report() }
            continuation.onTermination = { _ in NotificationCenter.default.removeObserver(token) }
            DispatchQueue.main.async(execute: report)
        }
    }
}
extension Tips {
    @resultBuilder public struct GroupBuilder: Sendable {
        public static func buildBlock() -> [any Tip] { [] }
        public static func buildBlock(_ components: any Tip...) -> [any Tip] { components }
        public static func buildPartialBlock(first: any Tip) -> [any Tip] { [first] }
        public static func buildPartialBlock(first: [any Tip]) -> [any Tip] { first }
        public static func buildPartialBlock(accumulated: [any Tip], next: any Tip) -> [any Tip] { accumulated + [next] }
        public static func buildPartialBlock(accumulated: [any Tip], next: [any Tip]) -> [any Tip] { accumulated + next }
        public static func buildPartialBlock(first: Void) -> [any Tip] { [] }
        public static func buildPartialBlock(first: Never) -> [any Tip] {}
        public static func buildIf(_ element: [any Tip]?) -> [any Tip] { element ?? [] }
        public static func buildEither(first: [any Tip]) -> [any Tip] { first }
        public static func buildEither(second: [any Tip]) -> [any Tip] { second }
        public static func buildArray(_ components: [[any Tip]]) -> [any Tip] { components.flatMap { $0 } }
    }
}
