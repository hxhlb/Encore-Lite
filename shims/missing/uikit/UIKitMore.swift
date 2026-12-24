// More of UIKit's Swift-only API of iOS 17 and 18, written against the SDK's UIKit (UIKitSwift.swift is the part that cannot be).
import ImageIO
import UIKit

// MARK: Reading pictures

public struct UIImageReader {
    public struct Configuration: Equatable {
        public var prefersHighDynamicRange = false
        public var preparesImagesForDisplay = false
        public var preferredThumbnailSize: CGSize = .zero
        public var pixelsPerInch: Double = 0
        public init() {}
    }
    public static let `default` = UIImageReader(configuration: Configuration())
    public let configuration: Configuration
    public init(configuration: Configuration) { self.configuration = configuration }

    public func image(contentsOf fileURL: URL) -> UIImage? { (try? Data(contentsOf: fileURL, options: .mappedIfSafe)).flatMap(image(data:)) }
    public func image(data: Data) -> UIImage? {
        let size = configuration.preferredThumbnailSize
        var made: UIImage?
        if size.width > 0, size.height > 0, let source = CGImageSourceCreateWithData(data as CFData, nil),
           let small = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                                                       kCGImageSourceThumbnailMaxPixelSize: max(size.width, size.height) * UIScreen.main.scale] as CFDictionary) {
            made = UIImage(cgImage: small, scale: UIScreen.main.scale, orientation: .up)
        } else {
            made = configuration.pixelsPerInch > 0 ? UIImage(data: data, scale: configuration.pixelsPerInch / 72) : UIImage(data: data)
        }
        return configuration.preparesImagesForDisplay ? made?.preparingForDisplay() ?? made : made
    }
    public func image(contentsOf fileURL: URL) async -> UIImage? { await Task.detached { self.image(contentsOf: fileURL) as UIImage? }.value }
    public func image(data: Data) async -> UIImage? { await Task.detached { self.image(data: data) as UIImage? }.value }
}

// MARK: List rows

extension UIListContentConfiguration {
    public static func header() -> UIListContentConfiguration { .groupedHeader() }
    public static func footer() -> UIListContentConfiguration { .groupedFooter() }
    /// iOS 16 draws rows opaque.
    public var alpha: CGFloat { get { 1 } set {} }
}
extension UIListContentConfiguration.ImageProperties {
    // Nothing on iOS 16 draws an outline around a row's picture.
    public var strokeColor: UIColor? { get { nil } set {} }
    public var strokeColorTransformer: UIConfigurationColorTransformer? { get { nil } set {} }
    public func resolvedStrokeColor(for tintColor: UIColor) -> UIColor { tintColor }
    public var strokeWidth: CGFloat { get { 0 } set {} }
}

// MARK: Windows

public struct UISceneSessionActivationRequest: Hashable {
    public let role: UISceneSession.Role
    public let session: UISceneSession?
    public var userActivity: NSUserActivity?
    public var options: UIScene.ActivationRequestOptions?
    public init(role: UISceneSession.Role = .windowApplication, userActivity: NSUserActivity? = nil, options: UIScene.ActivationRequestOptions? = nil) {
        self.role = role
        session = nil
        self.userActivity = userActivity
        self.options = options
    }
    @MainActor public init(session: UISceneSession, userActivity: NSUserActivity? = nil, options: UIScene.ActivationRequestOptions? = nil) {
        role = session.role
        self.session = session
        self.userActivity = userActivity
        self.options = options
    }
}
extension UIApplication {
    @MainActor public func activateSceneSession(for request: UISceneSessionActivationRequest, errorHandler: ((any Error) -> Void)? = nil) {
        requestSceneSessionActivation(request.session, userActivity: request.userActivity, options: request.options, errorHandler: errorHandler)
    }
}
public protocol UIWindowScenePlacement: Hashable { func _makeBridgedPlacement() -> AnyObject? }
extension UIWindowScenePlacement { public func _makeBridgedPlacement() -> AnyObject? { nil } }
public struct UIWindowSceneStandardPlacement: UIWindowScenePlacement { public init() {} }
public struct UIWindowSceneProminentPlacement: UIWindowScenePlacement { public init() {} }
public struct UIWindowSceneReplacePlacement: UIWindowScenePlacement { public init() {} }
public struct UIWindowScenePushPlacement: UIWindowScenePlacement { public init() {} }
extension UIWindowScenePlacement where Self == UIWindowSceneStandardPlacement { public static func standard() -> Self { Self() } }
extension UIWindowScenePlacement where Self == UIWindowSceneProminentPlacement { public static func prominent() -> Self { Self() } }
private let placementKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
extension UIWindowScene.ActivationRequestOptions {
    @MainActor public var placement: (any UIWindowScenePlacement)? {
        get { objc_getAssociatedObject(self, placementKey) as? any UIWindowScenePlacement }
        set { objc_setAssociatedObject(self, placementKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
}

// MARK: Pictures as data

@_cdecl("UIImageHEICRepresentation") public func heic(_ image: UIImage) -> Unmanaged<NSData>? {
    guard let picture = image.cgImage ?? UIGraphicsImageRenderer(size: image.size).image(actions: { _ in image.draw(at: .zero) }).cgImage else { return nil }
    let data = NSMutableData()
    guard let target = CGImageDestinationCreateWithData(data, "public.heic" as CFString, 1, nil) else { return nil }
    let turned: [UIImage.Orientation: Int] = [.up: 1, .down: 3, .left: 8, .right: 6, .upMirrored: 2, .downMirrored: 4, .leftMirrored: 5, .rightMirrored: 7]
    CGImageDestinationAddImage(target, picture, [kCGImagePropertyOrientation: turned[image.imageOrientation] ?? 1] as CFDictionary)
    return CGImageDestinationFinalize(target) ? Unmanaged.passRetained(data).autorelease() : nil
}
