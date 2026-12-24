#if ENCORE_MOBILE
import SwiftUI

// An app's own ShapeStyle that says what it is in resolve(in:), as iOS 17 lets it. Such a style draws through SwiftUI's default
// _apply(to:), which on iOS 16 does nothing: text and shapes came out black or not at all. `forced.txt` sends apps here.
@_silgen_name("encoreCustomStyle")
private func customStyle<S: ShapeStyle>(_ type: S.Type, _ found: UnsafeMutableRawPointer) -> Bool
@_silgen_name("encoreCallResolve")
private func callResolve(_ result: UnsafeMutableRawPointer, _ environment: UnsafeRawPointer, _ style: UnsafeRawPointer,
                         _ type: UnsafeRawPointer, _ table: UnsafeRawPointer, _ function: UnsafeRawPointer)
@_silgen_name("encoreFieldOffset")
private func fieldOffset(_ type: UnsafeRawPointer, _ name: UnsafePointer<CChar>) -> Int

private struct Found {
    var function, resolved, table: UnsafeRawPointer?
}
private let environmentOffset = "environment".withCString { fieldOffset(unsafeBitCast(_ShapeStyle_Shape.self as Any.Type, to: UnsafeRawPointer.self), $0) }

func encoreHasResolver<S: ShapeStyle>(_ style: S) -> Bool {
    var found = Found()
    return customStyle(S.self, &found)
}

/// What the app's resolve(in:) returns, or nil for a style without one.
func encoreResolved<S: ShapeStyle>(_ style: S, in environment: EnvironmentValues) -> (any ShapeStyle)? {
    var found = Found()
    guard customStyle(S.self, &found), let function = found.function, let table = found.table, let resolved = found.resolved,
          let type = unsafeBitCast(resolved, to: Any.Type.self) as? any ShapeStyle.Type else { return nil }
    func call<R: ShapeStyle>(_ type: R.Type) -> any ShapeStyle {
        let result = UnsafeMutablePointer<R>.allocate(capacity: 1)
        defer { result.deallocate() }
        withUnsafePointer(to: style) { style in
            withUnsafePointer(to: environment) { environment in
                callResolve(result, environment, style, unsafeBitCast(S.self as Any.Type, to: UnsafeRawPointer.self), table, function)
            }
        }
        return result.move()
    }
    return call(type)
}

extension ShapeStyle {
    @_silgen_name("$s7SwiftUI10ShapeStylePAAE6_apply2toyAA01_cd1_C0Vz_tF")
    public func encoreApply(to shape: inout _ShapeStyle_Shape) {
        if environmentOffset >= 0, encoreHasResolver(self) {
            let environment = withUnsafeBytes(of: &shape) { ($0.baseAddress! + environmentOffset).assumingMemoryBound(to: EnvironmentValues.self).pointee }
            if let resolved = encoreResolved(self, in: environment) {
                resolved._apply(to: &shape)
                return
            }
        }
        systemApply(to: &shape)
    }

    @_silgen_name("encoreSystemApply")
    private func systemApply(to shape: inout _ShapeStyle_Shape)
}

/// The color of such a style where a color is all there can be. It follows light and dark, but knows no other environment.
func encoreCustomColor(_ style: any ShapeStyle) -> Color? {
    guard encoreHasResolver(style) else { return nil }
    return Color(uiColor: UIColor { traits in
        var environment = EnvironmentValues()
        environment.colorScheme = traits.userInterfaceStyle == .dark ? .dark : .light
        let color = encoreResolved(style, in: environment).flatMap { encoreColor(of: $0) }
        return color.map { UIColor($0).resolvedColor(with: traits) } ?? .label
    })
}
#endif
