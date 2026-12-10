import Foundation
import LocalAuthentication
import Security
import Testing
import XKKeychain

/// Tests that `GenericPasswordItem` finds, saves and deletes items in the keychain.
///
/// The tests need a host app, because the keychain is not available to a test bundle without one.
/// Each test uses its own service, so the tests can run in parallel. Each test deletes its items when it ends.
final class GenericPasswordItemTests {

    private let service = "XKKeychainTests.\(UUID().uuidString)"

    deinit {
        try? GenericPasswordItem.deleteAll(service: service)
    }

    @discardableResult
    private func savedItem(account: String, secret: String? = nil, isSynchronizable: Bool = false) throws -> GenericPasswordItem {
        var item = GenericPasswordItem(service: service, account: account, isSynchronizable: isSynchronizable)
        item.secret.string = secret
        try item.save()
        return item
    }

    private func find(_ account: String, synchronization: SynchronizationFilter = .any) throws -> GenericPasswordItem? {
        try GenericPasswordItem.find(service: service, account: account, synchronization: synchronization)
    }

    // MARK: - Single items

    @Test func findReturnsNilWhenItemDoesNotExist() throws {
        #expect(try find("Not there") == nil)
    }

    @Test func saveAndFind() throws {
        try savedItem(account: "Account", secret: "Secret string")

        let item = try #require(try find("Account"))
        #expect(item.service == service)
        #expect(item.account == "Account")
        #expect(item.secret.string == "Secret string")
        #expect(item.accessGroup != nil)
        #expect(item.creationDate != nil)
        #expect(item.modificationDate != nil)
        #expect(!item.isSynchronizable)
    }

    @Test func saveSetsTheValuesThatTheKeychainStored() throws {
        let item = try savedItem(account: "Account")

        #expect(item.creationDate != nil)
        #expect(item.modificationDate != nil)
        #expect(item.accessGroup != nil)
        #expect(item.accessibility == .whenUnlocked)
    }

    @Test func saveReplacesSecret() throws {
        try savedItem(account: "Account", secret: "Secret string")

        var item = try #require(try find("Account"))
        item.secret.string = "New secret"
        try item.save()

        #expect(try find("Account")?.secret.string == "New secret")
    }

    @Test func saveOfNewItemReplacesAllTheValuesOfTheStoredItem() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.label = "My Label"
        item.secret.string = "Secret string"
        try item.save()

        try savedItem(account: "Account", secret: "Replacement")

        let stored = try #require(try find("Account"))
        #expect(stored.secret.string == "Replacement")
        #expect(stored.label == nil)
        #expect(try GenericPasswordItem.findAll(service: service).count == 1)
    }

    @Test func nilRemovesStoredValues() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.secret.string = "Secret string"
        item.generic["aKey"] = "a value"
        item.label = "My Label"
        item.descriptionText = "My description"
        item.comment = "My comment"
        item.creator = 0x786B3732
        item.type = 0x74657374
        try item.save()

        var stored = try #require(try find("Account"))
        stored.secret.data = nil
        stored.generic.data = nil
        stored.label = nil
        stored.descriptionText = nil
        stored.comment = nil
        stored.creator = nil
        stored.type = nil
        try stored.save()

        let updated = try #require(try find("Account"))
        #expect(updated.secret.data == nil)
        #expect(updated.generic.data == nil)
        #expect(updated.label == nil)
        #expect(updated.descriptionText == nil)
        #expect(updated.comment == nil)
        #expect(updated.creator == nil)
        #expect(updated.type == nil)
    }

    @Test func saveChangesTheAccountOfAFoundItemInPlace() throws {
        try savedItem(account: "Old account", secret: "Secret string")

        var item = try #require(try find("Old account"))
        item.account = "New account"
        try item.save()

        #expect(try find("Old account") == nil)
        #expect(try find("New account")?.secret.string == "Secret string")
        #expect(try GenericPasswordItem.findAll(service: service).count == 1)
    }

    @Test func saveAddsAFoundItemAgainAfterOtherCodeDeletedIt() throws {
        try savedItem(account: "Account", secret: "Secret string")
        var item = try #require(try find("Account"))
        try GenericPasswordItem.deleteAll(service: service)

        try item.save()

        #expect(try find("Account")?.secret.string == "Secret string")
    }

    @Test func storesSecretData() throws {
        let data = Data([7, 3, 3, 1, 99])
        var item = GenericPasswordItem(service: service, account: "Account")
        item.secret.data = data
        try item.save()

        #expect(try find("Account")?.secret.data == data)
    }

    @Test func storesCodableSecret() throws {
        struct Credentials: Codable, Equatable {
            var username: String
            var password: String
        }
        let credentials = Credentials(username: "avon", password: "top secret")

        var item = GenericPasswordItem(service: service, account: "Account")
        try item.secret.encode(credentials)
        try item.save()

        let stored = try #require(try find("Account"))
        #expect(try stored.secret.decode(Credentials.self) == credentials)
    }

    @Test func storesGenericValues() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.generic["name"] = "Subscript success"
        item.generic["number"] = 1337
        try item.save()

        let stored = try #require(try find("Account"))
        #expect(stored.generic["name"] as? String == "Subscript success")
        #expect(stored.generic["number"] as? Int == 1337)
        #expect(stored.secret.data == nil)
    }

    @Test func readsGenericAttributeThatOtherCodeSavedAsString() throws {
        // Version 1 handled a generic attribute that contains a string instead of data (commit d4a38f2)
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "Account",
            kSecAttrGeneric as String: "Generic string"
        ]
        #expect(SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess)

        let item = try #require(try find("Account"))
        #expect(item.generic.string == "Generic string")
    }

    @Test func storesAndUpdatesAttributes() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.label = "My Label"
        item.descriptionText = "My description"
        item.comment = "My comment"
        item.creator = 0x786B3732
        item.type = 0x74657374
        item.isInvisible = true
        item.isNegative = true
        try item.save()

        var stored = try #require(try find("Account"))
        #expect(stored.label == "My Label")
        #expect(stored.descriptionText == "My description")
        #expect(stored.comment == "My comment")
        #expect(stored.creator == 0x786B3732)
        #expect(stored.type == 0x74657374)
        #expect(stored.isInvisible)
        #expect(stored.isNegative)

        stored.label = "New Label"
        stored.isInvisible = false
        stored.isNegative = false
        try stored.save()

        let updated = try #require(try find("Account"))
        #expect(updated.label == "New Label")
        #expect(updated.descriptionText == "My description")
        #expect(!updated.isInvisible)
        #expect(!updated.isNegative)
    }

    @Test(arguments: Accessibility.allCases)
    func storesAccessibility(_ accessibility: Accessibility) throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(accessibility: accessibility))

        #expect(item.accessibility == accessibility)
        #expect(try find("Account")?.accessibility == accessibility)
    }

    @Test func changesAccessibilityOfAFoundItem() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(accessibility: .whenUnlocked))

        var stored = try #require(try find("Account"))
        try stored.save(protection: Protection(accessibility: .afterFirstUnlockThisDeviceOnly))

        #expect(try find("Account")?.accessibility == .afterFirstUnlockThisDeviceOnly)
    }

    @Test func saveWithoutProtectionKeepsTheAccessibilityOfAFoundItem() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(accessibility: .afterFirstUnlock))

        var stored = try #require(try find("Account"))
        stored.secret.string = "New secret"
        try stored.save()

        #expect(try find("Account")?.accessibility == .afterFirstUnlock)
    }

    @Test func delete() throws {
        let item = try savedItem(account: "Account")

        try item.delete()

        #expect(try find("Account") == nil)
    }

    @Test func deleteOfAFoundItemDeletesTheStoredItemAfterAChangeOfIdentity() throws {
        try savedItem(account: "Account")
        var item = try #require(try find("Account"))
        item.account = "Changed account"

        try item.delete()

        #expect(try find("Account") == nil)
    }

    @Test func deleteSucceedsWhenItemDoesNotExist() throws {
        try GenericPasswordItem(service: service, account: "Not there").delete()
    }

    @Test func saveThrowsForAccessGroupOutsideTheApp() {
        var item = GenericPasswordItem(service: service, account: "Account", accessGroup: "XKKeychainTests.not.entitled")
        item.secret.string = "Secret string"

        #expect(throws: KeychainError(status: errSecMissingEntitlement)) {
            try item.save()
        }
    }

    // MARK: - iCloud Keychain synchronization

    @Test func storesSynchronizableItem() throws {
        try savedItem(account: "Account", secret: "Synchronized", isSynchronizable: true)

        #expect(try find("Account")?.isSynchronizable == true)
        #expect(try find("Account", synchronization: .synchronizable)?.secret.string == "Synchronized")
        #expect(try find("Account", synchronization: .notSynchronizable) == nil)
    }

    @Test func synchronizableAndNotSynchronizableItemsWithTheSameAccountAreDifferent() throws {
        try savedItem(account: "Account", secret: "Local")
        let synchronized = try savedItem(account: "Account", secret: "Synchronized", isSynchronizable: true)

        #expect(try find("Account", synchronization: .notSynchronizable)?.secret.string == "Local")
        #expect(try find("Account", synchronization: .synchronizable)?.secret.string == "Synchronized")
        #expect(try GenericPasswordItem.findAll(service: service).count == 2)
        #expect(try GenericPasswordItem.findAll(service: service, synchronization: .synchronizable).count == 1)

        try synchronized.delete()

        #expect(try find("Account", synchronization: .synchronizable) == nil)
        #expect(try find("Account", synchronization: .notSynchronizable) != nil)
    }

    @Test func saveChangesTheSynchronizationOfAFoundItemInPlace() throws {
        try savedItem(account: "Account", secret: "Secret string")

        var item = try #require(try find("Account"))
        item.isSynchronizable = true
        try item.save()

        #expect(try find("Account", synchronization: .notSynchronizable) == nil)
        #expect(try find("Account", synchronization: .synchronizable)?.secret.string == "Secret string")
    }

    @Test func deleteAllIncludesSynchronizableItems() throws {
        try savedItem(account: "Local")
        try savedItem(account: "Synchronized", isSynchronizable: true)

        try GenericPasswordItem.deleteAll(service: service)

        #expect(try GenericPasswordItem.findAll(service: service).isEmpty)
    }

    @Test func saveThrowsForSynchronizableItemThatIsLimitedToThisDevice() {
        var item = GenericPasswordItem(service: service, account: "Account", isSynchronizable: true)

        let error = #expect(throws: KeychainError.self) {
            try item.save(protection: Protection(accessibility: .afterFirstUnlockThisDeviceOnly))
        }
        #expect(error?.status == errSecParam)
    }

    @Test func saveThrowsForSynchronizableItemThatRequiresAuthentication() {
        var item = GenericPasswordItem(service: service, account: "Account", isSynchronizable: true)

        let error = #expect(throws: KeychainError.self) {
            try item.save(protection: Protection(authentication: .userPresence))
        }
        #expect(error?.status == errSecParam)
    }

    @Test func saveThrowsWhenAFoundItemThatIsLimitedToThisDeviceStartsToSynchronize() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(accessibility: .whenUnlockedThisDeviceOnly))

        var stored = try #require(try find("Account"))
        stored.isSynchronizable = true

        let error = #expect(throws: KeychainError.self) {
            try stored.save()
        }
        #expect(error?.status == errSecParam)

        try stored.save(protection: Protection(accessibility: .whenUnlocked))
        #expect(try find("Account", synchronization: .synchronizable) != nil)
    }

    // MARK: - Authentication

    /// Returns true when the stored item has an access control with a constraint, such as an authentication.
    /// The description format of an access control is not public API, so the tests use it only to check for a constraint ("od(").
    private func storedItemHasAccessControlConstraint(account: String) throws -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnAttributes as String: true
        ]
        var result: AnyObject?
        try #require(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        let attributes = try #require(result as? [String: Any])
        let accessControl = try #require(attributes[kSecAttrAccessControl as String])
        return String(describing: accessControl).contains("od(")
    }

    // The iOS Simulator does not enforce authentication, so these tests check only that the keychain stores it.
    // Use the manual test screen of the test host app on a device to check the prompts.

    @Test(arguments: Authentication.allCases)
    func storesItemThatRequiresAuthentication(_ authentication: Authentication) throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.secret.string = "Protected"
        try item.save(protection: Protection(accessibility: .whenUnlockedThisDeviceOnly, authentication: authentication))

        #expect(try storedItemHasAccessControlConstraint(account: "Account"))
        #expect(item.accessibility == .whenUnlockedThisDeviceOnly)
        #expect(try find("Account")?.accessibility == .whenUnlockedThisDeviceOnly)
    }

    /// Returns true when the keychain contains the item. The check does not ask the person to authenticate:
    /// the keychain returns `errSecInteractionNotAllowed` for an item that requires authentication.
    private func storedItemExists(account: String) -> Bool {
        let context = LAContext()
        context.interactionNotAllowed = true
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecUseAuthenticationContext as String: context
        ]
        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    @Test func findAllWithoutContextDoesNotIncludeItemThatRequiresAuthentication() throws {
        try savedItem(account: "Open", secret: "Open secret")
        var item = GenericPasswordItem(service: service, account: "Protected")
        item.secret.string = "Protected secret"
        try item.save(protection: Protection(authentication: .userPresence))

        let accounts = try GenericPasswordItem.findAll(service: service).map(\.account)
        #if targetEnvironment(simulator)
        #expect(accounts == ["Open", "Protected"])
        #else
        #expect(accounts == ["Open"])
        #endif
    }

    @Test func deleteAllWithAccountPrefixWithoutContextDoesNotIncludeItemThatRequiresAuthentication() throws {
        try savedItem(account: "Test Open")
        var item = GenericPasswordItem(service: service, account: "Test Protected")
        try item.save(protection: Protection(authentication: .userPresence))

        try GenericPasswordItem.deleteAll(service: service, accountPrefix: "Test")

        #expect(!storedItemExists(account: "Test Open"))
        #if targetEnvironment(simulator)
        #expect(!storedItemExists(account: "Test Protected"))
        #else
        #expect(storedItemExists(account: "Test Protected"))
        #endif
    }

    @Test func deleteAllWithoutAccountPrefixIncludesItemThatRequiresAuthentication() throws {
        var item = GenericPasswordItem(service: service, account: "Protected")
        try item.save(protection: Protection(authentication: .userPresence))

        try GenericPasswordItem.deleteAll(service: service)

        #expect(!storedItemExists(account: "Protected"))
    }

    @Test func saveWithoutProtectionKeepsTheAuthenticationOfAFoundItem() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.secret.string = "Protected"
        try item.save(protection: Protection(authentication: .userPresence))

        var stored = try #require(try find("Account"))
        stored.label = "New Label"
        stored.secret.string = "New secret"
        try stored.save()

        #expect(try storedItemHasAccessControlConstraint(account: "Account"))
    }

    @Test func saveWithoutProtectionKeepsTheAuthenticationWhenTheItemSavesAgain() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(authentication: .biometryCurrentSet))

        item.secret.string = "New secret"
        try item.save()

        #expect(try storedItemHasAccessControlConstraint(account: "Account"))
    }

    @Test func saveOfNewItemWithoutProtectionKeepsTheAuthenticationOfTheStoredItem() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(authentication: .userPresence))

        try savedItem(account: "Account", secret: "Replacement")

        #expect(try storedItemHasAccessControlConstraint(account: "Account"))
        #expect(try find("Account")?.secret.string == "Replacement")
    }

    @Test func saveWithProtectionAddsAuthenticationToAFoundItem() throws {
        try savedItem(account: "Account", secret: "Secret string")
        #expect(try !storedItemHasAccessControlConstraint(account: "Account"))

        var stored = try #require(try find("Account"))
        try stored.save(protection: Protection(accessibility: .whenUnlockedThisDeviceOnly, authentication: .biometryAny))

        #expect(try storedItemHasAccessControlConstraint(account: "Account"))
        #expect(try find("Account")?.secret.string == "Secret string")
    }

    @Test func saveWithProtectionWithoutAuthenticationRemovesTheAuthentication() throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        try item.save(protection: Protection(authentication: .userPresence))

        var stored = try #require(try find("Account"))
        try stored.save(protection: Protection(accessibility: .afterFirstUnlock))

        #expect(try !storedItemHasAccessControlConstraint(account: "Account"))
        #expect(try find("Account")?.accessibility == .afterFirstUnlock)
    }

    // MARK: - Several items

    private func saveBulkItems() throws {
        try savedItem(account: "Test Account 2", secret: "Secret string 2")
        try savedItem(account: "Different Account 1", secret: "Secret string 3")
        try savedItem(account: "Test Account 1", secret: "Secret string 1")
    }

    @Test func findAllReturnsItemsInOrderOfAccount() throws {
        try saveBulkItems()

        let items = try GenericPasswordItem.findAll(service: service)
        #expect(items.map(\.account) == ["Different Account 1", "Test Account 1", "Test Account 2"])
        #expect(items.map(\.secret.string) == ["Secret string 3", "Secret string 1", "Secret string 2"])
    }

    @Test func findAllReturnsEmptyArrayWhenItemsDoNotExist() throws {
        #expect(try GenericPasswordItem.findAll(service: service).isEmpty)
    }

    @Test func findAllWithAccountPrefix() throws {
        try saveBulkItems()

        let items = try GenericPasswordItem.findAll(service: service, accountPrefix: "Test Account")
        #expect(items.map(\.account) == ["Test Account 1", "Test Account 2"])
    }

    @Test func deleteAllWithAccountPrefix() throws {
        try saveBulkItems()

        try GenericPasswordItem.deleteAll(service: service, accountPrefix: "Test Account")

        #expect(try GenericPasswordItem.findAll(service: service).map(\.account) == ["Different Account 1"])
    }

    @Test func deleteAllWithSelectiveAccountPrefix() throws {
        try saveBulkItems()

        try GenericPasswordItem.deleteAll(service: service, accountPrefix: "Test Account 1")

        #expect(try GenericPasswordItem.findAll(service: service).map(\.account) == ["Different Account 1", "Test Account 2"])
    }

    @Test func deleteAll() throws {
        try saveBulkItems()

        try GenericPasswordItem.deleteAll(service: service)

        #expect(try GenericPasswordItem.findAll(service: service).isEmpty)
    }

    @Test func deleteAllDoesNotChangeOtherServices() throws {
        try saveBulkItems()
        let otherService = "\(service).other"
        defer { try? GenericPasswordItem.deleteAll(service: otherService) }
        var other = GenericPasswordItem(service: otherService, account: "Test Account 1")
        try other.save()

        try GenericPasswordItem.deleteAll(service: service)

        #expect(try GenericPasswordItem.find(service: otherService, account: "Test Account 1") != nil)
    }
}
