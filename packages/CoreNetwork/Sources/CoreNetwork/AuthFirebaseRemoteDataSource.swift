import Foundation
import CoreModel
import FirebaseAuth
import FirebaseFunctions

public actor FirebaseAuthRemoteDataSource: AuthRemoteDataSource {
    private var synchronizedUIDs = Set<String>()

    public init() {}

    public func signIn(
        email: String,
        password: String
    ) async throws -> AuthSession {
        let result = try await Auth.auth().signIn(
            withEmail: email,
            password: password
        )

        try await synchronizePublicProfile(result.user)
        return mapAuthSession(from: result.user)
    }

    public func signUp(
        email: String,
        password: String,
        displayName: String?
    ) async throws -> AuthSession {
        let result = try await Auth.auth().createUser(
            withEmail: email,
            password: password
        )

        if let displayName, !displayName.isEmpty {
            let changeRequest = result.user.createProfileChangeRequest()
            changeRequest.displayName = displayName
            try await changeRequest.commitChanges()
        }

        try await synchronizePublicProfile(
            result.user,
            initialDisplayName: displayName
        )
        return mapAuthSession(from: result.user)
    }

    public func signInWithApple(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession {
        let credential = OAuthProvider.appleCredential(
            withIDToken: idToken,
            rawNonce: rawNonce,
            fullName: fullName
        )
        let result = try await Auth.auth().signIn(with: credential)

        let displayName = normalizedAppleDisplayName(fullName)
        try await synchronizePublicProfile(
            result.user,
            initialDisplayName: displayName
        )
        return mapAuthSession(from: result.user)
    }

    public func linkAppleAccount(
        idToken: String,
        rawNonce: String,
        fullName: PersonNameComponents?
    ) async throws -> AuthSession {
        guard let currentUser = Auth.auth().currentUser else {
            throw AuthRemoteDataSourceError.authenticatedUserRequired
        }

        let shouldSeedDisplayName = currentUser.displayName?.isEmpty ?? true
        let credential = OAuthProvider.appleCredential(
            withIDToken: idToken,
            rawNonce: rawNonce,
            fullName: fullName
        )
        let result = try await currentUser.link(with: credential)

        let displayName = shouldSeedDisplayName
            ? normalizedAppleDisplayName(fullName)
            : nil
        try await synchronizePublicProfile(
            result.user,
            initialDisplayName: displayName
        )
        return mapAuthSession(from: result.user)
    }

    public func signOut() async throws {
        try Auth.auth().signOut()
        synchronizedUIDs.removeAll()
    }

    public func currentSession() async throws -> AuthSession {
        guard let firebaseUser = Auth.auth().currentUser else {
            return .unauthenticated
        }

        try await synchronizePublicProfile(firebaseUser)
        return mapAuthSession(from: firebaseUser)
    }

    /**
     * Creates the public display document before other client features read it.
     *
     * Sign-in bootstrap sends no editable fields so the backend preserves an
     * existing public profile and safely migrates legacy display fields.
     *
     * @param user Authenticated Firebase user.
     * @param initialDisplayName Display name supplied during initial sign-up.
     */
    private func synchronizePublicProfile(
        _ user: FirebaseAuth.User,
        initialDisplayName: String? = nil
    ) async throws {
        guard !synchronizedUIDs.contains(user.uid) || initialDisplayName != nil else {
            return
        }

        var payload: [String: Any] = [:]
        if let initialDisplayName, !initialDisplayName.isEmpty {
            payload["displayName"] = initialDisplayName
        }

        let callable = Functions.functions().httpsCallable("syncUserProfile")
        _ = try await callable.call(payload)
        synchronizedUIDs.insert(user.uid)
    }

    private func normalizedAppleDisplayName(
        _ fullName: PersonNameComponents?
    ) -> String? {
        guard let fullName else {
            return nil
        }

        let value = PersonNameComponentsFormatter()
            .string(from: fullName)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func mapAuthSession(
        from user: FirebaseAuth.User
    ) -> AuthSession {
        let appUser = mapFirebaseUser(user)
        let isAppleAuthenticated = user.providerData.contains {
            $0.providerID == "apple.com"
        }
        let status: AuthStatus

        if user.isEmailVerified || isAppleAuthenticated {
            status = .authenticated
        } else {
            status = .pendingVerification(.email)
        }

        return AuthSession(
            user: appUser,
            status: status
        )
    }

    private func mapFirebaseUser(
        _ user: FirebaseAuth.User
    ) -> CoreModel.User {
        User(
            userId: user.uid,
            name: user.displayName,
            email: user.email,
            phoneNumber: user.phoneNumber,
            profilePictureUrl: user.photoURL?.absoluteString,
            userType: .tenant,
            likedProperties: []
        )
    }
}
