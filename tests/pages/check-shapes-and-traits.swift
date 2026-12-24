import UIKit
import AVFoundation
struct Tr: UITraitDefinition { static let defaultValue = 0; static let name = "x" }
struct Tb: UITraitDefinition { static let defaultValue = false }
enum En: Int { case a = 0, b = 1 }
struct Te: UITraitDefinition { static let defaultValue = En.a }
final class TV: UIView { var n = 0; @objc func ch() { n += 1 } }
@MainActor func more() async {
  let t = UITraitCollection(Tr.self, value: 3); ck("init trait", t[Tr.self] == 3, t[Tr.self]); let r = t.replacing(Tb.self, value: true); ck("replacing", r[Tb.self] && r[Tr.self] == 3, "\(r[Tb.self]) \(r[Tr.self])")
  let d = t.replacing(UITraitUserInterfaceStyle.self, value: .dark); ck("dark", d.userInterfaceStyle == .dark && d[Tr.self] == 3, d.userInterfaceStyle.rawValue); ck("enum", UITraitCollection(Te.self, value: .b)[Te.self] == .b); ck("scale", UITraitCollection(UITraitDisplayScale.self, value: 2).displayScale == 2)
  let sq = CGRect(x: 0, y: 0, width: 100, height: 100); func area<S: Shape>(_ s: S) -> CGRect { s.path(in: sq).boundingRect }
  let left = Rectangle().size(width: 60, height: 100), right = Rectangle().size(width: 60, height: 100).offset(x: 40)
  ck("union", area(left.union(right)).width == 100, area(left.union(right))); ck("intersection", area(left.intersection(right)).width == 20, area(left.intersection(right))); ck("subtracting", abs(area(left.subtracting(right)).width - 40) < 0.01, area(left.subtracting(right)))
  let x = left.symmetricDifference(right).path(in: sq); ck("xor", x.contains(CGPoint(x: 10, y: 50)) && !x.contains(CGPoint(x: 50, y: 50)) && x.contains(CGPoint(x: 90, y: 50))); ck("line", area(left.lineIntersection(right)).width <= 20.001 && area(left.lineSubtraction(right)).width >= 40, area(left.lineIntersection(right)))
  let v = TV(); v.registerForTraitChanges([UITraitUserInterfaceStyle.self], action: #selector(TV.ch)); let w = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first; w?.addSubview(v); v.overrideUserInterfaceStyle = .dark; try? await Task.sleep(for: .milliseconds(200)); ck("trait action", v.n >= 1, v.n)
  var b = UIBackgroundConfiguration.listHeader(); b.shadowProperties.radius = 3; ck("header", true); ck("reg", w?.windowScene?.registerForTraitChanges([UITraitUserInterfaceStyle.self], action: #selector(TV.ch)) != nil)
}
