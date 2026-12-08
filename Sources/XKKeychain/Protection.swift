import Security

/// How the keychain protects an item: when an app can read the item, and the authentication that a person must pass first.
///
/// The keychain stores the accessibility and the authentication as one value, so you give them together
/// to `GenericPasswordItem.save(protection:authenticationContext:)`. Define a protection once and use it for each save:
///
///     static let tokenProtection = Protection(accessibility: .whenUnlockedThisDeviceOnly, authentication: .biometryCurrentSet)
///
/// An item that synchronizes with iCloud Keychain cannot require authentication or have an accessibility that ends in `ThisDeviceOnly`.
public struct Protection: Hashable, Sendable {

    /// When an app can read the item.
    public var accessibility: Accessibility

    /// The authentication that a person must pass before an app can read the secret of the item,
    /// or nil when the item does not require authentication.
    public var authentication: Authentication?

    public init(accessibility: Accessibility = .whenUnlocked, authentication: Authentication? = nil) {
        self.accessibility = accessibility
        self.authentication = authentication
    }

    /// The attributes that write this protection to an item.
    ///
    /// When an item gets `kSecAttrAccessible` without `kSecAttrAccessControl`, the keychain removes the authentication of the item.
    func attributes() throws -> [String: Any] {
        if let authentication {
            return [kSecAttrAccessControl as String: try authentication.accessControl(accessibility: accessibility)]
        } else {
            return [kSecAttrAccessible as String: accessibility.securityValue]
        }
    }
}
