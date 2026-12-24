import SwiftUI
import Observation
import Charts
nonisolated(unsafe) var out: [String] = []
func ck(_ n: String, _ ok: Bool, _ v: Any = "") { let l = "\(ok ? "ok " : "NO ") \(n) \(ok ? "" : "\(v)")"; out.append(l); NSLog("ZZ %@", l) }
func eq<T>(_ n: String, _ a: T, _ b: String) { let s = String(describing: a), r = String(reflecting: a); ck(n, s == b || r == b, "\(s) / \(r)") }
@MainActor func conformances() {
  eq("Calendar.Identifier", Calendar.Identifier.gregorian, "gregorian"); eq("islamicCivil", Calendar.Identifier.islamicCivil, "islamic-civil")
  eq("String.Index", "abc".index("abc".startIndex, offsetBy: 2), "2[utf8]"); eq("Region", Locale.Region.germany, "DE"); eq("Currency", Locale.Currency("EUR"), "EUR"); eq("Language", Locale.LanguageCode.french, "fr")
  eq("Measurement", Locale.MeasurementSystem.metric, "metric"); eq("Numbering", Locale.NumberingSystem("latn"), "latn"); eq("Script", Locale.Script.latin, "Latn"); eq("Subdivision", Locale.Subdivision("usca"), "usca"); eq("Variant", Locale.Variant("POSIX"), "POSIX"); eq("Collation", Locale.Collation("phonebk"), "phonebk")
  let u = [UUID(), UUID(), UUID()].sorted(); ck("UUID <", u[0] < u[1] && u[1] < u[2])
  let any: [Any] = [Calendar.Identifier.gregorian, Locale.Region.germany, "abc".startIndex, UnitCurve.linear, Animation.linear, ScrollDismissesKeyboardMode.immediately, ButtonBorderShape.capsule, ImageRenderer(content: Text("a"))]
  for a in any { ck("print \(type(of: a))", "\(a)".count + String(reflecting: a).count > 0) }
  ck("dump", { var s = ""; dump(any, to: &s); return s.count > 20 }())
  ck("Set Animation", Set([Animation.linear, .linear, .easeIn(duration: 2)]).count == 2); ck("Set Mode", Set([ScrollDismissesKeyboardMode.immediately, .never, .never]).count == 2); ck("Set Curve", Set([UnitCurve.linear, .easeIn, .linear]).count == 2)
  ck("AnyHashable", AnyHashable(Animation.linear) == AnyHashable(Animation.linear)); ck("UnitCurve print", "\(UnitCurve.easeInOut)" != "")
  ck("DateComponents", "\(DateComponents(calendar: Calendar(identifier: .gregorian), year: 2024))" != ""); ck("Calendar", "\(Calendar(identifier: .hebrew))" != "" && String(reflecting: Calendar.current) != "")
  ck("Renderer Observable", (ImageRenderer(content: Text("a")) as Any) is any Observable); ck("as CustomDebug", (Calendar.Identifier.hebrew as Any as? CustomDebugStringConvertible)?.debugDescription == "hebrew")
}
MORE
struct Root: View { @State var lines: [String] = []; var body: some View { ScrollView { Text(lines.joined(separator: "\n")).font(.system(size: 9, design: .monospaced)).frame(maxWidth: .infinity, alignment: .leading) }.task { conformances(); await more(); lines = out.filter { !$0.hasPrefix("ok") } + ["\(out.filter { $0.hasPrefix("ok") }.count) of \(out.count) ok"]; NSLog("ZZ DONE %@", lines.last!) } } }
@main struct N: App { var body: some Scene { WindowGroup { Root() } } }
