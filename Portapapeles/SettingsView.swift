//
//  SettingsView.swift
//  Portapapeles
//
//  Created by FredyVaron on 20/09/26.
//

import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            Section("Atajo de teclado") {
                KeyboardShortcuts.Recorder(
                    "Abrir historial:",
                    name: .openHistory
                )

                Text(
                    "Selecciona una combinación para abrir el historial."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 420, height: 180)
    }
}

#Preview {
    SettingsView()
}
