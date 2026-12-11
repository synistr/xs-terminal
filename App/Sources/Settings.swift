import GhosttyTerminal
import GhosttyTheme
import UIKit

enum Settings {
    /// Ghostty's points are a third bigger than iOS's: 9 is 12 there, 50 columns on the iPhone XS.
    static var fontSize: Float {
        get { (UserDefaults.standard.object(forKey: "textSize") as? Float) ?? 9 }
        set { UserDefaults.standard.set(newValue, forKey: "textSize") }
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
