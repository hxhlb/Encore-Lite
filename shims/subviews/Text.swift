import Foundation

// Go through iOS 16's Collection witnesses. The specialized CharacterView
// accessors are newer, even though the public Collection API already exists.
@inline(never)
private func textFromCharacters<C: Collection>(_ view: C) -> String where C.Element == Character {
    var result = ""
    for character in view { result.append(character) }
    return result
}

extension String {
    @_silgen_name("$sSS10FoundationE11_charactersSSAA16AttributedStringV13CharacterViewV_tcfC")
    public init(encoreCharacters view: AttributedString.CharacterView) {
        self = textFromCharacters(view)
    }
}

extension AttributedString.CharacterView {
    @_silgen_name("$s10Foundation16AttributedStringV13CharacterViewV6_countSivg")
    public func encoreCount() -> Int { count }

    @_silgen_name("$s10Foundation16AttributedStringV13CharacterViewV6_index_8offsetBy07limitedH0AC5IndexVSgAJ_SiAJtF")
    public func encoreIndex(_ index: Index, offsetBy n: Int, limitedBy limit: Index) -> Index? {
        self.index(index, offsetBy: n, limitedBy: limit)
    }

    @_silgen_name("$s10Foundation16AttributedStringV13CharacterViewV6_index_8offsetByAC5IndexVAI_SitF")
    public func encoreIndex(_ index: Index, offsetBy n: Int) -> Index {
        self.index(index, offsetBy: n)
    }

    @_silgen_name("$s10Foundation16AttributedStringV13CharacterViewV9_distance4from2toSiAC5IndexV_AJtF")
    public func encoreDistance(from: Index, to: Index) -> Int { distance(from: from, to: to) }
}

import SwiftUI

extension Text {
    @_silgen_name("$s7SwiftUI4TextV15foregroundStyleyACxAA05ShapeE0RzlF")
    public func encoreForeground<Style: ShapeStyle>(_ style: Style) -> Text {
        encoreColor(of: style).map { foregroundColor($0) } ?? self
    }
}

/// The color a style comes to. Text that stays a Text can have one color only on iOS 16, so a gradient becomes its middle.
func encoreColor(of style: Any, depth: Int = 0) -> Color? {
    if let color = style as? Color { return color }
    if style is TintShapeStyle { return .accentColor }
    if style is BackgroundStyle { return Color(uiColor: .systemBackground) }
    if style is ForegroundStyle { return nil }
    let shades: [CGFloat] = [1, 0.5, 0.3, 0.2, 0.1]
    if style is HierarchicalShapeStyle {
        let level = Mirror(reflecting: style).children.lazy.compactMap { ($0.value as? UInt32).map(Int.init) ?? $0.value as? Int }.first ?? 0
        return level < 5 ? [Color.primary, .secondary, Color(uiColor: .tertiaryLabel), Color(uiColor: .quaternaryLabel), Color(uiColor: .quaternaryLabel)][level] : .secondary
    }
    func mixed(_ stops: [Gradient.Stop]) -> Color? {
        guard !stops.isEmpty else { return nil }
        var sum = (r: CGFloat(0), g: CGFloat(0), b: CGFloat(0), a: CGFloat(0))
        for stop in stops {
            var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
            UIColor(stop.color).getRed(&r, green: &g, blue: &b, alpha: &a)
            sum = (sum.r + r, sum.g + g, sum.b + b, sum.a + a)
        }
        let n = CGFloat(stops.count)
        return Color(.sRGB, red: sum.r / n, green: sum.g / n, blue: sum.b / n, opacity: sum.a / n)
    }
    if let gradient = style as? Gradient { return mixed(gradient.stops) }
    let name = String(describing: type(of: style))
    // A type-erased color is the color's own one reference.
    if name.hasPrefix("ColorBox"), MemoryLayout<Color>.size == MemoryLayout<AnyObject>.size { return unsafeBitCast(style as AnyObject, to: Color.self) }
    // Styles of ../missing/swiftui/SmallTypes.swift, another module.
    let named: [String: UIColor] = ["PlaceholderTextShapeStyle": .placeholderText, "FillShapeStyle": .systemFill, "SeparatorShapeStyle": .separator, "LinkShapeStyle": .link]
    if let known = named[name] { return Color(uiColor: known) }
    // The rest are wrappers and gradients with private parts: AnyShapeStyle, opacity(_:), Color.blue.secondary, LinearGradient…
    guard depth < 6 else { return nil }
    #if ENCORE_MOBILE
    if let custom = style as? any ShapeStyle, let color = encoreCustomColor(custom) { return color }
    #endif
    if name == "Resolved" {         // Color.Resolved, of ../missing/swiftui/Styles.swift
        let parts = Mirror(reflecting: style).children.compactMap { ($0.value as? Float).map(Double.init) }
        if parts.count == 4 { return Color(.sRGBLinear, red: parts[0], green: parts[1], blue: parts[2], opacity: parts[3]) }
    }
    var found: Color?, opacity: CGFloat = 1
    for child in Mirror(reflecting: style).children {
        switch child.label {
        case "opacity": opacity *= (child.value as? Double).map { CGFloat($0) } ?? (child.value as? Float).map { CGFloat($0) } ?? 1
        case "offset", "level": if let level = child.value as? Int, level >= 0 { opacity *= shades[min(level, 4)] }
        default: if found == nil { found = encoreColor(of: child.value, depth: depth + 1) }
        }
    }
    if found == nil, let parent = Mirror(reflecting: style).superclassMirror {
        for child in parent.children where found == nil { found = encoreColor(of: child.value, depth: depth + 1) }
    }
    return found.map { opacity < 1 ? $0.opacity(Double(opacity)) : $0 }
}
