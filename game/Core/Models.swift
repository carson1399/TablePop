import SwiftUI

// MARK: - Core Game Types

enum GameType: String, CaseIterable, Identifiable, Codable {
    case imposter
    case mostLikelyTo
    case charades
    case neverHaveIEver
    case truthOrDare
    case wouldYouRather
    case fiveSecondChallenge
    case hotPotato
    case sketchRelay
    case clueLimit
    case soundOff
    case roomSync
    case flashMemory
    case factDash
    case orderUp
    case closestCall
    case drawAndGuess
    case crocBite
    case balloonPop
    case crownDrop
    case goldRush

    var id: String { rawValue }

    // Use this same list for discovery, game setup and hosting. One-Night has its own engine.
    static let lanGames: [GameType] = [
        .imposter, .drawAndGuess, .sketchRelay, .roomSync, .mostLikelyTo,
        .wouldYouRather, .neverHaveIEver, .closestCall, .factDash, .orderUp, .flashMemory
    ]

    var supportsLAN: Bool { self == .goldRush || Self.lanGames.contains(self) }

    static func acceptsRoom(_ key: String) -> Bool {
        key == "onenight" || key == GameType.goldRush.rawValue || GameType(rawValue: key)?.supportsLAN == true
    }

    /// Tier-1 games where multi-phone LAN dramatically elevates gameplay (secret words, live canvas, simultaneous race).
    var recommendsLAN: Bool {
        switch self {
        case .goldRush, .imposter, .drawAndGuess, .sketchRelay, .roomSync, .closestCall, .factDash:
            return true
        default:
            return false
        }
    }

    var expansion: ExpansionGame? { ExpansionGame(rawValue: rawValue) }

    var title: String {
        switch self {
        case .imposter:            return "Imposter"
        case .mostLikelyTo:        return "Most Likely To"
        case .charades:            return "Charades"
        case .neverHaveIEver:      return "Never Have I Ever"
        case .truthOrDare:         return "Truth or Dare"
        case .wouldYouRather:      return "Would You Rather"
        case .fiveSecondChallenge: return "5 Second Challenge"
        case .hotPotato:           return "Hot Potato"
        case .crocBite:            return "Croc Bite"
        case .balloonPop:          return "Balloon Pop"
        case .crownDrop:           return "Crown Drop"
        case .goldRush:            return "Gold Rush"
        default: return expansion?.name.en ?? rawValue
        }
    }

    var tagline: String {
        switch self {
        case .imposter:            return "Find the fake, fool your friends!"
        case .mostLikelyTo:        return "Vote for the friend who fits best!"
        case .charades:            return "Act it out, guess the word!"
        case .neverHaveIEver:      return "Have you ever...?"
        case .truthOrDare:         return "Answer a question or take a challenge!"
        case .wouldYouRather:      return "Pick one — which would you choose?"
        case .fiveSecondChallenge: return "Name 3 things in 5 seconds!"
        case .hotPotato:           return "Pass the phone before it blows up!"
        case .crocBite:            return "Tap a tooth — don't get chomped!"
        case .balloonPop:          return "Pump it up and pass before it pops!"
        case .crownDrop:           return "Slide out a plank. Keep the crown up!"
        case .goldRush:            return "Mine solo, share a phone or team up on 2–3 devices. Shop between stages."
        default: return expansion?.tagline.en ?? ""
        }
    }

    var minPlayers: Int {
        switch self {
        case .imposter, .mostLikelyTo, .neverHaveIEver, .hotPotato: return 3
        case .charades, .truthOrDare, .wouldYouRather, .fiveSecondChallenge, .crocBite, .balloonPop: return 2
        case .roomSync: return 3
        case .goldRush: return 1
        default: return 2
        }
    }

    static let maxPlayers = 12
    var maxLocalPlayers: Int {
        switch self {
        case .crownDrop: return 6
        case .goldRush:  return 2
        default:         return Self.maxPlayers
        }
    }
    var maxLANPlayers: Int { self == .goldRush ? GoldRushEngine.maxPlayers : Self.maxPlayers }

    var coverAssetName: String { "cover-\(rawValue)" }

    func titleAssetName(for lang: AppLanguage) -> String {
        "title-\(lang.usesChineseArtwork ? "zh" : "en")-\(rawValue)"
    }

    var menuArtwork: String {
        switch self {
        case .imposter:            return "imposter-detective"
        case .mostLikelyTo:        return "home-crown"
        case .charades:            return "home-clapperboard"
        case .neverHaveIEver:      return "home-speech"
        case .truthOrDare:         return "home-flame"
        case .wouldYouRather:      return "home-signpost"
        case .fiveSecondChallenge: return "home-stopwatch"
        case .hotPotato:           return "potato-running"
        default: return ""
        }
    }

    var cardFill: Color {
        switch self {
        case .imposter:            return PCColor.adaptive("FFD64D", "483820")
        case .mostLikelyTo:        return PCColor.lightPurple
        case .charades:            return PCColor.mintGreen
        case .neverHaveIEver:      return PCColor.softPeach
        case .truthOrDare:         return PCColor.lightPink
        case .wouldYouRather:      return PCColor.lightBlue
        case .fiveSecondChallenge: return PCColor.lightPurple
        case .hotPotato:           return PCColor.mintGreen
        case .crocBite:            return GamePlayPalette.cleanMint
        case .balloonPop:          return GamePlayPalette.cleanPink
        case .goldRush:            return GamePlayPalette.cleanYellow
        default: return expansion?.fill ?? PCColor.cardSurface
        }
    }

    var accentColor: Color {
        switch self {
        case .imposter:            return PCColor.primaryPurple
        case .mostLikelyTo:        return PCColor.primaryPurple
        case .charades:            return Color(hex: "2BA97A")
        case .neverHaveIEver:      return Color(hex: "E07A5F")
        case .truthOrDare:         return Color(hex: "E55381")
        case .wouldYouRather:      return Color(hex: "3C8CE7")
        case .fiveSecondChallenge: return PCColor.primaryPurple
        case .hotPotato:           return Color(hex: "F28C28")
        case .crocBite:            return Color(hex: "2BE08A")
        case .balloonPop:          return Color(hex: "FF5C9E")
        case .crownDrop:           return Color(hex: "FFD35E")
        case .goldRush:            return Color(hex: "FFC83D")
        default: return expansion?.tint ?? PCColor.accentInk
        }
    }

    var howToPlay: [String] {
        switch self {
        case .imposter:
            return [
                "Everyone except the Imposter gets the same secret word.",
                "Pass the phone around — tap to peek at your role, then hide before passing.",
                "Take turns giving a 1-phrase clue without making the word too obvious.",
                "Discuss and vote out who you think is faking it!",
                "With two Imposters, find both without voting out a civilian.",
                "If the final guess is enabled, the last Imposter caught can still win by guessing the word."
            ]
        case .mostLikelyTo:
            return [
                "Read the prompt out loud to the group.",
                "Count to three and everyone points at the friend who fits best — or record votes in-app.",
                "In vote mode, every vote counts. The highest total across all questions wins."
            ]
        case .charades:
            return [
                "Hold the phone up on your forehead facing your friends.",
                "Friends act out or describe the word without saying it.",
                "Tilt DOWN (or tap Correct) when you nail it; tilt UP (or tap Pass) to skip."
            ]
        case .neverHaveIEver:
            return [
                "Read the 'Never Have I Ever...' card aloud.",
                "Anyone who has done it raises a hand, drops a finger, or shares the story.",
                "Choose Free Play, Fingers Mode, or Host Tally before starting the game.",
                "In Fingers Mode, each player starts with five fingers. The game ends when anyone runs out. Host Tally records one answer per player for each card."
            ]
        case .truthOrDare:
            return [
                "Pick whose turn it is — in order or by random spin.",
                "Choose Truth (answer honestly) or Dare (complete a fun, safe challenge).",
                "You can always skip any prompt that feels uncomfortable."
            ]
        case .wouldYouRather:
            return [
                "Read both trade-offs aloud to the group.",
                "Debate which side you'd pick — optionally tally real room votes.",
                "No wrong answers, just wild explanations!"
            ]
        case .fiveSecondChallenge:
            return [
                "Read the prompt for the active player and tap Start Timer.",
                "The player has 5 or 7 seconds, depending on the settings, to say 3 valid answers.",
                "The group judges whether they made it in time!"
            ]
        case .hotPotato:
            return [
                "A category appears and a hidden random timer starts ticking.",
                "Shout an answer that hasn't been used yet, tap Pass, and hand over the phone!",
                "Whoever is holding the phone when the potato blows up loses the round."
            ]
        case .crocBite:
            return [
                "Put the phone in the middle or pass it around turn by turn.",
                "Tap one tooth on your turn — one or more hidden teeth are traps!",
                "Hit a trap and you lose. Tap the last safe tooth to win. Dares are optional."
            ]
        case .balloonPop:
            return [
                "Tap the balloon to inflate it on your turn.",
                "After hitting the minimum pumps, pass anytime — or risk extra pumps to pressure the next friend!",
                "The player who pops the balloon loses. Dares are optional."
            ]
        case .crownDrop:
            return [
                "Share one phone and take turns pulling planks.",
                "Swipe the space around the tower to rotate the view. Pinch with two fingers to zoom.",
                "Drag a plank along its length until it clears the tower. Let go early to slide it back.",
                "Wait for the tower to settle. If the crown falls, the active player loses."
            ]
        case .goldRush:
            return [
                "Tap to drop your hook. On a shared phone, tap the left half for 1P and the right half for 2P.",
                "Reach the cash goal before time runs out. Only items pulled back count. Use your dynamite to drop a heavy load.",
                "After each stage, shop with your remaining cash. Purchases help everyone. You can save the cash instead.",
                "Solo runs end on a missed goal. Co-op teams share three lives and can retry while lives remain."
            ]
        default: return expansion?.rules.map(\.en) ?? []
        }
    }
}

// MARK: - Player & Avatar Models

enum BlobColorTheme: String, Codable {
    case yellow
    case purple
    case pink
    case mint
    case sky
    case peach
}

enum PlayerAvatar: String, CaseIterable, Codable, Identifiable {
    case detective
    case king
    case cleric
    case demon
    case dj
    case magician
    case painter
    case skater
    case snapback
    case starEyes
    case heartGlasses
    case wave
    case firefighter
    case angel
    case lawyer
    case policeOfficer

    var id: String { rawValue }
    var assetName: String {
        switch self {
        case .cleric, .dj, .painter, .skater:
            return "player-\(rawValue)"
        default:
            return "role-\(rawValue)"
        }
    }

    /// Clean, comfortable bright card background matching each 3D character's palette (paired with dark #111114 ink).
    var cardHex: String {
        switch self {
        case .king:          return "FFE680"
        case .detective:     return "F5E6D3"
        case .cleric:        return "F6F5F0"
        case .demon:         return "FFC4CE"
        case .dj:            return "BCE2FF"
        case .magician:      return "DDD0FF"
        case .painter:       return "B8F2D8"
        case .skater:        return "FFC8DF"
        case .snapback:      return "FFD9B8"
        case .starEyes:      return "C8DAFF"
        case .heartGlasses:  return "FFD0E8"
        case .wave:          return "E4D6FF"
        case .firefighter:   return "FFD2BC"
        case .angel:         return "DFF2FF"
        case .lawyer:        return "CBF0DA"
        case .policeOfficer: return "C2E2FF"
        }
    }

    var cardColor: Color { Color(hex: cardHex) }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let savedStyle = try container.decode(String.self)

        switch savedStyle {
        case "shades", "crown": self = .king
        case "cap": self = .skater
        case "heartEyes": self = .demon
        case "chill": self = .dj
        case "beret": self = .painter
        case "rainhat": self = .magician
        case "sunHat": self = .wave
        default: self = Self(rawValue: savedStyle) ?? .king
        }
    }
}

struct Player: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorTheme: BlobColorTheme = .yellow
    var avatar: PlayerAvatar

    private enum CodingKeys: String, CodingKey {
        case id, name, colorTheme
        case avatar = "accessory"
    }
}

// MARK: - Pack & Prompt Models

enum ContentRating: String, Codable, CaseIterable {
    case everyone = "Classic"
    case teen     = "Party"
    case spicy    = "Spicy 18+"
}

struct GamePack: Identifiable, Hashable {
    let id: String
    let game: GameType
    let title: String
    let subtitle: String
    let rating: ContentRating
    let isPremium: Bool
    let count: Int
}

struct ImposterWordItem: Identifiable, Hashable {
    let id: String
    let packId: String
    let word: String
    let category: String
    let hint: String
}

struct TextPromptItem: Identifiable, Hashable {
    let id: String
    let game: GameType
    let packId: String
    let text: String
    let rating: ContentRating
}

struct TruthOrDareItem: Identifiable, Hashable {
    let id: String
    let packId: String
    let isTruth: Bool
    let text: String
    let rating: ContentRating
}

struct WouldYouRatherItem: Identifiable, Hashable {
    let id: String
    let packId: String
    let optionA: String
    let optionB: String
    let iconA: String
    let iconB: String
    let rating: ContentRating
}

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case english            = "en"
    case french             = "fr"
    case german             = "de"
    case russian            = "ru"
    case spanish            = "es"
    case spanishMexico      = "es-MX"
    case chinese            = "zh"
    case traditionalChinese = "zh-Hant"
    case japanese           = "ja"
    case korean             = "ko"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .english:            return "English"
        case .french:             return "Français"
        case .german:             return "Deutsch"
        case .russian:            return "Русский"
        case .spanish:            return "Español"
        case .spanishMexico:      return "Español (México)"
        case .chinese:            return "简体中文"
        case .traditionalChinese: return "繁體中文"
        case .japanese:           return "日本語"
        case .korean:             return "한국어"
        }
    }

    /// Simplified and Traditional Chinese share Chinese title artwork; all other locales use English artwork.
    var usesChineseArtwork: Bool {
        self == .chinese || self == .traditionalChinese
    }

    // Keep unreleased translations available for QA without exposing unfinished packs.
    static let releasedLanguages: [AppLanguage] = [.english, .chinese, .traditionalChinese]

    var releasedLanguage: AppLanguage {
        Self.releasedLanguages.contains(self) ? self : .english
    }

    static var systemDefault: AppLanguage {
        defaultLanguage(for: Locale.preferredLanguages.first ?? "en")
    }

    static func defaultLanguage(for identifier: String) -> AppLanguage {
        let preferred = identifier.lowercased().replacingOccurrences(of: "_", with: "-")
        if preferred.hasPrefix("zh-hant") || preferred.hasPrefix("zh-tw") || preferred.hasPrefix("zh-hk") || preferred.hasPrefix("zh-mo") {
            return .traditionalChinese
        }
        if preferred.hasPrefix("zh") { return .chinese }
        return .english
    }
}

enum AppAppearance: String, Codable, CaseIterable, Identifiable {
    case light, dark

    var id: Self { self }
    var colorScheme: ColorScheme { self == .dark ? .dark : .light }

    func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .light: return L10n.t("Light", "亮色", lang: lang)
        case .dark:  return L10n.t("Dark", "深色", lang: lang)
        }
    }
}

struct AppSettings: Codable, Equatable {
    var soundEnabled: Bool = true
    var hapticsEnabled: Bool = true
    var allowSpicyContent: Bool = false
    var isPremiumUnlocked: Bool = false
    var language: AppLanguage = AppLanguage.systemDefault
    var appearance: AppAppearance = .dark
    var lanNickname: String = ""
    private(set) var hasCustomLANNickname = false

    var localizedLANNickname: String {
        let name = String(lanNickname.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !hasCustomLANNickname,
              let index = LANProfiles.nicknamesZH.firstIndex(of: name) ?? LANProfiles.nicknamesEN.firstIndex(of: name)
        else { return name }
        let names = language.usesChineseArtwork ? LANProfiles.nicknamesZH : LANProfiles.nicknamesEN
        return names.indices.contains(index) ? names[index] : name
    }

    mutating func saveLANProfile(name: String, previousName: String, avatar: PlayerAvatar) {
        if name != previousName {
            lanNickname = name
            hasCustomLANNickname = true
        }
        lanAvatar = avatar
    }

    var lanAvatar: PlayerAvatar = .king
    var hasCompletedOnboarding: Bool = false

    init(
        soundEnabled: Bool = true,
        hapticsEnabled: Bool = true,
        allowSpicyContent: Bool = false,
        isPremiumUnlocked: Bool = false,
        language: AppLanguage = AppLanguage.systemDefault,
        appearance: AppAppearance = .dark,
        lanNickname: String = "",
        lanAvatar: PlayerAvatar = .king,
        hasCompletedOnboarding: Bool = false
    ) {
        self.soundEnabled = soundEnabled
        self.hapticsEnabled = hapticsEnabled
        self.allowSpicyContent = allowSpicyContent
        self.isPremiumUnlocked = isPremiumUnlocked
        self.language = language.releasedLanguage
        self.appearance = appearance
        self.lanNickname = lanNickname
        self.lanAvatar = lanAvatar
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        allowSpicyContent = try c.decodeIfPresent(Bool.self, forKey: .allowSpicyContent) ?? false
        isPremiumUnlocked = try c.decodeIfPresent(Bool.self, forKey: .isPremiumUnlocked) ?? false
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language)?.releasedLanguage ?? .english
        appearance = try c.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? .dark
        lanNickname = try c.decodeIfPresent(String.self, forKey: .lanNickname) ?? ""
        // Older versions saved only the text. Only exact preset matches are localized.
        hasCustomLANNickname = try c.decodeIfPresent(Bool.self, forKey: .hasCustomLANNickname) ?? false
        lanAvatar = try c.decodeIfPresent(PlayerAvatar.self, forKey: .lanAvatar) ?? .king
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
    }
}
