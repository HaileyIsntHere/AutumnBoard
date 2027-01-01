//
//  ExceptionView.swift
//  AutumnBoard
//
//  Created by Hailey on 01.01.2027.
//

import SwiftUI

struct ExceptionView: View {
    @State private var exceptions: [String] {
        didSet {
            let encoder = JSONEncoder()
            do {
                let data = try encoder.encode(exceptions)
                UserDefaults.standard.set(data, forKey: "Exceptions")
            } catch {
                print("Failed to save exceptions")
            }
        }
    }
    
    var apps: [ThemeApp]
    @State private var searchText: String = ""
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            Text("Adding an app as an exception will fix if the app has it's own URL scheme and doesn't open correctly using it. Apps that are added as an exception will always use an AutumnBoard URL scheme.")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            List {
                ForEach(searchResults, id: \.self) { app in
                    Button(app.name) {
                        if exceptions.contains(app.bundle) {
                            exceptions.removeAll(where: {$0 == app.bundle})
                            Alert.shared.showError(title: "Exception Removed", message: "\(app.name) will no longer use AutumnBoard URL schemes.")
                        } else {
                            exceptions.append(app.bundle)
                            Alert.shared.showError(title: "Exception Added", message: "\(app.name) will always use AutumnBoard URL schemes.")
                        }
                    }
                    .padding(10)
                }
                .searchable(text: $searchText)
            }
            .navigationTitle("Exceptions")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    var searchResults: [ThemeApp] {
        if searchText.isEmpty {
            return apps
        } else {
            return apps.filter { $0.name.lowercased().contains(searchText.lowercased()) }
        }
    }
    
    init() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: "Exceptions") {
            do {
                let decoded = try decoder.decode([String].self, from: data)
                self.exceptions = decoded
            } catch {
                self.exceptions = []
            }
        } else {
            self.exceptions = []
        }
        
        if DeviceManager.shared.heartbeatReady {
            do {
                let appInfo = try DeviceManager.shared.listApps(gettaskallow: false)
                self.apps = appInfo
                
            } catch {
                Alert.shared.showError(title: "Error", message: error.localizedDescription)
                self.apps = []
                dismiss()
            }
        } else {
            Alert.shared.showError(title: "Heartbeat not Ready", message: "Make sure the loopback VPN and Wi-Fi are enabled.")
            self.apps = []
            dismiss()
        }
    }
}
