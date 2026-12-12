//
//  LoginViewModel.swift
//  auth
//
//  Created by builder on 1/31/26.
//


import Foundation
import CoreAppData
import CoreModel

@MainActor
public final class LoginViewModel: ObservableObject {

    // MARK: - Published State

    @Published
    public var form = LoginFormState()

    @Published
    public private(set) var uiState: LoginUiState = .idle

    // MARK: - Dependencies

    private let authRepository: AuthRepository

    // MARK: - Init

    public init(
        authRepository: AuthRepository
    ) {
        self.authRepository = authRepository
    }

    // MARK: - Apple Authentication

    public func signInWithApple(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async -> AuthSession? {
        guard !idToken.isEmpty, !rawNonce.isEmpty else {
            uiState = .error("Apple sign-in did not return a valid credential.")
            return nil
        }

        uiState = .loading
        defer {
            if case .loading = uiState {
                uiState = .idle
            }
        }

        do {
            return try await authRepository.signInWithApple(
                idToken: idToken,
                rawNonce: rawNonce,
                fullName: fullName
            )
        } catch {
            uiState = .error(error.localizedDescription)
            return nil
        }
    }

    // MARK: - Email and Password Login

    public func login() async -> AuthSession? {

        guard form.isValid else {

            uiState = .error(
                "Email and password are required"
            )

            return nil
        }

        uiState = .loading

        defer {

            if case .loading = uiState {
                uiState = .idle
            }
        }

        do {

            let session = try await authRepository.signIn(
                email: form.email,
                password: form.password
            )

            return session

        } catch {

            uiState = .error(
                error.localizedDescription
            )

            return nil
        }
    }
}
