//
//  SettingsView.swift
//  Portapapeles
//
//  Created by FredyVaron on 20/09/26.
//

import AppKit
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage(ClipboardMonitor.maximumRecordsKey)
    private var maximumRecords: Int = ClipboardMonitor.defaultMaximumRecords

    @State private var launchAtLogin: Bool = false
    @State private var loginItemError: String?
    @State private var isAccessibilityTrusted: Bool = ClipboardPanelController.isAccessibilityTrusted()

    private let limitOptions = [50, 100, 200, 500]

    var body: some View {
        Form {
            Section("Atajo de teclado") {
                KeyboardShortcuts.Recorder(
                    "Abrir historial:",
                    name: .openHistory
                )

                Text("Usa esta combinación desde cualquier aplicación para abrir o cerrar la ventana flotante.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Abrir al iniciar sesión", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        updateLaunchAtLogin(enabled: newValue)
                    }

                if let loginItemError {
                    Text(loginItemError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Picker("Límite del historial:", selection: $maximumRecords) {
                    ForEach(limitOptions, id: \.self) { limit in
                        Text("\(limit) registros").tag(limit)
                    }
                }

                Text("Los elementos fijados se conservan incluso al alcanzar el límite.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Permisos de Accesibilidad") {
                HStack {
                    Label(
                        isAccessibilityTrusted ? "Concedido" : "Pendiente",
                        systemImage: isAccessibilityTrusted
                            ? "checkmark.circle.fill"
                            : "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(isAccessibilityTrusted ? .green : .orange)
                    .accessibilityLabel(
                        isAccessibilityTrusted
                            ? "Permiso de Accesibilidad concedido"
                            : "Permiso de Accesibilidad pendiente"
                    )

                    Spacer()

                    if !isAccessibilityTrusted {
                        Button("Abrir Ajustes") {
                            ClipboardPanelController.openAccessibilitySettings()
                        }
                    }

                    Button("Verificar") {
                        isAccessibilityTrusted = ClipboardPanelController.isAccessibilityTrusted()
                    }
                }

                Text("Necesario para pegar automáticamente en la aplicación activa al elegir un registro.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 340)
        .onAppear {
            syncInitialState()
        }
        .task {
            for await _ in NotificationCenter.default.notifications(
                named: NSApplication.didBecomeActiveNotification
            ) {
                isAccessibilityTrusted = ClipboardPanelController.isAccessibilityTrusted()
            }
        }
    }

    private func syncInitialState() {
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
        isAccessibilityTrusted = ClipboardPanelController.isAccessibilityTrusted()
        if maximumRecords <= 0 {
            maximumRecords = ClipboardMonitor.defaultMaximumRecords
        }
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        loginItemError = nil
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginItemError = "No se pudo actualizar el inicio automático: \(error.localizedDescription)"
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }
}

#Preview {
    SettingsView()
}
