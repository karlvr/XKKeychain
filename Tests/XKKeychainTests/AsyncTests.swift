import Foundation
import LocalAuthentication
import Testing
import XKKeychain

/// Tests that the `async` operations of `GenericPasswordItem` work from the main actor, with an authentication context.
@MainActor
final class AsyncTests {

    private let service = "XKKeychainAsyncTests.\(UUID().uuidString)"

    deinit {
        try? GenericPasswordItem.deleteAll(service: service)
    }

    @Test func asyncOperations() async throws {
        var item = GenericPasswordItem(service: service, account: "Account")
        item.secret.string = "Secret string"
        try await item.save(authenticationContext: LAContext())
        #expect(item.creationDate != nil)

        let context = LAContext()
        context.localizedReason = "Read the test item"
        let found = try #require(try await GenericPasswordItem.find(service: service, account: "Account", authenticationContext: context))
        #expect(found.secret.string == "Secret string")
        #expect(try await GenericPasswordItem.findAll(service: service).count == 1)
        #expect(try await GenericPasswordItem.findAll(service: service, authenticationContext: context).first?.secret.string == "Secret string")

        var protected = found
        try await protected.save(protection: Protection(accessibility: .afterFirstUnlock), authenticationContext: context)
        #expect(protected.accessibility == .afterFirstUnlock)

        try await found.delete()
        #expect(try await GenericPasswordItem.find(service: service, account: "Account") == nil)

        try await item.save()
        try await GenericPasswordItem.deleteAll(service: service, accountPrefix: "Acc", authenticationContext: context)
        #expect(try await GenericPasswordItem.findAll(service: service).isEmpty)
    }
}
