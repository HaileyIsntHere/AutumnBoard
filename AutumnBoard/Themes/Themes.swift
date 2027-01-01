//
//  Themes.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import Foundation
import SwiftUI

@Observable
class Themes {
    static var shared = Themes()
    
    let decoder = JSONDecoder()
    let encoder = JSONEncoder()
    let storeURL = URL.documentsDirectory.appending(path: "themes.json")
    
    var themes: [Theme] {
        didSet {
            do {
                if let data = try? encoder.encode(themes) {
                    try data.write(to: storeURL)
                }
            } catch {
                print("An error occured saving the theme data")
            }
        }
    }
    
    var currentTheme: Int {
        didSet {
            UserDefaults.standard.set(currentTheme, forKey: "Current")
        }
    }
    
    func deleteTheme(_ themeID: UUID) {
        for theme in self.themes {
            if theme.id == themeID {
                let themePlace = self.themes.firstIndex(of: theme)
                self.themes.remove(at: themePlace!)
                
                let fileManager = FileManager.default
                let themesPath = URL.documentsDirectory.appending(path: "themes/\(theme.name)")
                
                do {
                    try fileManager.removeItem(at: themesPath)
                } catch {
                    print("Failed to delete theme files")
                }
            }
        }
    }
    
    func importTheme(_ url: URL) async {
        let fileManager = FileManager.default
        let uuid = UUID()
        
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
            do {
                var name: String
                if fileManager.fileExists(atPath: URL.documentsDirectory.appending(path: "themes\(url.path)").path) {
                    name = fileManager.displayName(atPath: url.path).appending(" \(Int.random(in: 1...100))")
                } else {
                    name = fileManager.displayName(atPath: url.path)
                }
                
                let contents = try fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: [.contentTypeKey, .nameKey])
                let icons = contents.map(\.lastPathComponent)
                let saveURL = URL.documentsDirectory.appending(path: "themes/\(uuid.uuidString)")
                let themesURL = saveURL.deletingLastPathComponent()
                
                try fileManager.createDirectory(at: themesURL, withIntermediateDirectories: true)
                try fileManager.createDirectory(at: saveURL, withIntermediateDirectories: false)
                for itemURL in contents {
                    if fileManager.displayName(atPath: itemURL.path).contains(".png") {
                        try fileManager.copyItem(at: itemURL, to: saveURL.appending(path: itemURL.lastPathComponent))
                    }
                }
                
                let theme = Theme(id: uuid, name: name, icons: icons)
                self.themes.append(theme)
            } catch {
                print("Failed to import theme from directory: \(error.localizedDescription)")
            }
        }
    
    func installTheme(name: String, theme: Theme) throws {
        let index = self.themes.firstIndex(of: theme)!
        currentTheme = index
        
        do {
            try ThemeBuilder.installTheme(name: name, theme: theme)
        } catch {
            throw NSError(domain: "ThemeInstall", code: 0, userInfo: [NSLocalizedDescriptionKey: error.localizedDescription])
        }
    }
    
    init() {
        if let current = UserDefaults.standard.object(forKey: "Current") {
            self.currentTheme = current as! Int
        } else {
            self.currentTheme = 0
        }
        
        
        do {
            let data = try Data(contentsOf: storeURL)
                if let decodedData = try? decoder.decode([Theme].self, from: data) {
                    self.themes = decodedData
                    return
                } else {
                    self.themes = []
                    return
                }
        } catch {
            print("An error occured reading themes.json")
        }
        
        self.themes = []
    }
}
