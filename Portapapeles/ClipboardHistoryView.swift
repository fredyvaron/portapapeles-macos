import AppKit
import SwiftData
import SwiftUI

// MARK: - Caché de miniaturas en memoria para scroll ultra fluido

private final class ThumbnailCache {
    static let shared = NSCache<NSUUID, NSImage>()
}

private struct CachedThumbnailView: View {
    let recordId: UUID
    let imageData: Data?

    @State private var loadedImage: NSImage?

    var body: some View {
        Group {
            if let loadedImage {
                Image(nsImage: loadedImage)
                    .resizable()
                    .scaledToFit()
            } else {
                Color.secondary.opacity(0.08)
            }
        }
        .frame(width: 70, height: 55)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: recordId) {
            if let cached = ThumbnailCache.shared.object(forKey: recordId as NSUUID) {
                loadedImage = cached
                return
            }
            guard let imageData else { return }
            let image = NSImage(data: imageData)
            if let image {
                ThumbnailCache.shared.setObject(image, forKey: recordId as NSUUID)
                loadedImage = image
            }
        }
    }
}

// MARK: - Vista Principal

struct ClipboardHistoryView: View {
    private let onRecordSelected: (() -> Void)?
    private let onCloseRequested: (() -> Void)?

    init(
        onRecordSelected: (() -> Void)? = nil,
        onCloseRequested: (() -> Void)? = nil
    ) {
        self.onRecordSelected = onRecordSelected
        self.onCloseRequested = onCloseRequested
    }

    @Environment(\.modelContext)
    private var modelContext

    @EnvironmentObject
    private var clipboardMonitor: ClipboardMonitor

    @Query(
        sort: \ClipboardRecord.createdAt,
        order: .reverse
    )
    private var records: [ClipboardRecord]

    @State
    private var searchText = ""

    @State
    private var selectedRecordId: UUID?

    // MARK: - Registros filtrados

    private var filteredRecords: [ClipboardRecord] {
        guard !searchText.isEmpty else {
            return records
        }

        return records.filter { record in
            let searchableText: String
            if record.contentType == "image" {
                searchableText = "Imagen"
            } else {
                searchableText = record.text ?? ""
            }

            return searchableText.localizedCaseInsensitiveContains(
                searchText
            )
        }
    }

    // MARK: - Vista principal

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            if filteredRecords.isEmpty {
                emptyView
            } else {
                historyList
            }

            Divider()

            footer
        }
        .frame(width: 440, height: 520)
        .onKeyPress(.escape) {
            onCloseRequested?()
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(down: true)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSelection(down: false)
            return .handled
        }
        .onKeyPress(.return) {
            if let selected = currentSelectedRecord() {
                copyRecord(selected)
                return .handled
            }
            return .ignored
        }
        .onChange(of: filteredRecords.first?.id) { _, newFirstId in
            if selectedRecordId == nil || !filteredRecords.contains(where: { $0.id == selectedRecordId }) {
                selectedRecordId = newFirstId
            }
        }
    }

    // MARK: - Buscador

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField(
                "Buscar en el historial...",
                text: $searchText
            )
            .textFieldStyle(.plain)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Limpiar búsqueda")
            }

            if clipboardMonitor.isPaused {
                Label("Pausado", systemImage: "pause.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding(12)
    }

    // MARK: - Lista con soporte de navegación

    private var historyList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(filteredRecords) { record in
                        recordButton(record)
                            .id(record.id)
                    }
                }
                .padding(8)
            }
            .onChange(of: selectedRecordId) { _, newId in
                if let newId {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        proxy.scrollTo(newId, anchor: .center)
                    }
                }
            }
        }
    }

    // MARK: - Registro individual

    private func recordButton(
        _ record: ClipboardRecord
    ) -> some View {
        let isSelected = record.id == selectedRecordId

        return Button {
            selectedRecordId = record.id
            copyRecord(record)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                recordPreview(record)

                VStack(alignment: .leading, spacing: 6) {
                    Text(recordTitle(record))
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .frame(
                            maxWidth: .infinity,
                            alignment: .leading
                        )

                    HStack {
                        Text(recordTypeDescription(record))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Spacer()

                        Text(
                            record.createdAt.formatted(
                                date: .abbreviated,
                                time: .shortened
                            )
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    isSelected
                        ? Color.accentColor.opacity(0.18)
                        : Color.primary.opacity(0.04)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    isSelected ? Color.accentColor.opacity(0.6) : Color.clear,
                    lineWidth: 1.5
                )
        )
        .contextMenu {
            Button {
                copyRecord(record)
            } label: {
                Label(
                    "Copiar",
                    systemImage: "doc.on.doc"
                )
            }

            Divider()

            Button(role: .destructive) {
                delete(record)
            } label: {
                Label(
                    "Eliminar",
                    systemImage: "trash"
                )
            }
        }
    }

    // MARK: - Vista previa

    @ViewBuilder
    private func recordPreview(
        _ record: ClipboardRecord
    ) -> some View {
        if record.contentType == "image" {
            CachedThumbnailView(
                recordId: record.id,
                imageData: record.imageData
            )
        } else {
            Image(systemName: "doc.on.doc")
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 70, height: 55)
                .background(
                    Color.secondary.opacity(0.08)
                )
                .clipShape(
                    RoundedRectangle(cornerRadius: 6)
                )
        }
    }

    // MARK: - Navegación por teclado

    private func currentSelectedRecord() -> ClipboardRecord? {
        if let id = selectedRecordId {
            return filteredRecords.first { $0.id == id }
        }
        return filteredRecords.first
    }

    private func moveSelection(down: Bool) {
        guard !filteredRecords.isEmpty else { return }

        guard let currentId = selectedRecordId,
              let currentIndex = filteredRecords.firstIndex(where: { $0.id == currentId }) else {
            selectedRecordId = filteredRecords.first?.id
            return
        }

        if down {
            let nextIndex = min(currentIndex + 1, filteredRecords.count - 1)
            selectedRecordId = filteredRecords[nextIndex].id
        } else {
            let prevIndex = max(currentIndex - 1, 0)
            selectedRecordId = filteredRecords[prevIndex].id
        }
    }

    // MARK: - Datos del registro

    private func recordTitle(
        _ record: ClipboardRecord
    ) -> String {
        if record.contentType == "image" {
            return "Imagen"
        }

        let text = record.text ?? ""

        if text.isEmpty {
            return "Texto vacío"
        }

        return text
    }

    private func recordTypeDescription(
        _ record: ClipboardRecord
    ) -> String {
        if record.contentType == "image" {
            return "Imagen"
        }

        return "Texto"
    }

    // MARK: - Copiar

    private func copyRecord(
        _ record: ClipboardRecord
    ) {
        if record.contentType == "image" {
            guard let data = record.imageData else {
                return
            }

            clipboardMonitor.copyImageToClipboard(
                data
            )
        } else {
            guard let text = record.text,
                  !text.isEmpty else {
                return
            }

            clipboardMonitor.copyToClipboard(
                text
            )
        }

        onRecordSelected?()
    }

    // MARK: - Vista vacía

    private var emptyView: some View {
        ContentUnavailableView {
            Label(
                searchText.isEmpty
                    ? "Historial vacío"
                    : "Sin resultados",
                systemImage: "clipboard"
            )
        } description: {
            Text(
                searchText.isEmpty
                    ? "Copia texto o una imagen para comenzar."
                    : "No encontramos elementos que coincidan."
            )
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }

    // MARK: - Pie de la ventana

    private var footer: some View {
        HStack(spacing: 12) {
            Text("\(records.count) registros")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                clipboardMonitor.togglePause()
            } label: {
                Label(
                    clipboardMonitor.isPaused ? "Reanudar" : "Pausar",
                    systemImage: clipboardMonitor.isPaused ? "play.fill" : "pause.fill"
                )
                .font(.caption)
            }
            .help(
                clipboardMonitor.isPaused
                    ? "Reanudar monitoreo del portapapeles"
                    : "Pausar monitoreo temporalmente (Modo incógnito)"
            )

            Button(
                "Borrar todo",
                role: .destructive
            ) {
                deleteAll()
            }
            .disabled(records.isEmpty)

            Button("Salir") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(10)
    }

    // MARK: - Eliminar

    private func delete(
        _ record: ClipboardRecord
    ) {
        modelContext.delete(record)

        do {
            try modelContext.save()
        } catch {
            print(
                "Error al eliminar el registro: \(error)"
            )
        }
    }

    private func deleteAll() {
        do {
            try modelContext.delete(model: ClipboardRecord.self)
            try modelContext.save()
        } catch {
            // Fallback manual si delete(model:) no está disponible
            for record in records {
                modelContext.delete(record)
            }
            try? modelContext.save()
        }
    }
}
