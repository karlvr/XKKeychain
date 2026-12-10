import Foundation
import Security

/// A generic password item in the keychain (`kSecClassGenericPassword`).
///
/// The service, the account, the access group and the iCloud Keychain synchronization together identify an item.
/// The service usually identifies your app or a third-party service. The account usually identifies the account
/// on that service that the credentials are for.
///
/// To read items, use `find(service:account:accessGroup:synchronization:authenticationContext:)` or
/// `findAll(service:accountPrefix:accessGroup:synchronization:authenticationContext:)`.
/// To add or change an item, set its properties and call `save()`.
/// An item that you found or saved remembers which item it is in the keychain, so `save()` changes that item,
/// even when you change the service, the account, the access group or the synchronization.
/// To set how the keychain protects the item, give a `Protection` to `save(protection:authenticationContext:)`.
///
/// Each operation has a synchronous version and an `async` version. A synchronous operation blocks its thread,
/// and it can wait for the person to authenticate. Use the `async` version on the main actor.
///
/// On macOS, XKKeychain uses the data protection keychain, which works the same as the keychain on iOS.
/// The app must have a keychain access group entitlement, for example from a signed app with a team.
public struct GenericPasswordItem: Hashable, Sendable {

    // MARK: - Identity

    /// The service of the item (`kSecAttrService`).
    public var service: String

    /// The account of the item (`kSecAttrAccount`).
    public var account: String

    /// The access group of the item (`kSecAttrAccessGroup`).
    /// When the value is nil, `save()` puts a new item in the default access group of the app.
    public var accessGroup: String?

    /// True when the item synchronizes with iCloud Keychain to the other devices of the person (`kSecAttrSynchronizable`).
    /// An item that synchronizes cannot require authentication or have an accessibility that ends in `ThisDeviceOnly`.
    public var isSynchronizable: Bool

    // MARK: - Values

    /// The secret of the item (`kSecValueData`). The keychain encrypts this value.
    public var secret = KeychainData()

    /// Information about the item that is not secret (`kSecAttrGeneric`).
    public var generic = KeychainData()

    // MARK: - Other attributes

    /// When an app can read the item, as the keychain stored it, or nil for an item that is not in the keychain.
    /// To change the accessibility, give a `Protection` to `save(protection:authenticationContext:)`.
    public private(set) var accessibility: Accessibility?

    /// The user-visible label of the item (`kSecAttrLabel`).
    public var label: String?

    /// The user-visible description of the kind of item (`kSecAttrDescription`).
    public var descriptionText: String?

    /// A user-editable comment about the item (`kSecAttrComment`).
    public var comment: String?

    /// The creator code of the item (`kSecAttrCreator`).
    public var creator: FourCharCode?

    /// The type code of the item (`kSecAttrType`).
    public var type: FourCharCode?

    /// True when the item must not be displayed to the user (`kSecAttrIsInvisible`).
    public var isInvisible = false

    /// True when the item does not have a valid password, so the user must always enter it (`kSecAttrIsNegative`).
    public var isNegative = false

    /// The date when the keychain added the item, or nil for an item that is not in the keychain.
    public private(set) var creationDate: Date?

    /// The date of the last change to the item in the keychain, or nil for an item that is not in the keychain.
    public private(set) var modificationDate: Date?

    /// The identity of the item in the keychain after the last find or save, or nil for an item that is not in the keychain.
    /// `save()` uses it to change the stored item in place.
    private var storedIdentity: ItemIdentity?

    /// Makes an item that is not in the keychain yet. To add it to the keychain, call `save()`.
    public init(service: String, account: String, accessGroup: String? = nil, isSynchronizable: Bool = false) {
        self.service = service
        self.account = account
        self.accessGroup = accessGroup
        self.isSynchronizable = isSynchronizable
    }

    /// The identity of the item from its current properties.
    private var identity: ItemIdentity {
        ItemIdentity(service: service, account: account, accessGroup: accessGroup, isSynchronizable: isSynchronizable)
    }
}

// MARK: - Finding items

extension GenericPasswordItem {

    /// Finds the item for a service and an account, and reads its secret.
    ///
    /// When the item requires authentication, the system asks the person to authenticate, and this method waits.
    /// Give a context to set the reason that the system shows, or to use an earlier authentication.
    /// When `accessGroup` is nil, the search includes all the access groups of the app.
    /// Returns nil when the keychain does not contain the item. Throws a `KeychainError` when the keychain operation fails,
    /// for example `errSecUserCanceled` when the person cancels the authentication.
    public static func find(
        service: String,
        account: String,
        accessGroup: String? = nil,
        synchronization: SynchronizationFilter = .any,
        authenticationContext: AuthenticationContext? = nil
    ) throws -> GenericPasswordItem? {
        try performFind(service: service, account: account, accessGroup: accessGroup, synchronization: synchronization, authenticationContext: authenticationContext)
    }

    /// Finds the item for a service and an account, and reads its secret, without blocking the caller.
    /// See the synchronous version for the details.
    ///
    /// The caller keeps the authentication context, so it can use the context again for later operations.
    public static func find(
        service: String,
        account: String,
        accessGroup: String? = nil,
        synchronization: SynchronizationFilter = .any,
        authenticationContext: AuthenticationContext? = nil,
        isolation: isolated (any Actor)? = #isolation
    ) async throws -> GenericPasswordItem? {
        let context = WaitingCallerValue(value: authenticationContext)
        return try await performInBackground {
            try performFind(service: service, account: account, accessGroup: accessGroup, synchronization: synchronization, authenticationContext: context.value)
        }
    }

    /// Finds all the items for a service, and reads their secrets.
    ///
    /// The keychain hides an item that requires authentication until the person authenticates. Without an authentication
    /// context, the search does not ask the person to authenticate, and the result does not include such items.
    /// With a context, the system asks the person to authenticate when a matching item requires it, and the result includes
    /// such items.
    /// When `accountPrefix` is not nil, the result contains only the items whose account starts with the prefix.
    /// When `accessGroup` is nil, the search includes all the access groups of the app.
    /// Returns the items in order of account, or an empty array when the keychain does not contain a matching item.
    /// Throws a `KeychainError` when the keychain operation fails, for example `errSecUserCanceled` when the person
    /// cancels the authentication.
    public static func findAll(
        service: String,
        accountPrefix: String? = nil,
        accessGroup: String? = nil,
        synchronization: SynchronizationFilter = .any,
        authenticationContext: AuthenticationContext? = nil
    ) throws -> [GenericPasswordItem] {
        try performFindAll(
            service: service,
            accountPrefix: accountPrefix,
            accessGroup: accessGroup,
            synchronization: synchronization,
            authenticationContext: authenticationContext
        )
    }

    /// Finds all the items for a service, and reads their secrets, without blocking the caller.
    /// See the synchronous version for the details.
    ///
    /// The caller keeps the authentication context, so it can use the context again for later operations.
    public static func findAll(
        service: String,
        accountPrefix: String? = nil,
        accessGroup: String? = nil,
        synchronization: SynchronizationFilter = .any,
        authenticationContext: AuthenticationContext? = nil,
        isolation: isolated (any Actor)? = #isolation
    ) async throws -> [GenericPasswordItem] {
        let context = WaitingCallerValue(value: authenticationContext)
        return try await performInBackground {
            try performFindAll(
                service: service,
                accountPrefix: accountPrefix,
                accessGroup: accessGroup,
                synchronization: synchronization,
                authenticationContext: context.value
            )
        }
    }

    private static func performFind(
        service: String,
        account: String,
        accessGroup: String?,
        synchronization: SynchronizationFilter,
        authenticationContext: AuthenticationContext?
    ) throws -> GenericPasswordItem? {
        var query = query(service: service, account: account, accessGroup: accessGroup, synchronization: synchronization)
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnAttributes as String] = true
        query[kSecReturnData as String] = true
        query.merge(authenticationContext.queryAttributes) { _, new in new }

        guard let result = try SecItem.copyMatching(query) else {
            return nil
        }
        guard let attributes = result as? [String: Any] else {
            throw KeychainError(status: errSecInternalError)
        }
        return GenericPasswordItem(attributes: attributes)
    }

    private static func performFindAll(
        service: String,
        accountPrefix: String?,
        accessGroup: String?,
        synchronization: SynchronizationFilter,
        authenticationContext: AuthenticationContext?
    ) throws -> [GenericPasswordItem] {
        var query = query(service: service, account: nil, accessGroup: accessGroup, synchronization: synchronization)
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true
        query[kSecReturnData as String] = true
        query.merge(authenticationContext.searchAttributes) { _, new in new }

        var items = try matchingAttributes(query).map(GenericPasswordItem.init(attributes:))
        if let accountPrefix {
            items = items.filter { $0.account.hasPrefix(accountPrefix) }
        }
        return items.sorted { $0.account < $1.account }
    }
}

// MARK: - Saving and deleting items

extension GenericPasswordItem {

    /// Saves the item to the keychain.
    ///
    /// When the item is not in the keychain, the save adds it. When the keychain contains the item, the save changes the
    /// stored item to match this item. A property that is nil removes the stored value. After the save, the item has
    /// the dates, the access group and the accessibility that the keychain stored.
    /// For a new item with a nil `accessGroup`, when the keychain contains the item in several access groups of the app,
    /// the save changes all of them.
    ///
    /// When `protection` is nil, the save does not write the protection: a new item gets the default of the keychain,
    /// which is `whenUnlocked` without authentication, and an item that is in the keychain keeps its protection.
    /// When `protection` is not nil, the save writes its accessibility and authentication together.
    /// A protection without authentication removes the authentication from the stored item.
    ///
    /// To change any property of an item that requires authentication, the system asks the person to authenticate,
    /// once for the save. Give a context to set the reason that the system shows, or to use an earlier authentication.
    /// Throws a `KeychainError` when the keychain operation fails, or when the item is not valid.
    public mutating func save(protection: Protection? = nil, authenticationContext: AuthenticationContext? = nil) throws {
        try performSave(protection: protection, authenticationContext: authenticationContext)
    }

    /// Saves the item to the keychain without blocking the caller. See the synchronous version for the details.
    ///
    /// The caller keeps the authentication context, so it can use the context again for later operations.
    public mutating func save(
        protection: Protection? = nil,
        authenticationContext: AuthenticationContext? = nil,
        isolation: isolated (any Actor)? = #isolation
    ) async throws {
        let context = WaitingCallerValue(value: authenticationContext)
        let item = self
        self = try await performInBackground {
            var item = item
            try item.performSave(protection: protection, authenticationContext: context.value)
            return item
        }
    }

    /// Deletes the item from the keychain.
    ///
    /// For an item that you found or saved, the delete removes that item from the keychain, even when you changed its identity.
    /// For a new item, the delete removes the items with its service, account and synchronization.
    /// When its `accessGroup` is nil, the delete includes all the access groups of the app.
    /// The delete succeeds when the keychain does not contain the item. Throws a `KeychainError` when the keychain operation fails.
    public func delete() throws {
        try SecItem.delete((storedIdentity ?? identity).query)
    }

    /// Deletes the item from the keychain without blocking the caller. See the synchronous version for the details.
    public func delete() async throws {
        let identity = storedIdentity ?? identity
        try await performInBackground {
            try SecItem.delete(identity.query)
        }
    }

    /// Deletes all the items for a service.
    ///
    /// Without an account prefix, the delete includes the items that require authentication, and the system does not ask
    /// the person to authenticate. When `accountPrefix` is not nil, the delete includes only the items whose account starts
    /// with the prefix. To match the prefix, the delete reads the accounts of the items, and the keychain hides an item that
    /// requires authentication until the person authenticates. So without an authentication context, the delete does not
    /// include such items. With a context, the system asks the person to authenticate when a matching item requires it.
    /// When `accessGroup` is nil, the delete includes all the access groups of the app.
    /// The delete succeeds when the keychain does not contain a matching item. Throws a `KeychainError` when the keychain
    /// operation fails, for example `errSecUserCanceled` when the person cancels the authentication.
    public static func deleteAll(
        service: String,
        accountPrefix: String? = nil,
        accessGroup: String? = nil,
        synchronization: SynchronizationFilter = .any,
        authenticationContext: AuthenticationContext? = nil
    ) throws {
        try performDeleteAll(
            service: service,
            accountPrefix: accountPrefix,
            accessGroup: accessGroup,
            synchronization: synchronization,
            authenticationContext: authenticationContext
        )
    }

    /// Deletes all the items for a service without blocking the caller. See the synchronous version for the details.
    ///
    /// The caller keeps the authentication context, so it can use the context again for later operations.
    public static func deleteAll(
        service: String,
        accountPrefix: String? = nil,
        accessGroup: String? = nil,
        synchronization: SynchronizationFilter = .any,
        authenticationContext: AuthenticationContext? = nil,
        isolation: isolated (any Actor)? = #isolation
    ) async throws {
        let context = WaitingCallerValue(value: authenticationContext)
        try await performInBackground {
            try performDeleteAll(
                service: service,
                accountPrefix: accountPrefix,
                accessGroup: accessGroup,
                synchronization: synchronization,
                authenticationContext: context.value
            )
        }
    }

    private mutating func performSave(protection: Protection?, authenticationContext: AuthenticationContext?) throws {
        try validate(protection: protection)
        // Use one context for all the keychain operations of the save, so the person authenticates only once
        let contextAttributes = authenticationContext.orNewContext.queryAttributes
        let protectionAttributes = try protection?.attributes() ?? [:]

        if let storedIdentity {
            let query = storedIdentity.query.merging(contextAttributes) { _, new in new }
            let attributes = attributesToUpdate(comparedWith: storedIdentity).merging(protectionAttributes) { _, new in new }
            if try SecItem.update(query, attributes: attributes) {
                readStoredAttributes(contextAttributes: contextAttributes)
                return
            }
            // The keychain does not contain the stored item any more, so add the item again
        }

        let addAttributes = identity.query.merging(attributesToAdd()) { _, new in new }.merging(protectionAttributes) { _, new in new }
        switch try SecItem.add(addAttributes) {
        case .added(let attributes):
            applyStoredAttributes(attributes)
        case .duplicate:
            // The keychain contains an item with the same identity, so replace its values
            let query = identity.query.merging(contextAttributes) { _, new in new }
            let attributes = attributesToUpdate(comparedWith: nil).merging(protectionAttributes) { _, new in new }
            _ = try SecItem.update(query, attributes: attributes)
            readStoredAttributes(contextAttributes: contextAttributes)
        }
    }

    private static func performDeleteAll(
        service: String,
        accountPrefix: String?,
        accessGroup: String?,
        synchronization: SynchronizationFilter,
        authenticationContext: AuthenticationContext?
    ) throws {
        let query = query(service: service, account: nil, accessGroup: accessGroup, synchronization: synchronization)
        guard let accountPrefix else {
            try SecItem.delete(query)
            return
        }

        var attributesQuery = query
        attributesQuery[kSecMatchLimit as String] = kSecMatchLimitAll
        attributesQuery[kSecReturnAttributes as String] = true
        attributesQuery.merge(authenticationContext.searchAttributes) { _, new in new }
        for attributes in try matchingAttributes(attributesQuery) {
            let identity = ItemIdentity(attributes: attributes)
            if identity.account.hasPrefix(accountPrefix) {
                try SecItem.delete(identity.query)
            }
        }
    }

    /// Throws when the keychain does not allow the combination of the item and the protection that the save writes.
    ///
    /// When the protection is nil, the stored item keeps its protection. The keychain does not report the authentication
    /// of the stored item, so only the keychain can check it.
    private func validate(protection: Protection?) throws {
        guard isSynchronizable else {
            return
        }
        if protection?.authentication != nil {
            throw KeychainError(status: errSecParam, message: "An item that synchronizes with iCloud Keychain cannot require authentication.")
        }
        if (protection?.accessibility ?? accessibility)?.isThisDeviceOnly == true {
            throw KeychainError(status: errSecParam, message: "An item that synchronizes with iCloud Keychain cannot have an accessibility that ends in ThisDeviceOnly.")
        }
    }
}

// MARK: - Keychain attributes

extension GenericPasswordItem {

    /// Makes an item from the attributes that the keychain returned.
    ///
    /// The item stores nil as an empty value, so an empty value becomes nil.
    fileprivate init(attributes: [String: Any]) {
        let identity = ItemIdentity(attributes: attributes)
        service = identity.service
        account = identity.account
        accessGroup = identity.accessGroup
        isSynchronizable = identity.isSynchronizable
        secret = KeychainData(attributeValue: attributes[kSecValueData as String])
        generic = KeychainData(attributeValue: attributes[kSecAttrGeneric as String])
        accessibility = (attributes[kSecAttrAccessible as String] as? String).flatMap(Accessibility.init(securityValue:))
        label = Self.nonEmptyString(attributes[kSecAttrLabel as String])
        descriptionText = Self.nonEmptyString(attributes[kSecAttrDescription as String])
        comment = Self.nonEmptyString(attributes[kSecAttrComment as String])
        creator = Self.nonZeroCode(attributes[kSecAttrCreator as String])
        type = Self.nonZeroCode(attributes[kSecAttrType as String])
        isInvisible = (attributes[kSecAttrIsInvisible as String] as? NSNumber)?.boolValue ?? false
        isNegative = (attributes[kSecAttrIsNegative as String] as? NSNumber)?.boolValue ?? false
        creationDate = attributes[kSecAttrCreationDate as String] as? Date
        modificationDate = attributes[kSecAttrModificationDate as String] as? Date
        storedIdentity = identity
    }

    /// The attributes that `save()` adds to the identity of a new item, apart from the protection.
    private func attributesToAdd() -> [String: Any] {
        var attributes: [String: Any] = [
            kSecReturnAttributes as String: true,
            kSecAttrIsInvisible as String: isInvisible,
            kSecAttrIsNegative as String: isNegative
        ]
        attributes[kSecValueData as String] = secret.data
        attributes[kSecAttrGeneric as String] = generic.data
        attributes[kSecAttrLabel as String] = label
        attributes[kSecAttrDescription as String] = descriptionText
        attributes[kSecAttrComment as String] = comment
        attributes[kSecAttrCreator as String] = creator
        attributes[kSecAttrType as String] = type
        return attributes
    }

    /// The attributes that `save()` changes in an item that is in the keychain, apart from the protection.
    ///
    /// The keychain cannot remove an attribute from an item, so a nil value becomes an empty value.
    /// The identity attributes change only when they are different from the stored identity.
    private func attributesToUpdate(comparedWith storedIdentity: ItemIdentity?) -> [String: Any] {
        var attributes: [String: Any] = [
            kSecValueData as String: secret.data ?? Data(),
            kSecAttrGeneric as String: generic.data ?? Data(),
            kSecAttrLabel as String: label ?? "",
            kSecAttrDescription as String: descriptionText ?? "",
            kSecAttrComment as String: comment ?? "",
            kSecAttrCreator as String: creator ?? 0,
            kSecAttrType as String: type ?? 0,
            kSecAttrIsInvisible as String: isInvisible,
            kSecAttrIsNegative as String: isNegative
        ]
        if let storedIdentity {
            if service != storedIdentity.service {
                attributes[kSecAttrService as String] = service
            }
            if account != storedIdentity.account {
                attributes[kSecAttrAccount as String] = account
            }
            if let accessGroup, accessGroup != storedIdentity.accessGroup {
                attributes[kSecAttrAccessGroup as String] = accessGroup
            }
            if isSynchronizable != storedIdentity.isSynchronizable {
                attributes[kSecAttrSynchronizable as String] = isSynchronizable
            }
        }
        return attributes
    }

    /// Reads the attributes that the keychain stores for the item, after a save.
    ///
    /// Give the context attributes of the save, so that the read does not ask the person to authenticate again.
    /// The save succeeded, so a failure of this read leaves the item as it is.
    private mutating func readStoredAttributes(contextAttributes: [String: Any]) {
        var query = identity.query.merging(contextAttributes) { _, new in new }
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnAttributes as String] = true
        if let attributes = (try? SecItem.copyMatching(query)) as? [String: Any] {
            applyStoredAttributes(attributes)
        } else {
            storedIdentity = identity
        }
    }

    /// Copies the attributes that the keychain sets, such as the dates, from the stored item.
    private mutating func applyStoredAttributes(_ attributes: [String: Any]) {
        accessGroup = attributes[kSecAttrAccessGroup as String] as? String ?? accessGroup
        creationDate = attributes[kSecAttrCreationDate as String] as? Date ?? creationDate
        modificationDate = attributes[kSecAttrModificationDate as String] as? Date ?? modificationDate
        if let value = attributes[kSecAttrAccessible as String] as? String {
            accessibility = Accessibility(securityValue: value)
        }
        storedIdentity = identity
    }

    /// Makes a query for the generic password items of a service.
    /// A nil account or access group does not limit the query.
    static func query(service: String, account: String?, accessGroup: String?, synchronization: SynchronizationFilter) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: synchronization.queryValue,
            kSecUseDataProtectionKeychain as String: true
        ]
        query[kSecAttrAccount as String] = account
        query[kSecAttrAccessGroup as String] = accessGroup
        return query
    }

    /// Returns the attributes of the items that match a query that returns all matches.
    private static func matchingAttributes(_ query: [String: Any]) throws -> [[String: Any]] {
        guard let result = try SecItem.copyMatching(query) else {
            return []
        }
        guard let results = result as? [[String: Any]] else {
            throw KeychainError(status: errSecInternalError)
        }
        return results
    }

    private static func nonEmptyString(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty else {
            return nil
        }
        return string
    }

    private static func nonZeroCode(_ value: Any?) -> FourCharCode? {
        guard let code = (value as? NSNumber)?.uint32Value, code != 0 else {
            return nil
        }
        return code
    }
}

/// The attributes that identify a generic password item in the keychain.
struct ItemIdentity: Hashable, Sendable {
    var service: String
    var account: String
    var accessGroup: String?
    var isSynchronizable: Bool

    /// Makes an identity from the attributes that the keychain returned.
    init(attributes: [String: Any]) {
        service = attributes[kSecAttrService as String] as? String ?? ""
        account = attributes[kSecAttrAccount as String] as? String ?? ""
        accessGroup = attributes[kSecAttrAccessGroup as String] as? String
        isSynchronizable = (attributes[kSecAttrSynchronizable as String] as? NSNumber)?.boolValue ?? false
    }

    init(service: String, account: String, accessGroup: String?, isSynchronizable: Bool) {
        self.service = service
        self.account = account
        self.accessGroup = accessGroup
        self.isSynchronizable = isSynchronizable
    }

    /// A query that matches the item. When the access group is nil, the query matches the item in all the access groups of the app.
    var query: [String: Any] {
        GenericPasswordItem.query(
            service: service,
            account: account,
            accessGroup: accessGroup,
            synchronization: isSynchronizable ? .synchronizable : .notSynchronizable
        )
    }
}
