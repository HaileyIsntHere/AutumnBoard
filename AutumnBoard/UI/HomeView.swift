//
//  HomeView.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import SwiftUI

struct HomeView: View {
    @Binding var currentTab: String
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "house.fill")
                    .resizable()
                    .frame(maxWidth: 50, maxHeight: 50)
                
                Text("AutumnBoard")
                    .font(.title)
                    .fontWeight(.bold)
                
                List {
                    Section {
                        VStack(alignment: .leading) {
                            Text("Current Theme:")
                                .font(.caption)
                            
                            Text(themes.themes.count != 0 ? themes.themes[themes.currentTheme].name : "No Theme")
                                .font(.headline)
                        }
                    }
                    
                    Section {
                        
                        Button("Add Newly Installed Apps") {
                            do {
                                try ThemeBuilder.updateTheme()
                            } catch {
                                Alert.shared.showError(title: "Error", message: error.localizedDescription)
                            }
                        }
                        
                        Button("Rebuild Current Theme") {
                            do {
                                try themes.installTheme(name: themes.themes[themes.currentTheme].name, theme: themes.themes[themes.currentTheme])
                            } catch {
                                Alert.shared.showError(title: "Error", message: error.localizedDescription)
                            }
                        }
                        
                    }
                    
                    Section {
                        Button("Manage Themes") {
                            currentTab = "Themes"
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    @Previewable @State var currentTab = "Home"
    HomeView(currentTab: $currentTab)
}
