import LocalAuthentication
import SwiftUI
import XKKeychain

/// A screen for the checks that the automatic tests cannot do: authentication prompts and iCloud Keychain synchronization.
///
/// The iOS Simulator does not enforce authentication, so run this screen on a device.
/// To check synchronization, save a synchronizable item on one device and find it on another device with the same Apple Account.
/// To check the operations on several items, save items with different accounts.
struct ManualTestView: View {

    @State private var authentication: Authentication? = .userPresence
    @State private var isSynchronizable = false
    @State private var account = "Manual test 1"
    @State private var secret = "top secret"
    @State private var log: [String] = []

    private let service = "XKKeychainTestHost"

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    Picker("Authentication", selection: $authentication) {
                        Text("None").tag(Authentication?.none)
                        ForEach(Authentication.allCases, id: \.self) { authentication in
                            Text(String(describing: authentication)).tag(Optional(authentication))
                        }
                    }
                    Toggle("Synchronizable", isOn: $isSynchronizable)
                    TextField("Account", text: $account)
                    TextField("Secret", text: $secret)
                }
                Section {
                    Button("Save the item") { perform(saveItem) }
                    Button("Find the item") { perform(findItem) }
                    Button("Change the secret of the item") { perform(changeSecret) }
                } footer: {
                    Text("Save the item replaces the item with the same account, and gives it the selected authentication.")
                }
                Section {
                    Button("Find all the items") { perform(findAllItems) }
                    Button("Find all the items with authentication") { perform(findAllItemsWithAuthentication) }
                    Button("Delete all the items", role: .destructive) { perform(deleteAllItems) }
                } footer: {
                    Text("Find all the items does not include the items that require authentication. Find all the items with authentication includes them.")
                }
                Section("Log") {
                    ForEach(log.indices.reversed(), id: \.self) { index in
                        Text(log[index])
                            .font(.caption.monospaced())
                    }
                }
            }
            .navigationTitle("XKKeychain")
        }
    }

    private func perform(_ action: @escaping @MainActor () async throws -> String) {
        Task {
            do {
                log.append(try await action())
            } catch {
                log.append("Failed: \(error.localizedDescription)")
            }
        }
    }

    private func saveItem() async throws -> String {
        var item = GenericPasswordItem(service: service, account: account, isSynchronizable: isSynchronizable)
        item.secret.string = secret
        try await item.save(protection: Protection(authentication: authentication))
        return "Saved \(account): authentication \(authentication.map { "\($0)" } ?? "none"), synchronizable \(isSynchronizable)"
    }

    private func findItem() async throws -> String {
        let context = LAContext()
        context.localizedReason = "Read the test item"
        guard let item = try await GenericPasswordItem.find(service: service, account: account, authenticationContext: context) else {
            return "Not found: \(account)"
        }
        return "Found \(item.account): secret \(item.secret.string ?? "nil"), label \(item.label ?? "nil"), synchronizable \(item.isSynchronizable)"
    }

    private func changeSecret() async throws -> String {
        let context = LAContext()
        context.localizedReason = "Change the test item"
        guard var item = try await GenericPasswordItem.find(service: service, account: account, authenticationContext: context) else {
            return "Not found: \(account)"
        }
        item.secret.string = secret
        try await item.save(authenticationContext: context)
        return "Changed the secret of \(account) to \(secret)"
    }

    private func findAllItems() async throws -> String {
        let items = try await GenericPasswordItem.findAll(service: service)
        return "Found \(items.count) items: \(describe(items))"
    }

    private func findAllItemsWithAuthentication() async throws -> String {
        let context = LAContext()
        context.localizedReason = "Read all the test items"
        let items = try await GenericPasswordItem.findAll(service: service, authenticationContext: context)
        return "Found \(items.count) items with authentication: \(describe(items))"
    }

    private func deleteAllItems() async throws -> String {
        try await GenericPasswordItem.deleteAll(service: service)
        return "Deleted all the items"
    }

    private func describe(_ items: [GenericPasswordItem]) -> String {
        items.map { "\($0.account) (secret \($0.secret.string ?? "nil"))" }
            .joined(separator: ", ")
    }
}
