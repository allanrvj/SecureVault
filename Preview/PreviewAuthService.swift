//
//  PreviewAuthService.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 17/10/2026.
//

import Foundation

#if DEBUG
    struct PreviewAuthService: AuthService {
        func signIn(email _: String, password _: String) async throws -> String {
            "userID"
        }

        func currentUserID() async -> String? {
            "userID"
        }

        func handleAuthRedirect(_: URL) async throws -> String {
            "userID"
        }

        func signIn(email _: String, password _: String) async throws {}
        func signOut() async throws {}
        func hasValidSession() async -> Bool {
            true
        }

        func signUp(email _: String, password _: String) async throws -> SignUpOutcome {
            .signedIn(userID: "userID")
        }

        func resendConfirmation(email _: String) async throws {}
        func handleAuthRedirect(_: URL) async throws {}
    }

    extension AuthViewModel {
        static var preview: AuthViewModel {
            AuthViewModel(service: PreviewAuthService(),
                          authenticator: FakeDeviceAuthenticator(),
                          preferenceStore: FakeKeychainStore())
        }
    }

    struct FakeDeviceAuthenticator: DeviceAuthenticator {
        var result: BiometricResult = .success
        func authenticate(reason _: String) async -> BiometricResult {
            result
        }
    }

    final class FakeKeychainStore: KeychainStore {
        private var storage: [String: Data] = [:]

        func get(_ key: String) throws -> Data? {
            storage[key]
        }

        func set(_ data: Data, for key: String) throws {
            storage[key] = data
        }

        func delete(_: String) throws {}
    }
#endif // DEBUG
