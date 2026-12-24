// Text that follows the clock through a format (iOS 18). iOS 16 only updates its own date styles, so the text is
// formatted when its view is evaluated and changes with the next evaluation. Timers and stopwatches are the system's own.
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
    public static func dateRange(startingAt date: Date) -> EncoreSwiftUIMissing::TimeDataSource<Range<Date>> { .init(read: { date..<max(date, Date()) }) }
    public static func dateRange(endingAt date: Date) -> EncoreSwiftUIMissing::TimeDataSource<Range<Date>> { .init(read: { min(date, Date())..<date }) }
}

@available(iOS 18.0, *)
extension Text {
    public init<V, F: Foundation.DiscreteFormatStyle>(_ source: EncoreSwiftUIMissing::TimeDataSource<V>, format: F)
        where V == F.FormatInput, F.FormatOutput == AttributedString {
        let now = Date()
        if source.read() is Date, let timer = format as? SystemFormatStyle.Timer {
            self.init(timerInterval: timer.interval.lowerBound...timer.interval.upperBound, countsDown: timer.down, showsHours: timer.showsHours)
        } else if source.read() is Date, let watch = format as? SystemFormatStyle.Stopwatch, watch.start < now {
            self.init(timerInterval: watch.start...now.addingTimeInterval(86400 * 30), countsDown: false, showsHours: watch.showsHours)
        } else { self.init(format.format(source.read())) }
    }
    @_disfavoredOverload
    public init<V, F: Foundation.DiscreteFormatStyle>(_ source: EncoreSwiftUIMissing::TimeDataSource<V>, format: F)
        where V == F.FormatInput, F.FormatOutput == String {
        self.init(verbatim: format.format(source.read()))
    }
}

@available(iOS 18.0, *)
extension FormatStyle where Self == SystemFormatStyle.Stopwatch {
    public static func stopwatch(startingAt startDate: Date, showsHours: Bool = true, maxFieldCount: Int = 4, maxPrecision: Duration = .milliseconds(10)) -> SystemFormatStyle.Stopwatch {
        .init(startingAt: startDate, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}
@available(iOS 18.0, *)
extension FormatStyle where Self == SystemFormatStyle.DateReference {
    public static func reference(to date: Date, allowedFields: Set<Date.RelativeFormatStyle.Field> = [.year, .month, .day, .hour, .minute], maxFieldCount: Int = 2,
                                 thresholdField: Date.RelativeFormatStyle.Field = .day) -> SystemFormatStyle.DateReference {
        .init(to: date, allowedFields: allowedFields, maxFieldCount: maxFieldCount, thresholdField: thresholdField)
    }
}
@available(iOS 18.0, *)
extension FormatStyle where Self == SystemFormatStyle.DateOffset {
    public static func offset(to anchor: Date, allowedFields: Set<Date.ComponentsFormatStyle.Field> = [.year, .month, .day, .hour, .minute, .second], maxFieldCount: Int = 2,
                              sign: NumberFormatStyleConfiguration.SignDisplayStrategy = .automatic) -> SystemFormatStyle.DateOffset {
        .init(to: anchor, allowedFields: allowedFields, maxFieldCount: maxFieldCount, sign: sign)
    }
}
@available(iOS 18.0, *)
extension FormatStyle where Self == SystemFormatStyle.Timer {
    public static func timer(countingDownIn interval: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 3, maxPrecision: Duration = .seconds(1)) -> SystemFormatStyle.Timer {
        .init(countingDownIn: interval, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
    public static func timer(countingUpIn interval: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 3, maxPrecision: Duration = .seconds(1)) -> SystemFormatStyle.Timer {
        .init(countingUpIn: interval, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}
