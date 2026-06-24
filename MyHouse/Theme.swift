import SwiftUI
import UIKit

// MARK: - Palette (warm ivory + espresso + brass), fully dark-mode aware.

enum Brand {
    static let accent       = Color("AccentColor")
    static let bg           = Color(light: 0xF4F7FC, dark: 0x0A0E1A)
    static let surface      = Color(light: 0xFFFFFF, dark: 0x141A2A)
    static let surfaceAlt   = Color(light: 0xEEF3FB, dark: 0x1B2236)
    static let ink          = Color(light: 0x0F1B33, dark: 0xEAF0FB)
    static let inkSecondary = Color(light: 0x64748B, dark: 0x94A3B8)
    static let line         = Color(light: 0xE5EBF5, dark: 0x232B40)
    static let gold         = accent  // kept as an alias so existing call-sites recolor automatically

    // Hero gradient stops (royal blue → indigo).
    static let heroTop      = Color(light: 0x3B82F6, dark: 0x2563EB)
    static let heroBottom   = Color(light: 0x1E3A8A, dark: 0x172554)

    // Clean, modern status colors.
    static let green = Color(light: 0x16A34A, dark: 0x4ADE80)
    static let amber = Color(light: 0xF59E0B, dark: 0xFBBF24)
    static let red   = Color(light: 0xEF4444, dark: 0xF87171)
}

extension HealthStatus {
    var tint: Color {
        switch self {
        case .green: return Brand.green
        case .amber: return Brand.amber
        case .red:   return Brand.red
        }
    }
}

// MARK: - Typography helpers

extension Font {
    /// Headline display font — modern bold sans (rounded for a friendly, app-y feel).
    static func display(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

// MARK: - Building blocks

/// Soft, elevated card surface.
struct LuxCard: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Brand.surface)
                    .shadow(color: .black.opacity(0.06), radius: 14, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Brand.line, lineWidth: 0.6)
            )
    }
}

extension View {
    func luxCard(padding: CGFloat = 16) -> some View { modifier(LuxCard(padding: padding)) }

    /// Standard screen background for the main tabs.
    func luxBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Brand.bg.ignoresSafeArea())
    }

    /// Warm background for Form-based screens.
    func luxForm() -> some View {
        self.scrollContentBackground(.hidden).background(Brand.bg.ignoresSafeArea())
    }
}

/// An understated, letter-spaced section label.
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.6)
            .foregroundStyle(Brand.inkSecondary)
            .padding(.leading, 4)
    }
}

/// Primary brass button.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Brand.accent)
                    .opacity(configuration.isPressed ? 0.85 : 1)
            )
            .shadow(color: Brand.accent.opacity(0.35), radius: 12, y: 6)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Global UIKit appearance (nav + tab bars)

enum AppTheme {
    static func configure() {
        let ink = UIColor(Brand.ink)
        let bg = UIColor(Brand.bg)

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bg
        nav.shadowColor = .clear
        nav.largeTitleTextAttributes = [
            .foregroundColor: ink,
            .font: roundedFont(32, .bold)
        ]
        nav.titleTextAttributes = [
            .foregroundColor: ink,
            .font: roundedFont(17, .semibold)
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(Brand.surface)
        tab.shadowColor = UIColor(Brand.line)

        let item = UITabBarItemAppearance()
        item.selected.iconColor = UIColor(Brand.accent)
        item.selected.titleTextAttributes = [.foregroundColor: UIColor(Brand.accent)]
        item.normal.iconColor = UIColor(Brand.inkSecondary)
        item.normal.titleTextAttributes = [.foregroundColor: UIColor(Brand.inkSecondary)]
        tab.stackedLayoutAppearance = item
        tab.inlineLayoutAppearance = item
        tab.compactInlineLayoutAppearance = item

        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
    }

    private static func roundedFont(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let desc = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: desc, size: size)
    }
}

// MARK: - Color hex utilities

extension Color {
    init(hex: UInt) { self.init(uiColor: UIColor(hex: hex)) }

    init(light: UInt, dark: UInt) {
        self.init(uiColor: UIColor { trait in
            UIColor(hex: trait.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
