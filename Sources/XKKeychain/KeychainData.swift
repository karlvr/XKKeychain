import Foundation

/// The value of a data attribute of a keychain item, such as the secret.
///
/// The keychain stores the value as data. Use the property or the method that matches how you stored the value:
/// raw data, a UTF-8 string, a `Codable` value, a property list dictionary, or an object that supports secure coding.
/// When you read a value as a different type from the type that you stored, you get nil or an error.
public struct KeychainData: Hashable, Sendable {

    /// The raw data, or nil when the attribute does not have a value.
    public var data: Data?

    /// Makes a value from raw data.
    public init(_ data: Data? = nil) {
        self.data = data
    }

    /// Makes a value from an attribute value that the keychain returned.
    ///
    /// The keychain usually returns data. For an item that other code saved, it can return a string or another object.
    /// A string becomes its UTF-8 data, and another object becomes a keyed archive of the object, as in version 1.
    /// Empty data becomes nil, because `GenericPasswordItem.save()` stores nil as empty data.
    init(attributeValue value: Any?) {
        switch value {
        case let data as Data:
            self.init(data.isEmpty ? nil : data)
        case let string as String:
            self.init(string.isEmpty ? nil : Data(string.utf8))
        case nil:
            self.init()
        case let object?:
            self.init(try? NSKeyedArchiver.archivedData(withRootObject: object, requiringSecureCoding: false))
        }
    }

    /// The data as a UTF-8 string. The value is nil when the data is nil or is not valid UTF-8.
    public var string: String? {
        get {
            data.flatMap { String(data: $0, encoding: .utf8) }
        }
        set {
            data = newValue.map { Data($0.utf8) }
        }
    }

    /// The data as a dictionary of property list values, stored as a keyed archive.
    ///
    /// The values must be property list types: strings, numbers, Booleans, data, dates, and arrays and dictionaries of them.
    /// When you set a dictionary that contains another type, the program stops.
    /// The value is nil when the data is nil or does not contain a dictionary.
    /// Version 1 of XKKeychain used the same archive format, so you can read dictionaries that version 1 stored.
    public var dictionary: [String: Any]? {
        get {
            guard let data, !data.isEmpty else {
                return nil
            }
            let object = try? NSKeyedUnarchiver.unarchivedObject(ofClasses: Self.propertyListClasses, from: data)
            return object as? [String: Any]
        }
        set {
            guard let newValue else {
                data = nil
                return
            }
            do {
                data = try NSKeyedArchiver.archivedData(withRootObject: newValue, requiringSecureCoding: true)
            } catch {
                preconditionFailure("The dictionary contains a value that is not a property list type: \(error)")
            }
        }
    }

    /// The value for a key in `dictionary`.
    ///
    /// When you set a value, the data changes to a dictionary archive. If the data did not contain a dictionary,
    /// the new dictionary contains only the new value. Set nil to remove the key.
    /// The value must be a property list type, as for `dictionary`.
    public subscript(key: String) -> Any? {
        get {
            dictionary?[key]
        }
        set {
            var dictionary = self.dictionary ?? [:]
            dictionary[key] = newValue
            self.dictionary = dictionary
        }
    }

    /// Decodes a value from JSON data.
    ///
    /// Returns nil when the data is nil. Throws when the data does not contain a valid value of the type.
    public func decode<Value: Decodable>(_ type: Value.Type, using decoder: JSONDecoder = JSONDecoder()) throws -> Value? {
        guard let data else {
            return nil
        }
        return try decoder.decode(type, from: data)
    }

    /// Replaces the data with the JSON encoding of a value.
    public mutating func encode<Value: Encodable>(_ value: Value, using encoder: JSONEncoder = JSONEncoder()) throws {
        data = try encoder.encode(value)
    }

    /// Unarchives an object from a keyed archive with secure coding.
    ///
    /// Give all the classes that the archive can contain.
    /// Returns nil when the data is nil or empty. Throws when the data is not a valid archive of the classes.
    public func unarchivedObject(ofClasses classes: [AnyClass]) throws -> Any? {
        guard let data, !data.isEmpty else {
            return nil
        }
        return try NSKeyedUnarchiver.unarchivedObject(ofClasses: classes, from: data)
    }

    /// Replaces the data with a keyed archive of an object, with secure coding.
    ///
    /// Throws when the object or an object that it contains does not support secure coding.
    public mutating func archive(_ object: Any) throws {
        data = try NSKeyedArchiver.archivedData(withRootObject: object, requiringSecureCoding: true)
    }

    /// The classes that a property list dictionary archive can contain.
    private static let propertyListClasses: [AnyClass] = [
        NSDictionary.self, NSMutableDictionary.self,
        NSArray.self, NSMutableArray.self,
        NSString.self, NSMutableString.self,
        NSData.self, NSMutableData.self,
        NSNumber.self, NSDate.self
    ]
}
