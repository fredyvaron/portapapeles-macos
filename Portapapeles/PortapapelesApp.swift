//
//  PortapapelesApp.swift
//  Portapapeles
//
//  Created by FredyVaron on 20/09/26.
//

import Foundation
import SwiftData
import SwiftUI

@main
struct PortapapelesApp: App {
    private let modelContainer: ModelContainer

    @StateObject
    private var clipboardMonitor: ClipboardMonitor

    @StateObject
    private var panelController: ClipboardPanelController

    init() {
        do {
            let schema = Schema([
                ClipboardRecord.self
            ])

            let applicationSupportURL =
                FileManager.default.urls(
                    for: .applicationSupportDirectory,
                    in: .userDomainMask
                ).first!

            let databaseFolderURL =
                applicationSupportURL
                    .appendingPathComponent(
                        "PortapapelesDataV2",
                        isDirectory: true
                    )

            try FileManager.default.createDirectory(
                at: databaseFolderURL,
                withIntermediateDirectories: true
            )

            let databaseURL =
                databaseFolderURL
                    .appendingPathComponent(
                        "Portapapeles.store"
                    )

            let configuration = ModelConfiguration(
                "PortapapelesV2",
                schema: schema,
                url: databaseURL,
                allowsSave: true,
                cloudKitDatabase: .none
            )

            let container = try ModelContainer(
                for: schema,
                configurations: [
                    configuration
                ]
            )

            let monitor = ClipboardMonitor()

            monitor.start(
                context: container.mainContext
            )

            let controller =
                ClipboardPanelController(
                    clipboardMonitor: monitor,
                    modelContainer: container
                )

            modelContainer = container

            _clipboardMonitor = StateObject(
                wrappedValue: monitor
            )

            _panelController = StateObject(
                wrappedValue: controller
            )
        } catch {
            fatalError(
                """
                No fue posible crear la base de datos.
                Error: \(error)
                """
            )
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ClipboardHistoryView(
                onOpenSettings: {
                    panelController.openSettings()
                }
            )
            .environmentObject(clipboardMonitor)
            .environmentObject(panelController)
        } label: {
            Label(
                clipboardMonitor.isPaused ? "Portapapeles (Pausado)" : "Portapapeles",
                systemImage: clipboardMonitor.isPaused ? "pause.circle" : "clipboard"
            )
        }
        .menuBarExtraStyle(.window)
        .modelContainer(modelContainer)

        Settings {
            SettingsView()
        }
    }
}
