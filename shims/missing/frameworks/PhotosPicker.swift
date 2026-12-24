// What iOS 17 added to PHPickerConfiguration. The type itself, the filters and the results are iOS 16's own (libswiftPhotosUI,
// which this library re-exports): SwiftUI's PhotosPicker takes them too. That picker has one form only, a sheet with
// everything in it, so "compact" (a row of photos within the app's view) and what else it should leave out are not used.
import UIKit

public struct PHPickerMode: Equatable, Hashable, Sendable {
    let compactForm: Bool
    public static var `default`: PHPickerMode { PHPickerMode(compactForm: false) }
    public static var compact: PHPickerMode { PHPickerMode(compactForm: true) }
}

@_silgen_name("$s8PhotosUI21PHPickerConfigurationV4modeAA0C4ModeVvs")
public func encoreSetPickerMode(_ mode: PHPickerMode) {}
@_silgen_name("$s8PhotosUI21PHPickerConfigurationV4modeAA0C4ModeVvg")
public func encorePickerMode() -> PHPickerMode { .default }
// PHPickerCapabilities and NSDirectionalRectEdge are plain sets of bits.
@_silgen_name("$s8PhotosUI21PHPickerConfigurationV20disabledCapabilitiesSo0cF0Vvs")
public func encoreSetDisabledCapabilities(_ capabilities: UInt) {}
@_silgen_name("$s8PhotosUI21PHPickerConfigurationV20disabledCapabilitiesSo0cF0Vvg")
public func encoreDisabledCapabilities() -> UInt { 0 }
@_silgen_name("$s8PhotosUI21PHPickerConfigurationV26edgesWithoutContentMarginsSo21NSDirectionalRectEdgeVvs")
public func encoreSetMarginlessEdges(_ edges: UInt) {}
@_silgen_name("$s8PhotosUI21PHPickerConfigurationV26edgesWithoutContentMarginsSo21NSDirectionalRectEdgeVvg")
public func encoreMarginlessEdges() -> UInt { 0 }
