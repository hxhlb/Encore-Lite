// SwiftUI's two directions (iOS 18). Compiled without SwiftUI: its interface carries bodies for them, which would clash with these.
@frozen public enum HorizontalDirection: Int8, CaseIterable, Codable, Sendable {
    case leading, trailing
    @frozen public struct Set: OptionSet, Equatable, Hashable, Sendable {
        public typealias Element = Set
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let leading = Set(rawValue: 1), trailing = Set(rawValue: 2), all = Set(rawValue: 3)
        public init(_ direction: HorizontalDirection) { self.init(rawValue: 1 << direction.rawValue) }
    }
}
@frozen public enum VerticalDirection: Int8, CaseIterable, Codable, Sendable {
    case up, down
    @frozen public struct Set: OptionSet, Sendable {
        public typealias Element = Set
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let up = Set(rawValue: 1), down = Set(rawValue: 2), all = Set(rawValue: 3)
        public init(_ direction: VerticalDirection) { self.init(rawValue: 1 << direction.rawValue) }
    }
}
