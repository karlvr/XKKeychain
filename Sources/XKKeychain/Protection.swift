import Security

/// How the keychain protects an item: when an app can read the item.
///
/// Give the protection to `GenericPasswordItem.save(protection:)`. Define a protection once and use it for each save:
///
///     static let tokenProtection = Protection(accessibility: .afterFirstUnlockThisDeviceOnly)
///
/// An item that synchronizes with iCloud Keychain cannot have an accessibility that ends in `ThisDeviceOnly`.
public struct Protection: Hashable, Sendable {

    /// When an app can read the item.
    public var accessibility: Accessibility

    public init(accessibility: Accessibility = .whenUnlocked) {
        self.accessibility = accessibility
    }

    /// The attributes that write this protection to an item.
    func attributes() -> [String: Any] {
        [kSecAttrAccessible as String: accessibility.securityValue]
    }
}
