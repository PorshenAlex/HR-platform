import Foundation
import FoundationKitAPI
import Testing

@Test func taggedIDKeepsScalarRepresentation() throws {
    enum Person {}
    let id = Tagged<Person, String>(rawValue: "123")
    let bytes = try JSONEncoder().encode(id)
    #expect(String(decoding: bytes, as: UTF8.self) == #""123""#)
    #expect(try JSONDecoder().decode(Tagged<Person, String>.self, from: bytes) == id)
}
