//
//  AutumnBoardApp.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import SwiftUI

@main
struct AutumnBoardApp: App {
    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
    }
    
    init() {
        DeviceManager.shared.lbStartHB()
    }
}
