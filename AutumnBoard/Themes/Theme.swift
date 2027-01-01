//
//  Theme.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import Foundation

struct Theme: Identifiable, Codable, Equatable, Hashable {
    var id = UUID()
    let name: String
    let icons: [String]
}
