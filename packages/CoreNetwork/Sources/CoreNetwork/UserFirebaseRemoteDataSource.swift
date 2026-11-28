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

    public func fetchUser(id: String) async throws -> CoreModel.User {
        let snapshot = try await db
            .collection(publicCollectionName)
            .document(id)
            .getDocument()

        guard let data = snapshot.data() else {
            throw RemoteDataSourceError.emptyResponse
        }

        let profileType = data["profileType"] as? String
        let userType: UserType
        switch profileType {
        case "AGENT":
            userType = .agent
        case "PROPERTY_OWNER":
            userType = .landlord
        default:
            userType = .tenant
        }

        return CoreModel.User(
            userId: snapshot.documentID,
            name: data["displayName"] as? String,
            profilePictureUrl: data["profilePictureUrl"] as? String,
            userType: userType,
            verified: false,
            likedProperties: []
        )
    }

    public func updateUser(_ user: CoreModel.User) async throws -> CoreModel.User {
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
        switch user.userType {
        case .tenant:
            payload["profileType"] = "TENANT"
        case .agent:
            payload["profileType"] = "AGENT"
        case .landlord:
            payload["profileType"] = "PROPERTY_OWNER"
        case .admin:
            // ADMIN is a trusted privilege, not a public self-declared category.
            break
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
