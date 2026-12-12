# iOS Sign in with Apple through Google Identity Platform

## Status

The iOS client now has the native Sign in with Apple credential-acquisition path and exchanges the result through Firebase Authentication. The provider must still be enabled in the target Firebase / Google Identity Platform project before production sign-in can succeed.

## Runtime sequence

1. The native SignInWithAppleButton starts Apple's AuthenticationServices flow.
2. Estatia generates a fresh cryptographically secure nonce for each request.
3. The button sends only SHA-256(rawNonce) to Apple. The original nonce stays in memory for this one authentication attempt.
4. iOS reads Apple's ID token and passes the ID token, original nonce, and original PersonNameComponents to AuthRepository.
5. FirebaseAuthRemoteDataSource creates the credential with Firebase's Apple-specific OAuthProvider.appleCredential(withIDToken:rawNonce:fullName:) API. Passing the original fullName matters because Apple may provide the name only on first authorization. The adapter derives a display-name string for the user profile separately, then signs in with Firebase Authentication / Identity Platform.
6. Firebase returns the Firebase user and UID. The client synchronizes the allowed public display profile through the existing syncUserProfile callable.
7. Protected Estatia API requests must later send the Firebase Authentication ID token as Authorization: Bearer <Firebase ID token>. Never send Apple's raw ID token or authorization code to the Estatia API.

The Firebase ID token is a short-lived bearer credential. Network code should obtain it from the Firebase SDK when making a request so the SDK can refresh it when necessary; do not persist it in app preferences or include it in logs.

## Apple Developer configuration

Use the App ID for the existing bundle identifier com.application.estatia:

1. In Apple Developer > Certificates, Identifiers & Profiles, enable the Sign in with Apple capability for the Estatia App ID.
2. The Xcode project enables the Sign in with Apple target capability and includes Configuration/Estatia.entitlements.
3. Regenerate or refresh development and distribution provisioning profiles after changing the App ID capability.
4. Confirm the capability is available for the App ID and the signing team used for device builds.

This repository change cannot enable the capability in the Apple Developer account or regenerate the private provisioning profiles.

## Firebase App Check

The backend's authenticated profile synchronization callable enforces App Check. The iOS app therefore configures App Check before `FirebaseApp.configure()`:

- Debug builds use `AppCheckDebugProviderFactory`. On the simulator (and debug-signed devices), the Firebase SDK generates a local debug token.
- Release builds use an app-defined `AppCheckProviderFactory` that returns Firebase's `AppAttestProvider`, together with the App Attest entitlement.
- The debug token must be copied from the local Xcode console and registered manually in Firebase Console > App Check > Apps > Manage debug tokens. Never commit it, put it in source code, or ship the Debug provider to users.
- The App Attest entitlement is build-configuration-specific: Debug uses `development` (while the Firebase debug provider is active), and Release uses `production`. Firebase App Check does not accept App Attest sandbox attestations for production. Enable App Attest for the App ID in Apple Developer and regenerate the development and distribution provisioning profiles before device builds.
- Do not enable enforcement for additional Firebase products as part of this code change without reviewing App Check metrics and all active clients.

No debug token, Apple credential, App Check secret, or production Firebase configuration is committed by this PR.

## Identity Platform / Firebase configuration

In the same Firebase project used by the iOS app and backend:

1. Enable Identity Platform / Firebase Authentication.
2. Enable Apple as a sign-in provider.
3. Configure the Apple Team ID, Service ID, Key ID, and private key requested by the Firebase console.
4. Confirm the iOS app's registered bundle ID is exactly com.application.estatia.
5. Configure Apple's private email relay as appropriate for Estatia's outbound email domain and sender.
6. Keep Apple private keys in the provider configuration or an approved secret manager. Never commit the .p8 key, service-account files, or private credentials.

The GoogleService-Info.plist is restored from the existing CI secret and is intentionally not committed.

## Account identity and linking

- The current Firebase UID remains the key for existing Estatia user and public-profile records.
- Email is optional contact/profile metadata. It is not an account key.
- Apple may return a privaterelay.appleid.com email address, and Apple normally shares the user's name only on the first successful authorization.
- The initial sign-in path does not automatically merge an Apple identity into an existing account based on a matching email address.
- AuthRepository.linkAppleAccount is available for an already authenticated user. It calls Firebase's link(with:) operation and preserves the existing Firebase UID.
- The account-settings UI and recovery flow that ask a signed-in user to explicitly link Apple are follow-up work. A credentialAlreadyInUse or accountExistsWithDifferentCredential response must be resolved by authenticating to the existing account and obtaining consent before linking. Do not silently create or merge accounts.
- Before linking identifiable email/phone data to an Apple private-relay identity, obtain the consent required by Apple's terms.

## Testing checklist

Test on a real Apple device signed in to iCloud with an Apple Account that has two-factor authentication enabled:

- First sign-in with the share-my-email choice.
- First sign-in with Hide My Email.
- Subsequent sign-in, where Apple may not return name/email again.
- User cancellation and retry.
- Token/nonce rejection and provider-not-enabled errors.
- Firebase UID remains unchanged when an additional Apple credential is linked.
- Sign-out and sign-in again.
- Backend receives a Firebase ID token, not the Apple ID token.

The unit test covers nonce generation and SHA-256 formatting. Repository tests cover forwarding of sign-in and explicit link requests. Simulator/unit tests cannot validate Apple's real account authorization or the Firebase console provider configuration.

## Related decisions

- Backend identity decision: ADR-0002 — Google Identity Platform as the initial identity provider.
- Backend configuration guide: Google Identity Platform setup.
- Official implementation references:
  - Firebase Authentication: https://firebase.google.com/docs/auth/ios/apple
  - Apple SignInWithAppleButton: https://developer.apple.com/documentation/authenticationservices/signinwithapplebutton/
