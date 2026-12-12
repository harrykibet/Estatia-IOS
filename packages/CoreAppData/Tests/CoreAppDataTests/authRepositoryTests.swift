import Testing
import Foundation
import CoreAppData
import CoreModel
import CoreNetwork

private actor MockAuthRemoteDataSource: AuthRemoteDataSource {
    private var appleSignInArguments: (idToken: String, rawNonce: String, fullName: PersonNameComponents?)?
    private var appleLinkArguments: (idToken: String, rawNonce: String, fullName: PersonNameComponents?)?

    func signIn(email: String, password: String) async throws -> AuthSession {
        .unauthenticated
    }

    func signUp(
        email: String,
        password: String,
        displayName: String?
    ) async throws -> AuthSession {
        .unauthenticated
    }

    func signInWithApple(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession {
        appleSignInArguments = (idToken, rawNonce, fullName)
        return .unauthenticated
    }

    func linkAppleAccount(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession {
        appleLinkArguments = (idToken, rawNonce, fullName)
        return .unauthenticated
    }

    func signOut() async throws {}
    func currentSession() async throws -> AuthSession { .unauthenticated }
    func lastAppleSignIn() -> (idToken: String, rawNonce: String, fullName: PersonNameComponents?)? {
        appleSignInArguments
    }
    func lastAppleLink() -> (idToken: String, rawNonce: String, fullName: PersonNameComponents?)? {
        appleLinkArguments
    }
}

@Test func authRepositoryForwardsAppleSignInCredential() async throws {
    let remote = MockAuthRemoteDataSource()
    let repository = RemoteAuthRepository(remote: remote)

    var fullName = PersonNameComponents()
    fullName.givenName = "Estatia"
    fullName.familyName = "User"

    _ = try await repository.signInWithApple(
        idToken: "apple-id-token",
        rawNonce: "original-random-nonce",
        fullName: fullName
    )

    let arguments = await remote.lastAppleSignIn()
    #expect(arguments?.idToken == "apple-id-token")
    #expect(arguments?.rawNonce == "original-random-nonce")
    #expect(arguments?.fullName?.givenName == "Estatia")
    #expect(arguments?.fullName?.familyName == "User")
}

@Test func authRepositoryForwardsAppleAccountLinkWithoutChangingIdentity() async throws {
    let remote = MockAuthRemoteDataSource()
    let repository = RemoteAuthRepository(remote: remote)

    _ = try await repository.linkAppleAccount(
        idToken: "apple-link-id-token",
        rawNonce: "link-request-nonce",
        fullName: nil
    )

    let arguments = await remote.lastAppleLink()
    #expect(arguments?.idToken == "apple-link-id-token")
    #expect(arguments?.rawNonce == "link-request-nonce")
    #expect(arguments?.fullName == nil)
}
