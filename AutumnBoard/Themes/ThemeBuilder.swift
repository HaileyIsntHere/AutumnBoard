//
//  ThemeBuilder.swift
//  AutumnBoard
//
//  Created by Hailey on 29.12.2026.
//

import Foundation
import SafariServices
import UIKit

extension String {
    func base64() -> String {
        return Data(self.utf8).base64EncodedString()
    }
}

struct Content: Codable {
    enum CodingKeys: String, CodingKey {
        case payloadDescription = "PayloadDescription"
        case payloadIdentifier = "PayloadIdentifier"
        case payloadType = "PayloadType"
        case payloadUUID = "PayloadUUID"
        case payloadVersion = "PayloadVersion"
        case fullScreen = "FullScreen"
        case ignoreManifestScope = "IgnoreManifestScope"
        case isRemovable = "IsRemovable"
        case label = "Label"
        case precomposed = "Precomposed"
        case url = "URL"
        case icon = "Icon"
    }
    var fullScreen: Bool = true
    var icon: Data
    var ignoreManifestScope: Bool = false
    var isRemovable: Bool = true
    var label: String
    var precomposed: Bool = false
    var url: String
    var payloadDescription: String = "AutumnBoard Theme App Payload"
    var payloadIdentifier: String
    var payloadType: String = "com.apple.webClip.managed"
    var payloadUUID = UUID()
    var payloadVersion: Int = 1
}

struct ThemeProfile: Codable {
    enum CodingKeys: String, CodingKey {
        case payloadContent = "PayloadContent"
        case payloadDescription = "PayloadDescription"
        case payloadDisplayName = "PayloadDisplayName"
        case payloadIdentifier = "PayloadIdentifier"
        case payloadType = "PayloadType"
        case payloadRemovalDisallowed = "PayloadRemovalDisallowed"
        case payloadUUID = "PayloadUUID"
        case payloadVersion = "PayloadVersion"
    }
    var payloadContent: [Content]
    var payloadDescription: String = "AutumnBoard Theme Profile"
    var payloadDisplayName: String
    var payloadIdentifier: String
    var payloadType: String = "Configuration"
    var payloadRemovalDisallowed: Bool = false
    var payloadUUID = UUID()
    var payloadVersion: Int = 1
}

class ThemeBuilder {
    static let listStorePath = URL.libraryDirectory.appending(path: "themedapps.json")
    
    static func buildTheme(name: String, installedApps: [ThemeApp], theme: Theme, previouslyThemedApps: [String] = []) throws {
        let plistEncoder = PropertyListEncoder()
        let jsonEncoder = JSONEncoder()
        plistEncoder.outputFormat = .xml
        let profileUUID = UUID().uuidString
        var themeProfile = ThemeProfile(payloadContent: [], payloadDisplayName: "Theme - \(theme.name) - \(profileUUID.components(separatedBy: "-").first!)", payloadIdentifier: "com.autumnboard.\(UUID().uuidString)")
        let themePath = URL.documentsDirectory.appending(path: "themes/\(theme.id.uuidString)")
        let hash: String
        let lcMode = UserDefaults.standard.bool(forKey: "LCMode")
        var themedApps = previouslyThemedApps
        Themes.shared.currentTheme = Themes.shared.themes.firstIndex(of: theme)!
        var exceptions: [String] {
            if let data = UserDefaults.standard.data(forKey: "Exceptions") {
                do {
                    return try JSONDecoder().decode([String].self, from: data)
                } catch {
                    print("Failed to decode exceptions")
                    return []
                }
            } else {
                return []
            }
        }
        let hardExceptions: [String] = ["com.apple.mobilesafari", "com.apple.camera", "com.apple.Maps", "com.apple.VoiceMemos", "com.apple.tips", "com.apple.Preferences", "ch.protonmail.protonmail", "com.apple.Bridge"]
        
        if let coolVar = UserDefaults.standard.string(forKey: "Hash") {
            hash = coolVar
        } else {
            hash = createHash()
        }
        
        for app in installedApps {
            if let index = theme.icons.firstIndex(where: {$0.contains(app.bundle)}) {
                let iconPath = themePath.appending(path: "/\(theme.icons[index])")
                let iconData: Data
                let url: String
                
                if let urlScheme = app.urlScheme, !(hardExceptions.contains(app.bundle)), !(exceptions.contains(app.bundle)) {
                    url = urlScheme.appending("://")
                } else {
                    if lcMode {
                        let tempUrl = "autumnboard://open-app?bundle=\(app.bundle)&hash=\(hash)"
                        url = "livecontainer://open-web-page?url=\(tempUrl.base64())"
                    } else {
                        url = "autumnboard://open-app?bundle=\(app.bundle)&hash=\(hash)"
                    }
                }
                
                do {
                    iconData = try Data(contentsOf: iconPath)
                } catch {
                    continue
                }
                
                let content = Content(icon: iconData, label: app.name, url: url, payloadIdentifier: app.bundle)
                
                themeProfile.payloadContent.append(content)
                themedApps.append(app.bundle)
            }
        }
        
        var profilePlist = Data()
        
        do {
            profilePlist = try plistEncoder.encode(themeProfile)
        } catch {
            throw NSError(domain: "ThemeBuilder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to build theme plist"])
        }
        
        do {
            let encoded = try jsonEncoder.encode(themedApps)
            try encoded.write(to: listStorePath)
        } catch {
            throw NSError(domain: "ThemeBuilder", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to commit list of themed apps"])
        }
        
        do {
            try installProfile(profilePlist)
        } catch {
            throw NSError(domain: "ProfileInstall", code: 1, userInfo: [NSLocalizedDescriptionKey: error.localizedDescription])
        }
    }
    
    static func createHash() -> String {
        let letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        let hash = String((0..<15).map{ _ in letters.randomElement()! })
        UserDefaults.standard.set(hash, forKey: "Hash")
        return hash
    }
    
    static func installTheme(name: String, theme: Theme) throws {
        if DeviceManager.shared.heartbeatReady {
            var apps: [ThemeApp] = []
            
            do {
                apps = try DeviceManager.shared.listApps(gettaskallow: false)
            } catch {
                throw NSError(domain: "ThemeBuilder", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to get list of installed apps from idevice: \(error.localizedDescription)"])
            }
            
            do {
                try buildTheme(name: name, installedApps: apps, theme: theme)
            } catch {
                throw NSError(domain: "ThemeBuilder", code: 0, userInfo: [NSLocalizedDescriptionKey: error.localizedDescription])
            }
        } else {
            throw NSError(domain: "ThemeBuilder", code: 5, userInfo: [NSLocalizedDescriptionKey: "Heartbeat not ready, make sure the loopback VPN is connected and you are on Wi-Fi."])
        }
    }
    
    static func updateTheme() throws {
        let decoder = JSONDecoder()
        
        if DeviceManager.shared.heartbeatReady {
            var apps: [ThemeApp] = []
            
            do {
                apps = try DeviceManager.shared.listApps(gettaskallow: false)
            } catch {
                throw NSError(domain: "ThemeBuilder", code: 4, userInfo: [NSLocalizedDescriptionKey: "Could not get app list : \(error.localizedDescription)"])
            }
            
            var decoded: [String]
            do {
                let data = try Data(contentsOf: listStorePath)
                decoded = try decoder.decode([String].self, from: data)
            } catch {
                throw NSError(domain: "ThemeBuilder", code: 7, userInfo: [NSLocalizedDescriptionKey: "Failed to get list of themed apps"])
            }
            
            var appsToInclude: [ThemeApp] = []
            
            for app in apps {
                if decoded.contains(app.bundle) {
                    continue
                } else {
                    appsToInclude.append(ThemeApp(name: app.name, bundle: app.bundle, urlScheme: app.urlScheme))
                }
            }
            
            if !appsToInclude.isEmpty {
                do {
                    try buildTheme(name: Themes.shared.themes[Themes.shared.currentTheme].name, installedApps: appsToInclude, theme: Themes.shared.themes[Themes.shared.currentTheme], previouslyThemedApps: decoded)
                } catch {
                    throw NSError(domain: "ThemeBuilder", code: 0, userInfo: [NSLocalizedDescriptionKey: error.localizedDescription])
                }
            } else {
                throw NSError(domain: "ThemeBuilder", code: 7, userInfo: [NSLocalizedDescriptionKey: "No new apps to add to theme"])
            }
        } else {
            throw NSError(domain: "ThemeBuilder", code: 5, userInfo: [NSLocalizedDescriptionKey: "Heartbeat not ready, make sure the loopback VPN is connected and you are on Wi-Fi."])
        }
    }
    
    static func installProfile(_ profile: Data) throws {
        guard let vc = UIApplication.shared.rootWindow() else {
            throw NSError(domain: "ProfileInstall", code: 2, userInfo: [NSLocalizedDescriptionKey: "No UIViewController found"])
        }
        
        guard let url = URL(string: "data:application/x-apple-aspen-config;base64,\(profile.base64EncodedString())") else {
            throw NSError(domain: "ProfileInstall", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode plist as URL"])
        }
        
        let safariView = SFSafariViewController(url: url)
        vc.present(safariView, animated: true)
    }
}
