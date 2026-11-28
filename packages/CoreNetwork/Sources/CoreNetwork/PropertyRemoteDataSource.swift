import Foundation
import CoreModel

public protocol PropertyRemoteDataSource: Sendable {
    func fetchProperty(id: String) async throws -> PropertyModel
    func fetchProperties() async throws -> [PropertyModel]
    func searchProperties(query: String?, filters: PropertySearchFilters) async throws -> [PropertyModel]
    func createProperty(_ property: PropertyModel) async throws -> PropertyModel
    func updateProperty(_ property: PropertyModel) async throws -> PropertyModel
    func deleteProperty(id: String) async throws
}

/**
 * Validates that a callable response confirms the requested listing entered
 * the pending-review state. Kept pure so the client contract is unit-testable.
 */
public enum PropertyPublicationResponsePolicy {
    public static func validate(_ rawResponse: Any, propertyId: String) throws {
        guard
            let response = rawResponse as? [String: Any],
            response["propertyId"] as? String == propertyId,
            response["publicationStatus"] as? String == "pending_review"
        else {
            throw RemoteDataSourceError.emptyResponse
        }
    }
}

public extension PropertyRemoteDataSource {
    /// Retryable submission operation for an already-created inactive draft.
    /// Non-Firebase and no-op sources must opt into a real implementation.
    func submitPropertyForReview(id: String) async throws {
        throw RemoteDataSourceError.backendLifecycleRequired
    }
}

public final class NoopPropertyRemoteDataSource: PropertyRemoteDataSource {
    public init() {}

    public func fetchProperty(id: String) async throws -> PropertyModel {
        var property = PropertyModel()
        property.id = id
        return property
    }

    public func fetchProperties() async throws -> [PropertyModel] {
        []
    }

    public func searchProperties(query: String?, filters: PropertySearchFilters) async throws -> [PropertyModel] {
        []
    }

    public func createProperty(_ property: PropertyModel) async throws -> PropertyModel {
        property
    }

    public func updateProperty(_ property: PropertyModel) async throws -> PropertyModel {
        property
    }

    public func deleteProperty(id: String) async throws {}
}
