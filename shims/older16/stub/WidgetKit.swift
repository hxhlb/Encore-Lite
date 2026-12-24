// Type-checking stand-in for the Live Activity half of iOS 16.0's WidgetKit (never linked), for the reason in ActivityKit.swift.
import EncoreActivityStub
import SwiftUI

public struct ActivityViewContext<Attributes: ActivityAttributes> { var storage: AnyObject }

@MainActor public struct ActivityConfiguration<Attributes: ActivityAttributes>: WidgetConfiguration {
    nonisolated public init<Content: View>(attributesType: Attributes.Type,
                                           @ViewBuilder content: @escaping (ActivityViewContext<Attributes>) -> Content) { fatalError() }
    public var body: some WidgetConfiguration { EmptyWidgetConfiguration() }
}
