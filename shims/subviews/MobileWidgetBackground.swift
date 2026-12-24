#if ENCORE_MOBILE
import SwiftUI
import UIKit

// iOS 17 widgets (and the widget previews apps draw in their own UI) call
// `View.containerBackground(for:alignment:content:)`. iOS 16's SwiftUI has no such
// modifier: the weak import is NULL, and so is its opaque result type, which made
// the enclosing view's `Body` unresolvable.
//
// The placement (declared in Subview.swift) carries no state: clients size the value
// from metadata that cannot be found under the SwiftUI name on iOS 16, so these
// stand-ins neither read nor write any bytes of it.
// Which one was asked for is remembered until the modifier that takes it, right after, and travels on in the alignment: neither the
// placement nor the view made of it has a place for it.
enum ContainerPlace: Int {
    case widget, screen, header, whole
    private static let key = "encore.container.place"
    static func remember(_ place: ContainerPlace) { Thread.current.threadDictionary[key] = place.rawValue }
    static func take() -> ContainerPlace {
        defer { Thread.current.threadDictionary[key] = nil }
        return (Thread.current.threadDictionary[key] as? Int).flatMap(ContainerPlace.init) ?? .widget
    }
    func marked(_ alignment: Alignment) -> Alignment {
        guard self != .widget, let mark = Self.marks.first(where: { $0.place == self && $0.side == alignment.horizontal }) ?? Self.marks.first(where: { $0.place == self }) else { return alignment }
        return Alignment(horizontal: mark.mark, vertical: alignment.vertical)
    }
    static func read(_ alignment: Alignment) -> (ContainerPlace, Alignment) {
        guard let mark = marks.first(where: { $0.mark == alignment.horizontal }) else { return (.widget, alignment) }
        return (mark.place, Alignment(horizontal: mark.side, vertical: alignment.vertical))
    }
    private static let marks: [(place: ContainerPlace, side: HorizontalAlignment, mark: HorizontalAlignment)] = [
        (.screen, .center, .init(PlaceMark<Int8, Int8>.self)), (.screen, .leading, .init(PlaceMark<Int8, Int16>.self)), (.screen, .trailing, .init(PlaceMark<Int8, Int32>.self)),
        (.header, .center, .init(PlaceMark<Int16, Int8>.self)), (.header, .leading, .init(PlaceMark<Int16, Int16>.self)), (.header, .trailing, .init(PlaceMark<Int16, Int32>.self)),
        (.whole, .center, .init(PlaceMark<Int32, Int8>.self)), (.whole, .leading, .init(PlaceMark<Int32, Int16>.self)), (.whole, .trailing, .init(PlaceMark<Int32, Int32>.self)),
    ]
}
private enum PlaceMark<Place, Side>: AlignmentID { static func defaultValue(in context: ViewDimensions) -> CGFloat { context.width / 2 } }

extension ContainerBackgroundPlacement {
    static func of(_ place: ContainerPlace) -> Self {
        ContainerPlace.remember(place)
        return Self()
    }
    @_silgen_name("$s7SwiftUI28ContainerBackgroundPlacementV9WidgetKitE6widgetACvgZ")
    public static func encoreWidgetPlacement() -> ContainerBackgroundPlacement { .of(.widget) }
    // Behind the marketing content of a paywall (../missing/storeui/Subscriptions.swift), which is the view it is put on.
    @_silgen_name("$s7SwiftUI28ContainerBackgroundPlacementV010_StoreKit_aB0E012subscriptionF0ACvgZ")
    public static func encoreStorePlacement() -> ContainerBackgroundPlacement { .of(.header) }
    @_silgen_name("$s7SwiftUI28ContainerBackgroundPlacementV010_StoreKit_aB0E012subscriptionF10FullHeightACvgZ")
    public static func encoreStoreFullHeightPlacement() -> ContainerBackgroundPlacement { .of(.whole) }
    @_silgen_name("$s7SwiftUI28ContainerBackgroundPlacementV010_StoreKit_aB0E012subscriptionF6HeaderACvgZ")
    public static func encoreStoreHeaderPlacement() -> ContainerBackgroundPlacement { .of(.header) }
}

extension View {
    // iOS 16 draws the background inside the view's own bounds, which is how a
    // widget's container background behaves when it is previewed in an app.
    @_silgen_name("$s7SwiftUI4ViewPAAE19containerBackground3for9alignment7contentQrAA09ContainerE9PlacementV_AA9AlignmentVqd__yXEtAaBRd__lF")
    public func encoreContainerBackgroundContent<V: View>(for placement: ContainerBackgroundPlacement, alignment: Alignment,
                                                   content: () -> V) -> some View {
        EncoreWidgetContainer(content: self, background: content(), alignment: ContainerPlace.take().marked(alignment))
    }
}

@_silgen_name("encore_widget_state") private func encoreWidgetState() -> Int32

// In a widget, iOS 17 fills the whole widget with the container background and insets the content by 16 points
// unless the configuration opted out. Elsewhere (app previews) the background takes the content's size.
// The stored properties lay out exactly like the `ModifiedContent<Content, _BackgroundModifier<Background>>` that
// `background(alignment:content:)` returns, which some clients (Buffer's widgets) still treat this value as, so
// nothing may be added to them; which widget is being drawn is read in the body.
struct EncoreWidgetContainer<Content: View, Background: View>: View {
    let content: Content
    let background: Background
    let alignment: Alignment

    @ViewBuilder var body: some View {
        let state = encoreWidgetState(), (place, alignment) = ContainerPlace.read(alignment)
        if state == 0 {
            switch place {
            case .widget: content.background(alignment: alignment) { background }
            case .screen: ZStack(alignment: alignment) { background.ignoresSafeArea(); content }
            case .header, .whole:
                // From the top of the screen, also when it is pulled down; down to the content's end, or the screen's.
                content.frame(maxWidth: .infinity).background(alignment: .top) {
                    GeometryReader { space in
                        let above = place == .whole ? space.frame(in: .global).minY : max(0, space.frame(in: .global).minY)
                        ZStack(alignment: alignment) { background }
                            .frame(width: space.size.width, height: place == .whole ? UIScreen.main.bounds.height : space.size.height + above).clipped().offset(y: -above)
                    }
                }
            }
        } else {
            EncoreWidgetMarginLayout(margin: state == 2 ? 16 : 0) { ZStack { content } }
                .background(alignment: alignment) { background }
        }
    }
}

// Fills the widget and centres the content inside the margins. Lock Screen widgets (under 100 points tall) get none.
struct EncoreWidgetMarginLayout: Layout {
    let margin: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let inset = bounds.height >= 100 ? margin : 0
        let inner = bounds.insetBy(dx: inset, dy: inset)
        for subview in subviews {
            subview.place(at: CGPoint(x: inner.midX, y: inner.midY), anchor: .center, proposal: ProposedViewSize(inner.size))
        }
    }
}

// WidgetKit's accented rendering for images. Without a widget host the images
// simply draw in full color.
public struct WidgetAccentedRenderingMode: Equatable, Sendable {
    let raw: Int8
}

extension WidgetAccentedRenderingMode {
    @_silgen_name("$s9WidgetKit0A21AccentedRenderingModeV8accentedACvgZ")
    public static func encoreAccented() -> WidgetAccentedRenderingMode { .init(raw: 0) }
    @_silgen_name("$s9WidgetKit0A21AccentedRenderingModeV11desaturatedACvgZ")
    public static func encoreDesaturated() -> WidgetAccentedRenderingMode { .init(raw: 2) }
    @_silgen_name("$s9WidgetKit0A21AccentedRenderingModeV9fullColorACvgZ")
    public static func encoreFullColor() -> WidgetAccentedRenderingMode { .init(raw: 3) }
    @_silgen_name("$s9WidgetKit0A21AccentedRenderingModeV19accentedDesaturatedACvgZ")
    public static func encoreAccentedDesaturated() -> WidgetAccentedRenderingMode { .init(raw: 1) }
}

extension Image {
    @_silgen_name("$s7SwiftUI5ImageV9WidgetKitE27widgetAccentedRenderingModeyQrAD0dghI0VSgF")
    public func encoreWidgetAccentedRenderingMode(_ mode: WidgetAccentedRenderingMode?) -> some View { self }
}
#endif
