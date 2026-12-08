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

    private(set) var settingsMessage: String?
    private(set) var isBiometricLockEnabled = false

    private var isAuthenticating = false
    private let service: AuthService
    private let authenticator: DeviceAuthenticator
    private let preference: BiometricPreference

    init(service: AuthService,
         authenticator: DeviceAuthenticator,
         preference: BiometricPreference) {
        self.service = service
        self.authenticator = authenticator
        self.preference = preference
        isBiometricLockEnabled = preference.isEnabled()
    }

    func restoreSession() async {
        guard await service.hasValidSession() else {
            state = .signedOut
            return
        }
        isBiometricLockEnabled = preference.isEnabled()
        state = isBiometricLockEnabled ? .locked : .signedIn
    }

    func signIn(email: String, password: String) async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            try await service.signIn(email: email, password: password)
            state = .signedIn
        } catch {
            errorMessage = "Sign in failed. Check your email and password."
        }
    }

    var pendingConfirmationEmail: String? // drives a "check your inbox" message

    func signUp(email: String, password: String) async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            switch try await service.signUp(email: email, password: password) {
            case .signedIn:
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
            try await service.handleAuthRedirect(url)

            // Email confirmation succeeded.
            pendingConfirmationEmail = nil

            // Apply the same biometric-lock behavior as session restoration.
            isBiometricLockEnabled = preference.isEnabled()
            state = isBiometricLockEnabled ? .locked : .signedIn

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
        state = .signedOut
    }

    func lock() {
        guard state == .signedIn, preference.isEnabled() else { return }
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

    func setBiometricLock(_ enabled: Bool) async {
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
        do {
            try preference.setEnabled(enabled)
            isBiometricLockEnabled = enabled
        } catch {
            settingsMessage = "Couldn't save the setting."
        }
    }

    #if DEBUG
        func resetBiometricLock() {
            preference.reset()
            isBiometricLockEnabled = false
            settingsMessage = nil
        }
    #endif // DEBUG
}
