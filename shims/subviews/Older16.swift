import SwiftUI
import UIKit

// SwiftUI of iOS 16.1 to 16.4 for phones on an earlier iOS 16. Newer phones use the system's: the patcher asks each phone what
// it lacks. The names are matched by build_missing.name_the_rest.

// MARK: - Bouncing

public struct ScrollBounceBehavior: Sendable {
    let kind: UInt8
    public static var automatic: Self { Self(kind: 0) }
    public static var always: Self { Self(kind: 1) }
    public static var basedOnSize: Self { Self(kind: 2) }
}
private struct BounceProbe: UIViewRepresentable {
    let behavior: ScrollBounceBehavior
    let axes: Axis.Set
    func makeUIView(context: Context) -> ScrollProbe {
        let view = ScrollProbe()
        view.isSetting = true
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: ScrollProbe, context: Context) {
        view.handle = { scroll in
            guard behavior.kind > 0 else { return }
            let always = behavior.kind == 1
            if axes.contains(.vertical), scroll.alwaysBounceVertical != always { scroll.alwaysBounceVertical = always }
            if axes.contains(.horizontal), scroll.alwaysBounceHorizontal != always { scroll.alwaysBounceHorizontal = always }
        }
        view.requestSample()
    }
}
private struct BounceKey: EnvironmentKey { static var defaultValue: [ScrollBounceBehavior] { [.automatic, .automatic] } }
extension EnvironmentValues {
    public var verticalScrollBounceBehavior: ScrollBounceBehavior {
        get { self[BounceKey.self][0] }
        set { self[BounceKey.self][0] = newValue }
    }
    public var horizontalScrollBounceBehavior: ScrollBounceBehavior {
        get { self[BounceKey.self][1] }
        set { self[BounceKey.self][1] = newValue }
    }
}

// MARK: - Sheets

/// Runs with the controller that is presented as a sheet, once the content is in it and on every update.
private struct SheetProbe: UIViewRepresentable {
    let change: (UIViewController, UISheetPresentationController?) -> Void
    final class Probe: UIView {
        var change: ((UIViewController, UISheetPresentationController?) -> Void)?
        override func didMoveToWindow() { super.didMoveToWindow(); apply() }
        func apply() {
            guard window != nil else { return }
            var responder: UIResponder? = self, controller: UIViewController?
            while let next = responder?.next {
                if let found = next as? UIViewController { controller = found; if found.presentingViewController?.presentedViewController === found { break } }
                responder = next
            }
            guard let controller, controller.presentingViewController != nil else { return }
            change?(controller, controller.sheetPresentationController)
        }
    }
    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: Probe, context: Context) {
        view.change = change
        DispatchQueue.main.async { view.apply() }
    }
}

public struct PresentationAdaptation: Sendable {
    let kind: UInt8
    public static var automatic: Self { Self(kind: 0) }
    public static var none: Self { Self(kind: 1) }
    public static var popover: Self { Self(kind: 2) }
    public static var sheet: Self { Self(kind: 3) }
    public static var fullScreenCover: Self { Self(kind: 4) }
}
public struct PresentationContentInteraction: Equatable, Sendable {
    let kind: UInt8
    public static var automatic: Self { Self(kind: 0) }
    public static var resizes: Self { Self(kind: 1) }
    public static var scrolls: Self { Self(kind: 2) }
}
public struct PresentationBackgroundInteraction: Sendable {
    let kind: UInt8
    var detent: String?
    public static var automatic: Self { Self(kind: 0) }
    public static var enabled: Self { Self(kind: 1) }
    public static var disabled: Self { Self(kind: 2) }
    public static func enabled(upThrough detent: PresentationDetent) -> Self {
        Self(kind: 1, detent: detent == .medium ? "com.apple.UIKit.medium" : detent == .large ? "com.apple.UIKit.large" : "")
    }
}
public struct MenuActionDismissBehavior: Equatable {
    let kind: UInt8
    public static var automatic: Self { Self(kind: 0) }
    public static var enabled: Self { Self(kind: 1) }
    public static var disabled: Self { Self(kind: 2) }
}

extension View {
    public func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View {
        background(BounceProbe(behavior: behavior, axes: axes))
    }
    public func presentationCornerRadius(_ cornerRadius: CGFloat?) -> some View {
        background(SheetProbe { _, sheet in sheet?.preferredCornerRadius = cornerRadius })
    }
    public func presentationContentInteraction(_ behavior: PresentationContentInteraction) -> some View {
        background(SheetProbe { _, sheet in sheet?.prefersScrollingExpandsWhenScrolledToEdge = behavior != .scrolls })
    }
    public func presentationBackgroundInteraction(_ interaction: PresentationBackgroundInteraction) -> some View {
        background(SheetProbe { _, sheet in
            guard let sheet else { return }
            if interaction.kind != 1 { sheet.largestUndimmedDetentIdentifier = nil; return }
            // A detent of the app's own has an identifier only SwiftUI knows: take the one below the largest.
            let known = sheet.detents.map(\.identifier)
            sheet.largestUndimmedDetentIdentifier = interaction.detent.map { name in
                name.isEmpty ? (known.count > 1 ? known[known.count - 2] : known.last ?? .large) : .init(name)
            } ?? known.last ?? .large
        })
    }
    public func presentationBackground<S: ShapeStyle>(_ style: S) -> some View {
        presentationBackground(alignment: .center) { Rectangle().fill(style) }
    }
    public func presentationBackground<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(alignment: alignment) { content().ignoresSafeArea() }
            .background(SheetProbe { controller, _ in controller.view.backgroundColor = .clear })
    }
    // Before iOS 16.4 a popover on an iPhone is always a sheet.
    public func presentationCompactAdaptation(_ adaptation: PresentationAdaptation) -> some View { self }
    public func presentationCompactAdaptation(horizontal: PresentationAdaptation, vertical: PresentationAdaptation) -> some View { self }
    public func menuActionDismissBehavior(_ behavior: MenuActionDismissBehavior) -> some View { self }
}

// MARK: - The rest

extension ButtonBorderShape { public static var circle: ButtonBorderShape { .capsule } }
extension Text {
    public func monospaced(_ isActive: Bool = true) -> Text { isActive ? font(.body.monospaced()) : self }
}
public struct MenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.content }
}
public struct CompactMenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.content }
}

private var safeAreaKey = 0
extension UIHostingController {
    /// Without any region the content ignores the safe area. `_disableSafeArea` is what iOS 16's own property sets.
    @MainActor public var safeAreaRegions: SafeAreaRegions {
        get { (objc_getAssociatedObject(self, &safeAreaKey) as? UInt).map { SafeAreaRegions(rawValue: $0) } ?? .all }
        set {
            objc_setAssociatedObject(self, &safeAreaKey, newValue.rawValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            _disableSafeArea = newValue.isEmpty
        }
    }
}
