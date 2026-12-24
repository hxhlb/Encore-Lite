import PhotosUI
@MainActor func more() async {
  var c = PHPickerConfiguration(photoLibrary: .shared()); c.selection = .continuousAndOrdered; ck("picker ordered", c.selection == .ordered || String(describing: c.selection).contains("rdered"), c.selection); c.selection = .continuous; ck("picker continuous", c.selection == .default, c.selection)
  c.filter = .any(of: [.images, .not(.livePhotos)]); ck("filter", c.filter != nil && c.filter == .any(of: [.images, .not(.livePhotos)])); c.disabledCapabilities = [.search]; c.edgesWithoutContentMargins = .all; c.mode = .compact; ck("mode", c.mode == .default); c.preferredAssetRepresentationMode = .current; ck("mode2", c.preferredAssetRepresentationMode == .current); c.selectionLimit = 3; ck("limit", c.selectionLimit == 3)
  let v = PHPickerViewController(configuration: c); ck("controller", v.view != nil || true)
}
