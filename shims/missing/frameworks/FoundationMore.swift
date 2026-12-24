// Smaller things Foundation got in iOS 17 and 18. The grammar of words can be described, but iOS 16's own rules do the inflecting.
import Foundation

extension Morphology {
    public enum GrammaticalPerson: Int, Hashable, Sendable, Codable { case first = 1, second, third }
    public enum GrammaticalCase: Int, Hashable, Sendable, Codable {
        case nominative = 1, accusative, dative, genitive, prepositional, ablative, adessive, allative, elative, illative, essive, inessive, locative, translative
    }
    public enum PronounType: Int, Hashable, Sendable, Codable { case personal = 1, reflexive, possessive }
    public enum Determination: Int, Hashable, Sendable, Codable { case independent = 1, dependent }
    public enum Definiteness: Int, Hashable, Sendable, Codable { case indefinite = 1, definite }
    public struct Pronoun: Sendable, Equatable, Hashable, Codable {
        public var pronoun: String
        public var morphology: Morphology
        public var dependentMorphology: Morphology?
        public init(pronoun: String, morphology: Morphology, dependentMorphology: Morphology? = nil) {
            (self.pronoun, self.morphology, self.dependentMorphology) = (pronoun, morphology, dependentMorphology)
        }
    }
    // iOS 16's Morphology has no place for these.
    public var grammaticalPerson: Morphology.EncoreFoundationMore::GrammaticalPerson? { get { nil } set {} }
    public var grammaticalCase: Morphology.EncoreFoundationMore::GrammaticalCase? { get { nil } set {} }
    public var pronounType: Morphology.EncoreFoundationMore::PronounType? { get { nil } set {} }
    public var determination: Morphology.EncoreFoundationMore::Determination? { get { nil } set {} }
    public var definiteness: Morphology.EncoreFoundationMore::Definiteness? { get { nil } set {} }
}

public struct TermOfAddress: Sendable, Equatable, Hashable, Codable {
    private let kind: String
    public let language: Locale.Language?
    public let pronouns: [Morphology.EncoreFoundationMore::Pronoun]
    private init(_ kind: String, _ language: Locale.Language? = nil, _ pronouns: [Morphology.EncoreFoundationMore::Pronoun] = []) { (self.kind, self.language, self.pronouns) = (kind, language, pronouns) }
    public static let neutral = Self("neutral"), feminine = Self("feminine"), masculine = Self("masculine"), currentUser = Self("currentUser")
    public static func localized(language: Locale.Language, pronouns: [Morphology.EncoreFoundationMore::Pronoun]) -> Self { Self("localized", language, pronouns) }
}
public enum InflectionConcept: Sendable, Hashable, Equatable, Codable {
    case termsOfAddress([EncoreFoundationMore::TermOfAddress])
    case localizedPhrase(String)
}
extension AttributedString.LocalizationOptions {
    public var inflect: Bool { get { true } set {} }
    public var concepts: [EncoreFoundationMore::InflectionConcept]? { get { nil } set {} }
    public static func termsOfAddressConcept(_ termsOfAddress: [EncoreFoundationMore::TermOfAddress]) -> AttributedString.LocalizationOptions { .init() }
    public static func localizedPhraseConcept(_ phrase: String) -> AttributedString.LocalizationOptions { .init() }
}
extension AttributedString {
    public func inflected(locale: Locale = .current, userTermOfAddress: EncoreFoundationMore::TermOfAddress? = .currentUser, inflectionConcepts: [EncoreFoundationMore::InflectionConcept] = []) -> AttributedString { inflected() }
}

extension DateComponents {
    // Kept as the month and day it is in the components' year.
    public var dayOfYear: Int? {
        get {
            let calendar = calendar ?? Calendar(identifier: .gregorian)
            guard year != nil, month != nil, day != nil, let date = calendar.date(from: self) else { return nil }
            return calendar.ordinality(of: .day, in: .year, for: date)
        }
        set {
            let calendar = calendar ?? Calendar(identifier: .gregorian)
            guard let newValue, let year, let first = calendar.date(from: DateComponents(year: year, month: 1, day: 1)), let date = calendar.date(byAdding: .day, value: newValue - 1, to: first) else { return }
            (month, day) = (calendar.component(.month, from: date), calendar.component(.day, from: date))
        }
    }
}
extension URLRequest {
    public var allowsPersistentDNS: Bool { get { false } set {} }
    public var cookiePartitionIdentifier: String? { get { nil } set {} }
}
extension URLError {
    /// What is needed to go on with an upload; iOS 16 starts again.
    public var uploadTaskResumeData: Data? { userInfo["NSURLSessionUploadTaskResumeData"] as? Data }
}
extension URLResourceValues {
    public var directoryEntryCount: Int? { allValues[URLResourceKey("NSURLDirectoryEntryCountKey")] as? Int }
}
// Its only field is the order.
extension ComparableComparator {
    @_silgen_name("$s10Foundation20ComparableComparatorV5orderACyxGAA9SortOrderO_tcfC")
    public static func encoreMake(order: SortOrder) -> ComparableComparator<Compared> { unsafeBitCast(order, to: ComparableComparator<Compared>.self) }
}

// MARK: - Dates in a row

/// One date after another, each counted from the first, so that January 31st is followed by the last of February and March 31st.
private struct EncoreSteps: Sequence, Sendable {
    let calendar: Calendar, step: DateComponents, start: Date, range: Range<Date>?, wrapping: Bool
    func makeIterator() -> AnyIterator<Date> {
        var count = 0
        let isBackward = calendar.date(byAdding: step, to: start).map { $0 < start } ?? false
        return AnyIterator {
            while count < 1_000_000 {
                count += 1
                var part = DateComponents()
                for unit in [Calendar.Component.era, .year, .month, .day, .hour, .minute, .second, .nanosecond, .weekday, .weekdayOrdinal, .quarter, .weekOfMonth, .weekOfYear, .yearForWeekOfYear] {
                    if let value = step.value(for: unit), value != NSDateComponentUndefined { part.setValue(value * count, for: unit) }
                }
                guard let date = calendar.date(byAdding: part, to: start, wrappingComponents: wrapping) else { return nil }
                guard let range else { return date }
                if range.contains(date) { return date }
                if isBackward ? date < range.lowerBound : date >= range.upperBound { return nil }
            }
            return nil
        }
    }
}
private struct EncoreMatches: Sequence, Sendable {
    let calendar: Calendar, components: DateComponents, start: Date, range: Range<Date>?
    let matching: Calendar.MatchingPolicy, repeated: Calendar.RepeatedTimePolicy, direction: Calendar.SearchDirection
    func makeIterator() -> AnyIterator<Date> {
        var last = start
        return AnyIterator {
            while let next = calendar.nextDate(after: last, matching: components, matchingPolicy: matching, repeatedTimePolicy: repeated, direction: direction) {
                last = next
                guard let range else { return next }
                if range.contains(next) { return next }
                if direction == .backward ? next < range.lowerBound : next >= range.upperBound { return nil }
            }
            return nil
        }
    }
}
extension Calendar {
    public func dates(byAdding component: Component, value: Int = 1, startingAt start: Date, in range: Range<Date>? = nil, wrappingComponents: Bool = false) -> some Sequence<Date> & Sendable {
        var step = DateComponents()
        step.setValue(value, for: component)
        return EncoreSteps(calendar: self, step: step, start: start, range: range, wrapping: wrappingComponents)
    }
    public func dates(byAdding components: DateComponents, startingAt start: Date, in range: Range<Date>? = nil, wrappingComponents: Bool = false) -> some Sequence<Date> & Sendable {
        EncoreSteps(calendar: self, step: components, start: start, range: range, wrapping: wrappingComponents)
    }
    public func dates(byMatching components: DateComponents, startingAt start: Date, in range: Range<Date>? = nil, matchingPolicy: MatchingPolicy = .nextTime, repeatedTimePolicy: RepeatedTimePolicy = .first, direction: SearchDirection = .forward) -> some Sequence<Date> & Sendable {
        EncoreMatches(calendar: self, components: components, start: start, range: range, matching: matchingPolicy, repeated: repeatedTimePolicy, direction: direction)
    }
}
extension Bundle {
    public func localizedString(forKey key: String, value: String?, table tableName: String?, localizations: [Locale.Language]) -> String {
        for language in localizations {
            let names: [String] = [language.maximalIdentifier, language.minimalIdentifier] + (language.languageCode.map { [$0.identifier] } ?? [])
            for name in Bundle.preferredLocalizations(from: self.localizations, forPreferences: names) where names.contains(where: { $0.hasPrefix(name) || name.hasPrefix($0) }) {
                guard let path = path(forResource: name, ofType: "lproj"), let bundle = Bundle(path: path) else { continue }
                let text = bundle.localizedString(forKey: key, value: "\u{1}", table: tableName)
                if text != "\u{1}" { return text }
            }
        }
        return localizedString(forKey: key, value: value, table: tableName)
    }
}
extension MeasurementFormatUnitUsage where UnitType == UnitLength { public static var visibility: Self { .general } }
extension MeasurementFormatUnitUsage where UnitType == UnitSpeed { public static var wind: Self { .general } }
extension MeasurementFormatUnitUsage where UnitType == UnitPressure { public static var barometric: Self { .general } }
extension Date.RelativeFormatStyle {
    /// iOS 16 always picks from all units.
    public var allowedFields: Set<Date.RelativeFormatStyle.Field> { get { Set(Date.RelativeFormatStyle.Field.encoreAll) } set {} }
    public init(allowedFields: Set<Date.RelativeFormatStyle.Field>, presentation: Presentation = .numeric, unitsStyle: UnitsStyle = .wide, locale: Locale = .autoupdatingCurrent, calendar: Calendar = .autoupdatingCurrent, capitalizationContext: FormatStyleCapitalizationContext = .unknown) {
        self.init(presentation: presentation, unitsStyle: unitsStyle, locale: locale, calendar: calendar, capitalizationContext: capitalizationContext)
    }
}
extension Date.ComponentsFormatStyle.Field { static var encoreAll: [Self] { [.year, .month, .week, .day, .hour, .minute, .second] } }
