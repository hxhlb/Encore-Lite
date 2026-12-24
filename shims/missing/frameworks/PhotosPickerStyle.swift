// SwiftUI's side of PhotosPicker.swift: the picker stays a button that opens a sheet. Module _PhotosUI_SwiftUI.
import SwiftUI

public struct PhotosPickerStyle: Equatable, Hashable, Sendable {
    let form: UInt8
    public static let presentation = PhotosPickerStyle(form: 0)
    public static let inline = PhotosPickerStyle(form: 1)
    public static let compact = PhotosPickerStyle(form: 2)
}
extension View {
    nonisolated public func photosPickerStyle(_ style: PhotosPickerStyle) -> some View { self }
    nonisolated public func photosPickerAccessoryVisibility(_ visibility: Visibility, edges: Edge.Set = .all) -> some View { self }
    nonisolated public func photosPickerDisabledCapabilities(_ disabledCapabilities: PHPickerCapabilities) -> some View { self }
}
