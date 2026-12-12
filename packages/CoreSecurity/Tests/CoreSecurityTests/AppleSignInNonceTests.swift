import Testing
@testable import CoreSecurity

private let expectedAlphabet = Set(
    "0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._"
)

@Test func appleNonceHasExpectedLengthAndAlphabet() throws {
    let nonce = try AppleSignInNonce.makeRawNonce()

    #expect(nonce.count == 32)
    #expect(nonce.allSatisfy { expectedAlphabet.contains($0) })
}

@Test func appleNonceGenerationProducesIndependentValues() throws {
    let first = try AppleSignInNonce.makeRawNonce()
    let second = try AppleSignInNonce.makeRawNonce()

    #expect(first != second)
}

@Test func appleNonceRejectsNonPositiveLengths() {
    #expect(throws: AppleSignInNonceError.self) {
        try AppleSignInNonce.makeRawNonce(length: 0)
    }
    #expect(throws: AppleSignInNonceError.self) {
        try AppleSignInNonce.makeRawNonce(length: -1)
    }
}

@Test func sha256MatchesKnownTestVector() {
    #expect(
        AppleSignInNonce.sha256("abc") ==
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    )
}
