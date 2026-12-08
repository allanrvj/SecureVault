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

            Button("Resend email") { Task { await viewModel.resendConfirmation() } }
                .disabled(viewModel.isSubmitting)

            Button("Back to log in") {
                viewModel.pendingConfirmationEmail = nil // otherwise Sign up would still show this screen
                dismiss()
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 72)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(.systemGroupedBackground))
    }
}

#if DEBUG
    #Preview {
        CheckInboxView(email: "", viewModel: .preview)
    }
#endif
