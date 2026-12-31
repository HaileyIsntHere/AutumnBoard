//
//  MainTabView.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import SwiftUI

struct MainTabView: View {
    @State private var currentTab: String = "Home"
    @State private var pairingStatus: Bool = false
    
    var body: some View {
        TabView(selection: $currentTab) {
             HomeView(currentTab: $currentTab)
                 .tag("Home")
                 .tabItem {
                     Label("Home", systemImage: "house")
                 }

             ThemesView(tabPath: $currentTab)
                 .tag("Themes")
                 .tabItem {
                     Label("Themes", systemImage: "paintbrush.fill")
                 }

             SettingsView()
                 .tag("Settings")
                 .tabItem {
                     Label("Settings", systemImage: "gearshape.fill")
                 }
         }
        .alert("Pairing File", isPresented: $pairingStatus) {
            Button("Select File") {
                
            }
        } message: {
            Text("Import your pairing file from iloader or idevice_pair to use AutumnBoard.")
        }
        .onAppear(perform: PairingFile.checkPairing)
        .onOpenURL { url in
            URLHandler.handleURL(url)
        }
    }
}

#Preview {
    MainTabView()
}
