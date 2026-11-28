//
//  ClipboardPanelController.swift
//  Portapapeles
//
//  Created by FredyVaron on 21/09/26.
//

import AppKit
import ApplicationServices
import Combine
import CoreGraphics
import KeyboardShortcuts
import SwiftData
import SwiftUI

final class FloatingClipboardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    var onEscape: (@MainActor () -> Void)?

    override func cancelOperation(_ sender: Any?) {
        Task { @MainActor [weak self] in
            self?.onEscape?()
        }
    }
}

@MainActor
final class ClipboardPanelController: ObservableObject {
    private let clipboardMonitor: ClipboardMonitor
    private let modelContainer: ModelContainer

    private var panel: FloatingClipboardPanel?
    private var settingsWindow: NSWindow?
    private var previousApplication: NSRunningApplication?
    private var isPasting: Bool = false
    private var isShowingAlert: Bool = false

    @Published private(set) var openTrigger = UUID()

    init(
        clipboardMonitor: ClipboardMonitor,
        modelContainer: ModelContainer
    ) {
        self.clipboardMonitor = clipboardMonitor
        self.modelContainer = modelContainer

        KeyboardShortcuts.onKeyUp(
            for: .openHistory
        ) { [weak self] in
            self?.toggleHistory()
        }
    }

    // MARK: - Mostrar u ocultar historial

    private func toggleHistory() {
        if panel?.isVisible == true {
            closeWithoutPasting()
            return
        }

        showHistory()
    }

    private func showHistory() {
        previousApplication = NSWorkspace.shared.frontmostApplication
        openTrigger = UUID()

        createPanelIfNeeded()

        if #available(macOS 14.0, *) {
            NSApplication.shared.activate()
        } else {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        panel?.center()
        panel?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Abrir ventana de Ajustes

    func openSettings() {
        if panel?.isVisible == true {
            panel?.orderOut(nil)
        }

        if settingsWindow == nil {
            let hostingController = NSHostingController(rootView: SettingsView())
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 340),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Ajustes de Portapapeles"
            window.contentViewController = hostingController
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }

        if #available(macOS 14.0, *) {
            NSApplication.shared.activate()
        } else {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Crear ventana flotante

    private func createPanelIfNeeded() {
        guard panel == nil else {
            return
        }

        let historyView = ClipboardHistoryView(
            onRecordSelected: { [weak self] in
                self?.pasteIntoPreviousApplication()
            },
            onCloseRequested: { [weak self] in
                self?.closeWithoutPasting()
            },
            onOpenSettings: { [weak self] in
                self?.openSettings()
            }
        )
        .environmentObject(clipboardMonitor)
        .environmentObject(self)
        .modelContainer(modelContainer)

        let hostingController = NSHostingController(
            rootView: historyView
        )

        let newPanel = FloatingClipboardPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: 460,
                height: 560
            ),
            styleMask: [
                .titled,
                .closable,
                .resizable,
                .fullSizeContentView
            ],
            backing: .buffered,
            defer: false
        )

        newPanel.title = "Historial del portapapeles"
        newPanel.contentViewController = hostingController
        newPanel.isReleasedWhenClosed = false
        newPanel.level = .floating
        newPanel.hidesOnDeactivate = false
        newPanel.minSize = NSSize(width: 380, height: 420)
        newPanel.maxSize = NSSize(width: 720, height: 820)

        newPanel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary
        ]

        newPanel.titlebarAppearsTransparent = true
        newPanel.titleVisibility = .hidden

        newPanel.onEscape = { [weak self] in
            self?.closeWithoutPasting()
        }

        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: newPanel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let hasSheet = self.panel?.attachedSheet != nil
                let hasModal = NSApp.modalWindow != nil || self.isShowingAlert
                if !self.isPasting && !hasSheet && !hasModal && self.panel?.isVisible == true {
                    self.closeWithoutPasting()
                }
            }
        }

        panel = newPanel
    }

    // MARK: - Seleccionar y pegar

    private func pasteIntoPreviousApplication() {
        isPasting = true
        let destinationApplication = previousApplication

        panel?.orderOut(nil)

        guard Self.isAccessibilityTrusted() else {
            isPasting = false
            showAccessibilityAlert(returningTo: destinationApplication)
            return
        }

        activateApplication(destinationApplication)

        DispatchQueue.main.asyncAfter(
            deadline: .now() + 0.25
        ) { [weak self] in
            self?.sendPasteCommand()
            self?.isPasting = false
        }
    }

    private func activateApplication(_ app: NSRunningApplication?) {
        guard let app else { return }
        if #available(macOS 14.0, *) {
            app.activate()
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }
    }

    // MARK: - Simular Command + V

    private func sendPasteCommand() {
        let source = CGEventSource(
            stateID: .hidSystemState
        )

        let keyV = CGKeyCode(9)

        guard
            let keyDown = CGEvent(
                keyboardEventSource: source,
                virtualKey: keyV,
                keyDown: true
            ),
            let keyUp = CGEvent(
                keyboardEventSource: source,
                virtualKey: keyV,
                keyDown: false
            )
        else {
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)

        DispatchQueue.main.asyncAfter(
            deadline: .now() + 0.02
        ) {
            keyUp.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Accesibilidad

    static func isAccessibilityTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    static func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func showAccessibilityAlert(returningTo destinationApplication: NSRunningApplication?) {
        isShowingAlert = true
        defer { isShowingAlert = false }

        if #available(macOS 14.0, *) {
            NSApplication.shared.activate()
        } else {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        let alert = NSAlert()
        alert.messageText = "Permiso de Accesibilidad necesario para pegar"
        alert.informativeText = """
        El elemento ya se copió a tu portapapeles (puedes usar ⌘V manualmente).

        Para que Portapapeles pegue automáticamente en la aplicación activa, habilítalo en Configuración del Sistema → Privacidad y seguridad → Accesibilidad.
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Abrir Configuración")
        alert.addButton(withTitle: "Solo copiar")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            Self.openAccessibilitySettings()
        } else {
            activateApplication(destinationApplication)
        }
    }

    // MARK: - Cerrar sin pegar

    private func closeWithoutPasting() {
        panel?.orderOut(nil)
        activateApplication(previousApplication)
    }
}
