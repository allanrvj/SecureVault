//
//  AuthService.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 17/10/2026.
//

import Foundation

enum SignUpOutcome {
    case signedIn(userID: String)
    case needsEmailConfirmation
}

/// Every call that starts a session returns the user's ID, so the app
/// always knows whose settings to load.
protocol AuthService {
    /// Returns the signed-in user's ID.
    func signIn(email: String, password: String) async throws -> String
    func signOut() async throws
    /// The current user's ID, or nil when there is no valid session.
    func currentUserID() async -> String?
    func signUp(email: String, password: String) async throws -> SignUpOutcome
    func resendConfirmation(email: String) async throws
    /// Returns the confirmed user's ID.
    func handleAuthRedirect(_ url: URL) async throws -> String
}
