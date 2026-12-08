import Security
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

/// The authentication that a person must pass before an app can read the secret of a keychain item.
///
/// Give the authentication in a `Protection` when you save an item. The keychain does not report the authentication of an item.
/// A device enforces the authentication. The iOS Simulator stores it, but does not enforce it.
/// An item that requires authentication cannot synchronize with iCloud Keychain.
public enum Authentication: CaseIterable, Hashable, Sendable {

    /// Face ID, Touch ID or Optic ID, or the device passcode.
    case userPresence

    /// Any biometry that is enrolled on the device. The item stays readable when the person enrolls a new face or finger.
    case biometryAny

    /// The biometry that is enrolled on the device when you save the item.
    /// When the person adds or removes a face or a finger, the item is not readable any more.
    case biometryCurrentSet

    /// The device passcode.
    case devicePasscode

    /// The access control flags of the case.
    var flags: SecAccessControlCreateFlags {
        switch self {
        case .userPresence: .userPresence
        case .biometryAny: .biometryAny
        case .biometryCurrentSet: .biometryCurrentSet
        case .devicePasscode: .devicePasscode
        }
    }

    /// Makes the access control value that requires this authentication for an item with an accessibility.
    func accessControl(accessibility: Accessibility) throws -> SecAccessControl {
        var error: Unmanaged<CFError>?
        guard let accessControl = SecAccessControlCreateWithFlags(nil, accessibility.securityValue, flags, &error) else {
            let cfError = error?.takeRetainedValue()
            throw KeychainError(
                status: cfError.map { OSStatus(CFErrorGetCode($0)) } ?? errSecParam,
                message: cfError.map { CFErrorCopyDescription($0) as String }
            )
        }
        return accessControl
    }
}

#if canImport(LocalAuthentication)
/// The context that a keychain operation uses to authenticate the person.
///
/// Set `localizedReason` to tell the person why the app needs the item.
/// To read several items after one authentication, use the same context and set `touchIDAuthenticationAllowableReuseDuration`.
public typealias AuthenticationContext = LAContext
#else
/// The context that a keychain operation uses to authenticate the person.
/// This platform does not support authentication, so you cannot make a context.
public enum AuthenticationContext {}
#endif

extension Optional where Wrapped == AuthenticationContext {

    /// The query attributes that make a keychain operation use this context.
    var queryAttributes: [String: Any] {
        #if canImport(LocalAuthentication)
        if let context = self {
            return [kSecUseAuthenticationContext as String: context]
        }
        #endif
        return [:]
    }
}
