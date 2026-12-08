import Foundation
import Security

/// The Security framework item functions, with result codes changed into thrown `KeychainError`s.
enum SecItem {

    /// The result of an add.
    enum AddResult {

        /// The keychain added the item, and returned these attributes of the new item.
        case added([String: Any])

        /// The keychain already contains an item with the same identity, so it did not add the item.
        case duplicate
    }

    /// Returns the result of a query, or nil when the keychain does not contain a matching item.
    static func copyMatching(_ query: [String: Any]) throws -> AnyObject? {
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return result
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError(status: status)
        }
    }

    /// Adds an item. To get the attributes of the new item, include `kSecReturnAttributes` in the attributes.
    static func add(_ attributes: [String: Any]) throws -> AddResult {
        var result: AnyObject?
        let status = SecItemAdd(attributes as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return .added(result as? [String: Any] ?? [:])
        case errSecDuplicateItem:
            return .duplicate
        default:
            throw KeychainError(status: status)
        }
    }

    /// Changes the attributes of the items that match a query.
    /// Returns false when the keychain does not contain a matching item.
    static func update(_ query: [String: Any], attributes: [String: Any]) throws -> Bool {
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        switch status {
        case errSecSuccess:
            return true
        case errSecItemNotFound:
            return false
        default:
            throw KeychainError(status: status)
        }
    }

    /// Deletes the items that match a query. The delete succeeds when the keychain does not contain a matching item.
    static func delete(_ query: [String: Any]) throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }
}
