import Testing
import CoreAppData
import CoreModel
import CoreNetwork

private actor MockAuthRemoteDataSource: AuthRemoteDataSource {
    private var appleSignInArguments: (idToken: String, rawNonce: String, displayName: String?)?
    private var appleLinkArguments: (idToken: String, rawNonce: String, displayName: String?)?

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
        displayName: String?
    ) async throws -> AuthSession {
        appleSignInArguments = (idToken, rawNonce, displayName)
        return .unauthenticated
    }

    func linkAppleAccount(
        idToken: String,
        rawNonce: String,
        displayName: String?
    ) async throws -> AuthSession {
        appleLinkArguments = (idToken, rawNonce, displayName)
        return .unauthenticated
    }

    func signOut() async throws {}
    func currentSession() async throws -> AuthSession { .unauthenticated }
    func lastAppleSignIn() -> (idToken: String, rawNonce: String, displayName: String?)? {
        appleSignInArguments
    }
    func lastAppleLink() -> (idToken: String, rawNonce: String, displayName: String?)? {
        appleLinkArguments
    }
}

@Test func authRepositoryForwardsAppleSignInCredential() async throws {
    let remote = MockAuthRemoteDataSource()
    let repository = RemoteAuthRepository(remote: remote)

    _ = try await repository.signInWithApple(
        idToken: "apple-id-token",
        rawNonce: "original-random-nonce",
        displayName: "Estatia User"
    )

    let arguments = await remote.lastAppleSignIn()
    #expect(arguments?.idToken == "apple-id-token")
    #expect(arguments?.rawNonce == "original-random-nonce")
    #expect(arguments?.displayName == "Estatia User")
}

@Test func authRepositoryForwardsAppleAccountLinkWithoutChangingIdentity() async throws {
    let remote = MockAuthRemoteDataSource()
    let repository = RemoteAuthRepository(remote: remote)

    _ = try await repository.linkAppleAccount(
        idToken: "apple-link-id-token",
        rawNonce: "link-request-nonce",
        displayName: nil
    )

    let arguments = await remote.lastAppleLink()
    #expect(arguments?.idToken == "apple-link-id-token")
    #expect(arguments?.rawNonce == "link-request-nonce")
    #expect(arguments?.displayName == nil)
}
