# SecureVault

[![CI](https://github.com/allanrvj/SecureVault/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/allanrvj/SecureVault/actions/workflows/ci.yml)

A SwiftUI iOS app that demonstrates a secure authentication flow: email/password sign-in against a Supabase backend, a persisted session, and an optional Face ID / Touch ID lock that the user turns on from a Settings screen.

I built it as a portfolio project to show how I structure a small, testable iOS app with modern Apple frameworks, and to document the security trade-offs I made along the way.

> **Status:** work in progress. See [Project status](#project-status) for what is done and what is planned.

| Login | Home | Settings | Locked Mode |
|:---:|:---:|:---:|:---:|
| <img src="Screenshots/login.jpg" width="180" alt="Login screen"> | <img src="Screenshots/home.jpg" width="180" alt="Home screen"> | <img src="Screenshots/settings.jpg" width="180" alt="Settings screen"> | <img src="Screenshots/locked.jpg" width="180" alt="Locked mode"> |

## What it does

- Sign in with email and password (Supabase Auth)
- Restore the session on launch, so the user doesn't type their password every time
- Log out, including when the network is unavailable
- Optional lock, turned on from Settings: when enabled, the app asks for Face ID / Touch ID (with device passcode as fallback) on cold launch, as soon as the app goes to the background, and after 1 minute without touches or typing
- Settings screen reached from a gear button on Home, using `NavigationStack`

## Tech stack

| Area | Technology |
|---|---|
| UI | SwiftUI, `NavigationStack` |
| State | Observation framework (`@Observable`), `@MainActor` |
| Concurrency | Swift 6 language mode with complete strict concurrency checking, `async`/`await` |
| Biometrics | LocalAuthentication (`LAContext`) |
| Secure storage | Keychain Services (Security framework) |
| Backend | Supabase Swift SDK (via Swift Package Manager) |
| Testing | XCTest with hand-written fakes |
| Auto-lock | Combine (`NotificationCenter` publishers, `debounce`, `Merge`) |

## Architecture

The app uses a lightweight MVVM structure. Views are thin, one view model owns the app's auth state, and everything that touches the outside world (network, Keychain, Face ID) sits behind a protocol so it can be replaced with a fake.

```
View  →  AuthViewModel  →  protocol (AuthService / DeviceAuthenticator / KeychainStore)
                                   ↑
                       real implementation or fake
```

```
SecureVault/
├── SecureVault/                App entry point (SecureVaultApp), AppConfig, Info.plist and assets
├── Services/           Protocols and their real implementations
│   ├── AuthService               protocol
│   ├── AutoLockMonitor           re-lock on backgrounding or inactivity (Combine)
│   ├── SupabaseAuthService       wraps SupabaseClient
│   ├── DeviceAuthenticator       protocol (+ system implementation using LocalAuthentication)
│   ├── KeychainStore             protocol
│   ├── SystemKeychainStore       Keychain Services implementation
│   └── BiometricPreference       stores each user's "lock enabled" setting
├── ViewModel/          AuthViewModel, PasswordPolicy
├── Views/              SignupLoginView, HomeView, SettingsView, LockedView
├── Components/         Reusable UI (BorderedField)
├── Extensions/         String+Validation
├── Preview/            Fakes used by SwiftUI previews (DEBUG only)
├── Screenshots/                Images used in this README
└── Secrets.example.xcconfig    Template for your own Secrets.xcconfig (not committed)
```

### App state

`AuthViewModel` is a `@MainActor @Observable` class with a single `state` enum (`loading`, `locked`, `signedOut`, `signedIn`). `RootView` switches on that state, so there is one source of truth for which screen is showing.

### Dependency injection

The view model receives its dependencies through its initializer. In the app these are the real implementations; in previews they are in-memory fakes, and the unit tests use the same approach. No view or view model imports `LocalAuthentication` directly, which is what makes the lock logic testable without a device.

## Design decisions

These are the decisions I'd want a reviewer to know about, and why I made them.

**Supabase is used for Auth only.** There are no database tables, so there is no row-level data to protect. Email confirmation is enabled and anonymous sign-ins are disabled. Only the publishable (anon) key is used in the app.

**The session is not stored twice.** The Supabase SDK already persists its session in the Keychain, so the app doesn't keep its own copy.

**The Face ID preference lives in the Keychain, not `UserDefaults`.** Keychain items survive app deletion, while a `UserDefaults` flag doesn't. If the flag were in `UserDefaults`, deleting and reinstalling the app would silently turn the lock off.

**The lock is opt-in, and enabling it requires a successful scan.** A user turns it on in Settings, and the switch only flips after Face ID succeeds. This proves biometrics work on that device before the gate exists, and it means the system's Face ID permission prompt appears in a context the user caused, instead of unexpectedly on a lock screen.

**Passcode fallback via `.deviceOwnerAuthentication`.** Face ID is tried first, then the device passcode. A biometrics-only policy can leave a user locked out after repeated failed scans or a changed appearance, and the device passcode already protects the Keychain items the app uses, so requiring biometrics alone adds friction without adding real security.

**The preference fails closed.** If the Keychain can't be read, the app assumes the lock is enabled. "Never set" means off, and "can't tell" means on.

**The lock setting belongs to the account, not the device.** Each user's choice is stored under its own Keychain key (based on their Supabase user ID). Signing out keeps it, so the same user gets it back on their next sign-in, while a different user signing in on the same device starts from the default instead of inheriting someone else's choice.

**Keychain items use `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.** They are readable only while the device is unlocked and are not migrated to other devices through backups.

**If the device has no passcode, the gate can't be enforced.** On the lock screen the user is let in instead of being locked out of their own account. In Settings, enabling the lock is refused with an explanation.

**The lock is a soft lock.** It is an app-level gate in front of an already-signed-in session, not system-enforced data protection. The session tokens are protected by the Keychain; the biometric prompt controls access to the UI.

**Offline sign-out clears the local session.** The SDK removes the session locally even if the request fails (verified by testing), so the user is always signed out on the device. The server-side refresh token is not revoked until it expires.

**The app re-locks on backgrounding and after inactivity.** `AutoLockMonitor` merges two Combine streams: `didEnterBackground` notifications, and a debounced stream of user activity (touches and typing) that fires after 1 minute of silence. It listens for `didEnterBackground` rather than `willResignActive`, because the latter also fires for Control Center and system dialogs. The monitor only calls `AuthViewModel.lock()`, which does nothing unless the user is signed in and the lock preference is on.

### Known limitations

- `currentUserID()` uses `try?`, so it can't distinguish "no session" from "refresh failed because the device is offline". An offline user with a valid session is treated as signed out.
- Turning the lock off does not require a scan.
- The app switcher snapshot is not covered yet: iOS captures the screen when the app is backgrounded, so vault content could appear there even though the app is locked. A privacy cover is planned.

## Project status

- [x] Login and home screens
- [x] Supabase email/password sign-in and sign-out
- [x] Session restoration on launch
- [x] Keychain wrapper behind a protocol
- [x] Face ID / Touch ID gate and lock screen
- [x] Settings screen with the Face ID toggle
- [x] Unit tests for the view model and the preference (using fakes)
- [x] Re-lock on backgrounding and after 1 minute of inactivity
- [x] Sign-up flow
- [ ] Forgot password flow

## Getting started

Requirements: Xcode (version: 26.3) (Swift 6 language mode), iOS (deployment target: 18.6).

1. Clone the repository and open `SecureVault.xcodeproj`.
2. Swift Package Manager resolves the Supabase dependency automatically.
3. Copy `Secrets.example.xcconfig` to `Secrets.xcconfig` and fill in your own Supabase project URL and publishable (anon) key. `Secrets.xcconfig` is git-ignored, so your keys are never committed. Don't use a service-role key in a client app.
4. In your own Supabase dashboard, go to **Authentication → Users → Add user** and create a test account (tick auto-confirm if offered). The app has no sign-up flow yet, so log in with that account.
5. `NSFaceIDUsageDescription` ("Privacy - Face ID Usage Description") is already set in `Info.plist`.
6. Run on a simulator. For Face ID, enable it under **Features > Face ID > Enrolled** and use **Matching Face** / **Non-matching Face** to simulate a scan. Test at least once on a real device.

Useful during development: `xcrun simctl keychain booted reset` clears the Keychain on the booted simulator (preference and session), which resets the app to a clean first-run state.

## Author

Allan Ray Jasa, iOS developer. [LinkedIn](https://www.linkedin.com/in/allan-ray-jasa/)

## License

MIT. See [LICENSE](LICENSE).
