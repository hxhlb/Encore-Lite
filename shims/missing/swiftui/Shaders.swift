// iOS 16's SwiftUI cannot run Metal shaders. The values are recorded and the view is drawn without the effect.
import SwiftUI

@available(iOS 17.0, *)
@dynamicMemberLookup
public struct ShaderLibrary: Equatable, @unchecked Sendable {
    let bundle: Bundle?
    var url: URL?
    public static func bundle(_ bundle: Bundle) -> ShaderLibrary { ShaderLibrary(bundle: bundle) }
    public static var `default`: ShaderLibrary { ShaderLibrary(bundle: .main) }
    public init(url: URL) { self.init(bundle: nil, url: url) }
    init(bundle: Bundle?, url: URL? = nil) {
        self.bundle = bundle
        self.url = url
    }
    public subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction(library: self, name: name) }
}

@available(iOS 17.0, *)
@dynamicCallable
public struct ShaderFunction: Equatable, @unchecked Sendable {
    public var library: ShaderLibrary
    public var name: String
    public init(library: ShaderLibrary, name: String) {
        self.library = library
        self.name = name
    }
    public func dynamicallyCall(withArguments args: [Shader.Argument]) -> Shader {
        Shader(function: self, arguments: args)
    }
}

@available(iOS 17.0, *)
public struct Shader: Equatable, @unchecked Sendable {
    public struct Argument: Equatable, @unchecked Sendable {
        enum Storage: Equatable {
            case floats([Float])
            case boundingRect
            case color(Color)
        }
        let storage: Storage
        public static func _float(_ x: Float) -> Argument { Argument(storage: .floats([x])) }
        public static func _float2(_ x: Float, _ y: Float) -> Argument { Argument(storage: .floats([x, y])) }
        public static func _float3(_ x: Float, _ y: Float, _ z: Float) -> Argument { Argument(storage: .floats([x, y, z])) }
        public static func _float4(_ x: Float, _ y: Float, _ z: Float, _ w: Float) -> Argument { Argument(storage: .floats([x, y, z, w])) }
        public static func data(_ data: Data) -> Argument { Argument(storage: .floats([])) }
        public static var boundingRect: Argument { Argument(storage: .boundingRect) }
        public static func color(_ color: Color) -> Argument { Argument(storage: .color(color)) }
    }
    public var function: ShaderFunction
    public var arguments: [Argument]
    public init(function: ShaderFunction, arguments: [Argument]) {
        self.function = function
        self.arguments = arguments
    }
}

extension View {
    @available(iOS 17.0, *)
    public func colorEffect(_ shader: Shader, isEnabled: Bool = true) -> some View { self }

    @available(iOS 17.0, *)
    public func distortionEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View { self }

    @available(iOS 17.0, *)
    public func layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View { self }
}
