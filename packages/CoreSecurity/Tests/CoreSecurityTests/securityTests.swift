import Testing
@testable import CoreSecurity

@Test func inMemorySecureStoreRoundTripsAndDeletesValues() throws {
    let store = InMemorySecureStore()

    try store.save("session-token", forKey: "session")
    #expect(try store.read(forKey: "session") == "session-token")

    try store.delete(forKey: "session")
    #expect(try store.read(forKey: "session") == nil)
}
