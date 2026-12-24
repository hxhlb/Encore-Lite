// The passkey extensions of iOS 17 and 18: a secret derived by the passkey (PRF) and data kept with it (large blob). iOS 16's
// passkeys have neither. An app may ask; the answer is that it is not supported (module AuthenticationServices).
import AuthenticationServices
import CryptoKit

public struct ASAuthorizationPublicKeyCredentialPRFAssertionInput {
    public struct InputValues {
        public let saltInput1: Data
        public let saltInput2: Data?
        public init(saltInput1: Data, saltInput2: Data? = nil) { self.saltInput1 = saltInput1; self.saltInput2 = saltInput2 }
        public static func saltInput1(_ saltInput1: Data, saltInput2: Data? = nil) -> InputValues { InputValues(saltInput1: saltInput1, saltInput2: saltInput2) }
    }
    public let inputValues: InputValues?
    public let perCredentialInputValues: [Data: InputValues]?
    public static func inputValues(_ inputValues: InputValues, perCredentialInputValues: [Data: InputValues]? = nil) -> Self { Self(inputValues: inputValues, perCredentialInputValues: perCredentialInputValues) }
    public static func perCredentialInputValues(_ perCredentialInputValues: [Data: InputValues]) -> Self { Self(inputValues: nil, perCredentialInputValues: perCredentialInputValues) }
}
public struct ASAuthorizationPublicKeyCredentialPRFAssertionOutput {
    public let first: SymmetricKey
    public let second: SymmetricKey?
    public init(first: SymmetricKey, second: SymmetricKey?) { self.first = first; self.second = second }
}
public struct ASAuthorizationPublicKeyCredentialPRFRegistrationInput {
    public typealias InputValues = ASAuthorizationPublicKeyCredentialPRFAssertionInput.InputValues
    public let shouldCheckForSupport: Bool
    public let inputValues: InputValues?
    public static var checkForSupport: Self { Self(shouldCheckForSupport: true, inputValues: nil) }
    public static func inputValues(_ inputValues: InputValues) -> Self { Self(shouldCheckForSupport: false, inputValues: inputValues) }
}
public struct ASAuthorizationPublicKeyCredentialPRFRegistrationOutput {
    public let isSupported: Bool
    public let first: SymmetricKey?
    public let second: SymmetricKey?
    public static var supported: Self { Self(isSupported: true, first: nil, second: nil) }
    public static var unsupported: Self { Self(isSupported: false, first: nil, second: nil) }
    init(isSupported: Bool, first: SymmetricKey?, second: SymmetricKey?) { self.isSupported = isSupported; self.first = first; self.second = second }
    public init(first: SymmetricKey, second: SymmetricKey?) { self.init(isSupported: true, first: first, second: second) }
}
public struct ASAuthorizationPublicKeyCredentialLargeBlobAssertionInput {
    public enum Operation { case read, write(Data) }
    public var operation: Operation
    public static var read: Self { Self(operation: .read) }
    public static func write(_ data: Data) -> Self { Self(operation: .write(data)) }
}
public struct ASAuthorizationPublicKeyCredentialLargeBlobRegistrationInput {
    public enum SupportRequirement { case required, preferred }
    public var supportRequirement: SupportRequirement
    public static var supportRequired: Self { Self(supportRequirement: .required) }
    public static var supportPreferred: Self { Self(supportRequirement: .preferred) }
}

private let kept = (prf: UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1), blob: UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1))
private func keep<T>(_ value: T?, _ key: UnsafeMutableRawPointer, on object: AnyObject) { objc_setAssociatedObject(object, key, value, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }

extension ASAuthorizationPlatformPublicKeyCredentialRegistrationRequest {
    public var prf: ASAuthorizationPublicKeyCredentialPRFRegistrationInput? { get { objc_getAssociatedObject(self, kept.prf) as? ASAuthorizationPublicKeyCredentialPRFRegistrationInput } set { keep(newValue, kept.prf, on: self) } }
    public var largeBlob: ASAuthorizationPublicKeyCredentialLargeBlobRegistrationInput? { get { objc_getAssociatedObject(self, kept.blob) as? ASAuthorizationPublicKeyCredentialLargeBlobRegistrationInput } set { keep(newValue, kept.blob, on: self) } }
}
extension ASAuthorizationPlatformPublicKeyCredentialAssertionRequest {
    public var prf: ASAuthorizationPublicKeyCredentialPRFAssertionInput? { get { objc_getAssociatedObject(self, kept.prf) as? ASAuthorizationPublicKeyCredentialPRFAssertionInput } set { keep(newValue, kept.prf, on: self) } }
    public var largeBlob: ASAuthorizationPublicKeyCredentialLargeBlobAssertionInput? { get { objc_getAssociatedObject(self, kept.blob) as? ASAuthorizationPublicKeyCredentialLargeBlobAssertionInput } set { keep(newValue, kept.blob, on: self) } }
}
extension ASAuthorizationPlatformPublicKeyCredentialRegistration { public var prf: ASAuthorizationPublicKeyCredentialPRFRegistrationOutput? { nil } }
extension ASAuthorizationPlatformPublicKeyCredentialAssertion { public var prf: ASAuthorizationPublicKeyCredentialPRFAssertionOutput? { nil } }
