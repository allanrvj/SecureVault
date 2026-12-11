//
//  BiometricPreferenceTests.swift
//  SecureVaultTests
//
//  Created by Allan Ray Jasa on 11/12/2026.
//

@testable import SecureVault
import XCTest

// File-level so they're shared without touching test-class isolation.
private let userID = "user-1"
private let otherUserID = "user-2"
private let userKey = "biometricUnlockEnabled.\(userID)"

/// @MainActor because the project's default isolation is MainActor, so
/// BiometricPreference and InMemoryKeychainStore are main-actor types.
@MainActor
final class BiometricPreferenceTests: XCTestCase {
    /// A fresh store and preference per test. Used instead of setUp(), which XCTest
    /// declares nonisolated and so can't touch main-actor types synchronously.
    private func makeSUT(for id: String = userID) -> (sut: BiometricPreference, store: InMemoryKeychainStore) {
        let store = InMemoryKeychainStore()
        return (BiometricPreference(store: store, userID: id), store)
    }

    // MARK: - Default

    func test_isEnabled_whenNeverSet_isOff() {
        let (sut, _) = makeSUT()

        XCTAssertFalse(sut.isEnabled(), "The lock is opt-in")
    }

    // MARK: - Saving and reading

    func test_setEnabledTrue_thenIsEnabled_isOn() throws {
        let (sut, _) = makeSUT()

        try sut.setEnabled(true)

        XCTAssertTrue(sut.isEnabled())
    }

    func test_setEnabledFalse_thenIsEnabled_isOff() throws {
        let (sut, _) = makeSUT()

        try sut.setEnabled(false)

        XCTAssertFalse(sut.isEnabled())
    }

    func test_setEnabled_overwritesPreviousValue() throws {
        let (sut, _) = makeSUT()

        try sut.setEnabled(true)
        try sut.setEnabled(false)

        XCTAssertFalse(sut.isEnabled())
    }

    func test_setEnabled_storesOneByteUnderPerUserKey() throws {
        let (sut, store) = makeSUT()

        try sut.setEnabled(true)
        XCTAssertEqual(try store.get(userKey), Data([1]))

        try sut.setEnabled(false)
        XCTAssertEqual(try store.get(userKey), Data([0]))
    }

    func test_isEnabled_withUnexpectedStoredData_isOff() throws {
        let (sut, store) = makeSUT()
        // Anything other than [1] reads as off (documents current behaviour).
        try store.set(Data([2]), for: userKey)

        XCTAssertFalse(sut.isEnabled())
    }

    func test_newInstanceForSameUser_readsSavedValue() throws {
        let (sut, store) = makeSUT()
        try sut.setEnabled(true)

        let again = BiometricPreference(store: store, userID: userID)

        XCTAssertTrue(again.isEnabled(), "The value lives in the store, not the struct")
    }

    // MARK: - Failures

    func test_isEnabled_whenReadFails_failsClosedAndIsOn() {
        let (sut, store) = makeSUT()
        store.getError = TestError()

        XCTAssertTrue(sut.isEnabled(), "Can't tell, so assume the user wants protection")
    }

    func test_isEnabled_whenReadFails_isOnEvenIfOffWasSaved() throws {
        let (sut, store) = makeSUT()
        try sut.setEnabled(false)
        store.getError = TestError()

        XCTAssertTrue(sut.isEnabled())
    }

    func test_setEnabled_whenWriteFails_throwsAndKeepsPreviousValue() throws {
        let (sut, store) = makeSUT()
        try sut.setEnabled(true)
        store.setError = TestError()

        XCTAssertThrowsError(try sut.setEnabled(false))
        XCTAssertTrue(sut.isEnabled())
    }

    // MARK: - Per user

    func test_users_haveIndependentSettings() throws {
        let (sut, store) = makeSUT()
        let other = BiometricPreference(store: store, userID: otherUserID)

        try sut.setEnabled(true)

        XCTAssertTrue(sut.isEnabled())
        XCTAssertFalse(other.isEnabled(), "Second user still has the default")
    }

    func test_users_savingOneDoesNotOverwriteTheOther() throws {
        let (sut, store) = makeSUT()
        let other = BiometricPreference(store: store, userID: otherUserID)

        try sut.setEnabled(true)
        try other.setEnabled(false)

        XCTAssertTrue(sut.isEnabled())
        XCTAssertFalse(other.isEnabled())
    }

    // MARK: - reset

    #if DEBUG
        func test_reset_removesSavedValue_soDefaultAppliesAgain() throws {
            let (sut, store) = makeSUT()
            try sut.setEnabled(true)

            sut.reset()

            XCTAssertFalse(sut.isEnabled())
            XCTAssertNil(try store.get(userKey))
        }

        func test_reset_onlyAffectsThatUser() throws {
            let (sut, store) = makeSUT()
            let other = BiometricPreference(store: store, userID: otherUserID)
            try sut.setEnabled(true)
            try other.setEnabled(true)

            sut.reset()

            XCTAssertFalse(sut.isEnabled())
            XCTAssertTrue(other.isEnabled())
        }

        func test_reset_whenNothingSaved_doesNotCrash() {
            let (sut, _) = makeSUT()

            sut.reset()

            XCTAssertFalse(sut.isEnabled())
        }
    #endif // DEBUG
}
