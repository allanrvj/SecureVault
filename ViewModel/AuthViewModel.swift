//
//  AuthViewModel.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 15/10/2026.
//

import Foundation
import Supabase

@MainActor
@Observable
final class AuthViewModel {
    enum State {
        case loading, locked, signedOut, signedIn
    }

    var state: State = .loading
    var errorMessage: String?
    var isSubmitting = false
    var pendingConfirmationEmail: String? // drives a "check your inbox" message

    private(set) var settingsMessage: String?
    private(set) var isBiometricLockEnabled = false

    private var isAuthenticating = false
    /// The signed-in user's lock setting; nil while nobody is signed in.
    private var preference: BiometricPreference?
    private let service: AuthService
    private let authenticator: DeviceAuthenticator
    private let preferenceStore: KeychainStore

    init(service: AuthService,
         authenticator: DeviceAuthenticator,
         preferenceStore: KeychainStore) {
        self.service = service
        self.authenticator = authenticator
        self.preferenceStore = preferenceStore
        // No preference is read here: nobody is signed in yet.
    }

    // MARK: - Session

    /// Points the lock setting at whoever just signed in.
    private func startSession(for userID: String) {
        let preference = BiometricPreference(store: preferenceStore, userID: userID)
        self.preference = preference
        isBiometricLockEnabled = preference.isEnabled()
    }

    /// Forgets the current user. Their saved setting stays in the Keychain
    /// for the next time they sign in.
    private func endSession() {
        preference = nil
        isBiometricLockEnabled = false
        settingsMessage = nil
    }

    func restoreSession() async {
        guard let userID = await service.currentUserID() else {
            state = .signedOut
            return
        }
        startSession(for: userID)
        state = isBiometricLockEnabled ? .locked : .signedIn
    }

    func signIn(email: String, password: String) async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            let userID = try await service.signIn(email: email, password: password)
            startSession(for: userID)
            state = .signedIn
        } catch {
            errorMessage = "Sign in failed. Check your email and password."
        }
    }

    func signUp(email: String, password: String) async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            switch try await service.signUp(email: email, password: password) {
            case let .signedIn(userID):
                startSession(for: userID)
                state = .signedIn
            case .needsEmailConfirmation:
                pendingConfirmationEmail = email
            }
        } catch {
            errorMessage = "Couldn't create your account. Please try again."
        }
    }

    func resendConfirmation() async {
        guard let email = pendingConfirmationEmail else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            try await service.resendConfirmation(email: email)
        } catch {
            errorMessage = "Couldn't resend the email. Please wait a minute and try again."
        }
    }

    func clearError() {
        errorMessage = nil
    }

    func handleAuthRedirect(_ url: URL) async {
        // Ignore URLs that aren't our authentication callback.
        guard url.scheme == "securevault",
              url.host == "login-callback" else {
            return
        }

        errorMessage = nil

        do {
            let userID = try await service.handleAuthRedirect(url)

            // Email confirmation succeeded.
            pendingConfirmationEmail = nil

            // The email link just proved who the user is, like a password sign-in,
            // so let them straight in. Their lock setting applies from here on
            // (backgrounding, idle timeout, next cold launch).
            startSession(for: userID)
            state = .signedIn

        } catch {
            errorMessage = "Couldn't verify your email. Please try the link again."
            state = .signedOut
        }
    }

    func signOut() async {
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            try await service.signOut()
        } catch {
            // Even if the network call fails, treat the user as signed out locally
        }
        // We can also put this code inside defer, or inside do{} and also inside catch{}
        // but I prefer it this way because it deliberately shows that no matter what happens
        // the state will be signed out
        endSession()
        state = .signedOut
    }

    // MARK: - Lock

    func lock() {
        // The setting was loaded for this user when their session started.
        guard state == .signedIn, isBiometricLockEnabled else { return }
        state = .locked
    }

    func unlock() async {
        guard state == .locked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        switch await authenticator.authenticate(reason: "Unlock SecureVault") {
        case .success:
            state = .signedIn
        case .unavailable:
            // No device passcode is set (possibly removed), but the flag to authenticate using FaceID
            // is still on in the Keychain preferences, and there is nothing to verify against.
            // Let the user in rather than trap them on the lock screen.
            state = .signedIn
        case .cancelled, .failed:
            state = .locked
        }
    }

    // MARK: - Settings

    func setBiometricLock(_ enabled: Bool) async {
        // Settings is only reachable while signed in; with no user there's nothing to save to.
        guard preference != nil else { return }
        settingsMessage = nil

        guard enabled else {
            save(false)
            return
        }

        guard !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        switch await authenticator.authenticate(reason: "Confirm to turn on Face ID unlock") {
        case .success:
            save(true)
        case .cancelled, .failed:
            break // the switch stays off
        case .unavailable:
            settingsMessage = "Set up a device passcode or Face ID in iOS Settings first."
        }
    }

    private func save(_ enabled: Bool) {
        guard let preference else { return }
        do {
            try preference.setEnabled(enabled)
            isBiometricLockEnabled = enabled
        } catch {
            settingsMessage = "Couldn't save the setting."
        }
    }

    #if DEBUG
        func resetBiometricLock() {
            preference?.reset()
            isBiometricLockEnabled = false
            settingsMessage = nil
        }
    #endif // DEBUG
}
