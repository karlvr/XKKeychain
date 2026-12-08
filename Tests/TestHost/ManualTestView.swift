import LocalAuthentication
import SwiftUI
import XKKeychain

/// A screen for the checks that the automatic tests cannot do: authentication prompts and iCloud Keychain synchronization.
///
/// The iOS Simulator does not enforce authentication, so run this screen on a device.
/// To check synchronization, save a synchronizable item on one device and find it on another device with the same Apple Account.
struct ManualTestView: View {

    @State private var authentication: Authentication? = .userPresence
    @State private var isSynchronizable = false
    @State private var secret = "top secret"
    @State private var log: [String] = []

    private let service = "XKKeychainTestHost"
    private let account = "Manual test"

    var body: some View {
        NavigationStack {
            Form {
                Section("New item") {
                    Picker("Authentication", selection: $authentication) {
                        Text("None").tag(Authentication?.none)
                        ForEach(Authentication.allCases, id: \.self) { authentication in
                            Text(String(describing: authentication)).tag(Optional(authentication))
                        }
                    }
                    Toggle("Synchronizable", isOn: $isSynchronizable)
                    TextField("Secret", text: $secret)
                }
                Section {
                    Button("Save a new item") { perform(saveNewItem) }
                    Button("Find the item") { perform(findItem) }
                    Button("Change the secret of the item") { perform(changeSecret) }
                    Button("Find all the items") { perform(findAllItems) }
                    Button("Delete all the items", role: .destructive) { perform(deleteAllItems) }
                } footer: {
                    Text("Find all the items does not include the items that require authentication.")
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

    private func saveNewItem() async throws -> String {
        try await GenericPasswordItem.deleteAll(service: service)
        var item = GenericPasswordItem(service: service, account: account, isSynchronizable: isSynchronizable)
        item.secret.string = secret
        try await item.save(protection: Protection(authentication: authentication))
        return "Saved: authentication \(authentication.map { "\($0)" } ?? "none"), synchronizable \(isSynchronizable)"
    }

    private func findItem() async throws -> String {
        let context = LAContext()
        context.localizedReason = "Read the test item"
        guard let item = try await GenericPasswordItem.find(service: service, account: account, authenticationContext: context) else {
            return "Not found"
        }
        return "Found: secret \(item.secret.string ?? "nil"), synchronizable \(item.isSynchronizable)"
    }

    private func changeSecret() async throws -> String {
        let context = LAContext()
        context.localizedReason = "Change the test item"
        guard var item = try await GenericPasswordItem.find(service: service, account: account, authenticationContext: context) else {
            return "Not found"
        }
        item.secret.string = secret
        try await item.save(authenticationContext: context)
        return "Changed the secret to \(secret)"
    }

    private func findAllItems() async throws -> String {
        let items = try await GenericPasswordItem.findAll(service: service)
        return "Found \(items.count) items: \(items.map { $0.secret.string ?? "nil" })"
    }

    private func deleteAllItems() async throws -> String {
        try await GenericPasswordItem.deleteAll(service: service)
        return "Deleted all the items"
    }
}
