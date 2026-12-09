//
//  LoginView.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 13/10/2026.
//

import SwiftUI

struct LoginView: View {
    @State private var email = ""
    @State private var password = ""
    @FocusState private var focusedField: Field?

    let viewModel: AuthViewModel

    private enum Field { case email, password }

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                AuthHeader(subtitle: "Sign in to open your vault")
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

                    BorderedField {
                        SecureField("Password", text: $password)
                            .textContentType(.password)
                            .focused($focusedField, equals: .password)
                            .submitLabel(.go)
                            .onSubmit {
                                if canSubmit {
                                    submit()
                                }
                            }
                    }

                    if let errorMessage = viewModel.errorMessage {
                        FormErrorText(errorText: errorMessage)
                    }
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 15) // extra room before the primary button

                Button(action: submit) {
                    if viewModel.isSubmitting {
                        ProgressView()
                    } else {
                        Text("Log in")
                    }
                }
                .primaryButtonStyle()
                .disabled(!canSubmit)
                HStack(spacing: 4) {
                    Text("Don't have an account?")
                    NavigationLink("Sign up") { SignUpView(viewModel: viewModel) }
                }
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
        Task { await viewModel.signIn(email: email, password: password) }
    }

    private var canSubmit: Bool {
        email.isValidEmail && !password.isEmpty && !viewModel.isSubmitting
    }
}

#if DEBUG
    #Preview {
        LoginView(viewModel: .preview)
    }
#endif // DEBUG
