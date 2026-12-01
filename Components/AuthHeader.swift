//
//  AuthHeader.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 30/11/2026.
//

import SwiftUI

struct AuthHeader: View {
    let subtitle: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("SecureVault").font(.largeTitle.bold())
            Text(subtitle).foregroundStyle(.secondary)
        }
    }
}

#Preview {
    AuthHeader(subtitle: "Sign in to open your vault")
}
