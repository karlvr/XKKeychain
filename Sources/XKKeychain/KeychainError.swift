import Foundation
import Security

/// A failure of a keychain operation.
///
/// Compare `status` with the Security framework result codes, for example `errSecInteractionNotAllowed`,
/// to handle a specific failure.
public struct KeychainError: Error, Hashable, Sendable {

    /// The result code of the failure. XKKeychain uses `errSecParam` for an item that is not valid.
    public let status: OSStatus

    /// A description of the failure from XKKeychain, or nil to use the description of `status`.
    public let message: String?

    public init(status: OSStatus, message: String? = nil) {
        self.status = status
        self.message = message
    }
}

extension KeychainError: LocalizedError {

    public var errorDescription: String? {
        if let message = message ?? SecCopyErrorMessageString(status, nil) as String? {
            return "Keychain error \(status): \(message)"
        } else {
            return "Keychain error \(status)"
        }
    }
}
