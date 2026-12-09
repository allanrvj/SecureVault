//
//  CheckInboxView.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 02/12/2026.
//

import SwiftUI

struct CheckInboxView: View {
    let email: String
    let viewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss // replaces presentationMode

    // Seconds left before Resend is allowed again. 0 means ready.
    @State private var cooldown = 0
    private let cooldownSeconds = 60

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "envelope.badge.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Check your inbox").font(.title.bold())
            Text("We sent a confirmation link to \(email). Tap it to finish creating your account.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            if let message = viewModel.errorMessage {
                FormErrorText(errorText: message)
            }

            Button(cooldown > 0 ? "Resend email in \(cooldown)s" : "Resend email") {
                Task {
                    await viewModel.resendConfirmation()
                    cooldown = cooldownSeconds // flipping this starts the countdown below
                }
            }
            .disabled(viewModel.isSubmitting || cooldown > 0)

            Button("Back to log in") {
                viewModel.pendingConfirmationEmail = nil // otherwise Sign up would still show this screen
                dismiss()
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 72)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemGroupedBackground))
        // Reruns whenever the id changes: false -> true starts the countdown.
        // SwiftUI also cancels it automatically if the view goes away.
        .task(id: cooldown > 0) {
            while cooldown > 0 {
                // Sleep throws when cancelled; bail out instead of spinning.
                guard await (try? Task.sleep(for: .seconds(1))) != nil else { return }
                cooldown -= 1
            }
        }
    }
}

#if DEBUG
    #Preview {
        CheckInboxView(email: "", viewModel: .preview)
    }
#endif
