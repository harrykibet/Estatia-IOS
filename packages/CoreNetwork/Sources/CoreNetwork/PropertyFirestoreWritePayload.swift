import Foundation
import CoreModel

/// Explicit allowlist for writes to the publicly readable properties/{id} document.
///
/// Contact details, owner display names, moderation state, engagement counters and
/// client-derived scores are deliberately excluded from this payload.
struct PropertyFirestoreWritePayload: Encodable {
    let id: String
    let ownerId: String
    let title: String?
    let description: String?
    let price: Double?
    let imageUrl: [String]
    let videoUrl: [String]
    let directVideoUrls: [String]?
    let hlsUrl: [String]?
    let video: Bool
    let latitude: Double?
    let longitude: Double?
    let createdAt: Date?
    let updatedAt: Date
    let active: Bool?
    let county: String?
    let propertyType: String?
    let bedrooms: Int?
    let bathrooms: Int?
    let areaSize: Double?
    let amenities: [String]?
    let features: String?
    let depositAmount: Double?
    let address: String?
    let availableFrom: String?
    let leaseTerms: String?
    let available: Bool

    init(property: PropertyModel, documentId: String, ownerId: String, isCreate: Bool) {
        self.id = documentId
        self.ownerId = ownerId
        self.title = property.title
        self.description = property.description
        self.price = property.price
        self.imageUrl = property.imageUrl
        self.videoUrl = property.videoUrl
        self.directVideoUrls = property.directVideoUrls
        self.hlsUrl = property.hlsUrl
        self.video = property.video
        self.latitude = property.latitude
        self.longitude = property.longitude
        self.createdAt = isCreate ? (property.createdAt ?? Date()) : nil
        self.updatedAt = Date()
        // New listings remain unpublished until a trusted server-side workflow activates them.
        self.active = isCreate ? false : nil
        self.county = property.county
        self.propertyType = property.propertyType
        self.bedrooms = property.bedrooms
        self.bathrooms = property.bathrooms
        self.areaSize = property.areaSize
        self.amenities = property.amenities
        self.features = property.features
        self.depositAmount = property.depositAmount
        self.address = property.address
        self.availableFrom = property.availableFrom
        self.leaseTerms = property.leaseTerms
        self.available = property.available
    }
}

/// Private contact data written only under properties/{id}/contact/info.
struct PropertyContactWritePayload: Encodable {
    let phone: String
    let email: String

    init(property: PropertyModel) {
        self.phone = property.contactPhone?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.email = property.contactEmail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
