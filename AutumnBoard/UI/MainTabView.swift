//
//  MainTabView.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import SwiftUI
internal import UniformTypeIdentifiers

struct MainTabView: View {
    @State private var currentTab: String = "Home"
    @State private var needsPairing: Bool = false
    @State private var pickerPresented: Bool = false
    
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
        .alert("Pairing File", isPresented: $needsPairing) {
            Button("Import") {
                pickerPresented.toggle()
            }
        } message: {
            Text("Import your pairing file from iloader or idevice_pair to use AutumnBoard.")
        }
        .onAppear {
            if !PairingFile.pairingExists {
                needsPairing = true
            } else {
                return
            }
        }
        .onOpenURL { url in
            URLHandler.handleURL(url)
        }
        .fileImporter(isPresented: $pickerPresented, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
            let fileManager = FileManager.default
            
            switch result {
            case .success(let files):
                if let url = files.first {
                    if fileManager.displayName(atPath: url.path).contains(".plist") || fileManager.displayName(atPath: url.path).contains(".mobiledevicepairing") {
                        PairingFile.importPairing(url)
                    } else {
                        print("Pairing file was not .plist or .mobiledevice pairing")
                        Alert.shared.showError(title: "Failed to Import", message: "Invalid pairing file format.")
                        return
                    }
                } else {
                    print("Imported file does not exist")
                    Alert.shared.showError(title: "Failed to Import", message: "Imported file does not exist")
                    return
                }
            case .failure(let error):
                print(error)
                return
            }
        }
    }
}
