struct ThemeKey: EnvironmentKey { static let defaultValue = Color.gray }
extension EnvironmentValues { var theme: Color { get { self[ThemeKey.self] } set { self[ThemeKey.self] = newValue } } }
struct Scheme: ShapeStyle { func resolve(in e: EnvironmentValues) -> Color { e.colorScheme == .dark ? .yellow : .red } }
struct Exact: ShapeStyle { func resolve(in e: EnvironmentValues) -> Color.Resolved { Color.Resolved(red: 0, green: 0.6, blue: 0.2) } }
struct Themed: ShapeStyle { func resolve(in e: EnvironmentValues) -> some ShapeStyle { e.theme.opacity(0.8) } }
struct Grad: ShapeStyle { func resolve(in e: EnvironmentValues) -> some ShapeStyle { LinearGradient(colors: [e.theme, .purple], startPoint: .leading, endPoint: .trailing) } }
struct Gen<A: ShapeStyle, B: ShapeStyle>: ShapeStyle { var a: A, b: B; func resolve(in e: EnvironmentValues) -> AnyShapeStyle { e.colorScheme == .dark ? AnyShapeStyle(a) : AnyShapeStyle(b) } }
struct Nested: ShapeStyle { func resolve(in e: EnvironmentValues) -> Themed { Themed() } }
enum Pick: ShapeStyle { case one, two; func resolve(in e: EnvironmentValues) -> Color { self == .one ? .orange : .teal } }
extension ShapeStyle where Self == Scheme { static var scheme: Scheme { Scheme() } }
struct Row<S: ShapeStyle>: View { let n: String; let s: S
    var body: some View { HStack { Text(n).foregroundStyle(s); Text(n + " view").padding(4).font(.title3).modifier(FG(s: s)); Circle().fill(s).frame(width: 26); Capsule().stroke(s, lineWidth: 3).frame(width: 40, height: 20); Image(systemName: "star.fill").foregroundStyle(s); Text("bg").background(s) } } }
struct FG<S: ShapeStyle>: ViewModifier { let s: S; func body(content: Content) -> some View { content.foregroundStyle(s) } }
struct Resolver: View { @Environment(\.self) var env; var body: some View { let c = Color.red.resolve(in: env); let d = Exact().resolve(in: env); Text("\(c.red, specifier: "%.2f") \(d.green, specifier: "%.2f")") } }
@ViewBuilder func all() -> some View {
    VStack(alignment: .leading, spacing: 10) {
        Row(n: "Scheme", s: .scheme); Row(n: "Exact", s: Exact()); Row(n: "Themed", s: Themed()); Row(n: "Grad", s: Grad()); Row(n: "Gen", s: Gen(a: .white, b: Pick.two)); Row(n: "Nested", s: Nested()); Row(n: "Pick", s: Pick.one)
        Row(n: "Opacity", s: Scheme().opacity(0.4)); Row(n: "Any", s: AnyShapeStyle(Exact())); Row(n: "Shadow", s: Pick.two.shadow(.drop(radius: 2, y: 3)))
        Row(n: "2nd", s: Scheme().secondary)
        (Text("two ").foregroundStyle(Pick.one) + Text("styles").foregroundStyle(Exact())).font(.title)
        Text("hier").foregroundStyle(Scheme(), Exact()); Label("tint", systemImage: "heart").tint(Pick.one)
        Resolver()
    }.environment(\.theme, .blue)
}
@MainActor let pages: [() -> AnyView] = [ { AnyView(all()) }, { AnyView(all().environment(\.colorScheme, .dark).background(.black)) } ]
