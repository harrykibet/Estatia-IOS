import CoreModel

/// Maps the explicitly public, user-selected profile category into the
/// existing presentation model. This value is not an authorization role;
/// privileged account roles must come from trusted server-side state.
enum PublicProfileCategoryMapper {
    static func userType(from fields: [String: Any]) -> UserType {
        switch fields["profileCategory"] as? String {
        case "AGENT":
            return .agent
        case "PROPERTY_OWNER":
            return .landlord
        case "TENANT":
            return .tenant
        default:
            // Legacy profileType and private userType fields are intentionally
            // ignored. They are not part of the public profile contract.
            return .tenant
        }
    }
}
