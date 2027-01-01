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
    @State private var navPath: [Theme] = []
    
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
                    ForEach(Themes.shared.themes) { theme in
                        NavigationLink(theme.name, value: theme)
                    }
                }
            }
            .navigationDestination(for: Theme.self) { theme in
                    List {
                        Section {
                            Text(theme.name)
                            
                            Text("^[\(theme.icons.count) icons](inflect: true)")
                        }
                        
                        Section {
                            Button("Install Theme") {
                                do {
                                    try Themes.shared.installTheme(name: theme.name, theme: theme)
                                } catch {
                                    Alert.shared.showError(title: "Error", message: error.localizedDescription)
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
                }

                .fileImporter(isPresented: $pickerPresented, allowedContentTypes: selectType == .dir ? [.folder] : [.data], allowsMultipleSelection: false) { result in
                    switch result {
                    case .success(let urls):
                        if let url = urls.first {
                            switch selectType {
                            case .dir:
                                Task {
                                    await Themes.shared.importTheme(url)
                                }
                            case .deb:
                                Task {
                                    await ExtractDeb.shared.importDeb(url)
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
            }
        .alert("Are you sure?", isPresented: $alertShowing) {
            Button("Delete", role: .destructive) {
                Themes.shared.deleteTheme(idToDelete!)
                navPath.removeAll()
            }
        } message: {
            Text("Do you really want to delete \(alertMessage)? This is irreversible!")
        }
                }
            }

    

    

