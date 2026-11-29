import SwiftUI
#if canImport(UIKit)
import UIKit
public typealias PlatformImage = UIImage
#else
import AppKit
public typealias PlatformImage = NSImage
#endif

public extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }

    init?(hexString: String) {
        let s = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(hex: v)
    }
}

/// Brand and theme tokens. The phone palette is Android's `design/Theme.kt` (iPhone follows Android); the desktop
/// palette is the Windows `Light.xaml` / `Dark.xaml` tokens (macOS follows Windows). Text pairs meet WCAG AA.
public struct Palette: Sendable {
    public let chrome: Color      // application base
    public let panel: Color       // cards and panels
    public let raised: Color      // composer, raised blocks, inputs
    public let line: Color        // borders and dividers
    public let text: Color
    public let muted: Color
    public let accent: Color      // accent text and selected icons
    public let brand: Color       // primary buttons and focus
    public let selected: Color    // selection and active navigation
    public let hover: Color
    public let star: Color
    public let danger: Color
    public let overdue: Color
    public let event: Color
    public let task: Color
    public let progress: Color
    public let isDark: Bool

    public static let phoneDark = Palette(
        chrome: Color(hex: 0x17151F), panel: Color(hex: 0x201E2B), raised: Color(hex: 0x262436), line: Color(hex: 0x302E40),
        text: Color(hex: 0xE8E6F0), muted: Color(hex: 0xA5A2BB), accent: Color(hex: 0xB9B6F2), brand: Color(hex: 0x6C6DB0),
        selected: Color(hex: 0x302F54), hover: Color(hex: 0x2A293B), star: Color(hex: 0xFFD34F), danger: Color(hex: 0xE5484D),
        overdue: Color(hex: 0xFF8A80), event: Color(hex: 0x6E8BFF), task: Color(hex: 0x5FD08A), progress: Color(hex: 0x7589FF), isDark: true)

    public static let phoneLight = Palette(
        chrome: Color(hex: 0xFBF9FE), panel: .white, raised: Color(hex: 0xF0EEF8), line: Color(hex: 0xE3DEF0),
        text: Color(hex: 0x27243E), muted: Color(hex: 0x5B5870), accent: Color(hex: 0x55518F), brand: Color(hex: 0x55518F),
        selected: Color(hex: 0xDCD9F2), hover: Color(hex: 0xF0EEF8), star: Color(hex: 0xB07D00), danger: Color(hex: 0xB42318),
        overdue: Color(hex: 0xB42318), event: Color(hex: 0x3657D6), task: Color(hex: 0x16803C), progress: Color(hex: 0x3F55D6), isDark: false)

    public static let desktopDark = Palette(
        chrome: Color(hex: 0x16151F), panel: Color(hex: 0x1E1D2A), raised: Color(hex: 0x252434), line: Color(hex: 0x33324A),
        text: Color(hex: 0xECEBF5), muted: Color(hex: 0xA4A3BE), accent: Color(hex: 0xBEBFF2), brand: Color(hex: 0x6C6DB0),
        selected: Color(hex: 0x302F54), hover: Color(hex: 0x2A293B), star: Color(hex: 0xFFD34F), danger: Color(hex: 0xE5484D),
        overdue: Color(hex: 0xFF8A80), event: Color(hex: 0x6E8BFF), task: Color(hex: 0x5FD08A), progress: Color(hex: 0x7589FF), isDark: true)

    public static let desktopLight = Palette(
        chrome: Color(hex: 0xF6F4FA), panel: .white, raised: Color(hex: 0xFAF9FD), line: Color(hex: 0xE2DFEE),
        text: Color(hex: 0x2A2940), muted: Color(hex: 0x5F5E7A), accent: Color(hex: 0x55569E), brand: Color(hex: 0x6C6DB0),
        selected: Color(hex: 0xE7E5F6), hover: Color(hex: 0xF0EEF8), star: Color(hex: 0xB07D00), danger: Color(hex: 0xB42318),
        overdue: Color(hex: 0xB42318), event: Color(hex: 0x3657D6), task: Color(hex: 0x16803C), progress: Color(hex: 0x3F55D6), isDark: false)

    public static func current(dark: Bool) -> Palette {
        #if os(macOS)
        return dark ? desktopDark : desktopLight
        #else
        return dark ? phoneDark : phoneLight
        #endif
    }

    /// Tag colors are theme tokens and never carry meaning alone (the name is always shown).
    public func tag(_ name: String?) -> Color {
        switch name {
        case "red": return Color(hex: isDark ? 0xFF8A80 : 0xC62828)
        case "orange": return Color(hex: isDark ? 0xFFB774 : 0xB45309)
        case "yellow": return Color(hex: isDark ? 0xFFD34F : 0x8A6D00)
        case "green": return Color(hex: isDark ? 0x5FD08A : 0x16803C)
        case "teal": return Color(hex: isDark ? 0x5ED1C9 : 0x0F766E)
        case "blue": return Color(hex: isDark ? 0x6E8BFF : 0x3657D6)
        case "purple": return Color(hex: isDark ? 0xB9B6F2 : 0x55518F)
        case "pink": return Color(hex: isDark ? 0xF5A3C7 : 0xB0306E)
        default: return muted
        }
    }
}

private struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.phoneDark }

public extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

/// Spacing (4-pt grid) and radii shared by both apps.
public enum Space {
    public static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 20, xxl: CGFloat = 24
    public static let screen: CGFloat = 20 // horizontal phone screen padding
    public static let cardGap: CGFloat = 10
    public static let touch: CGFloat = 44  // smallest interactive target on iPhone (Android uses 48 dp)
}

public enum Radius {
    #if os(macOS)
    public static let card: CGFloat = 12, panel: CGFloat = 16, control: CGFloat = 10, chip: CGFloat = 8
    #else
    public static let card: CGFloat = 20, panel: CGFloat = 20, control: CGFloat = 14, chip: CGFloat = 10
    #endif
}

public enum ThemeMode: String, CaseIterable, Identifiable, Sendable {
    case dark = "Dark", light = "Light", system = "System"
    public var id: String { rawValue }
    public var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

public enum BrandImages {
    public static func image(_ name: String) -> PlatformImage? {
        guard let url = UIResources.bundle.url(forResource: "Images/" + name, withExtension: nil) else { return nil }
        #if canImport(UIKit)
        return UIImage(contentsOfFile: url.path)
        #else
        return NSImage(contentsOf: url)
        #endif
    }

    public static var logo: Image {
        if let img = image("alondra1_logo.png") {
            #if canImport(UIKit)
            return Image(uiImage: img)
            #else
            return Image(nsImage: img)
            #endif
        }
        return Image(systemName: "bird")
    }

    public static var mountains: Image? {
        guard let img = image("bg_mountains.jpg") else { return nil }
        #if canImport(UIKit)
        return Image(uiImage: img)
        #else
        return Image(nsImage: img)
        #endif
    }
}

/// The workspace background: misty mountains behind the panels, darkened or lifted for legibility (Windows default).
public struct WorkspaceBackground: View {
    @Environment(\.palette) var p
    let enabled: Bool
    public init(enabled: Bool = true) { self.enabled = enabled }
    public var body: some View {
        ZStack {
            p.chrome
            if enabled, let m = BrandImages.mountains {
                m.resizable().aspectRatio(contentMode: .fill)
                    .saturation(0.9)
                    .opacity(p.isDark ? 0.22 : 0.30)
                    .blur(radius: 1.5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .ignoresSafeArea()
    }
}

/// Fixed design sizes that still follow Dynamic Type on iPhone (scaled relative to a text style); on the Mac, which has
/// no Dynamic Type, the size stays as designed.
public struct AppFont: ViewModifier {
    @ScaledMetric var size: CGFloat
    let weight: Font.Weight
    public init(size: CGFloat, weight: Font.Weight, relativeTo style: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
    }
    public func body(content: Content) -> some View { content.font(.system(size: size, weight: weight)) }
}

public extension View {
    func appFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        let style: Font.TextStyle = size >= 26 ? .largeTitle : size >= 20 ? .title2 : size >= 16 ? .body : size >= 13 ? .subheadline : .caption
        return modifier(AppFont(size: size, weight: weight, relativeTo: style))
    }
}
