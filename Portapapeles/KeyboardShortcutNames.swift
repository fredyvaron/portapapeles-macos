//
//  KeyboardShortcutNames.swift
//  Portapapeles
//
//  Created by FredyVaron on 20/09/26.
//

import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let openHistory = Self(
        "openHistory",
        default: .init(
            .v,
            modifiers: [.command, .shift]
        )
    )
}
