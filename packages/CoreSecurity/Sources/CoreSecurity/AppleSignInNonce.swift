import CryptoKit
import Foundation
import Security

/** Errors raised while creating a cryptographically secure Apple sign-in nonce. */
public enum AppleSignInNonceError: Error {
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

    /**
     * Generates a cryptographically random nonce using rejection sampling.
     * Rejection sampling avoids the modulo bias caused by mapping every byte
     * directly into an alphabet whose size is not a power of two.
     * @param length Number of nonce characters to generate.
     * @return A random nonce containing only Apple's supported characters.
     */
    public static func makeRawNonce(length: Int = 32) throws -> String {
        guard length > 0 else {
            throw AppleSignInNonceError.secureRandomGenerationFailed
        }

        let acceptanceLimit = 256 - (256 % characters.count)
        var nonce = ""

        while nonce.count < length {
            let byteCount = max(length - nonce.count, 16)
            var randomBytes = [UInt8](repeating: 0, count: byteCount)
            let status = SecRandomCopyBytes(
                kSecRandomDefault,
                randomBytes.count,
                &randomBytes
            )

            guard status == errSecSuccess else {
                throw AppleSignInNonceError.secureRandomGenerationFailed
            }

            for byte in randomBytes {
                let value = Int(byte)
                guard value < acceptanceLimit else {
                    continue
                }

                nonce.append(characters[value % characters.count])
                if nonce.count == length {
                    break
                }
            }
        }

        return nonce
    }

    /**
     * Returns the lowercase hexadecimal SHA-256 digest of a UTF-8 string.
     * @param value Input string.
     * @return 64-character lowercase hexadecimal digest.
     */
    public static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
