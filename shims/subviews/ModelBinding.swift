#if ENCORE_MOBILE
import SwiftUI

// `$router.path`, where `@State var router` holds an Observable object. iOS 16 makes a binding that leads through the
// state, and since the state still holds the same object it takes the binding for unchanged: NavigationStack(path:) never
// saw a new path. Lead to the object instead, as Bindable does. `forced.txt` sends apps here.
@_silgen_name("encoreIsObservable")
private func isObservable(_ type: UnsafeRawPointer) -> Bool

extension Binding {
    @_silgen_name("$s7SwiftUI7BindingV13dynamicMemberACyqd__Gs15WritableKeyPathCyxqd__G_tcluig")
    public func encoreMember<Subject>(_ keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> {
        guard Self.holdsModel else { return systemMember(keyPath) }
        let model = self
        return Binding<Subject>(get: { model.wrappedValue[keyPath: keyPath] }, set: { value, transaction in
            withTransaction(transaction) {
                var object = model.wrappedValue
                object[keyPath: keyPath] = value
            }
        })
    }

    /// Whether the value is an object views follow by what they read of it.
    private static var holdsModel: Bool {
        let kind = unsafeBitCast(Value.self, to: UnsafePointer<UInt>.self).pointee
        return (kind == 0 || kind > 0x7ff) && isObservable(unsafeBitCast(Value.self, to: UnsafeRawPointer.self))
    }

    @_silgen_name("encoreSystemMember")
    private func systemMember<Subject>(_ keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject>
}
#endif
