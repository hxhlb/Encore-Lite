// CGSize, CGPoint, CGRect and CGVector: Hashable (iOS 18 CoreGraphics overlay). Compile as module CoreGraphics.
//
// iOS 16's overlay already has CGSize: Equatable; Swift needs it declared again to build the Hashable witness
// table. Only the Hashable conformance descriptor is kept visible (`ld -r -exported_symbol`, see the build
// command), so the duplicate never shadows the overlay's. EncoreModern16 already has this conformance
// (shims/modern/swift/CoreGraphics): link this only into EncoreApps16.
import Foundation

extension CGSize: @retroactive Equatable {
  public static func == (lhs: CGSize, rhs: CGSize) -> Bool {
    lhs.width == rhs.width && lhs.height == rhs.height
  }
}

extension CGSize: @retroactive Hashable {
  public func hash(into hasher: inout Hasher) {
    hasher.combine(width)
    hasher.combine(height)
  }
}

extension CGPoint: @retroactive Equatable {
  public static func == (lhs: CGPoint, rhs: CGPoint) -> Bool { lhs.x == rhs.x && lhs.y == rhs.y }
}
extension CGPoint: @retroactive Hashable {
  public func hash(into hasher: inout Hasher) {
    hasher.combine(x)
    hasher.combine(y)
  }
}

extension CGVector: @retroactive Equatable {
  public static func == (lhs: CGVector, rhs: CGVector) -> Bool { lhs.dx == rhs.dx && lhs.dy == rhs.dy }
}
extension CGVector: @retroactive Hashable {
  public func hash(into hasher: inout Hasher) {
    hasher.combine(dx)
    hasher.combine(dy)
  }
}

extension CGRect: @retroactive Equatable {
  public static func == (lhs: CGRect, rhs: CGRect) -> Bool { lhs.origin == rhs.origin && lhs.size == rhs.size }
}
extension CGRect: @retroactive Hashable {
  public func hash(into hasher: inout Hasher) {
    hasher.combine(origin)
    hasher.combine(size)
  }
}
