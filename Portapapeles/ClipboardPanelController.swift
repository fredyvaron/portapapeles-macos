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
    private var previousApplication: NSRunningApplication?
    private var isPasting: Bool = false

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

        createPanelIfNeeded()

        if #available(macOS 14.0, *) {
            NSApplication.shared.activate()
        } else {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        panel?.center()
        panel?.makeKeyAndOrderFront(nil)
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
            }
        )
        .environmentObject(clipboardMonitor)
        .modelContainer(modelContainer)

        let hostingController = NSHostingController(
            rootView: historyView
        )

        let newPanel = FloatingClipboardPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: 440,
                height: 520
            ),
            styleMask: [
                .titled,
                .closable,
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
                if !self.isPasting && self.panel?.isVisible == true {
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

        guard requestAccessibilityPermission() else {
            isPasting = false
            activateApplication(destinationApplication)
            showAccessibilityAlert()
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

    private func requestAccessibilityPermission() -> Bool {
        let promptKey =
            kAXTrustedCheckOptionPrompt
                .takeUnretainedValue() as String

        let options = [
            promptKey: true
        ] as CFDictionary

        return AXIsProcessTrustedWithOptions(
            options
        )
    }

    private func showAccessibilityAlert() {
        let alert = NSAlert()

        alert.messageText =
            "Permiso de Accesibilidad requerido"

        alert.informativeText =
            """
            El registro ya está copiado.

            Para pegarlo automáticamente, activa \
            Portapapeles en Configuración del Sistema → \
            Privacidad y seguridad → Accesibilidad.

            Después vuelve a intentarlo.
            """

        alert.alertStyle = .informational
        alert.addButton(
            withTitle: "Entendido"
        )

        alert.runModal()
    }

    // MARK: - Cerrar sin pegar

    private func closeWithoutPasting() {
        panel?.orderOut(nil)
        activateApplication(previousApplication)
    }
}
