//
//  FormErrorText.swift
//  SecureVault
//
//  Created by Allan Ray Jasa on 01/12/2026.
//

import SwiftUI

struct FormErrorText: View {
    let errorText: String

    var body: some View {
        Text(errorText)
            .font(.footnote)
            .foregroundStyle(.red)
            .multilineTextAlignment(.center)
    }
}

#Preview {
    FormErrorText(errorText: "Error Text")
}
