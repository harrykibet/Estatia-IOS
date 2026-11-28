import Foundation
import CoreModel

#if canImport(FirebaseFirestore) && canImport(FirebaseFunctions) && canImport(FirebaseAuth)
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions

/// The Firebase adapter reads public profile data separately from private user state.
public actor FirebaseUserRemoteDataSource: UserRemoteDataSource {
    private let db: Firestore
    private let privateCollectionName: String
    private let publicCollectionName: String
    private let functions: Functions

    public init(
        db: Firestore = Firestore.firestore(),
        functions: Functions = Functions.functions(),
        privateCollectionName: String = "users",
        publicCollectionName: String = "publicProfiles"
    ) {
        self.db = db
        self.functions = functions
        self.privateCollectionName = privateCollectionName
        self.publicCollectionName = publicCollectionName
    }

    public func fetchUser(id: String) async throws -> User {
        let snapshot = try await db
            .collection(publicCollectionName)
            .document(id)
            .getDocument()

        guard let data = snapshot.data() else {
            throw RemoteDataSourceError.emptyResponse
        }

        return User(
            userId: snapshot.documentID,
            name: data["displayName"] as? String,
            profilePictureUrl: data["profilePictureUrl"] as? String,
            userType: .tenant,
            verified: false,
            likedProperties: []
        )
    }

    public func updateUser(_ user: User) async throws -> User {
        guard let userId = user.userId, !userId.isEmpty else {
            throw RemoteDataSourceError.missingUserId
        }
        guard Auth.auth().currentUser?.uid == userId else {
            throw RemoteDataSourceError.missingUserId
        }

        var payload: [String: Any] = [:]
        if let name = user.name {
            payload["displayName"] = name
        }
        if let profilePictureUrl = user.profilePictureUrl {
            payload["profilePictureUrl"] = profilePictureUrl
        }

        let callable = functions.httpsCallable("syncUserProfile")
        _ = try await callable.call(payload)
        return user
    }

    public func deleteUser(id: String) async throws {
        guard Auth.auth().currentUser?.uid == id else {
            throw RemoteDataSourceError.missingUserId
        }
        // Deleting the private account document without deleting Auth state,
        // public profile data, favourites and owned resources is unsafe.
        // This path stays disabled until the backend deletion lifecycle exists.
        throw RemoteDataSourceError.backendLifecycleRequired
    }

    public func fetchFavoritePropertyIds(userId: String) async throws -> [String] {
        let snapshot = try await db
            .collection(privateCollectionName)
            .document(userId)
            .getDocument()
        return snapshot.data()?["likedProperties"] as? [String] ?? []
    }

    public func addFavoriteProperty(userId: String, propertyId: String) async throws {
        guard Auth.auth().currentUser?.uid == userId else {
            throw RemoteDataSourceError.missingUserId
        }
        try await db.collection(privateCollectionName).document(userId).updateData([
            "likedProperties": FieldValue.arrayUnion([propertyId])
        ])
    }

    public func removeFavoriteProperty(userId: String, propertyId: String) async throws {
        guard Auth.auth().currentUser?.uid == userId else {
            throw RemoteDataSourceError.missingUserId
        }
        try await db.collection(privateCollectionName).document(userId).updateData([
            "likedProperties": FieldValue.arrayRemove([propertyId])
        ])
    }
}
#endif
