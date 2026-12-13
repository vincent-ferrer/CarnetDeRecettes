import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

enum Theme {
    static let background = Color(light: 0xF7F0E4, dark: 0x1E1D1A)
    static let sage = Color(light: 0x5F7A5A, dark: 0x8FAE88)
    static let sageText = Color(light: 0x3F5A3B, dark: 0xBFD6B8)
    static let onSage = Color(light: 0xFFFFFF, dark: 0x1E1D1A)
    static let clay = Color(light: 0xB8704F, dark: 0xD18A66)
    static let muted = Color(light: 0x6B685F, dark: 0xA9A59A)
    static let ink = Color(light: 0x2B2A26, dark: 0xF1EEE6)

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

extension View {
    func glassCard(_ radius: CGFloat = 22) -> some View {
        self.glassEffect(.regular, in: .rect(cornerRadius: radius))
    }

    func screenBackground() -> some View {
        self.background(Theme.background.ignoresSafeArea())
    }
}
