import AppKit
import SwiftData
import SwiftUI

// MARK: - Filtros de historial

private enum HistoryFilter: String, CaseIterable, Identifiable {
    case all = "Todo"
    case text = "Texto"
    case images = "Imágenes"
    case pinned = "Fijados"

    var id: String { rawValue }
}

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
        .accessibilityHidden(true)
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

// MARK: - Vista previa completa

private struct RecordPreviewSheet: View {
    let record: ClipboardRecord
    let onCopy: () -> Void
    let onTogglePin: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    record.contentType == "image" ? "Vista previa de imagen" : "Vista previa de texto",
                    systemImage: record.contentType == "image" ? "photo" : "doc.text"
                )
                .font(.headline)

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

            Divider()

            Group {
                if record.contentType == "image",
                   let data = record.imageData,
                   let image = NSImage(data: data) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityLabel("Vista previa ampliada de la imagen copiada")
                } else {
                    ScrollView {
                        Text(record.text ?? "")
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(4)
                    }
                    .background(Color.primary.opacity(0.03))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                if record.contentType != "image", let text = record.text {
                    Text("\(text.count) caracteres")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    onTogglePin()
                } label: {
                    Label(
                        record.isPinned ? "Desfijar" : "Fijar",
                        systemImage: record.isPinned ? "pin.slash" : "pin"
                    )
                }

                Button("Cerrar") {
                    onClose()
                }
                .keyboardShortcut(.cancelAction)

                Button("Copiar y usar") {
                    onCopy()
                    onClose()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 420, height: 380)
    }
}

// MARK: - Vista Principal

struct ClipboardHistoryView: View {
    private let onRecordSelected: (() -> Void)?
    private let onCloseRequested: (() -> Void)?
    private let onOpenSettings: (() -> Void)?

    init(
        onRecordSelected: (() -> Void)? = nil,
        onCloseRequested: (() -> Void)? = nil,
        onOpenSettings: (() -> Void)? = nil
    ) {
        self.onRecordSelected = onRecordSelected
        self.onCloseRequested = onCloseRequested
        self.onOpenSettings = onOpenSettings
    }

    @Environment(\.modelContext)
    private var modelContext

    @Environment(\.dismiss)
    private var dismiss

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.colorSchemeContrast)
    private var colorSchemeContrast

    @EnvironmentObject
    private var clipboardMonitor: ClipboardMonitor

    @EnvironmentObject
    private var panelController: ClipboardPanelController

    @Query(
        sort: \ClipboardRecord.createdAt,
        order: .reverse
    )
    private var records: [ClipboardRecord]

    @State private var searchText = ""
    @State private var selectedFilter: HistoryFilter = .all
    @State private var selectedRecordId: UUID?
    @State private var hoveredRecordId: UUID?
    @State private var previewRecord: ClipboardRecord?
    @State private var isConfirmingClearAll = false
    @State private var copiedFeedbackRecordId: UUID?

    @FocusState private var isSearchFocused: Bool
    @AccessibilityFocusState private var accessibilityFocusedRecordId: UUID?

    // MARK: - Registros ordenados y filtrados

    private var sortedRecords: [ClipboardRecord] {
        records.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private var filteredRecords: [ClipboardRecord] {
        sortedRecords.filter { record in
            switch selectedFilter {
            case .all:
                break
            case .text:
                if record.contentType == "image" { return false }
            case .images:
                if record.contentType != "image" { return false }
            case .pinned:
                if !record.isPinned { return false }
            }

            guard !searchText.isEmpty else {
                return true
            }

            let searchableText = record.contentType == "image"
                ? "Imagen"
                : (record.text ?? "")

            return searchableText.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var hasUnpinnedRecords: Bool {
        records.contains { !$0.isPinned }
    }

    // MARK: - Vista principal

    var body: some View {
        VStack(spacing: 0) {
            header

            filterBar

            Divider()

            if filteredRecords.isEmpty {
                emptyView
            } else {
                historyList
            }

            Divider()

            footer
        }
        .frame(
            minWidth: 380,
            idealWidth: 460,
            minHeight: 420,
            idealHeight: 560
        )
        .onAppear {
            resetSessionState()
        }
        .onChange(of: panelController.openTrigger) { _, _ in
            resetSessionState()
        }
        .onKeyPress(.escape) {
            if previewRecord != nil {
                previewRecord = nil
                return .handled
            }
            closePanelOrPopover()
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
        .onKeyPress(phases: .down) { press in
            if press.modifiers == .command,
               let number = Int(press.characters),
               (1...9).contains(number) {
                let index = number - 1
                if index < filteredRecords.count {
                    let record = filteredRecords[index]
                    selectedRecordId = record.id
                    copyRecord(record)
                    return .handled
                }
            }
            return .ignored
        }
        .onChange(of: filteredRecords.first?.id) { _, newFirstId in
            if selectedRecordId == nil || !filteredRecords.contains(where: { $0.id == selectedRecordId }) {
                selectedRecordId = newFirstId
            }
        }
        .sheet(item: $previewRecord) { record in
            RecordPreviewSheet(
                record: record,
                onCopy: {
                    copyRecord(record)
                },
                onTogglePin: {
                    togglePin(record)
                },
                onClose: {
                    previewRecord = nil
                }
            )
        }
        .confirmationDialog(
            "¿Borrar el historial?",
            isPresented: $isConfirmingClearAll,
            titleVisibility: .visible
        ) {
            Button("Borrar historial", role: .destructive) {
                deleteAllUnpinned()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(
                records.contains(where: \.isPinned)
                    ? "Se eliminarán todos los registros no fijados. Tus elementos fijados se conservarán."
                    : "Se eliminarán permanentemente todos los registros del historial."
            )
        }
    }

    // MARK: - Buscador

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField(
                "Buscar en el historial...",
                text: $searchText
            )
            .textFieldStyle(.plain)
            .focused($isSearchFocused)
            .accessibilityLabel("Buscar en el historial")
            .onKeyPress(.downArrow) {
                moveSelection(down: true)
                return .handled
            }
            .onKeyPress(.upArrow) {
                moveSelection(down: false)
                return .handled
            }
            .onSubmit {
                if let selected = currentSelectedRecord() {
                    copyRecord(selected)
                }
            }

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Limpiar búsqueda")
                .accessibilityLabel("Limpiar búsqueda")
            }

            if clipboardMonitor.isPaused {
                Label("Pausado", systemImage: "pause.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.28))
                    .overlay(
                        Capsule()
                            .stroke(Color.orange.opacity(0.75), lineWidth: 1)
                    )
                    .clipShape(Capsule())
                    .accessibilityLabel("Monitoreo del portapapeles pausado")
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Barra de filtros

    private var filterBar: some View {
        HStack(spacing: 6) {
            ForEach(HistoryFilter.allCases) { filter in
                let isActive = selectedFilter == filter
                Button {
                    selectedFilter = filter
                    selectedRecordId = filteredRecords.first?.id
                } label: {
                    Text(filter.rawValue)
                        .font(.caption.weight(isActive ? .semibold : .regular))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(
                                    isActive
                                        ? Color.accentColor.opacity(0.2)
                                        : Color.primary.opacity(0.05)
                                )
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    isActive ? Color.accentColor.opacity(0.7) : Color.clear,
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Lista con soporte de navegación

    private var historyList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(Array(filteredRecords.enumerated()), id: \.element.id) { index, record in
                        recordRow(record, index: index)
                            .id(record.id)
                    }
                }
                .padding(8)
            }
            .onChange(of: selectedRecordId) { _, newId in
                guard let newId else { return }
                if reduceMotion {
                    proxy.scrollTo(newId, anchor: .center)
                } else {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        proxy.scrollTo(newId, anchor: .center)
                    }
                }
            }
        }
    }

    // MARK: - Registro individual

    private func recordRow(
        _ record: ClipboardRecord,
        index: Int
    ) -> some View {
        let isSelected = record.id == selectedRecordId
        let isHovered = record.id == hoveredRecordId
        let isCopied = record.id == copiedFeedbackRecordId
        let highContrast = colorSchemeContrast == .increased

        return ZStack(alignment: .bottomTrailing) {
            Button {
                selectedRecordId = record.id
                copyRecord(record)
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    recordPreview(record)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 6) {
                            if record.isPinned {
                                Image(systemName: "pin.fill")
                                    .font(.caption)
                                    .foregroundStyle(Color.accentColor)
                                    .padding(.top, 2)
                                    .accessibilityHidden(true)
                            }

                            Text(recordTitle(record))
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                                .frame(
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )

                            if index < 9 {
                                Text("⌘\(index + 1)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.primary.opacity(0.06))
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    .accessibilityHidden(true)
                            }
                        }

                        HStack(spacing: 6) {
                            Text(recordMetadataText(record))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            if isCopied {
                                Text("Copiado")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.green)
                            }

                            Spacer(minLength: 56)
                        }
                    }
                }
                .padding(10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel(for: record))
            .accessibilityHint("Haz clic o presiona Enter para copiar y pegar")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
            .accessibilityFocused($accessibilityFocusedRecordId, equals: record.id)
            .accessibilityAction(named: record.isPinned ? "Desfijar" : "Fijar") {
                togglePin(record)
            }
            .accessibilityAction(named: "Vista previa completa") {
                previewRecord = record
            }
            .accessibilityAction(named: "Eliminar") {
                delete(record)
            }

            if isHovered || isSelected {
                HStack(spacing: 8) {
                    Button {
                        togglePin(record)
                    } label: {
                        Image(systemName: record.isPinned ? "pin.slash.fill" : "pin")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(record.isPinned ? Color.accentColor : .secondary)
                    .help(record.isPinned ? "Desfijar" : "Fijar")

                    Button {
                        previewRecord = record
                    } label: {
                        Image(systemName: "eye")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Vista previa completa")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.trailing, 10)
                .padding(.bottom, 8)
                .accessibilityHidden(true)
            }
        }
        .onHover { hovering in
            hoveredRecordId = hovering ? record.id : (hoveredRecordId == record.id ? nil : hoveredRecordId)
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    isSelected
                        ? Color.accentColor.opacity(highContrast ? 0.28 : 0.18)
                        : Color.primary.opacity(highContrast ? 0.08 : 0.04)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    isSelected
                        ? Color.accentColor.opacity(highContrast ? 0.95 : 0.65)
                        : (highContrast ? Color.primary.opacity(0.25) : Color.clear),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
        .contextMenu {
            Button {
                copyRecord(record)
            } label: {
                Label("Copiar y pegar", systemImage: "doc.on.doc")
            }

            Button {
                previewRecord = record
            } label: {
                Label("Vista previa completa", systemImage: "eye")
            }

            Button {
                togglePin(record)
            } label: {
                Label(
                    record.isPinned ? "Desfijar" : "Fijar",
                    systemImage: record.isPinned ? "pin.slash" : "pin"
                )
            }

            Divider()

            Button(role: .destructive) {
                delete(record)
            } label: {
                Label("Eliminar", systemImage: "trash")
            }
        }
    }

    // MARK: - Vista previa miniatura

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
                .accessibilityHidden(true)
        }
    }

    // MARK: - Navegación y sesión

    private func resetSessionState() {
        searchText = ""
        selectedFilter = .all
        previewRecord = nil
        copiedFeedbackRecordId = nil
        selectedRecordId = filteredRecords.first?.id

        Task { @MainActor in
            isSearchFocused = true
        }
    }

    private func closePanelOrPopover() {
        if let onCloseRequested {
            onCloseRequested()
        } else {
            dismiss()
        }
    }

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
            let firstId = filteredRecords.first?.id
            selectedRecordId = firstId
            accessibilityFocusedRecordId = firstId
            return
        }

        let targetIndex = down
            ? min(currentIndex + 1, filteredRecords.count - 1)
            : max(currentIndex - 1, 0)

        let targetId = filteredRecords[targetIndex].id
        selectedRecordId = targetId
        accessibilityFocusedRecordId = targetId
    }

    // MARK: - Datos del registro y accesibilidad

    private func recordTitle(
        _ record: ClipboardRecord
    ) -> String {
        if record.contentType == "image" {
            return "Imagen copiada"
        }

        let text = record.text ?? ""
        return text.isEmpty ? "Texto vacío" : text
    }

    private func recordMetadataText(
        _ record: ClipboardRecord
    ) -> String {
        let type = record.contentType == "image" ? "Imagen" : "Texto"
        let timestamp = record.createdAt.formatted(
            date: .abbreviated,
            time: .shortened
        )
        return "\(type) · \(timestamp)"
    }

    private func accessibilityLabel(for record: ClipboardRecord) -> String {
        let dateText = record.createdAt.formatted(date: .abbreviated, time: .shortened)
        let pinText = record.isPinned ? "Fijado. " : ""

        if record.contentType == "image" {
            return "\(pinText)Imagen copiada el \(dateText)"
        }

        let content = (record.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let snippet = content.isEmpty ? "Texto vacío" : String(content.prefix(160))
        return "\(pinText)Texto: \(snippet). Copiado el \(dateText)"
    }

    // MARK: - Copiar

    private func copyRecord(
        _ record: ClipboardRecord
    ) {
        if record.contentType == "image" {
            guard let data = record.imageData else {
                return
            }
            clipboardMonitor.copyImageToClipboard(data)
        } else {
            guard let text = record.text,
                  !text.isEmpty else {
                return
            }
            clipboardMonitor.copyToClipboard(text)
        }

        if let onRecordSelected {
            onRecordSelected()
        } else {
            copiedFeedbackRecordId = record.id
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                dismiss()
            }
        }
    }

    // MARK: - Vista vacía

    private var emptyView: some View {
        ContentUnavailableView {
            Label(
                emptyTitle,
                systemImage: "clipboard"
            )
        } description: {
            Text(emptyDescription)
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }

    private var emptyTitle: String {
        if !searchText.isEmpty {
            return "Sin resultados"
        }
        switch selectedFilter {
        case .all:
            return "Historial vacío"
        case .text:
            return "Sin textos guardados"
        case .images:
            return "Sin imágenes guardadas"
        case .pinned:
            return "Sin elementos fijados"
        }
    }

    private var emptyDescription: String {
        if !searchText.isEmpty {
            return "No encontramos elementos que coincidan con tu búsqueda."
        }
        switch selectedFilter {
        case .all:
            return "Copia texto o una imagen para comenzar."
        case .text:
            return "Los textos que copies aparecerán aquí."
        case .images:
            return "Las imágenes y capturas que copies aparecerán aquí."
        case .pinned:
            return "Fija elementos importantes para encontrarlos rápido aquí."
        }
    }

    // MARK: - Pie de la ventana

    private var footer: some View {
        HStack(spacing: 10) {
            Text(footerCountText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityLabel(footerCountText)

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
                isConfirmingClearAll = true
            }
            .disabled(!hasUnpinnedRecords)
            .help("Borrar el historial no fijado")

            Button {
                if onCloseRequested == nil {
                    dismiss()
                }
                onOpenSettings?()
            } label: {
                Image(systemName: "gearshape")
            }
            .help("Ajustes")
            .accessibilityLabel("Abrir ajustes")

            Button("Salir") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(10)
    }

    private var footerCountText: String {
        if filteredRecords.count == records.count {
            return "\(records.count) registros"
        }
        return "\(filteredRecords.count) de \(records.count) registros"
    }

    // MARK: - Acciones sobre registros

    private func togglePin(_ record: ClipboardRecord) {
        record.isPinned.toggle()
        do {
            try modelContext.save()
        } catch {
            print("Error al actualizar el estado fijado: \(error)")
        }
    }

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

    private func deleteAllUnpinned() {
        for record in records where !record.isPinned {
            modelContext.delete(record)
        }

        do {
            try modelContext.save()
        } catch {
            print("Error al limpiar el historial: \(error)")
        }
    }
}
