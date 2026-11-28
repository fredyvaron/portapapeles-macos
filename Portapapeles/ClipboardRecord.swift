//
//  ClipboardRecord.swift
//  Portapapeles
//
//  Created by FredyVaron on 20/09/26.
//

import Foundation
import SwiftData

@Model
final class ClipboardRecord {
    var id: UUID
    var contentType: String
    var text: String?

    @Attribute(.externalStorage)
    var imageData: Data?

    var createdAt: Date
    var isPinned: Bool = false

    init(
        id: UUID = UUID(),
        contentType: String,
        text: String? = nil,
        imageData: Data? = nil,
        createdAt: Date = Date(),
        isPinned: Bool = false
    ) {
        self.id = id
        self.contentType = contentType
        self.text = text
        self.imageData = imageData
        self.createdAt = createdAt
        self.isPinned = isPinned
    }
}
