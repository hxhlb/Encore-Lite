// PHPickerConfiguration.mode (iOS 17). "Compact" is a single row of photos within the app's own view. iOS 16's picker has
// one form only, so the choice is not used.
public struct PHPickerMode: Equatable, Hashable, Sendable {
    let compactForm: Bool
    public static var `default`: PHPickerMode { PHPickerMode(compactForm: false) }
    public static var compact: PHPickerMode { PHPickerMode(compactForm: true) }
}

@_silgen_name("$s8PhotosUI21PHPickerConfigurationV4modeAA0C4ModeVvs")
public func encoreSetPickerMode(_ mode: PHPickerMode) {}
