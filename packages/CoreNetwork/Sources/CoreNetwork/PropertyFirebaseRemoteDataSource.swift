import Foundation
import CoreModel

#if canImport(FirebaseFirestore) && canImport(FirebaseAuth) && canImport(FirebaseFunctions)
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions

/// Actor isolation keeps the non-Sendable Firebase SDK handles inside one
/// concurrency domain while satisfying PropertyRemoteDataSource's Sendable contract.
public actor FirebasePropertyRemoteDataSource: PropertyRemoteDataSource {
    private let db: Firestore
    private let auth: Auth
    private let functions: Functions
    private let collectionName: String

    public init(
        db: Firestore = Firestore.firestore(),
        auth: Auth = Auth.auth(),
        functions: Functions = Functions.functions(),
        collectionName: String = "properties"
    ) {
        self.db = db
        self.auth = auth
        self.functions = functions
        self.collectionName = collectionName
    }

    public func fetchProperty(id: String) async throws -> PropertyModel {
        let document = db.collection(collectionName).document(id)
        let snapshot = try await document.getDocument()
        var property = try snapshot.data(as: PropertyModel.self)
        property.id = property.id ?? snapshot.documentID

        // Legacy public documents may still contain contact fields. Never surface
        // those values from the public parent document.
        property.contactPhone = nil
        property.contactEmail = nil

        // Only the authenticated owner loads the separately gated contact record.
        if PropertyReadPolicy.canReadPrivateContact(
            authenticatedUid: auth.currentUser?.uid,
            propertyOwnerId: property.ownerId
        ) {
            let contact = try await document
                .collection("contact")
                .document("info")
                .getDocument()
            property.contactPhone = contact.data()?["phone"] as? String
            property.contactEmail = contact.data()?["email"] as? String
        }
        return property
    }

    public func fetchProperties() async throws -> [PropertyModel] {
        let snapshot = try await db.collection(collectionName)
            .whereField("active", isEqualTo: true)
            .getDocuments()
        return snapshot.documents.compactMap(decodePublicProperty)
    }

    public func searchProperties(query: String?, filters: PropertySearchFilters) async throws -> [PropertyModel] {
        // A caller may read all of their own listings, including unpublished
        // drafts. Other searches are constrained to the public active set.
        let isCurrentOwnerQuery = PropertyReadPolicy.isOwnerScopedQuery(
            authenticatedUid: auth.currentUser?.uid,
            requestedOwnerId: filters.ownerId
        )
        var ref: Query = db.collection(collectionName)
        if !isCurrentOwnerQuery {
            ref = ref.whereField("active", isEqualTo: true)
        }
        if let ownerId = filters.ownerId, !ownerId.isEmpty {
            ref = ref.whereField("ownerId", isEqualTo: ownerId)
        }
        if let county = filters.county, !county.isEmpty {
            ref = ref.whereField("county", isEqualTo: county)
        }
        if let propertyType = filters.propertyType, !propertyType.isEmpty {
            ref = ref.whereField("propertyType", isEqualTo: propertyType)
        }
        if let bedrooms = filters.bedrooms {
            ref = ref.whereField("bedrooms", isEqualTo: bedrooms)
        }
        if let bathrooms = filters.bathrooms {
            ref = ref.whereField("bathrooms", isEqualTo: bathrooms)
        }
        if let availableOnly = filters.availableOnly {
            ref = ref.whereField("available", isEqualTo: availableOnly)
        }
        if let minPrice = filters.minPrice {
            ref = ref.whereField("price", isGreaterThanOrEqualTo: minPrice)
        }
        if let maxPrice = filters.maxPrice {
            ref = ref.whereField("price", isLessThanOrEqualTo: maxPrice)
        }
        if let query, !query.isEmpty {
            ref = ref.order(by: "title")
                .whereField("title", isGreaterThanOrEqualTo: query)
                .whereField("title", isLessThanOrEqualTo: query + "\u{f8ff}")
        }

        let snapshot = try await ref.getDocuments()
        return snapshot.documents.compactMap(decodePublicProperty)
    }

    public func createProperty(_ property: PropertyModel) async throws -> PropertyModel {
        let uid = try authenticatedUserId()
        try validateRequestedOwner(property.ownerId, authenticatedUid: uid)

        let documentId = property.id?.isEmpty == false ? property.id! : UUID().uuidString
        let document = db.collection(collectionName).document(documentId)

        var mutable = property
        mutable.id = documentId
        mutable.ownerId = uid
        mutable.active = false
        mutable.viewsCount = nil

        let payload = PropertyFirestoreWritePayload(
            property: mutable,
            documentId: documentId,
            ownerId: uid,
            isCreate: true
        )
        let contactDocument = document
            .collection("contact")
            .document("info")
        let batch = db.batch()
        try batch.setData(from: payload, forDocument: document, merge: false)
        try batch.setData(
            from: PropertyContactWritePayload(property: mutable),
            forDocument: contactDocument,
            merge: false
        )
        // The public draft and its private contact child are created atomically.
        try await batch.commit()
        return mutable
    }

    /// Requests backend moderation for a fully uploaded owner-bound draft.
    ///
    /// This operation can be retried independently; it does not upload or mutate
    /// the listing. The backend verifies owner identity, contact data, required
    /// fields and Storage object ownership paths before accepting the submission.
    public func submitPropertyForReview(id: String) async throws {
        guard !id.isEmpty else {
            throw RemoteDataSourceError.missingPropertyId
        }
        guard let uid = auth.currentUser?.uid, !uid.isEmpty else {
            throw RemoteDataSourceError.missingUserId
        }

        let result = try await functions
            .httpsCallable("submitPropertyForReview")
            .call(["propertyId": id])
        try PropertyPublicationResponsePolicy.validate(
            result.data,
            propertyId: id
        )
    }

    public func updateProperty(_ property: PropertyModel) async throws -> PropertyModel {
        guard let propertyId = property.id, !propertyId.isEmpty else {
            throw RemoteDataSourceError.missingPropertyId
        }
        let uid = try authenticatedUserId()
        try validateRequestedOwner(property.ownerId, authenticatedUid: uid)

        let document = db.collection(collectionName).document(propertyId)
        let snapshot = try await document.getDocument()
        guard snapshot.exists else {
            throw RemoteDataSourceError.missingPropertyId
        }
        guard snapshot.data()?["ownerId"] as? String == uid else {
            throw RemoteDataSourceError.notPropertyOwner
        }

        var mutable = property
        mutable.ownerId = uid
        if let active = snapshot.data()?["active"] as? Bool {
            mutable.active = active
        }

        let payload = PropertyFirestoreWritePayload(
            property: mutable,
            documentId: propertyId,
            ownerId: uid,
            isCreate: false
        )
        // merge=true preserves server-owned active/moderation and engagement fields.
        let contactDocument = document
            .collection("contact")
            .document("info")
        let batch = db.batch()
        try batch.setData(from: payload, forDocument: document, merge: true)
        try batch.setData(
            from: PropertyContactWritePayload(property: mutable),
            forDocument: contactDocument,
            merge: true
        )
        // Listing edits and their private contact changes commit together.
        try await batch.commit()
        return mutable
    }

    public func deleteProperty(id: String) async throws {
        let uid = try authenticatedUserId()
        let document = db.collection(collectionName).document(id)
        let snapshot = try await document.getDocument()
        guard snapshot.exists else {
            throw RemoteDataSourceError.missingPropertyId
        }
        guard snapshot.data()?["ownerId"] as? String == uid else {
            throw RemoteDataSourceError.notPropertyOwner
        }

        // Firestore does not cascade-delete subcollections.
        try await document.collection("contact").document("info").delete()
        try await document.delete()
    }

    private func authenticatedUserId() throws -> String {
        guard let uid = auth.currentUser?.uid, !uid.isEmpty else {
            throw RemoteDataSourceError.missingUserId
        }
        return uid
    }

    private func validateRequestedOwner(_ requestedOwnerId: String?, authenticatedUid: String) throws {
        guard requestedOwnerId == nil || requestedOwnerId == authenticatedUid else {
            throw RemoteDataSourceError.notPropertyOwner
        }
    }

    private func decodePublicProperty(_ document: QueryDocumentSnapshot) -> PropertyModel? {
        guard var property = try? document.data(as: PropertyModel.self) else {
            return nil
        }
        property.id = property.id ?? document.documentID
        property.contactPhone = nil
        property.contactEmail = nil
        return property
    }
}
#endif
