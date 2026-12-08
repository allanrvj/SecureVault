//
//  SecureVaultApp.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 13/10/2026.
//

import Supabase
import SwiftUI

@main
struct SecureVaultApp: App {
    @State private var authViewModel = AuthViewModel(
        service: SupabaseAuthService(
            client: SupabaseClient(
                supabaseURL: AppConfig.supabaseURL,
                supabaseKey: AppConfig.supabaseKey,
                options: SupabaseClientOptions(auth: .init(emitLocalSessionAsInitialSession: true))
            )
        ),
        authenticator: SystemDeviceAuthenticator(),
        preference: BiometricPreference(store: SystemKeychainStore())
    )

    var body: some Scene {
        WindowGroup {
            RootView(viewModel: authViewModel)
                .onOpenURL { url in
                    Task {
                        await authViewModel.handleAuthRedirect(url)
                    }
                }
        }
    }

    struct RootView: View {
        let viewModel: AuthViewModel
        @State private var autoLock: AutoLockMonitor?

        var body: some View {
            Group {
                switch viewModel.state {
                case .loading:
                    ProgressView()
                        .task { await viewModel.restoreSession() }
                case .locked:
                    LockedView(viewModel: viewModel)
                case .signedOut:
                    NavigationStack { LoginView(viewModel: viewModel) }
                case .signedIn:
                    HomeView(viewModel: viewModel)
                }
            }
            .onAppear {
                guard autoLock == nil else { return }
                let monitor = AutoLockMonitor { viewModel.lock() }
                monitor.installTouchTracking()
                autoLock = monitor
            }
        }
    }
}
