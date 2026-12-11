import GhosttyTerminal
import GhosttyTheme
import UIKit

enum Settings {
    static var fontSize: Float {
        get { (UserDefaults.standard.object(forKey: "fontSize") as? Float) ?? 11 }
        set { UserDefaults.standard.set(newValue, forKey: "fontSize") }
    }

    static var theme: GhosttyThemeDefinition {
        get {
            UserDefaults.standard.string(forKey: "theme").flatMap(GhosttyThemeCatalog.theme(named:)) ?? .catppuccin_Mocha
        }
        set { UserDefaults.standard.set(newValue.name, forKey: "theme") }
    }
}

extension UIColor {
    convenience init(hex: String) {
        let value = UInt32(hex.hasPrefix("#") ? String(hex.dropFirst()) : hex, radix: 16) ?? 0
        self.init(
            red: CGFloat(value >> 16 & 0xFF) / 255, green: CGFloat(value >> 8 & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255, alpha: 1
        )
    }
}
