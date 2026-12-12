import Foundation
import CoreModel

public enum AuthRemoteDataSourceError: Error, Sendable {
    /// The requested account-link operation requires an existing Firebase user.
    case authenticatedUserRequired

    /// The selected data source cannot perform provider-backed authentication.
    case identityProviderNotSupported
}

public protocol AuthRemoteDataSource: Sendable {

    func signIn(
        email: String,
        password: String
    ) async throws -> AuthSession

    func signUp(
        email: String,
        password: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession

    /// Authenticates a user with an Apple identity token and its original nonce.
    /// The token must be obtained from Sign in with Apple for this request.
    func signInWithApple(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession

    /// Links Apple to the already authenticated Firebase account without
    /// merging accounts based on an email address.
    func linkAppleAccount(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession

    func signOut() async throws

    func currentSession() async throws -> AuthSession
}
