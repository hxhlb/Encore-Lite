// A client of iOS 17/18 API compiled against Apple's SDK, one page per feature. Each page is drawn to a picture.
import SwiftUI
import Charts
import MapKit
import Symbols
import TipKit
import ZZPairs
import ZZOlder
import UIKit

var fd: Int32 = -1
func say(_ s: String) { let d = Array((s + "\n").utf8); _ = d.withUnsafeBytes { write(fd, $0.baseAddress, d.count) } }
typealias S<T> = SwiftUI.State<T>

struct TabsPage: View {
    var sel = S(initialValue: 1)
    var body: some View {
        TabView(selection: sel.projectedValue) {
            Tab("Home", systemImage: "house", value: 0) { Text("Home page") }
            Tab("Chats", systemImage: "message", value: 1) { Text("Chats page, selected \(sel.wrappedValue)") }.badge(3)
            Tab(value: 2, role: .search) { Text("Search page") }
        }.tabViewStyle(.sidebarAdaptable)
    }
}
struct TabsFew: View {
    var body: some View { TabView { Tab("One", systemImage: "1.circle") { Text("first tab, no selection") }; Tab("Two", systemImage: "2.circle") { Text("2") } } }
}
struct TabsEach: View {
    var sel = S<String?>(initialValue: "b")
    var body: some View {
        TabView(selection: sel.projectedValue) {
            ForEach(["a", "b", "c"], id: \.self) { n in Tab(n.uppercased(), systemImage: n + ".circle", value: n) { Text("tab \(n)") } }
            if true { Tab("If", systemImage: "questionmark", value: "z") { Text("z") } }
        }
    }
}
struct EffectsPage: View {
    var on = S(initialValue: 0)
    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 24) {
                Image(systemName: "bell").symbolEffect(.bounce, value: on.wrappedValue)
                Image(systemName: "wifi").symbolEffect(.variableColor.iterative, options: .repeating)
                Image(systemName: "heart").symbolEffect(.pulse)
                Image(systemName: "gear").symbolEffect(.rotate, options: .repeat(.continuous))
                Image(systemName: "lungs").symbolEffect(.breathe)
                Image(systemName: "hand.raised").symbolEffect(.wiggle)
                Image(systemName: "star").symbolEffect(.scale.up, isActive: true)
                Image(systemName: "eye").symbolEffect(.disappear, isActive: false)
            }.font(.title)
            Image(systemName: on.wrappedValue % 2 == 0 ? "play" : "pause").contentTransition(.symbolEffect(.replace.downUp))
        }.onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { on.wrappedValue += 1; say("  bounce triggered") } }
    }
}
struct Pose { var y = 0.0; var a = 1.0 }
struct AnimPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Text("phase").phaseAnimator([1.0, 1.5]) { v, p in v.scaleEffect(p) }
            Text("key").keyframeAnimator(initialValue: Pose(), repeating: true) { v, p in v.offset(y: p.y).opacity(p.a) } keyframes: { _ in
                KeyframeTrack(\.y) { CubicKeyframe(20, duration: 0.4); SpringKeyframe(0, duration: 0.4) }
                KeyframeTrack(\.a) { LinearKeyframe(0.4, duration: 0.4); LinearKeyframe(1, duration: 0.4) }
            }
            Text("single").keyframeAnimator(initialValue: 0.0, repeating: true) { v, p in v.rotationEffect(.degrees(p)) } keyframes: { _ in
                for i in 0..<3 { LinearKeyframe(Double(i * 10), duration: 0.2) }
            }
        }
    }
}
struct Bouncy: CustomAnimation {
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        time > 1 ? nil : value.scaled(by: time * time)
    }
}
struct ValuesPage: View {
    let lines: [String] = {
        var out: [String] = []
        let s = Spring(mass: 1, stiffness: 100, damping: 20)
        out.append("spring \(s.stiffness.rounded()) \(s.damping.rounded()) \((s.settlingDuration * 100).rounded() / 100)")
        out.append("spring mid \((s.value(fromValue: 0.0, toValue: 10.0, initialVelocity: 0.0, time: 0.2) * 100).rounded() / 100)")
        out.append("curve v \((UnitCurve.easeInOut.velocity(at: 0.5) * 100).rounded() / 100)")
        let t = KeyframeTimeline(initialValue: 0.0) { LinearKeyframe(10.0, duration: 2) }
        out.append("timeline \(t.duration) \(t.value(progress: 0.5))")
        let text = "hello"
        if case .selection(let r) = TextSelection(insertionPoint: text.startIndex).indices { out.append("selection empty \(r.isEmpty)") }
        out.append("anim \(Animation(Bouncy()))".prefix(60).description)
        out.append("resolved \(Color.red.resolve(in: EnvironmentValues()).animatableData.first)")
        return out
    }()
    var body: some View { VStack(alignment: .leading) { ForEach(lines, id: \.self) { Text($0).font(.caption.monospaced()) } }.onAppear { lines.forEach { say("  " + $0) } } }
}
extension ContainerValues { var mark: String { get { self[MarkKey.self] } set { self[MarkKey.self] = newValue } } }
struct MarkKey: ContainerValueKey { static var defaultValue: String { "-" } }
struct Cards<C: View>: View {
    @ViewBuilder let content: C
    var body: some View {
        VStack {
            ForEach(subviews: content) { s in HStack { Text(s.containerValues.mark); s }.padding(6).background(.yellow) }
            Group(subviews: content) { all in Text("group of \(all.count)") }
            Group(sections: content) { all in ForEach(all) { sec in HStack { sec.content } } }
            ForEach(sections: content) { sec in Text("section with \(sec.content.count)") }
        }
    }
}
struct SubviewsPage: View { var body: some View { Cards { Text("one").containerValue(\.mark, "A"); Text("two"); ForEach(0..<2) { Text("each \($0)") }; if true { Text("if") } } } }
struct Bar: Identifiable { let id: Int; let v: Double }
let bars = (0..<6).map { Bar(id: $0, v: Double(($0 * 7) % 5 + 1)) }
struct ChartTwo: View { var body: some View { Chart { RuleMark(y: .value("a", 1)); RuleMark(y: .value("b", 2)).foregroundStyle(.red) }.frame(height: 200) } }
struct ChartMany: View { var body: some View { Chart {
    ForEach(bars) { BarMark(x: .value("x", $0.id), y: .value("y", $0.v)) }
    RuleMark(y: .value("mean", 3)).foregroundStyle(.red).zIndex(1)
    PointMark(x: .value("x", 2), y: .value("y", 5)).annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) { Text("top").font(.caption) }
}.frame(height: 200) } }
struct ChartAxis: View { var body: some View { Chart(bars) { BarMark(x: .value("x", $0.id), y: .value("y", $0.v)) }
    .chartXAxis { AxisMarks { _ in AxisGridLine(); AxisTick(); AxisValueLabel() } }.frame(height: 200) } }
struct ChartAxes: View { var body: some View { Chart(bars) { BarMark(x: .value("x", $0.id), y: .value("y", $0.v)) }
    .chartYAxis { AxisMarks(position: .leading); AxisMarks(position: .trailing) }.frame(height: 200) } }
struct ChartPick: View { var picked = S<Int?>(initialValue: nil); var body: some View { Chart(bars) { LineMark(x: .value("x", $0.id), y: .value("y", $0.v)) }
    .chartXSelection(value: picked.projectedValue).chartScrollableAxes(.horizontal).chartXVisibleDomain(length: 4).frame(height: 200) } }
struct ChartPie: View { var body: some View { Chart(bars) { SectorMark(angle: .value("v", $0.v), innerRadius: .ratio(0.6)).foregroundStyle(by: .value("n", "\($0.id)")) }.frame(height: 200) } }
struct MapPage: View {
    var pos = S(initialValue: MapCameraPosition.region(MKCoordinateRegion(center: .init(latitude: 40.75, longitude: -73.98), latitudinalMeters: 9000, longitudinalMeters: 9000)))
    var sel = S<Int?>(initialValue: nil)
    let line = [CLLocationCoordinate2D(latitude: 40.73, longitude: -74.0), .init(latitude: 40.75, longitude: -73.97), .init(latitude: 40.77, longitude: -73.99)]
    var body: some View {
        MapReader { proxy in
            Map(position: pos.projectedValue, selection: sel.projectedValue) {
                Marker("Pin", systemImage: "star", coordinate: line[1]).tint(.purple).tag(1)
                Annotation("Note", coordinate: line[0], anchor: .bottom) { Text("Custom").padding(6).background(.orange, in: Capsule()) }
                MapCircle(center: line[2], radius: 900).foregroundStyle(.green.opacity(0.3)).stroke(.green, lineWidth: 2)
                MapPolyline(coordinates: line).stroke(.red, style: StrokeStyle(lineWidth: 4, dash: [8, 4]))
                if sel.wrappedValue != nil { Marker("Chosen", coordinate: line[2]) }
                ForEach(line.indices, id: \.self) { Marker("\($0)", coordinate: .init(latitude: 40.72, longitude: -74.0 + Double($0) * 0.02)) }
                UserAnnotation()
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .mapControls { MapCompass(); MapScaleView() }
            .onMapCameraChange(frequency: .onEnd) { say("  camera \(($0.region.center.latitude * 100).rounded() / 100)"); _ = proxy.convert(CGPoint(x: 10, y: 10), from: .local) }
        }
    }
}
struct MyTip: Tip { var title: Text { Text("A tip title") }; var message: Text? { Text("With a message") }; var image: Image? { Image(systemName: "star") } }
struct TipPage: View { var body: some View { VStack { TipView(MyTip()); Text("below").popoverTip(MyTip()) }.padding() } }
struct Spark: Shape { func path(in r: CGRect) -> Path { Path(ellipseIn: r) } }
struct SmallPage: View {
    var pick = S(initialValue: 1); var text = S(initialValue: "typed text"); var tsel = S<TextSelection?>(initialValue: nil); var pos = S(initialValue: ScrollPosition(idType: Int.self))
    var shown = S(initialValue: true)
    var body: some View {
        VStack(spacing: 10) {
            ContentUnavailableView("Nothing", systemImage: "tray", description: Text("described")).frame(height: 130)
            Picker("p", selection: pick.projectedValue) { Text("a").tag(1); Text("b").tag(2) }.pickerStyle(.palette)
            TextField("t", text: text.projectedValue, selection: tsel.projectedValue)
            TextEditor(text: text.projectedValue).textEditorStyle(.plain).frame(height: 40).background(.mint)
            HStack { Circle().fill(.blue).stroke(.black, lineWidth: 2).frame(width: 30, height: 30)
                Rectangle().size(width: 10, height: 10, anchor: .bottomTrailing).fill(.link).frame(width: 30, height: 30).background(.gray)
                Text("fill").foregroundStyle(.placeholder)
                Text("fx").visualEffect { c, g in c.offset(CGSize(width: 4, height: 0)).rotation3DEffect(.degrees(20), axis: (0, 1, 0)) }
                Image(systemName: "sun.max").allowedDynamicRange(.high)
            }
            ScrollView { LazyVStack { ForEach(0..<60) { i in Text("row \(i)").id(i).scrollTransition(.interactive(timingCurve: .easeIn)) { c, p in c.opacity(p.isIdentity ? 1 : 0.5 + p.value) } } } }
                .scrollPosition(pos.projectedValue).onScrollPhaseChange { _, new, ctx in _ = ctx.velocity; say("  phase \(new)") }.frame(height: 90)
                .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { pos.wrappedValue.scrollTo(id: 40, anchor: .top) } }
            if shown.wrappedValue { Text("slides").transition(SlideTransition()) }
            Text("gest").gesture(RotateGesture(minimumAngleDelta: .degrees(2)).onChanged { _ = $0.rotation }).accessibilityDirectTouch(true, options: .requiresActivation)
            
        }.padding(.horizontal).typesettingLanguage(.explicit(.init(identifier: "en"))).onContinuousHover(coordinateSpace: .global) { _ in }.searchFocused(FocusState<Bool>().projectedValue)
    }
}
struct EmptyPages: View { var body: some View { VStack { ContentUnavailableView("Nothing here", systemImage: "tray", description: Text("Things you add show up here.")); ContentUnavailableView.search(text: "abc"); ContentUnavailableView { Label("Custom", systemImage: "bolt") } description: { Text("d") } actions: { Button("Do it") {} } } } }
struct IdScroll: View { var pos = S(initialValue: ScrollPosition(idType: Int.self)); var body: some View { ScrollView { LazyVStack { ForEach(0..<60) { i in Text("row \(i)").frame(height: 30).id(i) } }.scrollTargetLayout() }.scrollPosition(pos.projectedValue).onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { say("  asking for 40"); pos.wrappedValue.scrollTo(id: 40, anchor: .top) } } } }
struct MapMoves: View { var pos = S(initialValue: MapCameraPosition.region(MKCoordinateRegion(center: .init(latitude: 40.75, longitude: -73.98), latitudinalMeters: 9000, longitudinalMeters: 9000))); var sel = S<Int?>(initialValue: nil)
    var body: some View { Map(position: pos.projectedValue, selection: sel.projectedValue) { Marker("P", coordinate: .init(latitude: 48.86, longitude: 2.35)).tag(7) }.onMapCameraChange { say("  camera \(($0.region.center.latitude * 10).rounded() / 10) by user \(pos.wrappedValue.positionedByUser)") }
        .overlay(alignment: .top) { Text("sel \(sel.wrappedValue ?? -1)").background(.white).padding(60) }.onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { pos.wrappedValue = .camera(MapCamera(centerCoordinate: .init(latitude: 48.86, longitude: 2.35), distance: 20000)); sel.wrappedValue = 7 } } } }
struct Rest_fx: View { var body: some View { Text("styled").visualEffect { c, _ in c.saturation(0).brightness(0.2).scaleEffect(CGSize(width: 1.3, height: 1)) }.foregroundStyle(.red) } }
struct Rest_acc: View { var body: some View { Text("t").accessibilityLabel("time", isEnabled: true).accessibilityHidden(false, isEnabled: false) } }
struct Rest_watch: View { var body: some View { VStack { Text(TimeDataSource<Date>.currentDate, format: SystemFormatStyle.Stopwatch(startingAt: Date().addingTimeInterval(-75))); Text(TimeDataSource<Date>.currentDate, format: SystemFormatStyle.Timer(countingDownIn: Date()..<Date().addingTimeInterval(3700))) } } }
struct Rest_repeat: View { var body: some View { Button("role") {}.buttonRepeatBehavior(.enabled) } }
struct Rest_spring: View { var body: some View { Button("role") {}.springLoadingBehavior(.enabled) } }
struct Rest_image: View { var body: some View { Button("role", image: ImageResource(name: "x", bundle: .main)) {} } }
struct Rest_scale: View { var body: some View { Text("Big").textScale(.secondary) + Text(" normal") } }
struct Rest_spacing: View { var body: some View { List { Section("one") { Text("a") }; Section("two") { Text("b") } }.listSectionSpacing(.compact) } }
struct Rest_spacing2: View { var body: some View { List { Section("one") { Text("a") }; Section("two") { Text("b") } }.listSectionSpacing(5) } }
struct Rest_title: View { var body: some View { NavigationStack { Text("x").navigationTitle("Rest").toolbarTitleDisplayMode(.inlineLarge) } } }
struct Rest_e1: View { var body: some View { Text("env1").environment(\.labelsVisibility, .hidden) } }
struct Rest_e2: View { var body: some View { Text("env2").environment(\.allowedDynamicRange, .high) } }
struct Rest_e3: View { var body: some View { Text("env3").environment(\.verticalScrollBounceBehavior, .always) } }
struct Rest_e4: View { var body: some View { Text("env4").listSectionSpacing(.compact) } }
struct Rest_e5: View { var body: some View { Text("env5").environment(\.isFocusEffectEnabled, false) } }
func info<V: View>(_ v: V, _ n: String) { say("  \(n) \(String(reflecting: V.self)) size \(MemoryLayout<V>.size)"); withUnsafeBytes(of: v) { b in say("    " + (0..<b.count/8).map { String(b.load(fromByteOffset: $0*8, as: UInt.self), radix: 16) }.joined(separator: " ")) } }
struct InspectorPage: View { var on = S(initialValue: true); var body: some View { Color.teal.inspector(isPresented: on.projectedValue) { Text("inspector panel").inspectorColumnWidth(200) } } }
struct SplitPage: View { var col = S(initialValue: NavigationSplitViewColumn.detail); var body: some View { NavigationSplitView(preferredCompactColumn: col.projectedValue) { List { Text("side") }.navigationTitle("Side") } detail: { Text("detail") } } }
struct Donut: View { var body: some View { Chart(bars) { SectorMark(angle: .value("v", $0.v), innerRadius: .ratio(0.6), angularInset: 1.5).cornerRadius(4).foregroundStyle(by: .value("n", "s\($0.id)")) }.frame(height: 260).padding() } }
struct ToolbarPage: View {
    var body: some View {
        NavigationStack {
            List { Section { Text("row").badge(2) } }.navigationTitle("Bar").toolbar {
                if #available(iOS 16, *) { ToolbarItem(placement: .topBarTrailing) { Button("Right") {} } }
                ToolbarItem(placement: .topBarLeading) { Button("Left") {} }
            }.sheet(isPresented: .constant(false)) { Text("s").presentationSizing(.fitted) }
        }
    }
}
struct ToolbarPlain: View { var body: some View { NavigationStack { Text("x").navigationTitle("Plain").toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Right") {} }; ToolbarItem(placement: .bottomBar) { Button("Low") {} } } } } }
let pages: [(String, () -> AnyView)] = olderPages() + [
    ("tabs", { AnyView(TabsPage()) }), ("tabs-few", { AnyView(TabsFew()) }), ("tabs-each", { AnyView(TabsEach()) }), ("effects", { AnyView(EffectsPage()) }),
    ("animators", { AnyView(AnimPage()) }), ("values", { AnyView(ValuesPage()) }), ("subviews", { AnyView(SubviewsPage()) }), ("packs", { ZZPairs.out = { say($0) }; packs(); return AnyView(Text("packs")) }), ("v7", { more(7) }), ("v8", { more(8) }), ("v9", { more(9) }), ("v10", { more(10) }), ("v1", { variant(1) }), ("v2", { variant(2) }), ("v3", { variant(3) }), ("v4", { variant(4) }), ("v5", { variant(5) }), ("v6", { variant(6) }), ("chart-two", { AnyView(ChartTwo()) }), ("chart-many", { AnyView(ChartMany()) }), ("chart-axis", { AnyView(ChartAxis()) }), ("chart-axes", { AnyView(ChartAxes()) }), ("chart-pick", { AnyView(ChartPick()) }), ("chart-pie", { AnyView(ChartPie()) }),
    ("map", { AnyView(MapPage()) }), ("tips", { try? Tips.configure([.displayFrequency(.immediate)]); Tips.showAllTipsForTesting(); return AnyView(TipPage()) }),
    ("small", { AnyView(SmallPage()) }), ("empty", { AnyView(EmptyPages()) }), ("idscroll", { AnyView(IdScroll()) }), ("mapmoves", { AnyView(MapMoves()) }), ("r-fx", { AnyView(Rest_fx()) }), ("r-acc", { AnyView(Rest_acc()) }), ("r-watch", { AnyView(Rest_watch()) }), ("r-repeat", { AnyView(Rest_repeat()) }), ("r-spring", { AnyView(Rest_spring()) }), ("r-image", { AnyView(Rest_image()) }), ("r-scale", { AnyView(Rest_scale()) }), ("r-spacing", { AnyView(Rest_spacing()) }), ("r-spacing2", { AnyView(Rest_spacing2()) }), ("r-e1", { AnyView(Rest_e1()) }), ("r-e2", { AnyView(Rest_e2()) }), ("r-e3", { AnyView(Rest_e3()) }), ("r-info", { info(Text("x").listSectionSpacing(5), "cg"); info(Text("x").listSectionSpacing(.compact), "ls"); return AnyView(Text("i")) }), ("r-e4", { AnyView(Rest_e4()) }), ("r-e5", { AnyView(Rest_e5()) }), ("r-title", { AnyView(Rest_title()) }), ("inspector", { AnyView(InspectorPage()) }), ("split", { AnyView(SplitPage()) }), ("donut", { AnyView(Donut()) }), ("toolbar", { AnyView(ToolbarPage()) }), ("toolbar-plain", { AnyView(ToolbarPlain()) }),
] + dataPages + uikitPages + storePages + scrollPages + insetPages + idPages + taskPages + chartPages + envPages + meshPages + stylePages + dumpPages + shaderPages + shaderPages2 + hidePages + ownPages + treePages + fillPages + transPages + searchPages + searchPages2 + apiPages + toolPages + toolPages2 + toolPages3 + toolPages4 + numPages + monPages + nestPages + infPages
var window: UIWindow?
let last = Int((try? String(contentsOfFile: "/private/var/tmp/gal-to", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 999
func show(_ i: Int) {
    guard i < pages.count, i <= last, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { say("DONE"); return }
    let (name, make) = pages[i]
    say("PAGE \(i) \(name)")
    let w = UIWindow(windowScene: scene); w.windowLevel = .alert
    w.rootViewController = UIHostingController(rootView: make().frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(uiColor: .systemBackground)).environment(\.colorScheme, .light))
    w.isHidden = false; window = w
    DispatchQueue.main.asyncAfter(deadline: .now() + (name.hasPrefix("map") ? 3 : name.hasPrefix("sh-") ? 2 : 1.3)) {
        let r = UIGraphicsImageRenderer(bounds: w.bounds, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        try? r.pngData { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) }.write(to: URL(fileURLWithPath: "/private/var/tmp/gal-\(i)-\(name).png"))
        say("  drawn"); show(i + 1)
    }
}
@_cdecl("gest_start") public func start(_ f: Int32) { fd = f; dup2(f, 2); let from = Int((try? String(contentsOfFile: "/private/var/tmp/gal-from", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0; show(from) }
