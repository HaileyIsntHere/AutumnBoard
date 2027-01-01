//
//  ThemeApp.swift
//  AutumnBoard
//
//  Created by Hailey on 29.12.2026.
//

import Foundation

struct ThemeApp: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let bundle: String
    let urlScheme: String?
}
