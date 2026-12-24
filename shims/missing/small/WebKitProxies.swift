// A web view on iOS 16 follows the phone's own proxy settings only.
import Network
import WebKit

extension WKWebsiteDataStore { @MainActor public var proxyConfigurations: [Network.ProxyConfiguration] { get { [] } set {} } }
