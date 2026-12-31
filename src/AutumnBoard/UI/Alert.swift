//
//  Alert.swift
//  AutumnBoard
//
//  Created by Hailey on 28.12.2026.
//

import Foundation
import UIKit

class Alert {
    var alert = UIAlertController(title: "", message: "", preferredStyle: .alert)
    
     func showLoadingAlert() {
         alert.title = "Please wait..."
         alert.message = "Extracting DEB package. This may take up to 20 seconds."
         
        guard let vc = UIApplication.shared.windows.first?.rootViewController else {
            return
        }
        
        vc.present(alert, animated: false)
    }
    
    func hideLoadingAlert() {
        alert.dismiss(animated: false)
    }
    
    @MainActor
    func chooseTheme(themeNames: [String]) async -> String? {
        await withCheckedContinuation { continuation in
            guard let vc = UIApplication.shared.windows.first?.rootViewController else {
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
    
    static func showError(title: String, message: String) {
        let errorAlert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        
        guard let vc = UIApplication.shared.windows.first?.rootViewController else {
            return
        }
        
        let action = UIAlertAction(title: "OK", style: .default) { _ in
            errorAlert.dismiss(animated: false)
        }
        
        errorAlert.addAction(action)
        
        vc.present(errorAlert, animated: false)
    }
}

var alertUi = Alert()
