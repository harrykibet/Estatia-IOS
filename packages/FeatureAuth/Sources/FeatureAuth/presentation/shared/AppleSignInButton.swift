import AuthenticationServices
import CryptoKit
import Foundation
import Security
import SwiftUI

enum AppleSignInNonceError: Error {
    case secureRandomGenerationFailed
}

/**
 * Generates the nonce pair required by Apple's sign-in flow and Firebase Auth.
 *
 * Apple receives only the SHA-256 digest. The original nonce is retained until
 * Firebase verifies the Apple identity token, preventing replay of a token
 * minted for a different sign-in request.
 */
public enum AppleSignInNonce {
    private static let characters = Array(
        "0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._"
    )

    public static func makeRawNonce(length: Int = 32) throws -> String {
        guard length > 0 else {
            throw AppleSignInNonceError.secureRandomGenerationFailed
        }

        var randomBytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(
            kSecRandomDefault,
            randomBytes.count,
            &randomBytes
        )

        guard status == errSecSuccess else {
            throw AppleSignInNonceError.secureRandomGenerationFailed
        }

        return randomBytes.map { byte in
            characters[Int(byte) % characters.count]
        }.map(String.init).joined()
    }

    public static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}

/**
 * Native Sign in with Apple control.
 *
 * This view only acquires Apple's identity token. The token and raw nonce are
 * passed to the injected action, which delegates the exchange to Firebase Auth
 * in CoreNetwork. It never calls the Estatia API with Apple's raw token.
 */
@MainActor
public struct AppleSignInButton: View {
    private let isLoading: Bool
    private let onSignIn: @MainActor (String, String, PersonNameComponents?) async -> Void

    @State private var currentNonce: String?
    @State private var errorMessage: String?

    public init(
        isLoading: Bool = false,
        onSignIn: @escaping @MainActor (String, String, PersonNameComponents?) async -> Void
    ) {
        self.isLoading = isLoading
        self.onSignIn = onSignIn
    }

    public var body: some View {
        VStack(spacing: 8) {
            SignInWithAppleButton(
                .continue,
                onRequest: configure,
                onCompletion: complete
            )
            .signInWithAppleButtonStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .disabled(isLoading)
            .accessibilityLabel("Continue with Apple")

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    private func configure(_ request: ASAuthorizationAppleIDRequest) {
        do {
            let rawNonce = try AppleSignInNonce.makeRawNonce()
            currentNonce = rawNonce
            errorMessage = nil

            request.requestedScopes = [.fullName, .email]
            request.nonce = AppleSignInNonce.sha256(rawNonce)
        } catch {
            currentNonce = nil
            errorMessage = "Apple sign-in could not be started. Please try again."
        }
    }

    private func complete(_ result: Result<ASAuthorization, Error>) {
        Task { @MainActor in
            switch result {
            case .failure(let error):
                if let authorizationError = error as? ASAuthorizationError,
                   authorizationError.code == .canceled {
                    return
                }

                currentNonce = nil
                errorMessage = "Apple sign-in was not completed. Please try again."

            case .success(let authorization):
                guard let rawNonce = currentNonce else {
                    errorMessage = "Apple sign-in expired. Please try again."
                    return
                }

                guard let appleCredential = authorization.credential
                    as? ASAuthorizationAppleIDCredential else {
                    currentNonce = nil
                    errorMessage = "Apple returned an unsupported credential."
                    return
                }

                guard
                    let tokenData = appleCredential.identityToken,
                    let idToken = String(data: tokenData, encoding: .utf8),
                    !idToken.isEmpty
                else {
                    currentNonce = nil
                    errorMessage = "Apple did not return a valid identity token."
                    return
                }

                // Pass Apple's original PersonNameComponents unchanged. Firebase's
                // Apple credential initializer requires them because Apple may
                // return the user's name only during the first authorization.
                let fullName = appleCredential.fullName

                // Consume the nonce before invoking asynchronous application code.
                currentNonce = nil
                errorMessage = nil
                await onSignIn(idToken, rawNonce, fullName)
            }
        }
    }
}
