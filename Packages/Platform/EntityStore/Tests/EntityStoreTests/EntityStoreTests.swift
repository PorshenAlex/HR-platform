import EntityStoreAPI
import EntityStoreImpl
import Testing

@Test func versionFenceAndIndependentSubscribers() async {
    let store = EntityStore<Int, String>()
    var all = await store.stream().makeAsyncIterator()
    var one = await store.stream(id: 1).makeAsyncIterator()
    #expect(await all.next() == [:])
    let missing = await one.next()
    #expect(missing == .some(nil))
    let ids = await store.apply([
        .upsert(1, "first", version: 0), .upsert(1, "new", version: 2), .upsert(2, "b", version: 1)
    ])
    #expect(ids == [1, 2])
    #expect(await all.next() == [1: "new", 2: "b"])
    #expect(await one.next() == .some("new"))
    await store.apply([.remove(1, version: 3)])
    #expect(await one.next() == .some(nil))
    let rejected = await store.apply([.upsert(1, "stale", version: 2), .upsert(1, "same", version: 3)])
    #expect(rejected.isEmpty)
    #expect(await store.snapshot == [2: "b"])
    await store.apply([.upsert(1, "fresh", version: 4)])
    #expect(await one.next() == .some("fresh"))
    await store.invalidate()
    #expect(await one.next() == .some(nil))
    #expect(await one.next() == nil)
    #expect(await all.next() == [:])
    #expect(await all.next() == nil)
    let late = await store.apply([.upsert(1, "late", version: 5)])
    #expect(late.isEmpty)
}

@Test func separateStoresAndSlowConsumers() async {
    let a = EntityStore<String, Int>()
    let b = EntityStore<String, Int>()
    var events = await a.stream().makeAsyncIterator()
    for index in 0...100 { await a.apply([.upsert("id", index, version: UInt64(index))]) }
    #expect(await events.next() == ["id": 100])
    #expect(await b.snapshot.isEmpty)
}
