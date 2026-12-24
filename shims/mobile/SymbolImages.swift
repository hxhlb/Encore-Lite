// `Image(systemName:)` for names iOS 16's SwiftUI does not list: it gives up before asking the catalog, so the
// catalog fallback in SymbolNames.m is never reached. The patcher renames these two imports to the wrappers, and `forced.txt`
// sends apps here for Label(_:systemImage:), whose picture SwiftUI makes itself. Under Apple's names the functions are for
// this library's own views that take a symbol's name (tabs, empty states, buttons), which find them when it is linked.
import SwiftUI
import UIKit

@_silgen_name("encore_older_symbol_name") private func encoreOlderSymbolName(_ name: UnsafePointer<CChar>) -> UnsafePointer<CChar>?

private func encoreSymbolName(_ name: String) -> String {
    let renamed = name.withCString { encoreOlderSymbolName($0).map { String(cString: $0) } } ?? name
    if UIImage(systemName: renamed) != nil { return renamed }
    // Newer than this system altogether (questionmark.shield): draw the nearest relative rather than nothing, by
    // dropping trailing parts of the name until a symbol exists.
    var parts = renamed.split(separator: ".")
    while parts.count > 1 {
        parts.removeLast()
        let shorter = parts.joined(separator: ".")
        if UIImage(systemName: shorter) != nil { return shorter }
    }
    return renamed
}

@_silgen_name("encoreSystemImage") private func systemImage(_ name: __owned String) -> Image
@_silgen_name("encoreSystemImageValue") private func systemImage(_ name: __owned String, _ value: Double?) -> Image

extension Image {
    @_silgen_name("$encoreImageSystemName")
    public init(encoreSystemName name: String) { self = systemImage(encoreSymbolName(name)) }

    @_silgen_name("$encoreImageSystemVariable")
    public init(encoreSystemName name: String, variableValue: Double?) { self = systemImage(encoreSymbolName(name), variableValue) }

    @_silgen_name("$s7SwiftUI5ImageV10systemNameACSS_tcfC")
    public init(encoreOwn name: String) { self.init(encoreSystemName: name) }

    @_silgen_name("$s7SwiftUI5ImageV10systemName13variableValueACSS_SdSgtcfC")
    public init(encoreOwn name: String, variableValue: Double?) { self.init(encoreSystemName: name, variableValue: variableValue) }
}
extension Label where Title == Text, Icon == Image {
    @_silgen_name("$s7SwiftUI5LabelVA2A4TextVRszAA5ImageVRs_rlE_06systemE0ACyAeGGAA18LocalizedStringKeyV_SStcfC")
    public init(encoreKey titleKey: LocalizedStringKey, systemImage name: String) {
        self.init { Text(titleKey) } icon: { Image(encoreSystemName: name) }
    }
    @_silgen_name("$s7SwiftUI5LabelVA2A4TextVRszAA5ImageVRs_rlE_06systemE0ACyAeGGqd___SStcSyRd__lufC")
    public init<S: StringProtocol>(encoreTitle title: S, systemImage name: String) {
        self.init { Text(title) } icon: { Image(encoreSystemName: name) }
    }
}
