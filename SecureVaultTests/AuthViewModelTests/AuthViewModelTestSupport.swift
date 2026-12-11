//
//  AuthViewModelTestSupport.swift
//  SecureVaultTests
//
//  Shared test doubles and helpers for the AuthViewModel test files.
//
//  Created by Allan Ray Jasa on 10/11/2026.
//

@testable import SecureVault
import XCTest

// MARK: - Test doubles

//
// The fakes are `@unchecked Sendable` so they compile under both Swift 5 and
// Swift 6 language modes. Tests drive them sequentially, so there is no real
// concurrent access.

struct TestError: Error {}

final class FakeAuthService: AuthService, @unchecked Sendable {
    static let defaultUserID = "user-1"

    /// Who the fake signs in as. Change it to simulate a different account.
    var userID = FakeAuthService.defaultUserID
    var hasSession = false
    var signInError: Error?
    var signOutError: Error?
    var suspendSignIn = false

    /// nil means "signed in straight away as `userID`".
    var signUpOutcome: SecureVault.SignUpOutcome?
    var signUpError: Error?
    var suspendSignUp = false
    var resendConfirmationError: Error?
    var authRedirectError: Error?

    private(set) var signInCalls: [(email: String, password: String)] = []
    private(set) var signUpCalls: [(email: String, password: String)] = []
    private(set) var resendConfirmationEmails: [String] = []
    private(set) var handledRedirectURLs: [URL] = []
    private(set) var signOutCallCount = 0
    private(set) var isSignInSuspended = false
    private(set) var isSignUpSuspended = false
    private var signInContinuation: CheckedContinuation<Void, Never>?
    private var signUpContinuation: CheckedContinuation<Void, Never>?

    func signIn(email: String, password: String) async throws -> String {
        signInCalls.append((email, password))
        if suspendSignIn {
            await withCheckedContinuation { continuation in
                self.signInContinuation = continuation
                self.isSignInSuspended = true
            }
        }
        if let signInError {
            throw signInError
        }
        return userID
    }

    func finishSignIn() {
        isSignInSuspended = false
        signInContinuation?.resume()
        signInContinuation = nil
    }

    func signUp(email: String, password: String) async throws -> SecureVault.SignUpOutcome {
        signUpCalls.append((email, password))
        // Same parking trick as signIn: lets a test look at isSubmitting mid-call.
        if suspendSignUp {
            await withCheckedContinuation { continuation in
                self.signUpContinuation = continuation
                self.isSignUpSuspended = true
            }
        }
        if let signUpError {
            throw signUpError
        }
        return signUpOutcome ?? .signedIn(userID: userID)
    }

    func finishSignUp() {
        isSignUpSuspended = false
        signUpContinuation?.resume()
        signUpContinuation = nil
    }

    func resendConfirmation(email: String) async throws {
        resendConfirmationEmails.append(email)
        if let resendConfirmationError {
            throw resendConfirmationError
        }
    }

    func signOut() async throws {
        signOutCallCount += 1
        if let signOutError {
            throw signOutError
        }
    }

    func currentUserID() async -> String? {
        hasSession ? userID : nil
    }

    func handleAuthRedirect(_ url: URL) async throws -> String {
        handledRedirectURLs.append(url)
        if let authRedirectError {
            throw authRedirectError
        }
        return userID
    }
}

final class FakeDeviceAuthenticator: DeviceAuthenticator, @unchecked Sendable {
    var result: BiometricResult = .success
    var suspends = false

    private(set) var reasons: [String] = []
    private(set) var isSuspended = false
    private var continuation: CheckedContinuation<BiometricResult, Never>?

    var callCount: Int {
        reasons.count
    }

    func authenticate(reason: String) async -> BiometricResult {
        reasons.append(reason)
        guard suspends else { return result }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            self.isSuspended = true
        }
    }

    func finish(with result: BiometricResult) {
        isSuspended = false
        continuation?.resume(returning: result)
        continuation = nil
    }
}

// MARK: - Harness

struct Harness {
    let sut: AuthViewModel
    let service: FakeAuthService
    let authenticator: FakeDeviceAuthenticator
    let store: InMemoryKeychainStore
    /// The default fake user's setting, read straight from the store.
    let preference: BiometricPreference

    /// Any user's setting, for tests that switch accounts.
    func preference(for userID: String) async -> BiometricPreference {
        await BiometricPreference(store: store, userID: userID)
    }
}

/// `lockEnabled` seeds the default fake user's saved setting; nil leaves it never set.
@MainActor
func makeHarness(lockEnabled: Bool? = nil) -> Harness {
    let service = FakeAuthService()
    let authenticator = FakeDeviceAuthenticator()
    let store = InMemoryKeychainStore()
    let preference = BiometricPreference(store: store, userID: FakeAuthService.defaultUserID)
    if let lockEnabled {
        try? preference.setEnabled(lockEnabled) // read when that user's session starts
    }
    let sut = AuthViewModel(service: service,
                            authenticator: authenticator,
                            preferenceStore: store)
    return Harness(sut: sut,
                   service: service,
                   authenticator: authenticator,
                   store: store,
                   preference: preference)
}

/// A view model that has restored a valid session with the lock enabled.
@MainActor
func makeLockedHarness() async -> Harness {
    let harness = makeHarness(lockEnabled: true) // never set is off, so opt in explicitly
    harness.service.hasSession = true
    await harness.sut.restoreSession()
    XCTAssertEqual(harness.sut.state, .locked, "Precondition: view model should be locked")
    return harness
}

/// A view model straight after a password sign-in (never locked, whatever the setting).
@MainActor
func makeHarnessAfterSignIn(lockEnabled: Bool? = nil) async -> Harness {
    let harness = makeHarness(lockEnabled: lockEnabled)
    await harness.sut.signIn(email: "allan@example.com", password: "secret")
    XCTAssertEqual(harness.sut.state, .signedIn, "Precondition: view model should be signed in")
    return harness
}

/// Yields to the main actor until `condition` holds, so tests can observe
/// a call that is suspended mid-flight without sleeping.
@MainActor
func waitUntil(_ condition: @autoclosure () -> Bool,
               file: StaticString = #filePath,
               line: UInt = #line) async {
    for _ in 0 ..< 1000 {
        if condition() {
            return
        }
        await Task.yield()
    }
    XCTFail("Condition was not met in time", file: file, line: line)
}
