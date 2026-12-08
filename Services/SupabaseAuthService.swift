//
//  SupabaseAuthService.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 17/10/2026.
//

import Foundation
import Supabase

struct SupabaseAuthService: AuthService {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    func signIn(email: String, password: String) async throws {
        _ = try await client.auth.signIn(email: email, password: password)
    }

    func signOut() async throws {
        try await client.auth.signOut()
    }

    func hasValidSession() async -> Bool {
        // Throws if there is no session (or it can't be refreshed)
        await (try? client.auth.session) != nil
    }

    func signUp(email: String, password: String) async throws -> SignUpOutcome {
        let response = try await client.auth.signUp(email: email,
                                                    password: password,
                                                    redirectTo: URL(string: "securevault://login-callback")!)
        // No session means Supabase is waiting for the user to confirm their email.
        // (Check the AuthResponse shape in your supabase-swift version.)
        return response.session == nil ? .needsEmailConfirmation : .signedIn
    }

    func resendConfirmation(email: String) async throws {
        try await client.auth.resend(email: email, type: .signup)
    }

    func handleAuthRedirect(_ url: URL) async throws {
        _ = try await client.auth.session(from: url)
    }
}
