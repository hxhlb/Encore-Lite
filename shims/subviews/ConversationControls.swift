import SwiftUI
import UIKit

// Observe the search environment inside the native iOS 16 search hierarchy.
// The system still owns the text field, keyboard and cancel button.
private struct SearchActivity: View {
    @Binding var presented: Bool
    @Environment(\.isSearching) private var active
    @Environment(\.dismissSearch) private var dismissSearch

    var body: some View {
        Color.clear.onChange(of: active) { value in
            if presented != value { presented = value }
        }.onChange(of: presented) { value in
            if !value && active { dismissSearch() }
        }
    }
}

extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE10searchable4text11isPresented9placement6promptQrAA7BindingVySSG_AJySbGAA20SearchFieldPlacementVAA4TextVSgtF")
    public func encoreSearch(text: Binding<String>, isPresented: Binding<Bool>,
                             placement: SearchFieldPlacement, prompt: Text?) -> some View {
        background(SearchActivity(presented: isPresented).allowsHitTesting(false))
            .searchable(text: text, placement: placement, prompt: prompt)
    }
}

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
