import Security

/// When an app can read a keychain item, relative to the lock state of the device.
///
/// The cases match the `kSecAttrAccessible` values of the Security framework.
/// The cases that end in `ThisDeviceOnly` stop the item from moving to another device in a backup.
public enum Accessibility: CaseIterable, Hashable, Sendable {

    /// The item is readable only while the device is unlocked.
    case whenUnlocked

    /// The item is readable only while the device is unlocked, and only on this device.
    case whenUnlockedThisDeviceOnly

    /// The item is readable after the first unlock of the device since it started.
    /// Use this for items that background tasks must read.
    case afterFirstUnlock

    /// The item is readable after the first unlock of the device since it started, and only on this device.
    case afterFirstUnlockThisDeviceOnly

    /// The item is readable only while the device is unlocked and has a passcode, and only on this device.
    /// When the user removes the passcode, the system deletes the item.
    case whenPasscodeSetThisDeviceOnly

    /// The `kSecAttrAccessible` value of the case.
    var securityValue: CFString {
        switch self {
        case .whenUnlocked: kSecAttrAccessibleWhenUnlocked
        case .whenUnlockedThisDeviceOnly: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        case .afterFirstUnlock: kSecAttrAccessibleAfterFirstUnlock
        case .afterFirstUnlockThisDeviceOnly: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        case .whenPasscodeSetThisDeviceOnly: kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
        }
    }

    /// True when the item cannot move to another device, in a backup or with iCloud Keychain.
    var isThisDeviceOnly: Bool {
        switch self {
        case .whenUnlocked, .afterFirstUnlock: false
        case .whenUnlockedThisDeviceOnly, .afterFirstUnlockThisDeviceOnly, .whenPasscodeSetThisDeviceOnly: true
        }
    }

    /// Makes the case for a `kSecAttrAccessible` value. Returns nil when the value does not match a case.
    init?(securityValue: String) {
        guard let match = Self.allCases.first(where: { $0.securityValue as String == securityValue }) else {
            return nil
        }
        self = match
    }
}
