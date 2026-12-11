//
//  AuthViewModelRedirectTests.swift
//  SecureVaultTests
//
//  Created by Allan Ray Jasa on 11/12/2026.
//

@testable import SecureVault
import XCTest

/// File-level constant rather than a stored property on the @MainActor test class,
/// so Swift 6 has no isolation questions about initializing it. URL is Sendable.
private let callbackURL = URL(string: "securevault://login-callback#access_token=abc")!

@MainActor
final class AuthViewModelRedirectTests: XCTestCase {
    // MARK: - Ignored URLs

    func test_handleAuthRedirect_withWrongScheme_isIgnored() async throws {
        let harness = makeHarness()
        let url = try XCTUnwrap(URL(string: "https://login-callback"))

        await harness.sut.handleAuthRedirect(url)

        XCTAssertTrue(harness.service.handledRedirectURLs.isEmpty)
        XCTAssertEqual(harness.sut.state, .loading)
    }

    func test_handleAuthRedirect_withWrongHost_isIgnored() async throws {
        let harness = makeHarness()
        let url = try XCTUnwrap(URL(string: "securevault://something-else"))

        await harness.sut.handleAuthRedirect(url)

        XCTAssertTrue(harness.service.handledRedirectURLs.isEmpty)
        XCTAssertEqual(harness.sut.state, .loading)
    }

    func test_handleAuthRedirect_withIgnoredURL_keepsExistingError() async throws {
        let harness = makeHarness()
        harness.service.signInError = TestError()
        await harness.sut.signIn(email: "allan@example.com", password: "wrong")

        try await harness.sut.handleAuthRedirect(XCTUnwrap(URL(string: "https://example.com")))

        XCTAssertNotNil(harness.sut.errorMessage, "An unrelated URL shouldn't touch the UI")
    }

    // MARK: - Success

    func test_handleAuthRedirect_forwardsURLToService() async {
        let harness = makeHarness()

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertEqual(harness.service.handledRedirectURLs, [callbackURL])
    }

    func test_handleAuthRedirect_onSuccess_withLockEnabled_isSignedInWithLockLoaded() async {
        let harness = makeHarness(lockEnabled: true)

        await harness.sut.handleAuthRedirect(callbackURL)

        // Like a password sign-in: straight in, with the lock armed for later.
        XCTAssertEqual(harness.sut.state, .signedIn)
        XCTAssertTrue(harness.sut.isBiometricLockEnabled)
        XCTAssertNil(harness.sut.errorMessage)
    }

    func test_handleAuthRedirect_onSuccess_withLockDisabled_isSignedIn() async {
        let harness = makeHarness(lockEnabled: false)

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertEqual(harness.sut.state, .signedIn)
        XCTAssertFalse(harness.sut.isBiometricLockEnabled)
    }

    func test_handleAuthRedirect_onSuccess_withPreferenceNeverSet_isSignedInWithLockOff() async {
        let harness = makeHarness()

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertEqual(harness.sut.state, .signedIn)
        XCTAssertFalse(harness.sut.isBiometricLockEnabled, "The lock is opt-in")
    }

    func test_handleAuthRedirect_onSuccess_clearsPendingConfirmationEmail() async {
        let harness = makeHarness(lockEnabled: false)
        harness.service.signUpOutcome = .needsEmailConfirmation
        await harness.sut.signUp(email: "allan@example.com", password: "secret")
        XCTAssertNotNil(harness.sut.pendingConfirmationEmail)

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertNil(harness.sut.pendingConfirmationEmail)
        XCTAssertEqual(harness.sut.state, .signedIn)
    }

    func test_handleAuthRedirect_onSuccess_clearsPreviousError() async {
        let harness = makeHarness(lockEnabled: false)
        harness.service.authRedirectError = TestError()
        await harness.sut.handleAuthRedirect(callbackURL)
        XCTAssertNotNil(harness.sut.errorMessage)

        harness.service.authRedirectError = nil
        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertEqual(harness.sut.state, .signedIn)
    }

    func test_handleAuthRedirect_whenKeychainReadFails_failsClosedWithLockOn() async {
        let harness = makeHarness()
        harness.store.getError = TestError()

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertEqual(harness.sut.state, .signedIn)
        XCTAssertTrue(harness.sut.isBiometricLockEnabled, "Can't tell, so the lock is on")
    }

    // MARK: - Failure

    func test_handleAuthRedirect_onFailure_setsErrorAndIsSignedOut() async {
        let harness = makeHarness()
        harness.service.authRedirectError = TestError()

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertEqual(harness.sut.state, .signedOut)
        XCTAssertEqual(harness.sut.errorMessage, "Couldn't verify your email. Please try the link again.")
    }

    func test_handleAuthRedirect_onFailure_keepsPendingEmailSoUserCanResend() async {
        let harness = makeHarness()
        harness.service.signUpOutcome = .needsEmailConfirmation
        await harness.sut.signUp(email: "allan@example.com", password: "secret")
        harness.service.authRedirectError = TestError()

        await harness.sut.handleAuthRedirect(callbackURL)

        XCTAssertEqual(harness.sut.pendingConfirmationEmail, "allan@example.com")
    }
}
