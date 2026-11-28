import Foundation

/// Enforces owner-only reads of private property contact documents.
enum PropertyReadPolicy {
    static func isOwnerScopedQuery(
        authenticatedUid: String?,
        requestedOwnerId: String?
    ) -> Bool {
        guard let authenticatedUid, !authenticatedUid.isEmpty else {
            return false
        }
        return requestedOwnerId == authenticatedUid
    }

    static func canReadPrivateContact(
        authenticatedUid: String?,
        propertyOwnerId: String?
    ) -> Bool {
        guard
            let authenticatedUid, !authenticatedUid.isEmpty,
            let propertyOwnerId, !propertyOwnerId.isEmpty
        else {
            return false
        }
        return authenticatedUid == propertyOwnerId
    }
}
