//
//  PairingFile.swift
//  AutumnBoard
//
//  Created by Hailey on 28.12.2026.
//

import Foundation

extension URL {
    static var pairingFileURL: URL {
        .documentsDirectory.appending(path: "pairing_file.plist")
    }
}

enum PairingError: Error {
    case noFile
}

class PairingFile {
    private static let fileManager = FileManager.default
    
    static var pairingExists: Bool {
        fileManager.fileExists(atPath: URL.pairingFileURL.path)
    }
    
    static func checkPairing() {
        if self.pairingExists {
            return
        } else {
            Alert.shared.showError(title: "No Pairing File", message: "Pairing file not found. Import your pairing file from iloader or idevice_pair in Settings.")
        }
    }
    
    static func importPairing(_ url: URL) {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        do {
            try fileManager.copyItem(at: url, to: .pairingFileURL)
        } catch {
            Alert.shared.showError(title: "Import Failed", message: "Failed to copy Pairing File: \(NSLocalizedDescriptionKey)")
        }
    }
}
