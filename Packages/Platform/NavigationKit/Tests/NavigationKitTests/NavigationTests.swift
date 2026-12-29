import Foundation
import NavigationKitAPI
import NavigationKitImpl
import Testing

@MainActor @Test func routesAreMatchedAtomically() throws {
    let router = Router<String>()
    router.register(scheme: "app", host: "open") { _ in nil }
    router.register(scheme: "app", host: "open") { link in
        guard link.path == ["detail"], let id = link.parameters["id"] else { return nil }
        return ["list", id]
    }
    let link = try #require(URL(string: "APP://OPEN/detail?id=A%20B"))
    #expect(router.open(link))
    #expect(router.path == ["list", "A B"])
    for invalid in ["app://open/detail?id=a&id=b", "https://open/detail?id=a",
                    "app://name@open/detail?id=a", "app://open/other", "app://open:9/detail?id=a",
                    "app://open/detail?id=a#other", "app://wrong/detail?id=a"] {
        let url = try #require(URL(string: invalid))
        #expect(!router.open(url))
    }
    #expect(router.path == ["list", "A B"])
    router.pop()
    router.push("next")
    #expect(router.path == ["list", "next"])
    router.reset()
    router.pop()
    #expect(router.path.isEmpty)
}

@Test func ambiguousPathsAreRejected() throws {
    for raw in ["a%2Fb", "a//b", "%2e%2e", "a%5Cb", "a%00"] {
        let url = try #require(URL(string: "app://open/" + raw))
        #expect(DeepLink(url) == nil)
    }
}
