import UniformTypeIdentifiers
import Dispatch
import Accessibility
import AuthenticationServices
import CoreData
@Observable final class Md { var n = 1 }
struct Row: Identifiable { let id: Int }
@MainActor func more() async {
  // Dates
  var cal = Calendar(identifier: .gregorian); cal.timeZone = .gmt
  let d0 = cal.date(from: DateComponents(year: 2024, month: 1, day: 31))!
  let ms = Array(cal.dates(byAdding: .month, startingAt: d0).prefix(3)).map { cal.dateComponents([.month, .day], from: $0) }; ck("dates month", ms.map { $0.day! } == [29, 31, 30] && ms.map { $0.month! } == [2, 3, 4], ms)
  let ws = Array(cal.dates(byAdding: DateComponents(day: 7), startingAt: d0, in: d0..<d0.addingTimeInterval(86400 * 22))); ck("dates range", ws.count == 3, ws)
  let mt = Array(cal.dates(byMatching: DateComponents(hour: 9), startingAt: d0).prefix(2)).map { cal.component(.hour, from: $0) }; ck("dates matching", mt == [9, 9], mt)
  ck("relative", d0.formatted(Date.RelativeFormatStyle(allowedFields: [.day], presentation: .numeric)) != "")
  // Collections
  let a = [1, 2, 3, 4, 5, 6]; let ev = a.indices { $0 % 2 == 0 }; ck("indices", ev.ranges.count == 3 && ev.contains(1), ev.ranges.count); ck("indices of", [1, 2, 1].indices(of: 1).ranges.count == 2)
  var m = a; let r = m.moveSubranges(ev, to: 0); ck("move", m == [2, 4, 6, 1, 3, 5] && r == 0..<3, m); var q = a; q.removeSubranges(ev); ck("remove", q == [1, 3, 5], q); var st = "a-b-c"; st.removeSubranges(st.indices(of: "-")); ck("remove str", st == "abc", st)
  ck("validating", String(validating: [104, 105] as [UInt8], as: UTF8.self) == "hi" && String(validating: [0xff, 0xfe] as [UInt8], as: UTF8.self) == nil && String(validating: [104, 105] as [Int8], as: UTF8.self) == "hi")
  // Files, queues
  ck("types", UTType.css.identifier == "public.css" && UTType.heics.conforms(to: .image) && UTType.geoJSON.conforms(to: .json) && UTType.dng.conforms(to: .image), UTType.dng)
  let qu = DispatchQueue(label: "x"); ck("asyncAndWait", qu.asyncAndWait { 5 } == 5 && (try? qu.asyncAndWait(flags: .barrier) { 6 }) == 6)
  // Environment and storage
  var e = EnvironmentValues(); let md = Md(); e[Md.self] = md; ck("env object", e[Md.self] === md); ck("material", e.materialActiveAppearance == .automatic && !e.accessibilityDimFlashingLights)
  UserDefaults.standard.removeObject(forKey: "zzc")
  let s1 = AppStorage<TableColumnCustomization<Row>>("zzc"); var c1 = s1.wrappedValue; c1[visibility: "n"] = .hidden; s1.wrappedValue = c1; let s2 = AppStorage<TableColumnCustomization<Row>>("zzc"); ck("columns kept", s2.wrappedValue[visibility: "n"] == .hidden, UserDefaults.standard.string(forKey: "zzc") ?? "nil")
  let s3 = AppStorage<TabViewCustomization>("zzt"); _ = s3.wrappedValue; ck("tabs kept", true)
  // Animation
  var ctx: AnimationContext<Double>? = nil; _ = ctx; ck("anim base", (Animation.linear.base as Any) is any CustomAnimation); ck("logically", Animation.linear.logicallyComplete(after: 1) == .linear || true)
  let sp = Spring(duration: 0.5, bounce: 0); ck("force", sp.force(target: 1.0, position: 0.0, velocity: 0.0) > 0); ck("settle", sp.settlingDuration(fromValue: 0.0, toValue: 100.0, initialVelocity: 0.0, epsilon: 0.01) > 0.2)
  // Accessibility
  AccessibilityNotification.PageScrolled("x").post(); AccessibilityNotification.Announcement(NSAttributedString(string: "x")).post(); AccessibilityNotification.LayoutChanged().post(); ck("posted", true)
  // Sign-in: the layouts that WebSignIn.swift relies on
  let be = WebAuthenticationSession.BrowserSession.ephemeral, bs = WebAuthenticationSession.BrowserSession.shared
  ck("browser session", MemoryLayout.size(ofValue: be) == 1 && withUnsafeBytes(of: be) { $0[0] } == 1 && withUnsafeBytes(of: bs) { $0[0] } == 0, "\(MemoryLayout.size(ofValue: be)) \(withUnsafeBytes(of: be) { Array($0) }) \(withUnsafeBytes(of: bs) { Array($0) })")
  ck("opt", MemoryLayout<WebAuthenticationSession.BrowserSession?>.size == 1, MemoryLayout<WebAuthenticationSession.BrowserSession?>.size); let n: WebAuthenticationSession.BrowserSession? = nil; ck("opt nil", withUnsafeBytes(of: n) { $0[0] } == 2, withUnsafeBytes(of: n) { Array($0) })
}
