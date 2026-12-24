// Proxies for connections (iOS 17). URLSession on iOS 16 takes SOCKS and HTTP proxies from a dictionary, so those work there;
// relays, and proxies for a single NWConnection or a web view, do not exist (module Network).
import Foundation
import Network

public struct ProxyConfiguration: CustomDebugStringConvertible, Sendable {
    enum Kind: Sendable { case socks, http, relay }
    final class Login: @unchecked Sendable { var user: String?, password: String? }
    let kind: Kind
    let host: String
    let port: Int
    let login = Login()
    public var allowFailover = false
    public var matchDomains: [String] = []
    public var excludedDomains: [String] = []
    private init(_ kind: Kind, _ endpoint: NWEndpoint?) {
        self.kind = kind
        if case .hostPort(let host, let port)? = endpoint { self.host = "\(host)"; self.port = Int(port.rawValue) } else { host = ""; port = 0 }
    }
    public init(socksv5Proxy: NWEndpoint) { self.init(.socks, socksv5Proxy) }
    public init(httpCONNECTProxy: NWEndpoint, tlsOptions: NWProtocolTLS.Options? = nil) { self.init(.http, httpCONNECTProxy) }
    public init(relayHops: [RelayHop]) { self.init(.relay, nil) }
    public init(obliviousHTTPRelay: RelayHop, relayResourcePath: String, gatewayKeyConfig: Data, matchDomains: [String]) { self.init(.relay, nil); self.matchDomains = matchDomains }
    public func applyCredential(username: String, password: String) { login.user = username; login.password = password }
    public var debugDescription: String { "ProxyConfiguration(\(kind) \(host):\(port))" }

    public struct RelayHop: CustomDebugStringConvertible, Sendable {
        public init(http3RelayEndpoint: NWEndpoint, http2RelayEndpoint: NWEndpoint? = nil, tlsOptions: NWProtocolTLS.Options = .init(), additionalHTTPHeaderFields: [String: String] = [:]) {}
        public init(http2RelayEndpoint: NWEndpoint, tlsOptions: NWProtocolTLS.Options = .init(), additionalHTTPHeaderFields: [String: String] = [:]) {}
        public var debugDescription: String { "RelayHop" }
    }

    var dictionary: [AnyHashable: Any] {
        guard !host.isEmpty else { return [:] }
        var made: [AnyHashable: Any] = [:]
        switch kind {
        case .socks:
            made = ["SOCKSEnable": 1, "SOCKSProxy": host, "SOCKSPort": port, "kCFStreamPropertySOCKSVersion": "kCFStreamSocketSOCKSVersion5"]
            if let user = login.user { made["SOCKSUser"] = user; made["kCFStreamPropertySOCKSUser"] = user }
            if let password = login.password { made["kCFStreamPropertySOCKSPassword"] = password }
        case .http:
            made = ["HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port, "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port]
            if let user = login.user { made["kCFProxyUsernameKey"] = user }
            if let password = login.password { made["kCFProxyPasswordKey"] = password }
        case .relay: return [:]
        }
        if !excludedDomains.isEmpty { made["ExceptionsList"] = excludedDomains.flatMap { [$0, "*." + $0] } }
        return made
    }
}
private let proxiesKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
extension URLSessionConfiguration {
    public var proxyConfigurations: [ProxyConfiguration] {
        get { objc_getAssociatedObject(self, proxiesKey) as? [ProxyConfiguration] ?? [] }
        set {
            objc_setAssociatedObject(self, proxiesKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            let proxy = newValue.lazy.map(\.dictionary).first { !$0.isEmpty }
            if let proxy { connectionProxyDictionary = proxy } else if newValue.isEmpty { connectionProxyDictionary = nil }
        }
    }
}
extension NWParameters.PrivacyContext { public var proxyConfigurations: [ProxyConfiguration] { get { [] } set {} } }
