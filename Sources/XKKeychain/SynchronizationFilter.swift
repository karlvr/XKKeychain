import Security

/// The items that a search or a delete includes, by whether they synchronize with iCloud Keychain.
///
/// The keychain can contain an item that synchronizes and an item that does not, with the same service and account.
public enum SynchronizationFilter: Hashable, Sendable {

    /// The items that synchronize and the items that do not.
    case any

    /// Only the items that synchronize with iCloud Keychain.
    case synchronizable

    /// Only the items that do not synchronize with iCloud Keychain.
    case notSynchronizable

    /// The `kSecAttrSynchronizable` query value of the case.
    var queryValue: Any {
        switch self {
        case .any: kSecAttrSynchronizableAny
        case .synchronizable: true
        case .notSynchronizable: false
        }
    }
}
