import SwiftUI
import TipKit
struct Info: Codable, Sendable { let kind: String; let n: Int }
struct A: Tip { static let opened = Tips.Event(id: "opened"); @Parameter static var on: Bool = false; @Parameter(.transient) static var tr: Int = 1
  var title: Text { Text("First tip") }; var message: Text? { Text("Shown once a rule holds.") }; var image: Image? { Image(systemName: "star.fill") }
  var actions: [Action] { Action(id: "more", title: "Learn more"); Action(id: "bold") { Text("Bold **label**") } }
  var rules: [Rule] { #Rule(Self.$on) { $0 == true }; Rule(Self.opened) { PredicateExpressions.build_Comparison(lhs: PredicateExpressions.build_KeyPath(root: PredicateExpressions.build_donatedWithin(PredicateExpressions.build_KeyPath(root: $0, keyPath: \.donations), .week), keyPath: \.count), rhs: PredicateExpressions.build_Arg(2), op: .greaterThanOrEqual) }; #Rule(Self.$tr) { $0 > 0 } }
  var options: [any TipOption] { Tips.MaxDisplayCount(5); Tips.IgnoresDisplayFrequency(true) } }
struct B: Tip { var title: Text { Text("Second tip") }; var message: Text? { Text("After the first is closed.") } }
struct C: Tip { static let ev = Tips.Event<Info>(id: "infos"); var title: Text { Text("Filtered") }; var rules: [Rule] { Rule(Self.ev) { PredicateExpressions.build_Comparison(lhs: PredicateExpressions.build_KeyPath(root: PredicateExpressions.build_largestSubset(PredicateExpressions.build_DonationFilter(PredicateExpressions.build_KeyPath(root: $0, keyPath: \.donations), keyPath: \.n, op: .greaterThan, value: 0), groupedBy: \.kind), keyPath: \.count), rhs: PredicateExpressions.build_Arg(2), op: .greaterThanOrEqual) } } }
struct P: Tip { var title: Text { Text("Popover tip") }; var message: Text? { Text("Points at the button") }; var image: Image? { Image(systemName: "hand.tap") } }
struct U: UIViewRepresentable { func makeUIView(context: Context) -> TipUIView { let v = TipUIView(P()); v.cornerRadius = 24; v.imageStyle = Color.orange; v.setContentHuggingPriority(.required, for: .vertical); return v }; func updateUIView(_ v: TipUIView, context: Context) {} }
struct Root: View { @State var group = TipGroup(.ordered) { A(); B() }; @State var pop = false; @State var log = ""
  var body: some View { let _ = NSLog("ZZ body"); VStack(spacing: 14) {
    TipView(group.currentTip) { a in log = "action \(a.id) \(a.index ?? -1)" }
    TipView(C()).tipViewStyle(.miniTip)
    Button("donate") { Task { await A.opened.donate(); A.on = true; await C.ev.donate(Info(kind: "x", n: 1)); NSLog("ZZ %d on %d should %d cur %@", A.opened.donations.count, A.on ? 1 : 0, A().shouldDisplay ? 1 : 0, group.currentTip?.id ?? "nil") } }
    Button("popover") { pop = true }.popoverTip(pop ? P() : nil, arrowEdge: .bottom)
    Text("\(log) now \(group.currentTip?.id ?? "none")")
    U().frame(height: 90)
    Spacer() }.padding() }
}
@main struct N: App { init() { try? Tips.resetDatastore(); try? Tips.configure([.displayFrequency(.immediate), .datastoreLocation(.applicationDefault)]) }; var body: some Scene { WindowGroup { Root() } } }
