import TipKit
struct Info: Codable, Sendable { let kind: String; let n: Int }
struct A1: Tip { static let ev = Tips.Event(id: "openedx"); var title: Text { Text("a") }; var rules: [Rule] { #Rule(Self.ev) { $0.donations.count >= 2 } } }
struct A2: Tip { var title: Text { Text("a") }; var rules: [Rule] { Rule(A1.ev) { PredicateExpressions.build_Comparison(lhs: PredicateExpressions.build_KeyPath(root: PredicateExpressions.build_donatedWithin(PredicateExpressions.build_KeyPath(root: $0, keyPath: \.donations), .week), keyPath: \.count), rhs: PredicateExpressions.build_Arg(2), op: .greaterThanOrEqual) } } }
struct A3: Tip { @Parameter static var on: Bool = false; var title: Text { Text("a") }; var rules: [Rule] { #Rule(Self.$on) { $0 == true } } }
struct A4: Tip { @Parameter(.transient) static var tr: Int = 1; var title: Text { Text("a") }; var rules: [Rule] { #Rule(Self.$tr) { $0 > 0 } } }
struct A5: Tip { static let ev = Tips.Event<Info>(id: "infosx"); var title: Text { Text("Filtered") }; var rules: [Rule] { Rule(Self.ev) { PredicateExpressions.build_Comparison(lhs: PredicateExpressions.build_KeyPath(root: PredicateExpressions.build_largestSubset(PredicateExpressions.build_DonationFilter(PredicateExpressions.build_KeyPath(root: $0, keyPath: \.donations), keyPath: \.n, op: .greaterThan, value: 0), groupedBy: \.kind), keyPath: \.count), rhs: PredicateExpressions.build_Arg(2), op: .greaterThanOrEqual) } } }
struct A6: Tip { var title: Text { Text("a") }; var options: [any TipOption] { Tips.MaxDisplayCount(5); Tips.IgnoresDisplayFrequency(true); if Bool.random() { Tips.MaxDisplayDuration(3) } }; var actions: [Action] { Action(id: "x", title: "X"); for i in 0..<2 { Action(id: "\(i)") { Text("l") } } } }
struct A7: Tip { var title: Text { Text("a") } }
@MainActor func more() async {
  try? Tips.resetDatastore(); try? Tips.configure([.displayFrequency(.immediate)])
  ck("A1 before", !A1().shouldDisplay); await A1.ev.donate(); await A1.ev.donate(); ck("donations", A1.ev.donations.count == 2, A1.ev.donations.count); ck("A1", A1().shouldDisplay); ck("A2", A2().shouldDisplay)
  ck("A3 before", !A3().shouldDisplay); A3.on = true; ck("A3 value", A3.on); ck("A3", A3().shouldDisplay); ck("A4", A4().shouldDisplay); A4.tr = 0; ck("A4 off", !A4().shouldDisplay)
  await A5.ev.donate(Info(kind: "x", n: 1)); await A5.ev.donate(Info(kind: "x", n: 0)); ck("A5 before", !A5().shouldDisplay); A5.ev.sendDonation(Info(kind: "x", n: 3)); ck("A5", A5().shouldDisplay); ck("dyn", A5.ev.donations.last?.n == 3)
  ck("A6 options", A6().options.count >= 2, A6().options); ck("A6 actions", A6().actions.map(\.id) == ["x", "0", "1"] && A6().actions.map(\.index) == [0, 1, 2], A6().actions.map(\.id))
  let g = TipGroup(.ordered) { A7(); A6() }; ck("group", g.currentTip?.id == A7().id, g.currentTip?.id ?? "nil"); A7().invalidate(reason: .actionPerformed); ck("status", A7().status == .invalidated(.actionPerformed), A7().status); try? await Task.sleep(for: .milliseconds(100)); ck("group next", g.currentTip?.id == A6().id, g.currentTip?.id ?? "nil")
  var seen: [String] = []; for await t in g.currentTipUpdates { seen.append(t.id); break }; ck("updates", seen == [A6().id], seen)
  Tips.hideAllTipsForTesting(); ck("hidden", !A6().shouldDisplay); Tips.showTipsForTesting([A7.self]); ck("shown", A7().shouldDisplay); ck("error", TipKitError.tipsDatastoreAlreadyConfigured.localizedDescription != ""); try? Tips.resetDatastore()
}
