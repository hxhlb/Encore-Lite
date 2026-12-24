// Text that follows the clock through a format (iOS 18). iOS 16 only updates its own date styles, so the text is
// formatted when its view is evaluated and changes with the next evaluation.
import Foundation
import SwiftUI

@available(iOS 17.0, *)
public struct TimeDataSource<Value>: @unchecked Sendable {
    let read: () -> Value
}
@available(iOS 17.0, *)
extension TimeDataSource {
    public static var currentDate: EncoreSwiftUIMissing::TimeDataSource<Date> { .init(read: { Date() }) }
    public static func durationOffset(to date: Date) -> EncoreSwiftUIMissing::TimeDataSource<Duration> {
        .init(read: { .seconds(Date().timeIntervalSince(date)) })
    }
}

@available(iOS 18.0, *)
extension Text {
    public init<V, F: Foundation.DiscreteFormatStyle>(_ source: EncoreSwiftUIMissing::TimeDataSource<V>, format: F)
        where V == F.FormatInput, F.FormatOutput == AttributedString {
        self.init(format.format(source.read()))
    }
    @_disfavoredOverload
    public init<V, F: Foundation.DiscreteFormatStyle>(_ source: EncoreSwiftUIMissing::TimeDataSource<V>, format: F)
        where V == F.FormatInput, F.FormatOutput == String {
        self.init(verbatim: format.format(source.read()))
    }
}
