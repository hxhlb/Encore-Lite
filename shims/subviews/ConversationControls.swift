import SwiftUI
import UIKit

public struct IsSelectionEnabledTraitKey: _ViewTraitKey {
    public static var defaultValue: Bool { true }
}

#if !ENCORE_MOBILE      // ScrollTargets.swift
// IDs are resolved inside the nearest ScrollViewReader. Programmatic
// scrolling never replaces the app's own scroll view delegate.
extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE14scrollPosition2id6anchorQrAA7BindingVyqd__SgG_AA9UnitPointVSgtSHRd__lF")
    public func encoreScrollID<ID: Hashable>(id: Binding<ID?>, anchor: UnitPoint?) -> some View {
        ScrollViewReader { proxy in
            self.onAppear {
                if let target = id.wrappedValue { proxy.scrollTo(target, anchor: anchor) }
            }.onChange(of: id.wrappedValue) { target in
                if let target { proxy.scrollTo(target, anchor: anchor) }
            }
        }
    }
}
#endif
