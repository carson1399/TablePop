import SwiftUI
import UIKit

// MARK: - TablePop Design System Tokens

enum PCColor {
    // Base Surfaces
    static let warmBackground = adaptive("FFF9F4", "171220")
    static let cardSurface    = adaptive("FFFFFF", "262034")

    // Ink & Text
    static let deepPurple     = Color(hex: "24113F")
    static let ink            = adaptive("24113F", "FAF5FF")
    static let bodyInk        = adaptive("342746", "E5DCF1")
    static let secondaryInk   = adaptive("6B6078", "C6B8D4")
    static let accentInk      = adaptive("7950D6", "C8ACFF")

    // Brand & Candy Palette
    static let primaryPurple  = Color(hex: "7950D6")
    static let brightYellow   = Color(hex: "FFD64D")
    static let softYellow     = adaptive("FFF0B8", "47391F")
    static let lightPurple    = adaptive("E7D9FF", "3A2D56")
    static let lightPink      = adaptive("FFD6E5", "4D2A42")
    static let hotPink        = Color(hex: "FF8AB5")
    static let lightBlue      = adaptive("D7EDFF", "233C55")
    static let mintGreen      = adaptive("C8F3E4", "22433B")
    static let lightOrange    = adaptive("FFDCC5", "553325")
    static let softPeach      = adaptive("FFE6D5", "483032")

    // Bright action fills always use dark ink.
    static let actionMint     = Color(hex: "C8F3E4")
    static let actionPink     = Color(hex: "FFD6E5")
    static let actionLavender = Color(hex: "E7D9FF")

    // Semantic
    static let successGreen   = Color(hex: "41C982")
    static let failureRed     = Color(hex: "FF6685")
    static let errorInk       = adaptive("9D244C", "FFAFC7")
    static let successInk     = adaptive("146645", "9DEABF")
    static let outlineStroke  = Color(hex: "24113F")

    static func adaptive(_ light: String, _ dark: String) -> Color {
        let lightColor = UIColor(Color(hex: light))
        let darkColor = UIColor(Color(hex: dark))
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }
}

enum GameSetupPalette {
    static let canvas = PCColor.adaptive("F2F2F4", "000000")
    static let panel = PCColor.adaptive("FFFFFF", "18181C")
    static let control = PCColor.adaptive("E8E8EC", "414144")
    static let outline = PCColor.adaptive("D5D5DB", "55555A")
    static let divider = PCColor.adaptive("E4E4E8", "37373A")
    static let text = PCColor.adaptive("1C1C1E", "FAFAFC")
    static let secondaryText = PCColor.adaptive("58585F", "B9B9C0")
    static let toggle = PCColor.adaptive("286849", "377E56")
}

/// Clean pure-black in-game canvas + luminous solid cards with crisp jet-black typography.
enum GamePlayPalette {
    static let canvas        = Color.black
    static let cardInk       = Color(hex: "111114")
    static let cardSubInk    = Color(hex: "111114").opacity(0.58)
    static let cardTileFill  = Color.white.opacity(0.76)
    static let cardChipFill  = Color.black.opacity(0.08)

    static let cleanWhite    = Color(hex: "FBFBFD")
    static let cleanMint     = Color(hex: "B8F2D8")
    static let cleanYellow   = Color(hex: "FFE680")
    static let cleanSky      = Color(hex: "BCE2FF")
    static let cleanPeach    = Color(hex: "FFE0C8")
    static let cleanPink     = Color(hex: "FFC4CE")
    static let cleanLavender = Color(hex: "E2D6FF")

    static let darkSurface   = Color(hex: "18181C")
    static let darkBorder    = Color.white.opacity(0.10)
    static let successInk    = Color(hex: "126E43")
    static let dangerInk     = Color(hex: "B51D42")
}

enum HomePalette {
    static let heroCanvas = GamePlayPalette.canvas
    static let text = GameSetupPalette.text
    static let secondaryText = GameSetupPalette.secondaryText
    static let control = GameSetupPalette.panel
    static let controlStroke = GameSetupPalette.divider
    static let players = GameSetupPalette.panel
    static let playersText = GameSetupPalette.text
    static let playersStroke = GameSetupPalette.outline
    static let proInk = Color(hex: "2B1700")
    static let proGold = [Color(hex: "FFD35E"), Color(hex: "FFA928")]
    static let sparkle        = Color(hex: "FFD64D")

    static let featured       = PCColor.adaptive("FFD64D", "332652")
    static let featuredStroke = PCColor.adaptive("FFFFFF", "7356A3")
    static let featuredText   = PCColor.adaptive("24113F", "FFF8FF")
    static let featuredDetail = PCColor.adaptive("42324F", "E5D8F4")
    static let featuredBadge  = PCColor.adaptive("FFFAE6", "493A67")
    static let play           = Color(hex: "FFC83D")
    static let playIcon       = Color(hex: "1C112B")
    static let playGradient   = LinearGradient(
        colors: [play, Color(hex: "FFA928")],
        startPoint: .top,
        endPoint: .bottom
    )

    static func rimColor(for game: GameType) -> Color {
        switch game {
        case .imposter:            return Color(hex: "FF784F")
        case .truthOrDare:         return Color(hex: "FF4D8D")
        case .drawAndGuess:        return Color(hex: "2BE0B8")
        case .soundOff:            return Color(hex: "43A8FF")
        case .fiveSecondChallenge: return Color(hex: "FF9436")
        case .mostLikelyTo:        return Color(hex: "B96BFF")
        case .charades:            return Color(hex: "3CE09B")
        case .neverHaveIEver:      return Color(hex: "FF7A6E")
        case .wouldYouRather:      return Color(hex: "54C5FF")
        case .hotPotato:           return Color(hex: "A8E846")
        case .sketchRelay:         return Color(hex: "FF61C7")
        case .clueLimit:           return Color(hex: "A95CFF")
        case .roomSync:            return Color(hex: "FF65B3")
        case .flashMemory:         return Color(hex: "FFC940")
        case .factDash:            return Color(hex: "3BC9FF")
        case .orderUp:             return Color(hex: "FF9A4D")
        case .closestCall:         return Color(hex: "49E68B")
        case .crocBite:            return Color(hex: "34E58C")
        case .balloonPop:          return Color(hex: "FF5C9E")
        case .crownDrop:           return Color(hex: "FFD35E")
        case .goldRush:            return Color(hex: "FFC83D")
        }
    }

    struct Tile {
        let fill: Color
        let stroke: Color
        let artBackground: Color

        init(_ light: String, _ dark: String, stroke: String, artBackground: String) {
            fill = PCColor.adaptive(light, dark)
            self.stroke = PCColor.adaptive("DFD5E6", stroke)
            self.artBackground = PCColor.adaptive(light, artBackground)
        }
    }

    static let imposter   = Tile("FFE3CB", "3A2937", stroke: "674C55", artBackground: "624446")
    static let mostLikely = Tile("EBDFF5", "292540", stroke: "504470", artBackground: "59456F")
    static let charades   = Tile("DFF2EF", "1E3037", stroke: "3B5860", artBackground: "39605E")
    static let never      = Tile("FBE7E3", "352B39", stroke: "654C60", artBackground: "694752")
    static let truth      = Tile("FCD8DE", "3A253D", stroke: "654362", artBackground: "69425E")
    static let choice     = Tile("DCEDFC", "222F46", stroke: "405675", artBackground: "415978")
    static let timer      = Tile("EFDEFC", "2B2948", stroke: "4E4976", artBackground: "514776")
    static let potato     = Tile("E1EAC3", "253333", stroke: "4A6153", artBackground: "495D46")
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (255, 255, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - Typography

enum PCFont {
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }

    static func heading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func body(_ size: CGFloat = 16) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    static func caption(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .medium, design: .rounded)
    }
}

// MARK: - Reusable Button & Card Styles

struct PCTactileButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .headline) private var labelSize = 18.0
    var fill: Color = PCColor.brightYellow
    var foreground: Color = PCColor.deepPurple
    var borderColor: Color = PCColor.deepPurple
    var borderWidth: CGFloat = 2.5
    var cornerRadius: CGFloat = 28
    var height: CGFloat = 56

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PCFont.heading(labelSize))
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
                    .shadow(
                        color: borderColor.opacity(configuration.isPressed ? 0.05 : 0.18),
                        radius: configuration.isPressed ? 2 : 0,
                        x: 0,
                        y: configuration.isPressed ? 1 : 4
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: borderWidth)
            )
            .opacity(configuration.isPressed ? 0.78 : 1)
            .opacity(isEnabled ? 1 : 0.55)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PCPressButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .opacity(isEnabled ? 1 : 0.5)
    }
}

struct PCCardModifier: ViewModifier {
    var fill: Color = PCColor.cardSurface
    var cornerRadius: CGFloat = 24
    var strokeColor: Color = PCColor.ink.opacity(0.12)
    var lineWidth: CGFloat = 1.5
    var shadowOpacity: Double = 0.07

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: lineWidth)
            )
            .shadow(color: PCColor.deepPurple.opacity(shadowOpacity), radius: 10, x: 0, y: 5)
    }
}

extension View {
    func pcCard(
        fill: Color = PCColor.cardSurface,
        cornerRadius: CGFloat = 24,
        strokeColor: Color = PCColor.ink.opacity(0.10),
        lineWidth: CGFloat = 1.5,
        shadowOpacity: Double = 0.07
    ) -> some View {
        modifier(
            PCCardModifier(
                fill: fill,
                cornerRadius: cornerRadius,
                strokeColor: strokeColor,
                lineWidth: lineWidth,
                shadowOpacity: shadowOpacity
            )
        )
    }
}
