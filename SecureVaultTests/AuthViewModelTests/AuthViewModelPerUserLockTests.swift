//
//  AuthViewModelPerUserLockTests.swift
//  SecureVaultTests
//
//  The lock setting belongs to an account, not the device.
//
//  Created by Allan Ray Jasa on 11/12/2026.
//

@testable import SecureVault
import XCTest

/// File-level, like callbackURL in the redirect tests, to keep it outside the @MainActor class.
private let otherUserID = "user-2"

@MainActor
final class AuthViewModelPerUserLockTests: XCTestCase {
    func test_init_loadsNoSetting_becauseNobodyIsSignedIn() async {
        let harness = makeHarness(lockEnabled: true)

        XCTAssertFalse(harness.sut.isBiometricLockEnabled)
    }

    func test_signOut_clearsLoadedSetting_butKeepsTheSavedOne() async {
        let harness = await makeHarnessAfterSignIn(lockEnabled: true)
        XCTAssertTrue(harness.sut.isBiometricLockEnabled)

        await harness.sut.signOut()

        XCTAssertFalse(harness.sut.isBiometricLockEnabled)
        XCTAssertTrue(harness.preference.isEnabled(), "The user's saved choice survives sign-out")
    }

    func test_signOut_clearsSettingsMessage() async {
        let harness = await makeHarnessAfterSignIn()
        harness.authenticator.result = .unavailable
        await harness.sut.setBiometricLock(true)
        XCTAssertNotNil(harness.sut.settingsMessage)

        await harness.sut.signOut()

        XCTAssertNil(harness.sut.settingsMessage)
    }

    // These tests turn the lock ON before switching, because "off" is now also
    // the default: a test that saved "off" couldn't tell a saved choice from the default.

    func test_sameUserSigningBackIn_getsTheirSavedSetting() async {
        let harness = await makeHarnessAfterSignIn(lockEnabled: false)
        await harness.sut.setBiometricLock(true)
        await harness.sut.signOut()

        await harness.sut.signIn(email: "allan@example.com", password: "secret")

        XCTAssertTrue(harness.sut.isBiometricLockEnabled)
    }

    func test_differentUser_doesNotInheritPreviousUsersSetting() async {
        let harness = await makeHarnessAfterSignIn(lockEnabled: false)
        await harness.sut.setBiometricLock(true)
        await harness.sut.signOut()

        harness.service.userID = otherUserID
        await harness.sut.signIn(email: "someone@example.com", password: "secret")

        XCTAssertFalse(harness.sut.isBiometricLockEnabled, "New user starts from the default (off)")
        XCTAssertTrue(harness.preference.isEnabled(), "First user's choice is untouched")
    }

    func test_differentUser_savingASetting_doesNotChangePreviousUsersSetting() async {
        let harness = await makeHarnessAfterSignIn(lockEnabled: false)
        await harness.sut.signOut()

        harness.service.userID = otherUserID
        await harness.sut.signIn(email: "someone@example.com", password: "secret")
        await harness.sut.setBiometricLock(true)
        let isEnabledForOtherUser = await harness.preference(for: otherUserID).isEnabled()
        XCTAssertTrue(isEnabledForOtherUser)
        XCTAssertFalse(harness.preference.isEnabled())
    }

    func test_differentUser_viaEmailLink_loadsTheirOwnSetting() async throws {
        let harness = await makeHarnessAfterSignIn(lockEnabled: false)
        await harness.sut.signOut()

        harness.service.userID = otherUserID
        try? await harness.preference(for: otherUserID).setEnabled(true)
        try await harness.sut.handleAuthRedirect(XCTUnwrap(URL(string: "securevault://login-callback")))

        XCTAssertTrue(harness.sut.isBiometricLockEnabled, "Uses the second user's own setting")
    }

    func test_lock_afterSwitchingToUserWithLockOff_staysSignedIn() async {
        let harness = await makeHarnessAfterSignIn(lockEnabled: true)
        await harness.sut.signOut()

        harness.service.userID = otherUserID
        try? await harness.preference(for: otherUserID).setEnabled(false)
        await harness.sut.signIn(email: "someone@example.com", password: "secret")

        harness.sut.lock()

        XCTAssertEqual(harness.sut.state, .signedIn)
    }
}
