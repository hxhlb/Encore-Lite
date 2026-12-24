#if ENCORE_MOBILE
import SwiftUI
import UIKit

// Since iOS 17, updateUIView(_:context:) and updateUIViewController(_:context:) run under Observation: when a value they
// read from an @Observable model changes, SwiftUI calls them again. iOS 16 does not, and it calls them outside the
// attribute that the registrar would record (Graph.c), so the change was lost. Claude's web pages never loaded: the
// address arrives after the first update.
//
// An app's representable enters the graph through its protocol's _makeView, which iOS 16 exports. `forced.txt` sends that
// call here. The type's witness table, which the runtime keeps in writable memory, then gets these versions of "update"
// and "dismantle". A repeated update uses the view value and context of the last one, as nothing else has changed.

@_silgen_name("encoreTrackUpdate")
private func trackUpdate(_ update: () -> Void, _ changed: () -> @Sendable () -> Void)

private typealias WitnessTable = UnsafeMutablePointer<UnsafeRawPointer?>
@_silgen_name("encoreRepresentableSlots")
private func representableSlots(_ controller: Bool, _ update: UnsafeMutablePointer<Int>, _ dismantle: UnsafeMutablePointer<Int>,
                                _ tracked: UnsafeMutablePointer<UnsafeRawPointer?>) -> Bool
@_silgen_name("encoreSetRepresentableTarget") private func setTarget(_ function: UnsafeRawPointer?)

private struct Original { let update, dismantle: UnsafeRawPointer? }
private let lock = NSLock()
private var originals: [UnsafeRawPointer: Original] = [:]

private func original(_ table: WitnessTable) -> Original? {
    lock.lock(); defer { lock.unlock() }
    return originals[UnsafeRawPointer(table)]
}

private func track(_ table: WitnessTable, controller: Bool) {
    lock.lock(); defer { lock.unlock() }
    guard originals[UnsafeRawPointer(table)] == nil else { return }
    var update = 0, dismantle = 0, tracked: (UnsafeRawPointer?, UnsafeRawPointer?) = (nil, nil), image = Dl_info()
    let known = withUnsafeMutablePointer(to: &tracked) {
        $0.withMemoryRebound(to: UnsafeRawPointer?.self, capacity: 2) { representableSlots(controller, &update, &dismantle, $0) }
    }
    // A table that lies inside a binary is read-only. Only a type compiled together with SwiftUI has one.
    guard known, dladdr(table, &image) == 0 else { return }
    originals[UnsafeRawPointer(table)] = Original(update: table[update], dismantle: table[dismantle])
    table[dismantle] = tracked.1
    table[update] = tracked.0
}

// The last update of one UIKit object by one type. It lives as long as the object, or until it is dismantled: the
// context holds the coordinator, which often holds the object.
@MainActor private final class LastUpdate {
    var pass = 0
    var repeatUpdate: (() -> Void)?

    static var key: UInt8 = 0
    static func of(_ object: AnyObject, _ table: WitnessTable) -> LastUpdate {
        let all = objc_getAssociatedObject(object, &key) as? NSMutableDictionary ?? NSMutableDictionary()
        if all.count == 0 { objc_setAssociatedObject(object, &key, all, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
        let type = NSNumber(value: UInt(bitPattern: table))
        if let found = all[type] as? LastUpdate { return found }
        let made = LastUpdate()
        all[type] = made
        return made
    }

    func run(_ update: () -> Void, again: @escaping () -> Void) {
        pass += 1
        let current = pass
        repeatUpdate = nil
        trackUpdate(update) {
            // Reached only if the update read a model.
            repeatUpdate = again
            return { [weak self] in
                DispatchQueue.main.async {
                    guard let self, self.pass == current else { return }     // SwiftUI has updated it since
                    self.repeatUpdate?()
                }
            }
        }
    }

    func stop() {
        pass += 1
        repeatUpdate = nil
    }
}

@MainActor private func resize(_ view: UIView?) {
    guard let host = view?.superview, NSStringFromClass(type(of: host)).contains("PlatformViewHost") else { return }
    host.invalidateIntrinsicContentSize()
}

extension UIViewRepresentable {
    private static var table: WitnessTable {
        unsafeBitCast(Self.self as any UIViewRepresentable.Type, to: (UnsafeRawPointer, WitnessTable).self).1
    }

    @_silgen_name("encoreOriginalViewMake")
    private static func originalMake(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs
    @_silgen_name("encoreTrackedViewMake")
    public static func encoreMake(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        track(table, controller: false)
        return originalMake(view: view, inputs: inputs)
    }

    @_silgen_name("encoreOriginalViewUpdate")
    @MainActor private func originalUpdate(_ uiView: UIViewType, context: Context)
    @_silgen_name("encoreTrackedViewUpdate")
    @MainActor public func encoreUpdate(_ uiView: UIViewType, context: Context) {
        let table = Self.table
        guard let original = original(table) else { return }
        LastUpdate.of(uiView, table).run {
            setTarget(original.update)
            originalUpdate(uiView, context: context)
        } again: { [weak uiView] in
            guard let uiView else { return }
            encoreUpdate(uiView, context: context)
            resize(uiView)
        }
    }

    @_silgen_name("encoreOriginalViewDismantle")
    @MainActor private static func originalDismantle(_ uiView: UIViewType, coordinator: Coordinator)
    @_silgen_name("encoreTrackedViewDismantle")
    @MainActor public static func encoreDismantle(_ uiView: UIViewType, coordinator: Coordinator) {
        guard let original = original(table) else { return }
        LastUpdate.of(uiView, table).stop()
        setTarget(original.dismantle)
        originalDismantle(uiView, coordinator: coordinator)
    }
}

extension UIViewControllerRepresentable {
    private static var table: WitnessTable {
        unsafeBitCast(Self.self as any UIViewControllerRepresentable.Type, to: (UnsafeRawPointer, WitnessTable).self).1
    }

    @_silgen_name("encoreOriginalControllerMake")
    private static func originalMake(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs
    @_silgen_name("encoreTrackedControllerMake")
    public static func encoreMake(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        track(table, controller: true)
        return originalMake(view: view, inputs: inputs)
    }

    @_silgen_name("encoreOriginalControllerUpdate")
    @MainActor private func originalUpdate(_ controller: UIViewControllerType, context: Context)
    @_silgen_name("encoreTrackedControllerUpdate")
    @MainActor public func encoreUpdate(_ controller: UIViewControllerType, context: Context) {
        let table = Self.table
        guard let original = original(table) else { return }
        LastUpdate.of(controller, table).run {
            setTarget(original.update)
            originalUpdate(controller, context: context)
        } again: { [weak controller] in
            guard let controller else { return }
            encoreUpdate(controller, context: context)
            resize(controller.viewIfLoaded)
        }
    }

    @_silgen_name("encoreOriginalControllerDismantle")
    @MainActor private static func originalDismantle(_ controller: UIViewControllerType, coordinator: Coordinator)
    @_silgen_name("encoreTrackedControllerDismantle")
    @MainActor public static func encoreDismantle(_ controller: UIViewControllerType, coordinator: Coordinator) {
        guard let original = original(table) else { return }
        LastUpdate.of(controller, table).stop()
        setTarget(original.dismantle)
        originalDismantle(controller, coordinator: coordinator)
    }
}
#endif
