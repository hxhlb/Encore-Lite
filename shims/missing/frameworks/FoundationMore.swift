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
