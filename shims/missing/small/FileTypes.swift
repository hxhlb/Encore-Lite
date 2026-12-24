// Kinds of files that have a name of their own since iOS 18 (module UniformTypeIdentifiers).
import UniformTypeIdentifiers

extension UTType {
    public static var css: UTType { UTType(importedAs: "public.css", conformingTo: .text) }
    public static var heics: UTType { UTType(importedAs: "public.heics", conformingTo: .image) }
    public static var exr: UTType { UTType(importedAs: "com.ilm.openexr-image", conformingTo: .image) }
    public static var dng: UTType { UTType(importedAs: "com.adobe.raw-image", conformingTo: .rawImage) }
    public static var jpegxl: UTType { UTType(importedAs: "public.jpeg-xl", conformingTo: .image) }
    public static var tarArchive: UTType { UTType(importedAs: "public.tar-archive", conformingTo: .archive) }
    public static var ahap: UTType { UTType(importedAs: "com.apple.haptics.ahap", conformingTo: .data) }
    public static var geoJSON: UTType { UTType(importedAs: "public.geojson", conformingTo: .json) }
    public static var linkPresentationMetadata: UTType { UTType(importedAs: "com.apple.linkpresentation.metadata", conformingTo: .data) }
}
