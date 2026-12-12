//
//  estatiaTests.swift
//  estatiaTests
//
//  Created by builder on 5/1/25.
//

import Testing
import FeatureAuth
@testable import estatia

struct estatiaTests {

    @Test func appleNonceIsCryptographicallyRandomAndHashedForApple() throws {
        let first = try AppleSignInNonce.makeRawNonce()
        let second = try AppleSignInNonce.makeRawNonce()

        #expect(first.count == 32)
        #expect(second.count == 32)
        #expect(first != second)

        let hashed = AppleSignInNonce.sha256(first)
        #expect(hashed.count == 64)
        #expect(hashed != first)
        #expect(hashed == AppleSignInNonce.sha256(first))
    }

}
