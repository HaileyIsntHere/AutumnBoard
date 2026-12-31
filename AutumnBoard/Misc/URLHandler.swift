//
//  URLHandler.swift
//  AutumnBoard
//
//  Created by Hailey on 27.12.2026.
//

import Foundation


class URLHandler {
    static func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "autumnboard" else { return }
        guard let hash = UserDefaults.standard.string(forKey: "Hash") else { return }
        guard url.path.contains(hash) else {
            Alert.showError(title: "Invalid URL", message: "URL call came from an external app")
            return
        }
        
        guard let bundleID = url.host() else {
            print("No bundle ID passed to URL scheme")
            return
        }
        
        print(bundleID)
        
        let appDidOpen = openApp(bundleID)
        
        if appDidOpen {
            // horrible band aid fix bc url schemes were hanging it :3
            exit(0)
        } else {
            Alert.showError(title: "Failed to open URL", message: "Failed to open app via URL scheme")
        }
    }
    
    // credit: Stossy11
    static func openApp(_ bundle: String) -> Bool {
        if let cls = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type {
            if let workspace = cls.perform(NSSelectorFromString("defaultWorkspace"))?.takeUnretainedValue() as? NSObject {
                let selector = NSSelectorFromString("openApplicationWithBundleID:")
                if workspace.responds(to: selector) {
                    return (workspace.perform(selector, with: bundle)) != nil
                }
            }
        }
        return false
    }
    
}
