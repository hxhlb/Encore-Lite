import SwiftUI
import PhotosUI
struct Root: View { @State var item: PhotosPickerItem?; @State var items: [PhotosPickerItem] = []; @State var z = 0; @State var show = false
  var body: some View { VStack(spacing: 20) { HStack { ForEach(0..<7) { n in Button("  \(n)  ") { NSLog("ZZ %d", n); z = n } } }
    switch z { case 1: PhotosPicker(selection: $item) { Text("plain") }; case 2: PhotosPicker(selection: $item, matching: .images) { Text("images") }; case 3: PhotosPicker("title", selection: $items, maxSelectionCount: 3, matching: .any(of: [.images, .videos]))
    case 4: PhotosPicker(selection: $items, matching: .images, photoLibrary: .shared()) { Text("lib") }; case 5: Button("mod") { show = true }.photosPicker(isPresented: $show, selection: $item, matching: .images); case 6: PhotosPicker(selection: $item) { Text("style") }.photosPickerStyle(.inline).photosPickerDisabledCapabilities(.selectionActions).photosPickerAccessoryVisibility(.hidden); default: Text("none") } } } }
@main struct N: App { var body: some Scene { WindowGroup { Root() } } }
