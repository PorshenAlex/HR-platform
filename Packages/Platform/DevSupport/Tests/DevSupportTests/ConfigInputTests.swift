#if DEBUG
@testable import DevSupportImpl
import RemoteConfigAPI
import Testing

struct ConfigInputTests {
    @Test func scalarValues() {
        #expect(ConfigInput.parse("true", kind: .bool) == .bool(true))
        #expect(ConfigInput.parse("0", kind: .bool) == nil)
        #expect(ConfigInput.parse(" 0,5 ", kind: .number) == .number(0.5))
        #expect(ConfigInput.parse("nan", kind: .number) == nil)
        #expect(ConfigInput.parse("false", kind: .string) == .string("false"))
        #expect(ConfigInput.parse("", kind: .string) == .string(""))
    }

    @Test func nestedValuesMustMatchRootType() {
        let text = #"{"list":[null,1,"one",false]}"#
        let value = ConfigInput.parse(text, kind: .object)
        #expect(value?.objectValue?["list"]?.arrayValue?.count == 4)
        #expect(ConfigInput.parse(text, kind: .array) == nil)
        #expect(ConfigInput.parse("[]", kind: .array) == .array([]))
        #expect(ConfigInput.parse("{", kind: .object) == nil)
    }
}
#endif
