// WidgetKit of iOS 16.1: what a Live Activity shows around the camera. iOS 16.0 has no place for other apps
// there: the configuration keeps the Lock Screen's half, and the island can only be declared.
//
// Module WidgetKit (module-abi-name).
@_weakLinked import EncoreActivityStub
import EncoreWidgetStub
import SwiftUI

public struct DynamicIslandMode: Equatable {
    let mode: Int
    public static let expanded = DynamicIslandMode(mode: 0)
    public static let compactLeading = DynamicIslandMode(mode: 1)
    public static let compactTrailing = DynamicIslandMode(mode: 2)
    public static let minimal = DynamicIslandMode(mode: 3)
}

public struct DynamicIsland {
    public init<Expanded: View, CompactLeading: View, CompactTrailing: View, Minimal: View>(
        expanded: @escaping () -> DynamicIslandExpandedContent<Expanded>, @ViewBuilder compactLeading: @escaping () -> CompactLeading,
        @ViewBuilder compactTrailing: @escaping () -> CompactTrailing, @ViewBuilder minimal: @escaping () -> Minimal) {}
    public func widgetURL(_ url: URL?) -> DynamicIsland { self }
    public func keylineTint(_ color: Color?) -> DynamicIsland { self }
    public func contentMargins(_ edges: Edge.Set = .all, _ length: Double, for mode: DynamicIslandMode) -> DynamicIsland { self }
}

public struct DynamicIslandExpandedContent<Content: View> {
    public var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
}

public struct DynamicIslandExpandedRegionPosition {
    let position: Int
    public static let leading = DynamicIslandExpandedRegionPosition(position: 0)
    public static let trailing = DynamicIslandExpandedRegionPosition(position: 1)
    public static let center = DynamicIslandExpandedRegionPosition(position: 2)
    public static let bottom = DynamicIslandExpandedRegionPosition(position: 3)
}

public struct DynamicIslandExpandedRegionVerticalPlacement: Equatable {
    let placement: Int
    public static let `default` = DynamicIslandExpandedRegionVerticalPlacement(placement: 0)
    public static let belowIfTooWide = DynamicIslandExpandedRegionVerticalPlacement(placement: 1)
}

public struct DynamicIslandExpandedRegion<Content: View> {
    let content: Content
    public init(_ position: DynamicIslandExpandedRegionPosition, priority: Double = 0, @ViewBuilder content: () -> Content) { self.content = content() }
    public var _viewRepresentation: some View { content }
    public func contentMargins(_ edges: Edge.Set = .all, _ length: Double) -> DynamicIslandExpandedRegion<Content> { self }
}

extension View {
    public func dynamicIsland(verticalPlacement: DynamicIslandExpandedRegionVerticalPlacement) -> some View { self }
}

// ActivityConfiguration.init(for:content:dynamicIsland:)
@_silgen_name("$s9WidgetKit21ActivityConfigurationV3for7content13dynamicIslandACyxGxm_qd__AA0C11ViewContextVyxGcAA07DynamicH0VAJctc7SwiftUI0I0Rd__lufC")
public func encoreActivityConfiguration<Attributes: ActivityAttributes, Content: View>(
    for attributes: Attributes.Type, content: @escaping (ActivityViewContext<Attributes>) -> Content,
    dynamicIsland: @escaping (ActivityViewContext<Attributes>) -> DynamicIsland) -> ActivityConfiguration<Attributes> {
    ActivityConfiguration(attributesType: attributes, content: content)
}

// ActivityViewContext.isStale (16.2)
extension ActivityViewContext {
    @_silgen_name("$s9WidgetKit19ActivityViewContextV7isStaleSbvg")
    public func encoreIsStale() -> Bool { false }
}
