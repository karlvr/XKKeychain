# XKKeychain

XKKeychain is a Swift library for generic password items in the keychain on iOS, macOS, tvOS, watchOS and visionOS.

* Find, save and delete items with one call, and get Swift errors when a keychain operation fails.
* Store secrets as strings, data, `Codable` values or dictionaries.
* Synchronize items with iCloud Keychain.
* Protect items with Face ID, Touch ID, Optic ID or the device passcode.
* Use `async` operations that do not block the main actor while the person authenticates.
* Find and delete all the items for a service, or the items whose account starts with a prefix.

## Requirements

* iOS 15, macOS 12, tvOS 15, watchOS 8 or visionOS 1, or later.
* Swift 6 tools (Xcode 16 or later).
* On macOS, XKKeychain uses the data protection keychain. The app must have a keychain access group entitlement, for example from a signed app with a team.
* tvOS does not support authentication.

## Installation

XKKeychain is available through [Swift Package Manager](https://www.swift.org/documentation/package-manager/).

In Xcode, choose File > Add Package Dependencies… and enter the repository URL:

    https://github.com/karlvr/XKKeychain.git

In a `Package.swift` manifest, add XKKeychain to the package dependencies:

```swift
dependencies: [
    .package(url: "https://github.com/karlvr/XKKeychain.git", from: "2.0.0")
]
```

Then add the `XKKeychain` product to the dependencies of your target:

```swift
.target(
    name: "YourTarget",
    dependencies: [
        .product(name: "XKKeychain", package: "XKKeychain")
    ]
)
```

Version 1 of XKKeychain is an Objective-C library. It is available through CocoaPods, with `pod 'XKKeychain', '~> 1.0'`.
Version 2 is available only through Swift Package Manager.

## Usage

```swift
import XKKeychain
```

### Items, services and accounts

A `GenericPasswordItem` is a generic password item in the keychain. The service name and the account name together identify each item.
The service name usually identifies the service, such as your app or a third-party service. The account name usually identifies the account
on that service that the credentials are for.

The examples use these names:

```swift
let serviceName = "your app name, or the service you're accessing, e.g. com.twitter"
let accountName = "the account name the credential is for, e.g. avon"
```

### Synchronous and asynchronous operations

Each operation has a synchronous version and an `async` version. A synchronous operation blocks its thread,
and it waits while the person authenticates. On the main actor, use the `async` version:

```swift
let item = try await GenericPasswordItem.find(service: serviceName, account: accountName)
```

The other examples use the synchronous versions. In an `async` function, add `await` to use the `async` versions.

### Finding an item

When the keychain does not contain the item, `find` returns `nil`. When the keychain operation fails, `find` throws a `KeychainError`.

```swift
do {
    if let item = try GenericPasswordItem.find(service: serviceName, account: accountName) {
        let password = item.secret.string
    } else {
        // The keychain does not contain the item
    }
} catch {
    print("Failed to access the keychain: \(error.localizedDescription)")
}
```

### Reading and writing the secret

The `secret` of an item contains the information that you want to protect. The keychain stores the secret as data.
You can read and write it as data, a string, a `Codable` value or a dictionary. Read the secret as the same type that you used to store it.

```swift
let data = item.secret.data
let password = item.secret.string
let token = try item.secret.decode(Token.self) // JSON
let dictionary = item.secret.dictionary
let value = item.secret["aKey"]
```

```swift
item.secret.data = Data([1, 2, 3])
item.secret.string = "top secret"
try item.secret.encode(token) // JSON
item.secret.dictionary = ["aKey": "a value", "aNumber": 42]
item.secret["aKey"] = "a value"
```

Dictionaries can contain only property list values: strings, numbers, Booleans, data, dates, and arrays and dictionaries of them.
Set a key to `nil` to remove it.

For an object that supports secure coding, use `archive(_:)` and `unarchivedObject(ofClasses:)`.

### Storing information that is not secret

You can store more information in the item. This information is not secret. It is in the `generic` property, which
supports the same value types as the secret.

```swift
let nickname = item.generic["nickname"] as? String
item.generic["nickname"] = "Avon"
```

### Saving an item

Make an item, set its properties and save it. When the keychain does not contain the item, `save()` adds it.
When the keychain contains the item, `save()` changes the stored item to match the item. A property that is `nil` removes the stored value.

```swift
var item = GenericPasswordItem(service: serviceName, account: accountName)
item.secret.string = "top secret"
item.generic["aKey"] = "a non private value"

do {
    try item.save()
} catch {
    print("Failed to save to the keychain: \(error.localizedDescription)")
}
```

To change an item, find it, change it and save it again. An item that you found or saved remembers which item it is in the keychain.
So when you change its service, account, access group or synchronization, `save()` changes that item and does not add another item.

```swift
if var item = try GenericPasswordItem.find(service: serviceName, account: accountName) {
    item.account = "new account name"
    item.secret.string = "new secret"
    try item.save()
}
```

After a save, the item has the values that the keychain stored, such as `creationDate`, `modificationDate`, `accessGroup` and `accessibility`.

The keychain cannot remove a value from an item, so XKKeychain stores `nil` as an empty value. So an empty string or empty data that you save reads back as `nil`.

The item also has the other attributes of a generic password item, for example `label`, `descriptionText` and `comment`.

### Protecting an item

A `Protection` sets when an app can read the item, and the authentication that a person must pass first.
The keychain stores the accessibility and the authentication as one value, so you give them together when you save:

```swift
try item.save(protection: Protection(accessibility: .afterFirstUnlock))
```

When you do not give a protection, `save()` does not write it. A new item gets the default of the keychain, which is
`whenUnlocked` without authentication. An item that is in the keychain keeps its protection, so a change to its secret
does not change how the keychain protects it.

The `accessibility` property of an item shows the accessibility that the keychain stored.

### Synchronizing with iCloud Keychain

To synchronize an item to the other devices of the person, set `isSynchronizable`.

```swift
var item = GenericPasswordItem(service: serviceName, account: accountName, isSynchronizable: true)
item.secret.string = "top secret"
try item.save()
```

The keychain can contain an item that synchronizes and an item that does not, with the same service and account.
`find`, `findAll` and `deleteAll` include both kinds. To include only one kind, give a `synchronization` filter:

```swift
let syncedItem = try GenericPasswordItem.find(service: serviceName, account: accountName, synchronization: .synchronizable)
```

An item that synchronizes cannot require authentication, and its accessibility cannot end in `ThisDeviceOnly`.
When you save such an item, `save()` throws a `KeychainError` with the status `errSecParam`.

### Protecting an item with Face ID

To make the person authenticate before your app can read the secret of an item, give a `Protection` with an `authentication`.
The person can use Face ID, Touch ID, Optic ID or the device passcode, as the `Authentication` case allows.

```swift
let tokenProtection = Protection(accessibility: .whenUnlockedThisDeviceOnly, authentication: .biometryCurrentSet)

var item = GenericPasswordItem(service: serviceName, account: accountName)
item.secret.string = "top secret"
try item.save(protection: tokenProtection)
```

When you find the item, the system asks the person to authenticate. To set the reason that the system shows,
give an `LAContext`. You can use the same context for later operations, for example to save a change without another prompt.

```swift
let context = LAContext()
context.localizedReason = "Sign in to your account"
if var item = try await GenericPasswordItem.find(service: serviceName, account: accountName, authenticationContext: context) {
    item.secret.string = "new secret"
    try await item.save(authenticationContext: context)
}
```

To use Face ID, add the `NSFaceIDUsageDescription` key to the `Info.plist` file of your app.

Some behaviour of the keychain affects items that require authentication:

* The keychain does not report the authentication of an item, so an item does not have an `authentication` property.
  When you save without a protection, the stored item keeps its authentication.
* To remove the authentication from an item, save it with a protection that does not have an authentication,
  for example `Protection(accessibility: .whenUnlocked)`.
* The keychain hides an item that requires authentication until the person authenticates.
  Without an `LAContext`, `findAll` does not include such items, and `deleteAll` with an account prefix does not delete them.
  To include them, give a context. The system then asks the person to authenticate.
* To change any property of such an item, not only its secret, the person must authenticate.
  The system asks once for each save. To delete the item, the person does not need to authenticate.
* The iOS Simulator stores the authentication, but it does not enforce it. To check the prompts, use a device.

### Access groups

To share items with other apps or with app extensions, set the `accessGroup` of the item to a keychain access group of your app.
`find`, `findAll` and `deleteAll` also take an `accessGroup`. When you do not give an access group, they include all the access groups of the app.

```swift
let item = GenericPasswordItem(service: serviceName, account: accountName, accessGroup: "TEAMID.com.example.shared")
let sharedItem = try GenericPasswordItem.find(service: serviceName, account: accountName, accessGroup: "TEAMID.com.example.shared")
```

### Finding several items

You can find all the items for a service, or the items whose account name starts with a prefix.
You get the items in order of account name, and each item contains its secret.
When the keychain does not contain a matching item, you get an empty array.

```swift
let items = try GenericPasswordItem.findAll(service: serviceName)
let workItems = try GenericPasswordItem.findAll(service: serviceName, accountPrefix: "work-")
```

The result does not include the items that require authentication. To include them, give an `LAContext`:

```swift
let context = LAContext()
context.localizedReason = "Show your saved accounts"
let allItems = try await GenericPasswordItem.findAll(service: serviceName, authenticationContext: context)
```

### Deleting items

You can delete one item, all the items for a service, or the items whose account name starts with a prefix.
When the keychain does not contain a matching item, the delete succeeds.
A delete with a prefix does not include the items that require authentication, unless you give an `LAContext`.

```swift
try item.delete()
try GenericPasswordItem(service: serviceName, account: accountName).delete()
try GenericPasswordItem.deleteAll(service: serviceName, accountPrefix: "work-")
try GenericPasswordItem.deleteAll(service: serviceName)
```

### Errors

When a keychain operation fails, XKKeychain throws a `KeychainError`. Its `status` is the result code from the Security framework.

```swift
do {
    try item.save()
} catch let error as KeychainError where error.status == errSecInteractionNotAllowed {
    // The device is locked, and the item is not accessible while the device is locked
} catch let error as KeychainError where error.status == errSecUserCanceled {
    // The person canceled the authentication
}
```

## Migrating from version 1

Version 2 is a Swift rewrite. It reads the items that version 1 saved, because both versions use the same item class, service, account and data.
Version 1 stored dictionaries as keyed archives. Version 2 reads them if they contain only property list values.

| Version 1 | Version 2 |
| --- | --- |
| `XKKeychainGenericPasswordItem` (a class) | `GenericPasswordItem` (a struct) |
| `itemForService:account:error:` | `GenericPasswordItem.find(service:account:)` |
| `itemsForService:error:` | `GenericPasswordItem.findAll(service:)` |
| `itemsForService:accountPrefix:error:` | `GenericPasswordItem.findAll(service:accountPrefix:)` |
| `saveWithError:` | `save()`, which is `mutating` |
| `deleteWithError:` | `delete()` |
| `removeItemsForService:error:` | `GenericPasswordItem.deleteAll(service:)` |
| `removeItemsForService:accountPrefix:error:` | `GenericPasswordItem.deleteAll(service:accountPrefix:)` |
| `XKKeychainDataAttribute` | `KeychainData` |
| `dataValue`, `stringValue`, `dictionaryValue` | `data`, `string`, `dictionary` |
| `transformableValue` | `archive(_:)` and `unarchivedObject(ofClasses:)`, with secure coding |
| `accessible` (a `CFTypeRef`) | `save(protection:)` with an `Accessibility` case, and the read-only `accessibility` |
| `invisible`, `negative` (`NSNumber`) | `isInvisible`, `isNegative` (`Bool`) |
| `creator`, `type` (`NSNumber`) | `creator`, `type` (`FourCharCode`) |
| `NSError` with the `XKKeychain` domain | `KeychainError` |

Some behaviour is different:

* Version 1 deleted the stored item and then added the new item, so a failed add lost the item.
  Version 2 changes the stored item in one operation. As in version 1, a property that is `nil` removes the stored value.
* When you change the service or the account of an item that you found, version 2 changes that item. Version 1 added another item.
* `findAll` returns the items in order of account, and each item contains its secret.
* On macOS, version 2 uses the data protection keychain. It does not find items that version 1 saved in the file-based macOS keychain.

## Contributing

The tests use the keychain, so they run in a small host app, on the iOS Simulator or on a device.
[XcodeGen](https://github.com/yonaskolb/XcodeGen) makes the test project from `Tests/project.yml`.
The repository uses [mise](https://mise.jdx.dev) to install the correct version of XcodeGen.

1. Install XcodeGen. In the repository folder, run:

        mise install

2. Make the test project. Do this again after you change `Tests/project.yml`. Git ignores the project.

        mise exec -- xcodegen generate --spec Tests/project.yml

3. Open `Tests/XKKeychainTests.xcodeproj` in Xcode, choose an iOS Simulator, and choose Product > Test.

To run the tests from the command line, use the name of a simulator that you have:

    xcodebuild test -project Tests/XKKeychainTests.xcodeproj -scheme XKKeychainTests -destination 'platform=iOS Simulator,name=iPhone 18 Pro'

Xcode includes new files in `Tests/XKKeychainTests` and `Tests/TestHost` in the test project automatically, so you do not need to make the project again for them.

### Testing on a device

The iOS Simulator does not enforce authentication, and it cannot synchronize with iCloud Keychain. To check these features, use a device:

1. Make the file `Tests/Local.xcconfig` with your team ID. Git ignores this file.

        DEVELOPMENT_TEAM = YOURTEAMID

2. Choose your device in Xcode, and run the `XKKeychainTests` scheme.
3. The test host app shows a manual test screen. Use it to save an item that requires authentication, and to find it.
   To check synchronization, save a synchronizable item on one device and find it on another device with the same Apple Account.

## Author

Karl von Randow, karl@xk72.com

## License

XKKeychain is available under the MIT license. See the LICENSE file for more info.
