// Members that later versions of Foundation call from code compiled into the app.
import Foundation

extension AttributedString.UnicodeScalarView {
    public func _distance(from start: Index, to end: Index) -> Int {
        var count = 0, at = Swift.min(start, end)
        let last = Swift.max(start, end)
        while at < last { formIndex(after: &at); count += 1 }
        return start <= end ? count : -count
    }
    public func _index(_ i: Index, offsetBy distance: Int, limitedBy limit: Index) -> Index? {
        var at = i
        for _ in 0..<abs(distance) {
            if at == limit { return nil }
            if distance > 0 { formIndex(after: &at) } else { formIndex(before: &at) }
        }
        return at
    }
}

extension FloatingPointFormatStyle.Currency {
    // "$1.2K" is written out in full: iOS 16's currency style has no such choice.
    public func notation(_ notation: NumberFormatStyleConfiguration.Notation) -> Self { self }
}
