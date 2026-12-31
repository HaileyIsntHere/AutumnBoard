//
//  ThemesView.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import Foundation
import SwiftUI
internal import UniformTypeIdentifiers

struct ThemesView: View {
    @State private var pickerPresented: Bool = false
    @State private var selectType: SelectType = .none
    @State private var alertShowing: Bool = false
    @State private var alertMessage: String = ""
    @State private var idToDelete: UUID? = nil
    @State private var navPath = NavigationPath()
    @Binding var tabPath: String
    
    enum SelectType {
        case deb
        case dir
        case none
    }
    
    var body: some View {
        NavigationStack(path: $navPath) {
            VStack(spacing: 20) {
                Image(systemName: "paintbrush.fill")
                    .resizable()
                    .frame(width: 50, height: 50)
                
                Text("Themes")
                    .font(.title)
                    .fontWeight(.bold)
                
                List {
                    ForEach(themes.themes) { theme in
                        NavigationLink(theme.name) {
                            List {
                                Section {
                                    Text(theme.name)
                                    
                                    Text("^[\(theme.icons.count) icons](inflect: true)")
                                }
                                
                                Section {
                                    Button("Install Theme") {
                                        do {
                                            try themes.installTheme(name: theme.name, theme: theme)
                                        } catch {
                                            Alert.showError(title: "Error", message: error.localizedDescription)
                                        }
                                    }
                                    
                                }
                                
                                Section {
                                    Button("Delete Theme", role: .destructive) {
                                        alertMessage = theme.name
                                        idToDelete = theme.id
                                        alertShowing = true
                                    }
                                }
                            }
                            .navigationTitle(theme.name)
                            .alert("Are you sure?", isPresented: $alertShowing) {
                                Button("Delete", role: .destructive) {
                                    tabPath = "Home"
                                    themes.deleteTheme(idToDelete!)
                                    navPath = NavigationPath()
                                }
                            } message: {
                                Text("Do you really want to delete \(alertMessage)? This is irreversible!")
                            }
                        }
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Add Theme", systemImage: "plus") {
                        Button("Import from Folder", systemImage: "folder") {
                            selectType = .dir
                            pickerPresented = true
                        }
                        
                        Button("Import from DEB", systemImage: "archivebox") {
                            selectType = .deb
                            pickerPresented = true
                        }
                    }
                }
            }
            .fileImporter(isPresented: $pickerPresented, allowedContentTypes: selectType == .dir ? [.folder] : [.data], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        switch selectType {
                        case .dir:
                            Task {
                                await themes.importTheme(url)
                            }
                        case .deb:
                            alertUi.showLoadingAlert()
                            
                            Task {
                                await extractDeb.importDeb(url)
                            }
                        default:
                            return
                        }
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
    
    

