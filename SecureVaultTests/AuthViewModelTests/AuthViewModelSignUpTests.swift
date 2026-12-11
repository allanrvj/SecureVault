//
//  AuthViewModelSignUpTests.swift
//  SecureVaultTests
//
//  Created by Allan Ray Jasa on 11/12/2026.
//

@testable import SecureVault
import XCTest

@MainActor
final class AuthViewModelSignUpTests: XCTestCase {
    /// Signed out, after a sign-up that is waiting for the email link.
    private func makePendingConfirmationHarness() async -> Harness {
        let harness = makeHarness()
        harness.service.hasSession = false
        await harness.sut.restoreSession()
        harness.service.signUpOutcome = .needsEmailConfirmation
        await harness.sut.signUp(email: "allan@example.com", password: "secret")
        XCTAssertEqual(harness.sut.pendingConfirmationEmail, "allan@example.com",
                       "Precondition: a confirmation email should be pending")
        return harness
    }

    // MARK: - signUp

    func test_signUp_whenSignedInImmediately_isSignedInWithoutError() async {
        let harness = makeHarness() // signUpOutcome nil: the fake signs in straight away

        await harness.sut.signUp(email: "allan@example.com", password: "secret")

        XCTAssertEqual(harness.sut.state, .signedIn)
        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertNil(harness.sut.pendingConfirmationEmail)
        XCTAssertFalse(harness.sut.isSubmitting)
    }

    func test_signUp_whenSignedInImmediately_loadsThatUsersLockSetting() async {
        let harness = makeHarness(lockEnabled: false)

        await harness.sut.signUp(email: "allan@example.com", password: "secret")

        XCTAssertFalse(harness.sut.isBiometricLockEnabled)
    }

    func test_signUp_forwardsCredentialsToService() async {
        let harness = makeHarness()

        await harness.sut.signUp(email: "allan@example.com", password: "secret")

        XCTAssertEqual(harness.service.signUpCalls.count, 1)
        XCTAssertEqual(harness.service.signUpCalls.first?.email, "allan@example.com")
        XCTAssertEqual(harness.service.signUpCalls.first?.password, "secret")
    }

    func test_signUp_whenEmailConfirmationNeeded_storesEmailAndStaysSignedOut() async {
        let harness = makeHarness()
        harness.service.hasSession = false
        await harness.sut.restoreSession()
        harness.service.signUpOutcome = .needsEmailConfirmation

        await harness.sut.signUp(email: "allan@example.com", password: "secret")

        XCTAssertEqual(harness.sut.state, .signedOut)
        XCTAssertEqual(harness.sut.pendingConfirmationEmail, "allan@example.com")
        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertFalse(harness.sut.isSubmitting)
    }

    func test_signUp_onFailure_setsErrorMessageAndStaysSignedOut() async {
        let harness = makeHarness()
        harness.service.hasSession = false
        await harness.sut.restoreSession()
        harness.service.signUpError = TestError()

        await harness.sut.signUp(email: "allan@example.com", password: "secret")

        XCTAssertEqual(harness.sut.state, .signedOut)
        XCTAssertEqual(harness.sut.errorMessage, "Couldn't create your account. Please try again.")
        XCTAssertNil(harness.sut.pendingConfirmationEmail)
        XCTAssertFalse(harness.sut.isSubmitting)
    }

    func test_signUp_afterFailure_clearsPreviousErrorOnRetry() async {
        let harness = makeHarness()
        harness.service.signUpError = TestError()
        await harness.sut.signUp(email: "allan@example.com", password: "secret")
        XCTAssertNotNil(harness.sut.errorMessage)

        harness.service.signUpError = nil
        await harness.sut.signUp(email: "allan@example.com", password: "secret")

        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertEqual(harness.sut.state, .signedIn)
    }

    func test_signUp_whileInFlight_isSubmittingIsTrueThenResets() async {
        let harness = makeHarness()
        harness.service.suspendSignUp = true

        let task = Task { await harness.sut.signUp(email: "allan@example.com", password: "secret") }
        await waitUntil(harness.service.isSignUpSuspended)

        XCTAssertTrue(harness.sut.isSubmitting)

        harness.service.finishSignUp()
        await task.value

        XCTAssertFalse(harness.sut.isSubmitting)
        XCTAssertEqual(harness.sut.state, .signedIn)
    }

    // MARK: - resendConfirmation

    func test_resendConfirmation_withPendingEmail_resendsToThatEmail() async {
        let harness = await makePendingConfirmationHarness()

        await harness.sut.resendConfirmation()

        XCTAssertEqual(harness.service.resendConfirmationEmails, ["allan@example.com"])
        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertFalse(harness.sut.isSubmitting)
        // Still waiting for the link, so the "check your inbox" message stays up.
        XCTAssertEqual(harness.sut.pendingConfirmationEmail, "allan@example.com")
    }

    func test_resendConfirmation_withoutPendingEmail_doesNothing() async {
        let harness = makeHarness()

        await harness.sut.resendConfirmation()

        XCTAssertTrue(harness.service.resendConfirmationEmails.isEmpty)
        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertFalse(harness.sut.isSubmitting)
    }

    func test_resendConfirmation_onFailure_setsErrorMessage() async {
        let harness = await makePendingConfirmationHarness()
        harness.service.resendConfirmationError = TestError()

        await harness.sut.resendConfirmation()

        XCTAssertEqual(harness.sut.errorMessage,
                       "Couldn't resend the email. Please wait a minute and try again.")
        XCTAssertEqual(harness.sut.pendingConfirmationEmail, "allan@example.com")
        XCTAssertFalse(harness.sut.isSubmitting)
    }

    func test_resendConfirmation_afterFailure_clearsPreviousErrorOnRetry() async {
        let harness = await makePendingConfirmationHarness()
        harness.service.resendConfirmationError = TestError()
        await harness.sut.resendConfirmation()
        XCTAssertNotNil(harness.sut.errorMessage)

        harness.service.resendConfirmationError = nil
        await harness.sut.resendConfirmation()

        XCTAssertNil(harness.sut.errorMessage)
        XCTAssertEqual(harness.service.resendConfirmationEmails.count, 2)
    }

    // MARK: - clearError

    func test_clearError_removesErrorMessage() async {
        let harness = makeHarness()
        harness.service.signInError = TestError()
        await harness.sut.signIn(email: "allan@example.com", password: "wrong")
        XCTAssertNotNil(harness.sut.errorMessage)

        harness.sut.clearError()

        XCTAssertNil(harness.sut.errorMessage)
    }
}
