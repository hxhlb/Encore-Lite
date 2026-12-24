import SwiftUI

public protocol CoordinateSpaceProtocol {
  var coordinateSpace: CoordinateSpace { get }
}

public struct LocalCoordinateSpace: CoordinateSpaceProtocol {
  public init() {}
  public var coordinateSpace: CoordinateSpace { return .local }
}

public struct GlobalCoordinateSpace: CoordinateSpaceProtocol {
  public init() {}
  public var coordinateSpace: CoordinateSpace { return .global }
}

public struct NamedCoordinateSpace: CoordinateSpaceProtocol, Equatable {
  @usableFromInline var _name: AnyHashable
  @usableFromInline init(_ name: AnyHashable) { self._name = name }
  public var coordinateSpace: CoordinateSpace { return .named(_name) }
  public static func == (a: NamedCoordinateSpace, b: NamedCoordinateSpace) -> Bool {
    return a._name == b._name
  }
}

extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace {
  public static var local: LocalCoordinateSpace { return LocalCoordinateSpace() }
}

extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace {
  public static var global: GlobalCoordinateSpace { return GlobalCoordinateSpace() }
}

extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
  public static func named<H: Hashable>(_ name: H) -> NamedCoordinateSpace {
    return NamedCoordinateSpace(AnyHashable(name))
  }
  public static var scrollView: NamedCoordinateSpace {
    return NamedCoordinateSpace(AnyHashable("SwiftUI.ScrollView"))
  }
  public static func scrollView(axis: Axis) -> NamedCoordinateSpace {
    switch axis {
    case .horizontal: return NamedCoordinateSpace(AnyHashable("SwiftUI.ScrollView.horizontal"))
    case .vertical: return NamedCoordinateSpace(AnyHashable("SwiftUI.ScrollView.vertical"))
    }
  }
}

extension DragGesture {
  @_silgen_name("$s7SwiftUI11DragGestureV15minimumDistance15coordinateSpaceAC12CoreGraphics7CGFloatV_xtcAA010CoordinateH8ProtocolRzlufC")
  public init<Space: CoordinateSpaceProtocol>(_encDistance: CGFloat, space: Space) {
    self.init(minimumDistance: _encDistance, coordinateSpace: space.coordinateSpace)
  }
}

extension SpatialTapGesture {
  @_silgen_name("$s7SwiftUI17SpatialTapGestureV5count15coordinateSpaceACSi_xtcAA010CoordinateH8ProtocolRzlufC")
  public init<Space: CoordinateSpaceProtocol>(_encCount: Int, space: Space) {
    self.init(count: _encCount, coordinateSpace: space.coordinateSpace)
  }
}

extension View {
  // The view this returns is a type apps name together with their own coordinate space, so it has to ask for the protocol those conform to.
  @_silgen_name("$s7SwiftUI4ViewPAAE12onTapGesture5count15coordinateSpace7performQrSi_qd__ySo7CGPointVctAA010CoordinateI8ProtocolRd__lF")
  public func _enc_tap<Space: CoordinateSpaceProtocol>(count: Int, space: Space, perform: @escaping (CGPoint) -> Void) -> some View {
    onTapGesture(count: count, coordinateSpace: space.coordinateSpace, perform: perform)
  }
}

@_silgen_name("encore_scroll_container")
private func scrollContainer(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ axis: Int32, _ result: UnsafeMutablePointer<CGRect>) -> Bool

extension GeometryProxy {
  /// Where the scroll view's own space is on the screen, if that is the one asked for and there is one (shims/subviews/ScrollSpace.swift).
  private func scrollSpace(_ space: CoordinateSpace) -> CGRect?? {
    guard case .named(let name) = space, let text = name as? String, text.hasPrefix("SwiftUI.ScrollView") else { return nil }
    let axis: Int32 = text.hasSuffix(".horizontal") ? 1 : text.hasSuffix(".vertical") ? 2 : 0
    let place = frame(in: CoordinateSpace.global)
    var found = CGRect.zero
    return .some(scrollContainer(place.minX, place.minY, place.width, place.height, axis, &found) ? found : nil)
  }
  @_silgen_name("$s7SwiftUI13GeometryProxyV6bounds2ofSo6CGRectVSgAA20NamedCoordinateSpaceV_tF")
  public func _enc_bounds(of coordinateSpace: NamedCoordinateSpace) -> CGRect? {
    if let scroll = scrollSpace(coordinateSpace.coordinateSpace) {
      let place = frame(in: CoordinateSpace.global)
      return scroll.map { $0.offsetBy(dx: -place.minX, dy: -place.minY) }
    }
    // A name nobody has given to a view means the whole screen; there is no view then to have bounds.
    let named = frame(in: coordinateSpace.coordinateSpace), here = frame(in: CoordinateSpace.local)
    return named == frame(in: CoordinateSpace.global) && named != here ? nil : named
  }
  @_silgen_name("$s7SwiftUI13GeometryProxyV5frame2inSo6CGRectVx_tAA23CoordinateSpaceProtocolRzlF")
  public func _enc_frame<C: CoordinateSpaceProtocol>(in coordinateSpace: C) -> CGRect {
    if case .some(.some(let scroll)) = scrollSpace(coordinateSpace.coordinateSpace) {
      return frame(in: CoordinateSpace.global).offsetBy(dx: -scroll.minX, dy: -scroll.minY)
    }
    return self.frame(in: coordinateSpace.coordinateSpace)
  }
}

extension View {
  @_silgen_name("$s7SwiftUI4ViewPAAE15coordinateSpaceyQrAA015NamedCoordinateE0VF")
  public func _enc_coordinateSpace(_ name: NamedCoordinateSpace) -> some View {
    return coordinateSpace(name: name._name)
  }
}
