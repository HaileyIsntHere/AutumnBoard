//
//  ExtractDeb.swift
//  AutumnBoard
//
//  Created by Hailey on 28.12.2026.
//

import Combine
import Foundation
import NVHTarGzip_Swift
import SWCompression
import SwiftUI

enum SelectType {
    case none
    case dir
    case deb
}

class ExtractDeb {
    static var shared = ExtractDeb()
    
    func importDeb(_ url: URL) async {
        
        
        let fileManager = FileManager.default
        let tgz = NVHTarGzip.shared
        
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        await MainActor.run {
            Alert.shared.showLoadingAlert()
        }
        
        guard fileManager.displayName(atPath: url.path).contains(".deb") else {
            await MainActor.run {
                Alert.shared.showError(title: "Invalid File", message: "File is not a DEB package.")
            }
            return
        }
        
            var dataTar = Data()
            
            do {
                let getDataTar = try extractDataTar(from: url)
                dataTar = getDataTar.data
            } catch {
                print(error.localizedDescription)
                await MainActor.run {
                    Alert.shared.showError(title: "Invalid DEB", message: "File is not a valid DEB package.")
                }
                return
            }
        
        await MainActor.run {
            Alert.shared.showLoadingAlert()
        }
            
            var decompressedData = Data()
            
            do {
                decompressedData = try XZArchive.unarchive(archive: dataTar)
            } catch {
                print("An error occured decompressing data.tar.xz")
                await MainActor.run {
                    Alert.shared.showError(title: "Failed to decompress", message: "Failed to decompress the DEB file.")
                }
                return
            }

        let tempPath = URL.temporaryDirectory.appending(path: "unexpanded-deb")
        let dataPath = URL.temporaryDirectory.appending(path: "data-temp")

            do {
        try decompressedData.write(to: tempPath)
            } catch {
                print("Failed to write decompressed data from data.tar.xz")
                return
            }
            
            do {
        try tgz.unTarFile(atPath: tempPath.path, toPath: dataPath.path)
            } catch {
                print("Failed to unexpand data.tar")
                await MainActor.run {
                    Alert.shared.showError(title: "Invalid DEB", message: "File is not a valid DEB package.")
                }
                return
            }
            
            do {
        try fileManager.removeItem(at: tempPath)
            } catch {
                print("Failed to remove expanded deb temp files")
                return
        }

            do {
                let themesInFile = try fileManager.contentsOfDirectory(at: dataPath.appending(path: "/var/jb/Library/Themes"), includingPropertiesForKeys: [.nameKey])
                let themeNames = themesInFile.map(\.lastPathComponent)
                guard !themeNames.isEmpty else {
                    await MainActor.run {
                        Alert.shared.hideLoadingAlert()
                    }
                    return
                }

                let name: String

                if themesInFile.count == 1 {
                    name = themeNames[0]
                } else {
                    guard let selectedTheme = await Alert.shared.chooseTheme(themeNames: themeNames) else { return }
                    name = selectedTheme
                    await MainActor.run { Alert.shared.showLoadingAlert() }
                }
                
        let themePath = dataPath.appending(path: "var/jb/Library/Themes/\(name)/IconBundles")
        let contents = try fileManager.contentsOfDirectory(at: themePath, includingPropertiesForKeys: [.contentTypeKey, .nameKey])
        let icons = contents.map(\.lastPathComponent)
        let uuid: UUID = UUID()
        let newPath = URL.documentsDirectory.appending(path: "themes/".appending(uuid.uuidString))
        try fileManager.createDirectory(at: newPath, withIntermediateDirectories: true)

        for itemURL in contents {
            try fileManager.copyItem(at: itemURL, to: newPath.appending(path: itemURL.lastPathComponent))
        }

        try fileManager.removeItem(at: dataPath)
                
                
                let theme = Theme(id: uuid, name: name, icons: icons)
                await MainActor.run {
                    Themes.shared.themes.append(theme)
                    Alert.shared.hideLoadingAlert()
                }
                
            } catch {
                print("Failed to copy theme from extracted DEB: \(error.localizedDescription)")
                await MainActor.run {
                    Alert.shared.showError(title: "Invalid DEB", message: "No themes were found in the DEB file.")
                }
            }
    }

    // credit: Stossy11
        func extractDataTar(from debURL: URL) throws -> (filename: String, data: Data) {
        let debData = try Data(contentsOf: debURL)
        let magic = "!<arch>\n".data(using: .ascii)!

        guard debData.starts(with: magic) else {
            throw NSError(domain: "DebExtractor", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid .deb/ar header"])
        }

        var offset = magic.count

        while offset + 60 <= debData.count {
                // each 'ar' file header is exactly 60 bytes
            let headerData = debData.subdata(in: offset..<(offset + 60))
                
                // bytes 0..<16: Filename (padded with spaces, sometimes trailing '/')
            let rawName = String(data: headerData.subdata(in: 0..<16), encoding: .ascii)?
                .trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: "/", with: "") ?? ""
                
                // bytes 48..<58: File size in ASCII decimal
            let sizeString = String(data: headerData.subdata(in: 48..<58), encoding: .ascii)?
                .trimmingCharacters(in: .whitespaces) ?? "0"

            guard let fileSize = Int(sizeString) else { break }

            let payloadStart = offset + 60
            let payloadEnd = payloadStart + fileSize
            guard payloadEnd <= debData.count else { break }

            if rawName.hasPrefix("data.tar") {
                let payload = debData.subdata(in: payloadStart..<payloadEnd)
                return (rawName, payload)
            }

                // advanced to next header (ar entries are 2-byte aligned)
            offset = payloadEnd + (fileSize % 2)
        }

        throw NSError(domain: "DebExtractor", code: 3, userInfo: [NSLocalizedDescriptionKey: "data.tar not found"])
    }
}
