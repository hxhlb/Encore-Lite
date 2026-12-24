# Test pages

Small clients of iOS 17 and 18 API, for seeing on the phone what the compatibility library does with it. They are compiled against
Apple's iOS SDK, as an app is, then adapted by the package's own `encore-patch rewrite` and signed, so they take the same way as
a real app.

- `styles`, `backgrounds-and-anchors`, `swiftui`, `symbols`, `tips`, `photos` and `snapping` define
  `@MainActor let pages: [() -> AnyView]`. An app around them shows one page at a time.
- `gallery` is a whole app that draws each of its pages to a picture.
- `check-*` define `more()`, which goes in place of `MORE` in `check-checks.swift`. Each check prints one line, `ok` or `NO`.

The SDK is not here, and neither are the macros of its toolchain (`@Model`, `@Entry`, `#Preview`), which Apple only ships with Xcode.
