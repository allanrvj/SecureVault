//
//  BiometricPreference.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 19/10/2026.
//

import Foundation

/// One user's Face ID unlock setting. Each account gets its own Keychain entry,
/// so someone else signing in on the same device starts from the default
/// instead of inheriting the previous user's choice.
struct BiometricPreference {
    private let store: KeychainStore
    private let key: String

    init(store: KeychainStore, userID: String) {
        self.store = store
        key = "biometricUnlockEnabled.\(userID)"
    }

    func isEnabled() -> Bool {
        do {
            guard let data = try store.get(key) else { return false } // never set: default off (opt-in)
            return data == Data([1])
        } catch {
            // Can't read the preference: assume the user wants protection
            return true
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        try store.set(Data([enabled ? 1 : 0]), for: key)
    }

    #if DEBUG
        func reset() {
            try? store.delete(key)
        }
    #endif
}
