//
//  SignUpView.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 30/11/2026.
//

import SwiftUI

struct SignUpView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var repeatPassword = ""
    @FocusState private var focusedField: Field?

    let viewModel: AuthViewModel

    private enum Field { case email, password, repeatPassword }

    var body: some View {
        if let email = viewModel.pendingConfirmationEmail {
            CheckInboxView(email: email, viewModel: viewModel)
        } else {
            form
        }
    }

    private var form: some View {
        ScrollView {
            VStack(spacing: 32) {
                AuthHeader(subtitle: "Create an account")
                VStack(spacing: 24) {
                    BorderedField {
                        TextField("Email", text: $email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focusedField, equals: .email)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .password }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        BorderedField {
                            SecureField("Password", text: $password)
                                .textContentType(.newPassword)
                                .focused($focusedField, equals: .password)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .repeatPassword }
                        }
                        Text(PasswordPolicy.requirementsHint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 4)
                    }

                    BorderedField {
                        SecureField("Repeat password", text: $repeatPassword)
                            .textContentType(.newPassword)
                            .focused($focusedField, equals: .repeatPassword)
                            .submitLabel(.go)
                            .onSubmit {
                                if canSubmit {
                                    submit()
                                }
                            }
                    }

                    if let formMessage {
                        FormErrorText(errorText: formMessage)
                    }
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 15) // extra room before the primary button

                Button(action: submit) {
                    if viewModel.isSubmitting {
                        ProgressView()
                    } else {
                        Text("Sign up")
                    }
                }
                .primaryButtonStyle()
                .disabled(!canSubmit)
            }
            .padding(.horizontal, 24)
            .padding(.top, 72)
        }
        .scrollDismissesKeyboard(.interactively)
        .onTapGesture { focusedField = nil }
        .background(Color(.systemGroupedBackground))
        .onAppear {
            viewModel.clearError()
        }
    }

    private func submit() {
        Task {
            await viewModel.signUp(email: email, password: password)
            // Don't keep the password in memory longer than needed
            password = ""
            repeatPassword = ""
        }
    }

    private var passwordsMatch: Bool {
        password == repeatPassword
    }

    private var canSubmit: Bool {
        email.isValidEmail
            && PasswordPolicy.isValid(password)
            && passwordsMatch
            && !viewModel.isSubmitting // blocks double-submits
    }

    /// Local validation wins over the server error: while passwords mismatch the
    /// user can't submit anyway, so an old server error would just be stale noise.
    private var formMessage: String? {
        if !repeatPassword.isEmpty, !passwordsMatch {
            return "Passwords do not match"
        }
        return viewModel.errorMessage
    }
}

#if DEBUG
    #Preview {
        SignUpView(viewModel: .preview)
    }
#endif
