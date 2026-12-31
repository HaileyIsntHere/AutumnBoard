//
//  SettingsView.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import SwiftUI
internal import UniformTypeIdentifiers

struct SettingsView: View {
    @AppStorage("LCMode") private var lcMode: Bool = false
    @State private var pickerShown: Bool = false
    @State private var deletePresented: Bool = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "gearshape.fill")
                    .resizable()
                    .frame(width: 50, height: 50)
                
                Text("Settings")
                    .font(.title)
                    .fontWeight(.bold)
                
                List {
                    Section {
                        Link("Star on GitHub", destination: URL(string: "https://github.com/pngn7105/AutumnBoard")!)
                    }
                    
                    Section("Pairing") {
                        Button("Import Pairing File") {
                            pickerShown = true
                        }
                    }
                    
                    Section("Profile Options") {
                        Toggle(isOn: $lcMode) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("LiveContainer Mode")
                                    .font(.body)
                                
                                Text("Enabling this makes generated theme profiles compatible with the app running in LiveContainer. Rebuild the theme for this to take effect after changing it.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    
                    Section("About") {
                        Text("Release 0.1 (Build 1)")
                    }
                }
            }
            .fileImporter(isPresented: $pickerShown, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        PairingFile.importPairing(url)
                    }
                case .failure(let error):
                    if (error as? CocoaError)?.code != .userCancelled {
                        print("Failed to select a theme: \(error)")
                    }
                }
            }
        }
    }
}

#Preview {
    SettingsView()
}
