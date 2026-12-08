import Foundation
import Testing
import XKKeychain

/// Tests that `KeychainData` converts its data to and from each supported value type, without the keychain.
struct KeychainDataTests {

    @Test func stringRoundTrip() {
        var value = KeychainData()
        value.string = "Secret string"
        #expect(value.data == Data("Secret string".utf8))
        #expect(value.string == "Secret string")

        value.string = nil
        #expect(value.data == nil)
    }

    @Test func stringIsNilForInvalidUTF8() {
        let value = KeychainData(Data([0xFF, 0xFE]))
        #expect(value.string == nil)
    }

    @Test func dictionaryRoundTrip() throws {
        var value = KeychainData()
        value.dictionary = ["name": "Dictionary success", "number": 1337, "flag": true]

        let dictionary = try #require(value.dictionary)
        #expect(dictionary["name"] as? String == "Dictionary success")
        #expect(dictionary["number"] as? Int == 1337)
        #expect(dictionary["flag"] as? Bool == true)
    }

    @Test func subscriptReadsWritesAndRemoves() {
        var value = KeychainData()
        value["name"] = "Subscript success"
        value["number"] = 1337
        #expect(value["name"] as? String == "Subscript success")
        #expect(value["number"] as? Int == 1337)

        value["name"] = nil
        #expect(value["name"] == nil)
        #expect(value["number"] as? Int == 1337)
    }

    @Test func subscriptReplacesDataThatIsNotADictionary() {
        var value = KeychainData()
        value.string = "Not a dictionary"
        #expect(value["name"] == nil)

        value["name"] = "Replaced"
        #expect(value.dictionary?.count == 1)
        #expect(value["name"] as? String == "Replaced")
    }

    @Test func readsDictionaryArchiveFromVersion1() throws {
        // Version 1 archived an NSMutableDictionary with +[NSKeyedArchiver archivedDataWithRootObject:], without secure coding
        let dictionary = NSMutableDictionary()
        dictionary["name"] = NSMutableString(string: "Version 1")
        dictionary["number"] = NSNumber(value: 1337)
        let data = try NSKeyedArchiver.archivedData(withRootObject: dictionary, requiringSecureCoding: false)

        let value = KeychainData(data)
        #expect(value["name"] as? String == "Version 1")
        #expect(value["number"] as? Int == 1337)
    }

    @Test func codableRoundTrip() throws {
        struct Token: Codable, Equatable {
            var accessToken: String
            var expiry: Date
        }
        let token = Token(accessToken: "abc", expiry: Date(timeIntervalSinceReferenceDate: 1000))

        var value = KeychainData()
        try value.encode(token)
        #expect(try value.decode(Token.self) == token)
    }

    @Test func decodeReturnsNilWithoutData() throws {
        #expect(try KeychainData().decode(String.self) == nil)
    }

    @Test func decodeThrowsForWrongType() {
        var value = KeychainData()
        value.string = "Not JSON"
        #expect(throws: DecodingError.self) {
            try value.decode([String].self)
        }
    }

    @Test func unarchivedObjectIsNilForEmptyData() throws {
        #expect(try KeychainData(Data()).unarchivedObject(ofClasses: [NSURL.self]) == nil)
    }

    @Test func archiveRoundTrip() throws {
        let url = NSURL(string: "https://example.com")!

        var value = KeychainData()
        try value.archive(url)
        #expect(try value.unarchivedObject(ofClasses: [NSURL.self]) as? NSURL == url)
    }
}
