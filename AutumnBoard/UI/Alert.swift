//
//  Alert.swift
//  AutumnBoard
//
//  Created by Hailey on 28.12.2026.
//

import Foundation
import UIKit
internal import UniformTypeIdentifiers

extension UIApplication {
    func rootWindow() -> UIViewController? {
        // get view controller without using deprecated methods
        let scenes = UIApplication.shared.connectedScenes
        let windowScene = scenes.first as? UIWindowScene
        let window = windowScene?.windows.first
        return window?.rootViewController
    }
}

class Alert {
    static var shared = Alert()
    
    var alert = UIAlertController(title: "", message: "", preferredStyle: .alert)
    
     func showLoadingAlert() {
         alert.title = "Please wait..."
         alert.message = "Extracting DEB package. This may take up to 20 seconds."
         
         guard let vc = UIApplication.shared.rootWindow() else { return }
        
        vc.present(alert, animated: false)
    }
    
    func hideLoadingAlert() {
        alert.dismiss(animated: false)
    }
    
    @MainActor
    func chooseTheme(themeNames: [String]) async -> String? {
        await withCheckedContinuation { continuation in
            guard let vc = UIApplication.shared.rootWindow() else {
                continuation.resume(returning: nil)
                return
            }

            alert.title = "Choose a theme"
            alert.message = "This package contains multiple themes. Choose one to install:"
            let chooseAlert = UIAlertController(title: alert.title, message: alert.message, preferredStyle: .alert)

            for theme in themeNames {
                let uiAction = UIAlertAction(title: theme, style: .default) { _ in
                    continuation.resume(returning: theme)
                }
                chooseAlert.addAction(uiAction)
            }

            alert.dismiss(animated: false) {
                vc.present(chooseAlert, animated: false)
            }
        }
    }
    
    func showError(title: String, message: String) {
        alert.dismiss(animated: false)
        
        let errorAlert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        
        guard let vc = UIApplication.shared.rootWindow() else { return }
        
        let action = UIAlertAction(title: "OK", style: .default) { _ in
            errorAlert.dismiss(animated: false)
        }
        
        errorAlert.addAction(action)
        
        vc.present(errorAlert, animated: false)
    }
}
