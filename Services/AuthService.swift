//
//  AuthService.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 17/10/2026.
//

import Foundation

enum SignUpOutcome { case signedIn, needsEmailConfirmation }

protocol AuthService {
    func signIn(email: String, password: String) async throws
    func signOut() async throws
    func hasValidSession() async -> Bool
    func signUp(email: String, password: String) async throws -> SignUpOutcome
    func resendConfirmation(email: String) async throws
    func handleAuthRedirect(_ url: URL) async throws
}
