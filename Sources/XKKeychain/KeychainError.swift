import Foundation
import Security

/// A failure of a keychain operation.
///
/// Compare `status` with the Security framework result codes, for example `errSecInteractionNotAllowed`,
/// to handle a specific failure.
public struct KeychainError: Error, Hashable, Sendable {

    /// The result code of the failure.
    public let status: OSStatus

    public init(status: OSStatus) {
        self.status = status
    }
}

extension KeychainError: LocalizedError {

    public var errorDescription: String? {
        if let message = SecCopyErrorMessageString(status, nil) as String? {
            return "Keychain error \(status): \(message)"
        } else {
            return "Keychain error \(status)"
        }
    }
}
