// iOS 17's content-builder Map on iOS 16. iOS 16's Map<Content> is only a wrapper whose body is its Content, so the newer
// initializers produce a MapContentView, which shows an MKMapView with everything the content describes.
//
// Module _MapKit_SwiftUI (module-abi-name). Names that differ from Apple's are matched by build_missing.name_the_rest.
import MapKit
import SwiftUI

// MARK: - What a map shows

public struct EncoreMapItem {
    enum Shape {
        case marker(CLLocationCoordinate2D, image: String?, text: String?)
        case view(CLLocationCoordinate2D, anchor: UnitPoint, AnyView)
        case overlay(MKOverlay)
        case user(((UserLocation) -> AnyView)?)
    }
    var shape: Shape
    var title: String?
    var tag: AnyHashable?
    var tint: UIColor?
    var stroke: UIColor?
    var width: CGFloat?
    var dash: [CGFloat] = []
    var showsTitle = true
    var orderValue = 0
}

@MainActor @preconcurrency public protocol MapContent {
    associatedtype Body: MapContent
    @MapContentBuilder var body: Body { get }
    var _encoreItems: [EncoreMapItem] { get }
}
extension MapContent {
    public var _encoreItems: [EncoreMapItem] { body._encoreItems }
}
extension MapContent where Body == Never {
    public var body: Never { fatalError() }
}
extension Never: MapContent {
    public var _encoreItems: [EncoreMapItem] { [] }
}

public struct EmptyMapContent: MapContent {
    public init() {}
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [] }
}
public struct AnyMapContent: MapContent {
    let base: any MapContent
    public init<C: MapContent>(_ base: C) { self.base = base }
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { base._encoreItems }
}
@frozen public struct TupleMapContent<T>: MapContent {
    public var value: T
    public init(_ value: T) { self.value = value }
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] {
        if let one = value as? any MapContent { return one._encoreItems }
        return Mirror(reflecting: value).children.flatMap { ($0.value as? any MapContent)?._encoreItems ?? [] }
    }
}
@frozen public struct _ConditionalMapContent<TrueContent, FalseContent> {
    @frozen public enum Storage { case trueContent(TrueContent), falseContent(FalseContent) }
    @usableFromInline let storage: Storage
    public init(trueContent: TrueContent, falseType: FalseContent.Type) { storage = .trueContent(trueContent) }
    public init(falseContent: FalseContent, trueType: TrueContent.Type) { storage = .falseContent(falseContent) }
}
extension _ConditionalMapContent: MapContent where TrueContent: MapContent, FalseContent: MapContent {
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] {
        switch storage {
        case .trueContent(let content): content._encoreItems
        case .falseContent(let content): content._encoreItems
        }
    }
}
extension Optional: MapContent where Wrapped: MapContent {
    public typealias Body = Never
    @MainActor public var _encoreItems: [EncoreMapItem] { self?._encoreItems ?? [] }
}

private struct EncoreLifted<Content>: View {
    let content: Content
    var body: Never { fatalError() }
}
extension ForEach: MapContent where Content: MapContent {
    public typealias Body = Never
    @MainActor public var _encoreItems: [EncoreMapItem] { data.flatMap { content($0)._encoreItems } }
}
extension ForEach where Content: MapContent {
    // ForEach's own initializers want views, so one is made of a view with the same layout as the content.
    init(encoreMap data: Data, id: KeyPath<Data.Element, ID>, content: @escaping (Data.Element) -> Content) {
        let made = ForEach<Data, ID, EncoreLifted<Content>>(data, id: id) { EncoreLifted(content: content($0)) }
        self = withUnsafePointer(to: made) { UnsafeRawPointer($0).assumingMemoryBound(to: Self.self).pointee }
    }
    public init(_ data: Data, @MapContentBuilder content: @escaping (Data.Element) -> Content) where ID == Data.Element.ID, Data.Element: Identifiable {
        self.init(encoreMap: data, id: \.id, content: content)
    }
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @MapContentBuilder content: @escaping (Data.Element) -> Content) {
        self.init(encoreMap: data, id: id, content: content)
    }
    public init(_ data: Range<Int>, @MapContentBuilder content: @escaping (Int) -> Content) where Data == Range<Int>, ID == Int {
        self.init(encoreMap: data, id: \.self, content: content)
    }
}

@resultBuilder public struct MapContentBuilder {
    public static func buildBlock() -> EmptyMapContent { EmptyMapContent() }
    public static func buildBlock<C: MapContent>(_ content: C) -> C { content }
    public static func buildLimitedAvailability(_ content: any MapContent) -> some MapContent { AnyMapContent(content) }
}

// MARK: - Markers, annotations and shapes

/// The first text in a view.
private func plain(_ value: Any, _ depth: Int = 0) -> String? {
    if let text = value as? Text { return text._resolveText(in: EnvironmentValues()) }
    if let text = value as? String { return text }
    guard depth < 6 else { return nil }
    for child in Mirror(reflecting: value).children where child.label != "table" && child.label != "arguments" {
        if let found = plain(child.value, depth + 1) { return found }
    }
    return nil
}
private func localized(_ key: LocalizedStringKey) -> String? { Text(key)._resolveText(in: EnvironmentValues()) }

public struct Marker<Label: View>: MapContent {
    let title: String?
    let coordinate: CLLocationCoordinate2D
    var image: String?
    var monogram: String?

    private init(_ title: String?, _ coordinate: CLLocationCoordinate2D, image: String? = nil, monogram: String? = nil) {
        (self.title, self.coordinate, self.image, self.monogram) = (title, coordinate, image, monogram)
    }
    public init(coordinate: CLLocationCoordinate2D, @ViewBuilder label: () -> Label) { self.init(plain(label()), coordinate) }
    public init(_ titleKey: LocalizedStringKey, coordinate: CLLocationCoordinate2D) where Label == Text { self.init(localized(titleKey), coordinate) }
    public init<S: StringProtocol>(_ title: S, coordinate: CLLocationCoordinate2D) where Label == Text { self.init(String(title), coordinate) }
    public init(_ titleKey: LocalizedStringKey, monogram: Text, coordinate: CLLocationCoordinate2D) where Label == SwiftUI.Label<Text, Text> {
        self.init(localized(titleKey), coordinate, monogram: plain(monogram))
    }
    public init<S: StringProtocol>(_ title: S, monogram: Text, coordinate: CLLocationCoordinate2D) where Label == SwiftUI.Label<Text, Text> {
        self.init(String(title), coordinate, monogram: plain(monogram))
    }
    public init(_ titleKey: LocalizedStringKey, systemImage: String, coordinate: CLLocationCoordinate2D) where Label == SwiftUI.Label<Text, Image> {
        self.init(localized(titleKey), coordinate, image: systemImage)
    }
    public init<S: StringProtocol>(_ title: S, systemImage: String, coordinate: CLLocationCoordinate2D) where Label == SwiftUI.Label<Text, Image> {
        self.init(String(title), coordinate, image: systemImage)
    }
    public init(_ titleKey: LocalizedStringKey, image: String, coordinate: CLLocationCoordinate2D) where Label == SwiftUI.Label<Text, Image> {
        self.init(localized(titleKey), coordinate, image: image)
    }
    public init<S: StringProtocol>(_ title: S, image: String, coordinate: CLLocationCoordinate2D) where Label == SwiftUI.Label<Text, Image> {
        self.init(String(title), coordinate, image: image)
    }
    public init(item: MKMapItem) where Label == Text { self.init(item.name, item.placemark.coordinate) }

    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [EncoreMapItem(shape: .marker(coordinate, image: image, text: monogram), title: title)] }
}

public struct Annotation<Label: View, Content: View>: MapContent {
    let title: String?
    let coordinate: CLLocationCoordinate2D
    let anchor: UnitPoint
    let content: AnyView

    public init(coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        (title, self.coordinate, self.anchor, self.content) = (plain(label()), coordinate, anchor, AnyView(content()))
    }
    public init(coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, accessoryAnchor: UnitPoint,
                @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        (title, self.coordinate, self.anchor, self.content) = (plain(label()), coordinate, anchor, AnyView(content()))
    }
    public init(_ titleKey: LocalizedStringKey, coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center,
                @ViewBuilder content: () -> Content) where Label == Text {
        (title, self.coordinate, self.anchor, self.content) = (localized(titleKey), coordinate, anchor, AnyView(content()))
    }
    public init(_ titleKey: LocalizedStringKey, coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, accessoryAnchor: UnitPoint,
                @ViewBuilder content: () -> Content) where Label == Text {
        (title, self.coordinate, self.anchor, self.content) = (localized(titleKey), coordinate, anchor, AnyView(content()))
    }
    public init<S: StringProtocol>(_ title: S, coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center,
                                   @ViewBuilder content: () -> Content) where Label == Text {
        (self.title, self.coordinate, self.anchor, self.content) = (String(title), coordinate, anchor, AnyView(content()))
    }
    public init<S: StringProtocol>(_ title: S, coordinate: CLLocationCoordinate2D, anchor: UnitPoint = .center, accessoryAnchor: UnitPoint,
                                   @ViewBuilder content: () -> Content) where Label == Text {
        (self.title, self.coordinate, self.anchor, self.content) = (String(title), coordinate, anchor, AnyView(content()))
    }

    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [EncoreMapItem(shape: .view(coordinate, anchor: anchor, content), title: title)] }
}

public struct UserLocation {
    public let location: CLLocation?
    public let heading: CLHeading?
}
public struct DefaultUserAnnotationContent: View { public var body: some View { EmptyView() } }
public struct UserAnnotation<Content: View>: MapContent {
    let content: ((UserLocation) -> AnyView)?
    public init() where Content == DefaultUserAnnotationContent { content = nil }
    public init(anchor: UnitPoint = .center) where Content == EmptyView { content = nil }
    public init(anchor: UnitPoint = .center, @ViewBuilder content: @escaping () -> Content) { self.content = { _ in AnyView(content()) } }
    public init(anchor: UnitPoint = .center, @ViewBuilder content: @escaping (UserLocation) -> Content) { self.content = { AnyView(content($0)) } }
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [EncoreMapItem(shape: .user(content))] }
}

public struct MapCircle: MapContent {
    let overlay: MKCircle
    public init(center: CLLocationCoordinate2D, radius: CLLocationDistance) { overlay = MKCircle(center: center, radius: radius) }
    public init(mapRect: MKMapRect) { overlay = MKCircle(mapRect: mapRect) }
    public init(_ circle: MKCircle) { overlay = circle }
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [EncoreMapItem(shape: .overlay(overlay))] }
}
public struct MapPolyline: MapContent {
    public struct ContourStyle {
        let geodesic: Bool
        public static var straight: Self { Self(geodesic: false) }
        public static var geodesic: Self { Self(geodesic: true) }
    }
    let overlay: MKPolyline
    public init(coordinates: [CLLocationCoordinate2D], contourStyle: ContourStyle = .straight) {
        overlay = contourStyle.geodesic ? MKGeodesicPolyline(coordinates: coordinates, count: coordinates.count)
            : MKPolyline(coordinates: coordinates, count: coordinates.count)
    }
    public init(points: [MKMapPoint], contourStyle: ContourStyle = .straight) { overlay = MKPolyline(points: points, count: points.count) }
    public init(_ polyline: MKPolyline) { overlay = polyline }
    public init(_ route: MKRoute) { overlay = route.polyline }
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [EncoreMapItem(shape: .overlay(overlay))] }
}
public struct MapPolygon: MapContent {
    let overlay: MKPolygon
    public init(coordinates: [CLLocationCoordinate2D]) { overlay = MKPolygon(coordinates: coordinates, count: coordinates.count) }
    public init(points: [MKMapPoint]) { overlay = MKPolygon(points: points, count: points.count) }
    public init(_ polygon: MKPolygon) { overlay = polygon }
    public typealias Body = Never
    public var _encoreItems: [EncoreMapItem] { [EncoreMapItem(shape: .overlay(overlay))] }
}

struct EncoreMapChange<Base: MapContent>: MapContent {
    let base: Base
    let change: (inout EncoreMapItem) -> Void
    typealias Body = Never
    var _encoreItems: [EncoreMapItem] {
        base._encoreItems.map { item in
            var item = item
            change(&item)
            return item
        }
    }
}
private func color(_ style: some ShapeStyle) -> UIColor {
    if let color = style as? Color { return UIColor(color) }
    func find(_ value: Any, _ depth: Int) -> Color? {
        if let color = value as? Color { return color }
        if depth > 5 { return nil }
        for child in Mirror(reflecting: value).children { if let found = find(child.value, depth + 1) { return found } }
        return nil
    }
    return find(style, 0).map { UIColor($0) } ?? .tintColor
}
extension MapContent {
    public func tint<S: ShapeStyle>(_ tint: S) -> some MapContent { EncoreMapChange(base: self) { $0.tint = color(tint) } }
    public func tag<V: Hashable>(_ tag: V) -> some MapContent { EncoreMapChange(base: self) { $0.tag = AnyHashable(tag) } }
    public func foregroundStyle<S: ShapeStyle>(_ content: S) -> some MapContent { EncoreMapChange(base: self) { $0.tint = color(content) } }
    public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> some MapContent {
        EncoreMapChange(base: self) { ($0.stroke, $0.width) = (color(content), lineWidth) }
    }
    public func stroke(lineWidth: CGFloat = 1) -> some MapContent { EncoreMapChange(base: self) { $0.width = lineWidth } }
    public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> some MapContent {
        EncoreMapChange(base: self) { ($0.stroke, $0.width, $0.dash) = (color(content), style.lineWidth, style.dash) }
    }
    public func strokeStyle(style: StrokeStyle) -> some MapContent { EncoreMapChange(base: self) { ($0.width, $0.dash) = (style.lineWidth, style.dash) } }
    public func annotationTitles(_ visibility: Visibility) -> some MapContent { EncoreMapChange(base: self) { $0.showsTitle = visibility != .hidden } }
    public func annotationSubtitles(_ visibility: Visibility) -> some MapContent { self }
    public func mapOverlayLevel(level: MKOverlayLevel) -> some MapContent { self }
}

// MARK: - Camera

public struct MapCamera: Equatable {
    public var centerCoordinate: CLLocationCoordinate2D
    public var distance: Double
    public var heading: Double
    public var pitch: Double
    public init(centerCoordinate: CLLocationCoordinate2D, distance: Double, heading: Double = 0, pitch: Double = 0) {
        (self.centerCoordinate, self.distance, self.heading, self.pitch) = (centerCoordinate, distance, heading, pitch)
    }
    public init(_ camera: MKMapCamera) {
        self.init(centerCoordinate: camera.centerCoordinate, distance: camera.centerCoordinateDistance, heading: camera.heading, pitch: camera.pitch)
    }
    public static func == (a: MapCamera, b: MapCamera) -> Bool {
        a.centerCoordinate.latitude == b.centerCoordinate.latitude && a.centerCoordinate.longitude == b.centerCoordinate.longitude
            && a.distance == b.distance && a.heading == b.heading && a.pitch == b.pitch
    }
}

public struct MapCameraPosition: Equatable {
    indirect enum Kind {
        case automatic, camera(MapCamera), region(MKCoordinateRegion), rect(MKMapRect), item(MKMapItem), user(Bool, MapCameraPosition), moved
    }
    let kind: Kind
    public static var automatic: Self { Self(kind: .automatic) }
    public static func camera(_ camera: MapCamera) -> Self { Self(kind: .camera(camera)) }
    public static func region(_ region: MKCoordinateRegion) -> Self { Self(kind: .region(region)) }
    public static func rect(_ rect: MKMapRect) -> Self { Self(kind: .rect(rect)) }
    public static func item(_ item: MKMapItem, allowsAutomaticPitch: Bool = true) -> Self { Self(kind: .item(item)) }
    public static func userLocation(followsHeading: Bool = false, fallback: Self) -> Self { Self(kind: .user(followsHeading, fallback)) }
    public var camera: MapCamera? { if case .camera(let value) = kind { value } else { nil } }
    public var region: MKCoordinateRegion? { if case .region(let value) = kind { value } else { nil } }
    public var rect: MKMapRect? { if case .rect(let value) = kind { value } else { nil } }
    public var item: MKMapItem? { if case .item(let value) = kind { value } else { nil } }
    public var positionedByUser: Bool { if case .moved = kind { true } else { false } }
    public var followsUserLocation: Bool { if case .user = kind { true } else { false } }
    public var followsUserHeading: Bool { if case .user(let heading, _) = kind { heading } else { false } }
    public var fallbackPosition: MapCameraPosition? { if case .user(_, let position) = kind { position } else { nil } }
    public var allowsAutomaticPitch: Bool { true }
    public static func == (a: Self, b: Self) -> Bool {
        switch (a.kind, b.kind) {
        case (.automatic, .automatic), (.moved, .moved): true
        case (.camera(let x), .camera(let y)): x == y
        case (.region(let x), .region(let y)):
            x.center.latitude == y.center.latitude && x.center.longitude == y.center.longitude
                && x.span.latitudeDelta == y.span.latitudeDelta && x.span.longitudeDelta == y.span.longitudeDelta
        case (.rect(let x), .rect(let y)): MKMapRectEqualToRect(x, y)
        case (.item(let x), .item(let y)): x == y
        case (.user(let x, let p), .user(let y, let q)): x == y && p == q
        default: false
        }
    }
}

public struct MapCameraBounds {
    var region: MKCoordinateRegion?
    var minimum: Double?
    var maximum: Double?
    public init(centerCoordinateBounds: MKCoordinateRegion, minimumDistance: Double? = nil, maximumDistance: Double? = nil) {
        (region, minimum, maximum) = (centerCoordinateBounds, minimumDistance, maximumDistance)
    }
    public init(centerCoordinateBounds: MKMapRect, minimumDistance: Double? = nil, maximumDistance: Double? = nil) {
        (region, minimum, maximum) = (MKCoordinateRegion(centerCoordinateBounds), minimumDistance, maximumDistance)
    }
    public init(minimumDistance: Double? = nil, maximumDistance: Double? = nil) { (minimum, maximum) = (minimumDistance, maximumDistance) }
}
public struct MapCameraUpdateContext {
    public let camera: MapCamera
    public let region: MKCoordinateRegion
    public let rect: MKMapRect
}
public struct MapCameraUpdateFrequency {
    let continuous: Bool
    public static var onEnd: Self { Self(continuous: false) }
    public static var continuous: Self { Self(continuous: true) }
}
extension _MapKit_SwiftUI::MapInteractionModes {
    public static var rotate: _MapKit_SwiftUI::MapInteractionModes { .init(rawValue: 1 << 2) }
    public static var pitch: _MapKit_SwiftUI::MapInteractionModes { .init(rawValue: 1 << 3) }
}

// MARK: - Style

public struct PointOfInterestCategories: ExpressibleByArrayLiteral {
    let filter: MKPointOfInterestFilter
    public static var all: Self { Self(filter: .includingAll) }
    public static var excludingAll: Self { Self(filter: .excludingAll) }
    public static func including(_ categories: [MKPointOfInterestCategory]) -> Self { Self(filter: .init(including: categories)) }
    public static func including(_ categories: MKPointOfInterestCategory...) -> Self { including(categories) }
    public static func excluding(_ categories: [MKPointOfInterestCategory]) -> Self { Self(filter: .init(excluding: categories)) }
    public static func excluding(_ categories: MKPointOfInterestCategory...) -> Self { excluding(categories) }
    init(filter: MKPointOfInterestFilter) { self.filter = filter }
    public init(arrayLiteral: MKPointOfInterestCategory...) { self = .including(arrayLiteral) }
}
public struct MapStyle {
    public struct Elevation {
        let realistic: Bool
        public static var automatic: Self { Self(realistic: false) }
        public static var flat: Self { Self(realistic: false) }
        public static var realistic: Self { Self(realistic: true) }
        var style: MKMapConfiguration.ElevationStyle { realistic ? .realistic : .flat }
    }
    public struct StandardEmphasis {
        let muted: Bool
        public static var automatic: Self { Self(muted: false) }
        public static var muted: Self { Self(muted: true) }
    }
    let configuration: MKMapConfiguration
    public static var standard: Self { standard() }
    public static var imagery: Self { imagery() }
    public static var hybrid: Self { hybrid() }
    public static func standard(elevation: Elevation = .automatic, emphasis: StandardEmphasis = .automatic,
                                pointsOfInterest: PointOfInterestCategories = .all, showsTraffic: Bool = false) -> Self {
        let made = MKStandardMapConfiguration(elevationStyle: elevation.style, emphasisStyle: emphasis.muted ? .muted : .default)
        made.pointOfInterestFilter = pointsOfInterest.filter
        made.showsTraffic = showsTraffic
        return Self(configuration: made)
    }
    public static func standard(elevation: Elevation = .automatic, pointsOfInterest: PointOfInterestCategories = .all, showsTraffic: Bool = false) -> Self {
        standard(elevation: elevation, emphasis: .automatic, pointsOfInterest: pointsOfInterest, showsTraffic: showsTraffic)
    }
    public static func imagery(elevation: Elevation = .automatic) -> Self { Self(configuration: MKImageryMapConfiguration(elevationStyle: elevation.style)) }
    public static func hybrid(elevation: Elevation = .automatic, pointsOfInterest: PointOfInterestCategories = .all, showsTraffic: Bool = false) -> Self {
        let made = MKHybridMapConfiguration(elevationStyle: elevation.style)
        made.pointOfInterestFilter = pointsOfInterest.filter
        made.showsTraffic = showsTraffic
        return Self(configuration: made)
    }
}

final class EncoreMapBox { weak var map: MKMapView? }
struct EncoreMapSettings {
    var style: MapStyle?
    var changes: [(MapCameraUpdateFrequency, (MapCameraUpdateContext) -> Void)] = []
    var controls: Set<String> = ["MapCompass"]
    var box: EncoreMapBox?
}
private struct EncoreMapKey: EnvironmentKey { static var defaultValue: EncoreMapSettings { EncoreMapSettings() } }
extension EnvironmentValues {
    var encoreMap: EncoreMapSettings {
        get { self[EncoreMapKey.self] }
        set { self[EncoreMapKey.self] = newValue }
    }
}
extension View {
    public func mapStyle(_ value: MapStyle) -> some View { transformEnvironment(\.encoreMap) { $0.style = value } }
    public func onMapCameraChange(frequency: MapCameraUpdateFrequency = .onEnd, _ action: @escaping (MapCameraUpdateContext) -> Void) -> some View {
        transformEnvironment(\.encoreMap) { $0.changes.append((frequency, action)) }
    }
    public func onMapCameraChange(frequency: MapCameraUpdateFrequency = .onEnd, _ action: @escaping () -> Void) -> some View {
        transformEnvironment(\.encoreMap) { $0.changes.append((frequency, { _ in action() })) }
    }
    // The controls are the map's own; which ones is read from the types the builder produced.
    public func mapControls<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        let names = String(reflecting: C.self)
        let found = ["MapCompass", "MapScaleView", "MapUserLocationButton", "MapPitchToggle"].filter { names.contains($0) }
        return transformEnvironment(\.encoreMap) { $0.controls = Set(found) }
    }
    public func mapControlVisibility(_ visibility: Visibility) -> some View {
        transformEnvironment(\.encoreMap) { if visibility == .hidden { $0.controls = [] } }
    }
    public func mapScope(_ scope: Namespace.ID) -> some View { self }
}
public struct MapCompass: View { public init(scope: Namespace.ID? = nil) {}; public var body: some View { EmptyView() } }
public struct MapScaleView: View { public init(anchorEdge: HorizontalEdge = .leading, scope: Namespace.ID? = nil) {}; public var body: some View { EmptyView() } }
public struct MapUserLocationButton: View { public init(scope: Namespace.ID? = nil) {}; public var body: some View { EmptyView() } }
public struct MapPitchToggle: View { public init(scope: Namespace.ID? = nil) {}; public var body: some View { EmptyView() } }

// MARK: - The map view

private final class EncorePoint: MKPointAnnotation {
    var item: EncoreMapItem
    init(_ item: EncoreMapItem) { self.item = item; super.init() }
}
private final class EncoreHostedView: MKAnnotationView {
    private let host = UIHostingController(rootView: AnyView(EmptyView()))
    private var anchor = UnitPoint.center
    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        host.view.backgroundColor = .clear
        addSubview(host.view)
    }
    required init?(coder: NSCoder) { nil }
    func show(_ view: AnyView, anchor: UnitPoint) {
        host.rootView = view
        self.anchor = anchor
        let size = host.sizeThatFits(in: CGSize(width: 1000, height: 1000))
        frame.size = size
        host.view.frame = CGRect(origin: .zero, size: size)
        centerOffset = CGPoint(x: (0.5 - anchor.x) * size.width, y: (0.5 - anchor.y) * size.height)
    }
}

struct EncoreMapView: UIViewRepresentable {
    let position: MapCameraPosition
    let binding: Binding<MapCameraPosition>?
    let bounds: MapCameraBounds?
    let modes: _MapKit_SwiftUI::MapInteractionModes
    let items: [EncoreMapItem]
    let select: ((AnyHashable?) -> Void)?
    let selected: AnyHashable?

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: EncoreMapView
        var settings = EncoreMapSettings()
        var placed: MapCameraPosition?
        var overlays: [ObjectIdentifier: EncoreMapItem] = [:]
        var placing = false
        var button: MKUserTrackingButton?
        init(_ parent: EncoreMapView) { self.parent = parent }

        func report(_ map: MKMapView, ended: Bool) {
            let context = MapCameraUpdateContext(camera: MapCamera(map.camera), region: map.region, rect: map.visibleMapRect)
            for (frequency, action) in settings.changes where frequency.continuous || ended { action(context) }
        }
        func mapViewDidChangeVisibleRegion(_ map: MKMapView) { if map.window != nil { report(map, ended: false) } }
        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            guard map.window != nil else { return }
            report(map, ended: true)
            // A finger moved it: the app's position no longer holds.
            if !placing, let binding = parent.binding, !binding.wrappedValue.positionedByUser,
               map.gestureRecognizers?.contains(where: { $0.state == .ended || $0.state == .changed }) == true
                || map.subviews.first?.gestureRecognizers?.contains(where: { $0.state == .ended || $0.state == .changed }) == true {
                placed = MapCameraPosition(kind: .moved)
                binding.wrappedValue = MapCameraPosition(kind: .moved)
            }
            placing = false
        }
        func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                guard let item = parent.items.first(where: { if case .user(let view?) = $0.shape { _ = view; return true } else { return false } }),
                      case .user(let make?) = item.shape else { return nil }
                let view = map.dequeueReusableAnnotationView(withIdentifier: "user") as? EncoreHostedView
                    ?? EncoreHostedView(annotation: annotation, reuseIdentifier: "user")
                view.show(make(UserLocation(location: map.userLocation.location, heading: map.userLocation.heading)), anchor: .center)
                return view
            }
            guard let point = annotation as? EncorePoint else { return nil }
            switch point.item.shape {
            case .marker(_, let image, let text):
                let view = map.dequeueReusableAnnotationView(withIdentifier: "marker") as? MKMarkerAnnotationView
                    ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "marker")
                view.annotation = annotation
                view.markerTintColor = point.item.tint
                view.glyphImage = image.flatMap { UIImage(systemName: $0) ?? UIImage(named: $0) }
                view.glyphText = text
                view.titleVisibility = point.item.showsTitle ? .adaptive : .hidden
                view.displayPriority = .required
                return view
            case .view(_, let anchor, let content):
                let view = map.dequeueReusableAnnotationView(withIdentifier: "view") as? EncoreHostedView
                    ?? EncoreHostedView(annotation: annotation, reuseIdentifier: "view")
                view.annotation = annotation
                view.show(content, anchor: anchor)
                return view
            default: return nil
            }
        }
        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            let item = overlays[ObjectIdentifier(overlay)]
            let made: MKOverlayPathRenderer
            switch overlay {
            case let circle as MKCircle: made = MKCircleRenderer(circle: circle)
            case let line as MKPolyline: made = MKPolylineRenderer(polyline: line)
            case let polygon as MKPolygon: made = MKPolygonRenderer(polygon: polygon)
            default: return MKOverlayRenderer(overlay: overlay)
            }
            let line = overlay is MKPolyline
            made.strokeColor = item?.stroke ?? (line ? item?.tint ?? .tintColor : nil)
            made.fillColor = line ? nil : item?.tint ?? (item?.stroke == nil ? UIColor.tintColor.withAlphaComponent(0.4) : nil)
            made.lineWidth = item?.width ?? (line ? 3 : 0)
            if let dash = item?.dash, !dash.isEmpty { made.lineDashPattern = dash.map { NSNumber(value: Double($0)) } }
            return made
        }
        func mapView(_ map: MKMapView, didSelect annotation: MKAnnotation) {
            if let point = annotation as? EncorePoint, let tag = point.item.tag { parent.select?(tag) }
        }
        func mapView(_ map: MKMapView, didDeselect annotation: MKAnnotation) { if annotation is EncorePoint { parent.select?(nil) } }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: UIScreen.main.bounds)        // a region needs a size to fit in
        map.delegate = context.coordinator
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        coordinator.settings = context.environment.encoreMap
        coordinator.settings.box?.map = map
        map.isScrollEnabled = modes.contains(.pan)
        map.isZoomEnabled = modes.contains(.zoom)
        map.isRotateEnabled = modes.contains(.rotate)
        map.isPitchEnabled = modes.contains(.pitch)
        if let style = coordinator.settings.style, map.preferredConfiguration !== style.configuration { map.preferredConfiguration = style.configuration }
        let controls = coordinator.settings.controls
        map.showsCompass = controls.contains("MapCompass")
        map.showsScale = controls.contains("MapScaleView")
        if controls.contains("MapUserLocationButton"), coordinator.button == nil {
            let button = MKUserTrackingButton(mapView: map)
            button.backgroundColor = .systemBackground
            button.layer.cornerRadius = 8
            button.translatesAutoresizingMaskIntoConstraints = false
            map.addSubview(button)
            NSLayoutConstraint.activate([button.topAnchor.constraint(equalTo: map.safeAreaLayoutGuide.topAnchor, constant: 12),
                                         button.trailingAnchor.constraint(equalTo: map.safeAreaLayoutGuide.trailingAnchor, constant: -12)])
            coordinator.button = button
        }
        if let bounds {
            map.cameraBoundary = bounds.region.flatMap { MKMapView.CameraBoundary(coordinateRegion: $0) }
            if bounds.minimum != nil || bounds.maximum != nil {
                map.cameraZoomRange = MKMapView.CameraZoomRange(minCenterCoordinateDistance: bounds.minimum ?? MKMapCameraZoomDefault,
                                                                maxCenterCoordinateDistance: bounds.maximum ?? MKMapCameraZoomDefault)
            }
        }
        update(map, coordinator)
        let wanted = binding?.wrappedValue ?? position
        if coordinator.placed == nil || binding != nil && coordinator.placed != wanted {
            let first = coordinator.placed == nil
            coordinator.placed = wanted
            coordinator.placing = true
            place(map, wanted, animated: !first && context.transaction.animation != nil)
        }
    }

    // Annotations keep their identity by order, so moving one moves its view instead of replacing it.
    private func update(_ map: MKMapView, _ coordinator: Coordinator) {
        var points = map.annotations.compactMap { $0 as? EncorePoint }.sorted { $0.item.order < $1.item.order }
        var shown: [EncoreMapItem] = [], drawn: [(MKOverlay, EncoreMapItem)] = [], user = false
        for item in items {
            switch item.shape {
            case .marker, .view: shown.append(item)
            case .overlay(let overlay): drawn.append((overlay, item))
            case .user: user = true
            }
        }
        map.showsUserLocation = user || { if case .user = (binding?.wrappedValue ?? position).kind { return true } else { return false } }()
        for (index, item) in shown.enumerated() {
            var item = item
            item.order = index
            let same = index < points.count && points[index].item.isMarker == item.isMarker
            let point = same ? points[index] : EncorePoint(item)
            point.item = item
            point.title = item.title
            if let place = item.coordinate, place.latitude != point.coordinate.latitude || place.longitude != point.coordinate.longitude { point.coordinate = place }
            if same {
                if let view = map.view(for: point) as? EncoreHostedView, case .view(_, let anchor, let content) = item.shape { view.show(content, anchor: anchor) }
                if let view = map.view(for: point) as? MKMarkerAnnotationView { view.markerTintColor = item.tint }
            } else {
                if index < points.count { map.removeAnnotation(points[index]); points[index] = point }
                map.addAnnotation(point)
            }
            if select != nil, let tag = item.tag {
                let isSelected = map.selectedAnnotations.contains { $0 === point }
                if tag == selected, !isSelected { map.selectAnnotation(point, animated: true) }
                else if tag != selected, isSelected { map.deselectAnnotation(point, animated: true) }
            }
        }
        if points.count > shown.count { map.removeAnnotations(Array(points[shown.count...])) }

        // Shapes are values in the app: draw them again only when what they describe changed.
        let key = drawn.map { "\($0.0.encoreKey) \($0.1.look)" }
        let old = map.overlays.map { "\($0.encoreKey) \(coordinator.overlays[ObjectIdentifier($0)]?.look ?? "")" }
        if key != old {
            map.removeOverlays(map.overlays)
            coordinator.overlays = Dictionary(drawn.map { (ObjectIdentifier($0.0), $0.1) }) { a, _ in a }
            map.addOverlays(drawn.map(\.0))
        }
    }

    private func place(_ map: MKMapView, _ position: MapCameraPosition, animated: Bool) {
        switch position.kind {
        case .moved: break
        case .camera(let camera):
            map.setCamera(MKMapCamera(lookingAtCenter: camera.centerCoordinate, fromDistance: camera.distance, pitch: camera.pitch, heading: camera.heading),
                          animated: animated)
        case .region(let region):
            if CLLocationCoordinate2DIsValid(region.center) { map.setRegion(map.regionThatFits(region), animated: animated) }
        case .rect(let rect): if !rect.isNull { map.setVisibleMapRect(rect, animated: animated) }
        case .item(let item):
            map.setRegion(MKCoordinateRegion(center: item.placemark.coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000), animated: animated)
        case .user(let heading, let fallback):
            if case .user = fallback.kind {} else { place(map, fallback, animated: animated) }
            if [.authorizedWhenInUse, .authorizedAlways].contains(CLLocationManager().authorizationStatus) {
                map.setUserTrackingMode(heading ? .followWithHeading : .follow, animated: animated)
            }
        case .automatic:
            var rect = MKMapRect.null
            for item in items {
                if let place = item.coordinate { rect = rect.union(MKMapRect(origin: MKMapPoint(place), size: MKMapSize(width: 0, height: 0))) }
                if case .overlay(let overlay) = item.shape { rect = rect.union(overlay.boundingMapRect) }
            }
            guard !rect.isNull else { return }
            if rect.width == 0, rect.height == 0 {
                map.setRegion(MKCoordinateRegion(center: rect.origin.coordinate, latitudinalMeters: 1500, longitudinalMeters: 1500), animated: animated)
            } else {
                map.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 60, left: 40, bottom: 40, right: 40), animated: animated)
            }
        }
    }
}
extension EncoreMapItem {
    var order: Int {
        get { orderValue }
        set { orderValue = newValue }
    }
    var isMarker: Bool { if case .marker = shape { true } else { false } }
    var coordinate: CLLocationCoordinate2D? {
        switch shape {
        case .marker(let place, _, _), .view(let place, _, _): place
        default: nil
        }
    }
    var look: String { "\(String(describing: tint)) \(String(describing: stroke)) \(width ?? -1) \(dash)" }
}
extension MKOverlay {
    var encoreKey: String {
        let r = boundingMapRect
        return "\(type(of: self)) \(r.origin.x) \(r.origin.y) \(r.width) \(r.height) \((self as? MKMultiPoint)?.pointCount ?? 0)"
    }
}

// MARK: - Map's initializers

public struct MapContentView<SelectionValue: Hashable, Content: MapContent>: View {
    // Not optional: SwiftUI follows a binding only when it is a property by itself.
    let position: Binding<MapCameraPosition>
    let bounds: MapCameraBounds?
    let modes: _MapKit_SwiftUI::MapInteractionModes
    let selection: Binding<SelectionValue?>
    let selects: Bool
    let content: Content

    public var body: some View {
        EncoreMapView(position: position.wrappedValue, binding: position, bounds: bounds, modes: modes, items: content._encoreItems,
                      select: selects ? { selection.wrappedValue = $0?.base as? SelectionValue } : nil,
                      selected: selection.wrappedValue.map { AnyHashable($0) })
    }
}

extension _MapKit_SwiftUI::Map {
    typealias Modes = _MapKit_SwiftUI::MapInteractionModes
    // iOS 16's Map stores nothing but its Content.
    init(encore content: Content) { self = withUnsafePointer(to: content) { UnsafeRawPointer($0).assumingMemoryBound(to: Self.self).pointee } }
}
extension _MapKit_SwiftUI::Map {
    public init(bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, scope: Namespace.ID? = nil)
        where Content == MapContentView<Never, EmptyMapContent> {
        self.init(encore: MapContentView(position: .constant(.automatic), bounds: bounds, modes: interactionModes, selection: .constant(nil), selects: false, content: EmptyMapContent()))
    }
    public init<C: MapContent>(bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, scope: Namespace.ID? = nil,
                @MapContentBuilder content: () -> C)
        where Content == MapContentView<Never, C> {
        self.init(encore: MapContentView(position: .constant(.automatic), bounds: bounds, modes: interactionModes, selection: .constant(nil), selects: false, content: content()))
    }
    public init<SelectedValue: Hashable>(bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil)
        where Content == MapContentView<SelectedValue, EmptyMapContent> {
        self.init(encore: MapContentView(position: .constant(.automatic), bounds: bounds, modes: interactionModes, selection: selection, selects: true, content: EmptyMapContent()))
    }
    public init<SelectedValue: Hashable, C: MapContent>(bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil,
                @MapContentBuilder content: () -> C)
        where Content == MapContentView<SelectedValue, C> {
        self.init(encore: MapContentView(position: .constant(.automatic), bounds: bounds, modes: interactionModes, selection: selection, selects: true, content: content()))
    }
    public init(initialPosition: MapCameraPosition, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, scope: Namespace.ID? = nil)
        where Content == MapContentView<Never, EmptyMapContent> {
        self.init(encore: MapContentView(position: .constant(initialPosition), bounds: bounds, modes: interactionModes, selection: .constant(nil), selects: false, content: EmptyMapContent()))
    }
    public init<C: MapContent>(initialPosition: MapCameraPosition, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, scope: Namespace.ID? = nil,
                @MapContentBuilder content: () -> C)
        where Content == MapContentView<Never, C> {
        self.init(encore: MapContentView(position: .constant(initialPosition), bounds: bounds, modes: interactionModes, selection: .constant(nil), selects: false, content: content()))
    }
    public init<SelectedValue: Hashable>(initialPosition: MapCameraPosition, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil)
        where Content == MapContentView<SelectedValue, EmptyMapContent> {
        self.init(encore: MapContentView(position: .constant(initialPosition), bounds: bounds, modes: interactionModes, selection: selection, selects: true, content: EmptyMapContent()))
    }
    public init<SelectedValue: Hashable, C: MapContent>(initialPosition: MapCameraPosition, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil,
                @MapContentBuilder content: () -> C)
        where Content == MapContentView<SelectedValue, C> {
        self.init(encore: MapContentView(position: .constant(initialPosition), bounds: bounds, modes: interactionModes, selection: selection, selects: true, content: content()))
    }
    public init(position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, scope: Namespace.ID? = nil)
        where Content == MapContentView<Never, EmptyMapContent> {
        self.init(encore: MapContentView(position: position, bounds: bounds, modes: interactionModes, selection: .constant(nil), selects: false, content: EmptyMapContent()))
    }
    public init<C: MapContent>(position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, scope: Namespace.ID? = nil,
                @MapContentBuilder content: () -> C)
        where Content == MapContentView<Never, C> {
        self.init(encore: MapContentView(position: position, bounds: bounds, modes: interactionModes, selection: .constant(nil), selects: false, content: content()))
    }
    public init<SelectedValue: Hashable>(position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil)
        where Content == MapContentView<SelectedValue, EmptyMapContent> {
        self.init(encore: MapContentView(position: position, bounds: bounds, modes: interactionModes, selection: selection, selects: true, content: EmptyMapContent()))
    }
    public init<SelectedValue: Hashable, C: MapContent>(position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: _MapKit_SwiftUI::MapInteractionModes = .all, selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil,
                @MapContentBuilder content: () -> C)
        where Content == MapContentView<SelectedValue, C> {
        self.init(encore: MapContentView(position: position, bounds: bounds, modes: interactionModes, selection: selection, selects: true, content: content()))
    }
}

// MARK: - Reading a map

public struct MapProxy {
    let box: EncoreMapBox
    // On iOS 16 a coordinate space cannot be turned into a view's: the map's own is meant in practice.
    public func convert<S: CoordinateSpaceProtocol>(_ point: CGPoint, from space: S) -> CLLocationCoordinate2D? {
        guard let map = box.map else { return nil }
        let global = String(describing: space.coordinateSpace) == "global"
        return map.convert(global ? map.convert(point, from: nil) : point, toCoordinateFrom: map)
    }
    public func convert<S: CoordinateSpaceProtocol>(_ coordinate: CLLocationCoordinate2D, to space: S) -> CGPoint? {
        guard let map = box.map else { return nil }
        let point = map.convert(coordinate, toPointTo: map)
        return String(describing: space.coordinateSpace) == "global" ? map.convert(point, to: nil) : point
    }
    public func camera(framing region: MKCoordinateRegion) -> MapCamera {
        MapCamera(centerCoordinate: region.center, distance: region.span.latitudeDelta * 111_000 * 1.9)
    }
    public func camera(framing rect: MKMapRect) -> MapCamera { camera(framing: MKCoordinateRegion(rect)) }
}
public struct MapReader<Content: View>: View {
    let content: (MapProxy) -> Content
    private var box = SwiftUI.State(initialValue: EncoreMapBox())
    public init(@ViewBuilder content: @escaping (MapProxy) -> Content) { self.content = content }
    public var body: some View {
        let box = self.box.wrappedValue
        content(MapProxy(box: box)).transformEnvironment(\.encoreMap) { $0.box = box }
    }
}

// MARK: - Look Around

private struct EncoreLookAround: UIViewControllerRepresentable {
    let scene: MKLookAroundScene?
    let navigates, labels: Bool
    let filter: MKPointOfInterestFilter
    let badge: MKLookAroundBadgePosition
    func makeUIViewController(context: Context) -> MKLookAroundViewController { MKLookAroundViewController() }
    func updateUIViewController(_ controller: MKLookAroundViewController, context: Context) {
        controller.scene = scene
        controller.isNavigationEnabled = navigates
        controller.showsRoadLabels = labels
        controller.pointOfInterestFilter = filter
        controller.badgePosition = badge
    }
}
public struct LookAroundPreview: View {
    private let shown: EncoreLookAround
    public init(initialScene: MKLookAroundScene?, allowsNavigation: Bool = true, showsRoadLabels: Bool = true,
                pointsOfInterest: PointOfInterestCategories = .all, badgePosition: MKLookAroundBadgePosition = .topLeading) {
        shown = EncoreLookAround(scene: initialScene, navigates: allowsNavigation, labels: showsRoadLabels, filter: pointsOfInterest.filter, badge: badgePosition)
    }
    public init(scene: Binding<MKLookAroundScene?>, allowsNavigation: Bool = true, showsRoadLabels: Bool = true,
                pointsOfInterest: PointOfInterestCategories = .all, badgePosition: MKLookAroundBadgePosition = .topLeading) {
        self.init(initialScene: scene.wrappedValue, allowsNavigation: allowsNavigation, showsRoadLabels: showsRoadLabels,
                  pointsOfInterest: pointsOfInterest, badgePosition: badgePosition)
    }
    public var body: some View { shown }
}
