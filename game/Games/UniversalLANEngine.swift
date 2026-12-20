import Foundation
import Combine
import UIKit

// MARK: - Universal Multi-Phone LAN Models

enum UniversalLANPhase: String, Codable {
    case lobby
    case study   // Flash Memory 8s memorize phase
    case active  // Main synchronized or asymmetric interactive round
    case reveal  // Round truth, vote breakdown & scores
    case summary // Match leaderboard (can play again or switch game in same room!)
}

struct LANDrawStroke: Codable, Equatable, Identifiable {
    let id: String
    let colorHex: String
    let points: [[Double]] // Normalized [x, y] in 0...1
    var width: Double? = nil // Fraction of the shorter canvas edge
}

struct UniversalLANPlayer: Identifiable, Codable, Equatable, LANProfileSeat {
    let id: String
    var name: String
    var avatar: PlayerAvatar = .king
    let isHostDevice: Bool
    var isNativeApp: Bool
    var lastSeen: TimeInterval
    var score: Int = 0
    var fingers: Int = 5 // For Never Have I Ever
    var hasSubmitted: Bool = false
    var answerText: String = ""
    var answerInt: Int? = nil
    var answerOrder: [Int] = []
    var votedPlayerID: String? = nil

    func isOnline(at now: TimeInterval = Date().timeIntervalSince1970) -> Bool {
        isHostDevice || (now - lastSeen <= 6.0)
    }
}

struct UniversalPlayerDTO: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let isHost: Bool
    var avatar: PlayerAvatar? = nil
    let isNativeApp: Bool
    let isOnline: Bool
    let score: Int
    let fingers: Int
    let hasSubmitted: Bool
    // Populated in reveal/summary
    let revealDetail: String?
    let votesReceived: Int
    let isHighlighted: Bool
}

struct UniversalChoiceDTO: Codable, Identifiable, Equatable {
    let id: Int
    let label: String
    let count: Int?
    let isCorrect: Bool
}

struct UniversalClientStateDTO: Codable, Equatable {
    let cardHex: String?
    let secretWord: String?
    let ballotHistory: [String]?
    let phase: String
    let lang: String
    let roomCode: String
    let gameId: String
    let gameTitle: String
    let packId: String
    let packTitle: String
    let roundIndex: Int
    let totalRounds: Int
    let secondsLeft: Int
    let timerRunning: Bool

    let playerId: String?
    let playerName: String?
    let players: [UniversalPlayerDTO]

    // Round display content (private per-player isolated!)
    let interactionMode: String
    let spotlightPlayerId: String?
    let spotlightPlayerName: String?
    let secondaryPlayerName: String?
    let publicPrompt: String
    let publicSubtext: String
    let choices: [UniversalChoiceDTO]
    let studyItems: [String]

    // Private per-player fields (ONLY populated for the authorized player!)
    let privateBadge: String?
    let privateBadgeEvil: Bool
    let privateTitle: String?
    let privateSubtitle: String?
    let mySubmitted: Bool
    let mySelectionText: String?

    // Live drawing canvas (for Sketch Relay & Draw and Guess)
    let isDrawingGame: Bool
    let canDraw: Bool
    let guesserID: String?
    var canGuess: Bool { phase == "active" && playerId != nil && playerId == guesserID }
    let strokes: [LANDrawStroke]
    let drawTurnID: String?
    let standardTurnID: String?
    let caughtImposterID: String?
    let revoteCandidateIDs: [String]?
    let isRepeatBallot: Bool?

    var isBallot: Bool {
        phase == "active" && (interactionMode == "imposter_vote" || interactionMode == "player_vote")
    }
    var ballotCandidates: [UniversalPlayerDTO] {
        guard isBallot, !mySubmitted, !isSpectating, let playerId else { return [] }
        if interactionMode == "imposter_vote" {
            return eligiblePlayers.filter { candidate in
                candidate.id != playerId && (revoteCandidateIDs == nil || revoteCandidateIDs!.contains(candidate.id))
            }
        }
        return players
    }
    var isSpectating: Bool { playerId != nil && playerId == caughtImposterID }
    var eligiblePlayers: [UniversalPlayerDTO] { players.filter { $0.id != caughtImposterID } }

    // Reveal fields
    let revealHeadline: String?
    let revealReason: String?
    let revealPositive: Bool
    let revealLines: [String]
    let partyRound: LANPartyRoundDTO?
}

struct UniversalSubmitDTO: Codable {
    let token: String
    let action: String
    let targetId: String?
    let choiceIndex: Int?
    let numberValue: Int?
    let orderIndices: [Int]?
    let textValue: String?
    var partyTurnID: String? = nil
    var drawing: [LANDrawStroke]? = nil
}

struct UniversalDrawDTO: Codable {
    let token: String
    let op: String          // "stroke", "undo", "clear"
    let stroke: LANDrawStroke?
    let turnID: String
}

// MARK: - Universal Authoritative LAN Engine

@MainActor
final class UniversalLANEngine: ObservableObject {
    static let supportedGames = GameType.lanGames

    @Published var phase: UniversalLANPhase = .lobby
    @Published private(set) var selectedGame: GameType = .imposter
    @Published private(set) var selectedPackID: String = "imp_general"
    private var canPlayPack: (GamePack) -> Bool = { !$0.isPremium && $0.count > 0 }
    @Published var totalRounds: Int = 5
    @Published var roundIndex: Int = 0

    @Published var players: [UniversalLANPlayer] = []
    @Published var heartbeatNow: TimeInterval = Date().timeIntervalSince1970
    @Published var secondsLeft: Int = 0
    @Published var isTimerRunning: Bool = false

    @Published var serverRunning: Bool = false
    @Published var joinURL: String = ""
    @Published var networkSource: String = "Wi-Fi"
    @Published var serverError: String?
    private var hostAvatar: PlayerAvatar = .king
    @Published var hostPlayerName: String = "Host"

    // Live Round State
    @Published var interactionMode: String = ""
    @Published var spotlightPlayerID: String? = nil
    @Published var secondaryPlayerID: String? = nil
    @Published var publicPrompt: String = ""
    @Published var publicSubtext: String = ""
    @Published var choices: [UniversalChoiceDTO] = []
    @Published var studyItems: [String] = []
    @Published var strokes: [LANDrawStroke] = []
    @Published var turnsPerPlayer = 1
    private var drawingIndex = -1
    private var guesserID: String?
    private var drawingsSolved = 0
    private var remainingItems: [String] = []

    var isLastRound: Bool {
        roundIndex + 1 >= totalRounds || (selectedGame == .neverHaveIEver && players.contains { $0.fingers == 0 })
    }

    @Published var revealHeadline: String = ""
    @Published var revealReason: String = ""
    @Published var revealPositive: Bool = true
    @Published var revealLines: [String] = []

    @Published private var relayGalleryIndex = 0

    private var partyTurnID = ""
    private var relayChains: [LANRelayChain] = []
    private var relayStepIndex = 0
    var usesPartyRounds: Bool { selectedGame.hasParallelLANRounds }

    // Secret / Game-Specific Round Internals
    private var imposterIDs: Set<String> = []
    private var cardAvatar: PlayerAvatar?
    private var caughtImposterID: String?
    private var isRevote = false
    private var revoteCandidateIDs: Set<String>? = nil
    private var previousBallot: [String] = []
    private var currentImposterWord: (word: String, category: String) = ("", "")
    @Published var imposterShowHint = true
    @Published var allowImposterGuess = true
    @Published var imposterCount = 1
    @Published var discussionSeconds = 120
    private var stoleWin = false
    private var currentSecretWord: String = ""
    private var currentCorrectChoiceIndex: Int = 0
    private var currentTargetNumber: Int = 0
    private var currentOrderSolution: [Int] = []
    private var currentOrderDisplayLabels: [String] = []
    private var currentOrderDisplayMapping: [Int] = [] // display idx -> original idx

    // Decks for match
    private var imposterDeck: [ImposterWordItem] = []
    private var textDeck: [TextPromptItem] = []
    private var wyrDeck: [WouldYouRatherItem] = []
    var usesPlayerTurns: Bool {
        selectedGame == .drawAndGuess
    }
    private var expansionDeck: [ExpansionCard] = []

    let roomCode: String
    var lang: AppLanguage = .english
    private var server: LANPartyServer?
    private var tokenToPlayerID: [String: String] = [:]
    private var timerCancellable: AnyCancellable?
    private(set) var hostPlayerID: String?

    init() {
        self.roomCode = String(format: "%04d", Int.random(in: 1000...9999))
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.heartbeatNow = Date().timeIntervalSince1970
                guard self.isTimerRunning, self.secondsLeft > 0 else { return }
                self.secondsLeft -= 1
                if self.phase == .active && self.secondsLeft <= 5 && self.secondsLeft > 0 {
                    SoundHapticsManager.shared.tick()
                } else if self.secondsLeft == 0 {
                    self.isTimerRunning = false
                    self.handleTimerExpired()
                }
            }
    }

    var hostPlayer: UniversalLANPlayer? {
        guard let id = hostPlayerID else { return nil }
        return players.first { $0.id == id }
    }

    var minPlayersRequired: Int {
        selectedGame.minLANPlayers
    }

    var canPlaySelectedPack: Bool {
        QuestionBank.packs(for: selectedGame).contains { $0.id == selectedPackID && canPlayPack($0) }
    }

    var hasOfflinePlayers: Bool {
        players.contains { !$0.isOnline(at: heartbeatNow) }
    }

    var canStartMatch: Bool {
        Self.supportedGames.contains(selectedGame) && hostPlayer != nil && (phase == .lobby || phase == .summary) &&
        (minPlayersRequired...12).contains(players.count) &&
        !hasOfflinePlayers && canPlaySelectedPack
    }

    // MARK: - Server Lifecycle + Bonjour Advertising

    func startHosting(
        hostName: String,
        avatar: PlayerAvatar,
        language: AppLanguage,
        initialGame: GameType?,
        initialPackID: String?,
        canPlayPack: @escaping (GamePack) -> Bool
    ) {
        self.canPlayPack = canPlayPack
        self.lang = language
        let clean = String(hostName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        self.hostPlayerName = clean.isEmpty ? L10n.t("Host", "房主", lang: language) : clean
        if let g = initialGame {
            guard Self.supportedGames.contains(g) else { return }
            selectGame(g, preferredPackID: initialPackID)
        } else {
            selectGame(selectedGame, preferredPackID: initialPackID)
        }
        hostAvatar = avatar
        seatHost()
        launchServer()
    }

    func selectGame(_ game: GameType, preferredPackID: String? = nil) {
        guard phase == .lobby, Self.supportedGames.contains(game) else { return }
        selectedGame = game
        let packs = QuestionBank.packs(for: game)
        let preferredPack = packs.first { $0.id == preferredPackID && canPlayPack($0) }
        let defaultPack = packs.first { !$0.isPremium && canPlayPack($0) }
        selectedPackID = (preferredPack ?? defaultPack)?.id ?? ""
        switch game {
        case .drawAndGuess: turnsPerPlayer = 1
        case .sketchRelay: totalRounds = 1
        case .imposter, .roomSync: totalRounds = 3
        default: totalRounds = 5
        }
        publishBonjourMetadata()
    }

    func selectPack(_ id: String) {
        guard phase == .lobby, QuestionBank.packs(for: selectedGame).contains(where: { $0.id == id && canPlayPack($0) }) else {
            return
        }
        selectedPackID = id
    }

    private func launchServer() {
        server?.stop()
        serverRunning = false
        serverError = nil
        joinURL = ""
        let srv = LANPartyServer { [weak self] request, respond in
            Task { @MainActor [weak self] in
                guard let self else {
                    respond(.notFound())
                    return
                }
                respond(self.route(request: request))
            }
        }
        self.server = srv
        srv.start(
            preferredPort: 8088,
            bonjourName: "PartyClub-\(roomCode)",
            initialMetadata: currentBonjourMetadata()
        ) { [weak self, weak srv] result in
            guard let self, let srv, self.server === srv else { return }
            switch result {
            case .success:
                self.serverRunning = true
                self.refreshAddress()
            case .failure(let err):
                self.serverRunning = false
                self.serverError = err.localizedDescription
            }
        }
    }

    func ensureServerHealthy() {
        if server == nil || !(server?.isRunning ?? false) {
            launchServer()
        } else {
            refreshAddress()
        }
    }

    func updateLanguage(_ newLang: AppLanguage) {
        self.lang = newLang
    }

    func refreshAddress() {
        guard let srv = server, srv.isRunning else { return }
        let addr = LANPartyServer.localIPv4Addresses()
        self.networkSource = addr.sourceLabel
        if addr.primary == "127.0.0.1" {
            self.joinURL = ""
            self.serverError = L10n.t("Connect to Wi-Fi or a hotspot to invite players.", "连上 Wi-Fi 或热点后就能邀请玩家。", lang: lang)
        } else {
            self.joinURL = "http://\(addr.primary):\(srv.port)"
            self.serverError = nil
        }
        publishBonjourMetadata()
    }

    func stopHosting() {
        server?.stop()
        server = nil
        serverRunning = false
        joinURL = ""
    }

    private func currentBonjourMetadata() -> [String: String] {
        [
            "code": roomCode,
            "host": hostPlayerName,
            "players": String(players.count),
            "max": "12",
            "phase": phase.rawValue,
            "game": selectedGame.rawValue
        ]
    }

    private func publishBonjourMetadata() {
        server?.updateBonjourMetadata(currentBonjourMetadata())
    }

    func updateHostProfile(name: String, avatar: PlayerAvatar) {
        guard phase == .lobby else { return }
        hostPlayerName = name
        hostAvatar = avatar
        seatHost()
        publishBonjourMetadata()
    }

    private func seatHost() {
        if let index = players.firstIndex(where: { $0.isHostDevice }) {
            hostPlayerID = players[index].id
            players[index].name = hostPlayerName
            players[index].avatar = hostAvatar
            return
        }
        let id = "host-\(UUID().uuidString.prefix(6))"
        hostPlayerID = id
        players.insert(UniversalLANPlayer(
            id: id, name: hostPlayerName, avatar: hostAvatar, isHostDevice: true,
            isNativeApp: true, lastSeen: Date().timeIntervalSince1970
        ), at: 0)
    }

    func removePlayer(id: String) {
        guard phase == .lobby, id != hostPlayerID else { return }
        players.removeAll { $0.id == id }
        tokenToPlayerID = tokenToPlayerID.filter { $0.value != id }
        publishBonjourMetadata()
    }

    #if DEBUG
    /// Screenshot-only helper: seat fake joined players so the lobby / active dashboards can be captured.
    func debugSeatFakePlayers(_ names: [String]) {
        let now = Date().timeIntervalSince1970
        for (offset, name) in names.enumerated() {
            let pid = "fake-\(offset)-\(UUID().uuidString.prefix(4))"
            let avatar = PlayerAvatar.allCases.first { candidate in
                !players.contains { $0.avatar == candidate }
            } ?? .king
            players.append(UniversalLANPlayer(
                id: pid, name: name, avatar: avatar, isHostDevice: false,
                isNativeApp: offset % 2 == 0, lastSeen: now
            ))
            tokenToPlayerID["faketoken\(offset)"] = pid
        }
        publishBonjourMetadata()
    }

    func debugSubmitFakeAnswers() {
        let now = Date().timeIntervalSince1970
        for i in players.indices where !players[i].isHostDevice {
            players[i].lastSeen = now
            players[i].hasSubmitted = true
            if players[i].answerText.isEmpty { players[i].answerText = "阿杰" }
            if let first = players.first(where: { !$0.isHostDevice && $0.id != players[i].id }) {
                players[i].votedPlayerID = first.id
            }
        }
    }

    /// Screenshot-only helper: draw a simple cat so the live canvas isn't blank.
    func debugSeedDrawing() {
        guard selectedGame == .drawAndGuess else { return }
        strokes.removeAll()
        func arc(cx: Double, cy: Double, rx: Double, ry: Double, from: Double, to: Double, steps: Int, hex: String, width: Double) {
            var pts: [[Double]] = []
            for i in 0...steps {
                let t = from + (to - from) * Double(i) / Double(steps)
                pts.append([cx + rx * cos(t), cy + ry * sin(t)])
            }
            strokes.append(LANDrawStroke(id: UUID().uuidString, colorHex: hex, points: pts, width: width))
        }
        func line(_ a: [Double], _ b: [Double], hex: String, width: Double) {
            strokes.append(LANDrawStroke(id: UUID().uuidString, colorHex: hex, points: [a, b], width: width))
        }
        let ink = "#1E1630"
        arc(cx: 0.50, cy: 0.54, rx: 0.22, ry: 0.19, from: 0, to: .pi * 2, steps: 64, hex: ink, width: 0.022)
        line([0.33, 0.42], [0.28, 0.25], hex: ink, width: 0.022)
        line([0.28, 0.25], [0.42, 0.36], hex: ink, width: 0.022)
        line([0.67, 0.42], [0.72, 0.25], hex: ink, width: 0.022)
        line([0.72, 0.25], [0.58, 0.36], hex: ink, width: 0.022)
        arc(cx: 0.42, cy: 0.50, rx: 0.030, ry: 0.034, from: 0, to: .pi * 2, steps: 20, hex: ink, width: 0.018)
        arc(cx: 0.58, cy: 0.50, rx: 0.030, ry: 0.034, from: 0, to: .pi * 2, steps: 20, hex: ink, width: 0.018)
        arc(cx: 0.50, cy: 0.57, rx: 0.07, ry: 0.05, from: 0.15 * .pi, to: 0.85 * .pi, steps: 24, hex: "#FF4D8D", width: 0.020)
        line([0.20, 0.55], [0.30, 0.57], hex: ink, width: 0.014)
        line([0.20, 0.62], [0.30, 0.61], hex: ink, width: 0.014)
        line([0.80, 0.55], [0.70, 0.57], hex: ink, width: 0.014)
        line([0.80, 0.62], [0.70, 0.61], hex: ink, width: 0.014)
        arc(cx: 0.50, cy: 0.76, rx: 0.13, ry: 0.07, from: .pi * 1.1, to: .pi * 1.9, steps: 24, hex: ink, width: 0.018)
    }
    #endif

    // MARK: - Match Lifecycle

    @discardableResult
    func startMatch() -> Bool {
        guard canStartMatch else { return false }
        if usesPlayerTurns {
            totalRounds = players.count * turnsPerPlayer
        }
        SoundHapticsManager.shared.tap()

        for i in players.indices {
            players[i].score = 0
            players[i].fingers = 5
            clearPlayerRoundState(index: i)
        }
        roundIndex = 0
        drawingIndex = -1
        prepareDecks()
        guard hasRoundContent else { return false }
        beginRound()
        return phase == .active || phase == .study
    }

    func returnToLobby() {
        isTimerRunning = false
        phase = .lobby
        roundIndex = 0
        secondsLeft = 0
        spotlightPlayerID = nil
        secondaryPlayerID = nil
        guesserID = nil
        publicPrompt = ""
        publicSubtext = ""
        interactionMode = ""
        choices = []
        studyItems = []
        currentSecretWord = ""
        for i in players.indices {
            clearPlayerRoundState(index: i)
            players[i].score = 0
            players[i].fingers = 5
        }
        strokes.removeAll()
        relayChains.removeAll()
        partyTurnID = ""
        publishBonjourMetadata()
    }

    func nextRoundOrSummary() {
        guard phase == .reveal else { return }
        if isLastRound {
            isTimerRunning = false
            phase = .summary
            SoundHapticsManager.shared.roundResult(selectedGame)
            publishBonjourMetadata()
        } else {
            roundIndex += 1
            beginRound()
        }
    }

    private var hasRoundContent: Bool {
        switch selectedGame {
        case .imposter: return !imposterDeck.isEmpty
        case .mostLikelyTo, .neverHaveIEver: return !textDeck.isEmpty
        case .wouldYouRather: return !wyrDeck.isEmpty
        default: return !expansionDeck.isEmpty
        }
    }

    // At a cycle boundary, avoid both the previous last card and the same opening.
    private static func reshuffle<T>(_ cards: inout [T], at round: Int) {
        guard cards.count > 2, round > 0, round.isMultiple(of: cards.count) else { return }
        let first = Int.random(in: 1..<(cards.count - 1))
        cards.swapAt(0, first)
        cards[1...].shuffle()
    }

    // Keep the current room's deal order across replays, including one-round matches.
    private var dealtCount = 0
    private func redeal<Card: Identifiable>(_ old: [Card], _ available: [Card]) -> [Card] {
        let shuffled = available.shuffled()
        guard dealtCount > 0, !old.isEmpty, old.count == available.count,
              Set(old.map(\.id)) == Set(available.map(\.id)) else { return shuffled }
        let used = min(dealtCount, old.count)
        if used == old.count {
            var next = shuffled
            if let i = next.firstIndex(where: { $0.id != old[used - 1].id && $0.id != old[0].id }) {
                next.swapAt(0, i)
            }
            return next
        }
        // Retain the order of previously used cards so a series of short
        // matches consumes the entire pack before repeating a card.
        return Array(old.dropFirst(used)) + old.prefix(used)
    }

    private func prepareDecks() {
        defer { dealtCount = 0 }
        imposterDeck = redeal(imposterDeck, QuestionBank.imposterWords.filter { $0.packId == selectedPackID })

        let rawText: [TextPromptItem]
        switch selectedGame {
        case .mostLikelyTo:        rawText = QuestionBank.mostLikelyToPrompts
        case .neverHaveIEver:      rawText = QuestionBank.neverHaveIEverPrompts
        default:                   rawText = []
        }
        textDeck = redeal(textDeck, rawText.filter { $0.packId == selectedPackID })

        wyrDeck = redeal(wyrDeck, QuestionBank.wouldYouRatherPrompts.filter { $0.packId == selectedPackID })

        expansionDeck = redeal(expansionDeck, ExpansionQuestionBank.cards(in: selectedPackID))
    }

    private func clearPlayerRoundState(index i: Int) {
        players[i].hasSubmitted = false
        players[i].answerText = ""
        players[i].answerInt = nil
        players[i].answerOrder = []
        players[i].votedPlayerID = nil
    }

    private func beginRound() {
        Self.reshuffle(&imposterDeck, at: roundIndex)
        Self.reshuffle(&textDeck, at: roundIndex)
        Self.reshuffle(&wyrDeck, at: roundIndex)
        if selectedGame != .drawAndGuess { Self.reshuffle(&expansionDeck, at: roundIndex) }
        if selectedGame == .sketchRelay {
            dealtCount = players.count
        } else if selectedGame != .drawAndGuess {
            dealtCount = roundIndex % max(1, imposterDeck.count + textDeck.count + wyrDeck.count + expansionDeck.count) + 1
        }
        // Pick once per question, independently of seats and roles. Revotes keep this color.
        let palette: [PlayerAvatar] = [.king, .dj, .magician, .painter, .skater, .snapback, .wave, .angel, .lawyer, .demon]
        cardAvatar = palette.filter { $0 != cardAvatar }.randomElement() ?? .king
        for i in players.indices { clearPlayerRoundState(index: i) }
        strokes.removeAll()
        caughtImposterID = nil
        isRevote = false
        revoteCandidateIDs = nil
        previousBallot.removeAll()
        drawingsSolved = 0
        revealHeadline = ""
        revealReason = ""
        revealLines = []
        choices = []
        studyItems = []
        currentSecretWord = ""
        isTimerRunning = false
        secondsLeft = 0

        partyTurnID = UUID().uuidString
        let spotlight = players[roundIndex % players.count]
        let partner = players[(roundIndex + 1) % players.count]
        spotlightPlayerID = spotlight.id
        secondaryPlayerID = partner.id

        switch selectedGame {
        case .imposter:
            interactionMode = "imposter_vote"
            let item = imposterDeck[roundIndex % max(1, imposterDeck.count)]
            currentImposterWord = PromptTranslator.imposterWord(item, lang: lang)
            stoleWin = false
            let count = max(1, min(imposterCount, PartyRules.maxImposters(players.count)))
            imposterIDs = Set(players.shuffled().prefix(count).map(\.id))
            publicPrompt = L10n.t("Describe your word without giving it away, then vote out the Imposter!", "轮流用一句话描述你的词，讨论后秘密投票找出卧底！", lang: lang)
            publicSubtext = count == 1
                ? L10n.t("Find the Imposter. A tie gets one revote.", "找出 1 名卧底。最高票并列时重投一次。", lang: lang)
                : L10n.t("Catch both Imposters. A tie gets one revote.", "连续找出 2 名卧底。最高票并列时重投一次。", lang: lang)
            secondsLeft = discussionSeconds
            isTimerRunning = true
            phase = .active

        case .mostLikelyTo:
            interactionMode = "player_vote"
            let item = textDeck[roundIndex % max(1, textDeck.count)]
            publicPrompt = PromptTranslator.textPrompt(item, lang: lang)
            publicSubtext = L10n.t("Secretly vote for who fits best!", "在各自手机上秘密投出最符合的人！", lang: lang)
            phase = .active

        case .wouldYouRather:
            interactionMode = "ab_choice"
            let item = wyrDeck[roundIndex % max(1, wyrDeck.count)]
            let pair = PromptTranslator.wouldYouRather(item, lang: lang)
            publicPrompt = L10n.t("Which one would you rather pick?", "以下两个选项，你宁愿选哪一个？", lang: lang)
            publicSubtext = L10n.t("Lock in your side secretly!", "秘密站队，全员投完一起揭晓比例！", lang: lang)
            choices = [
                UniversalChoiceDTO(id: 0, label: pair.a, count: nil, isCorrect: false),
                UniversalChoiceDTO(id: 1, label: pair.b, count: nil, isCorrect: false)
            ]
            phase = .active

        case .neverHaveIEver:
            interactionMode = "yes_no"
            let item = textDeck[roundIndex % max(1, textDeck.count)]
            publicPrompt = PromptTranslator.textPrompt(item, lang: lang)
            publicSubtext = L10n.t("Put a finger down if you have.", "做过就放下一根手指。", lang: lang)
            choices = [
                UniversalChoiceDTO(id: 0, label: L10n.t("Never", "没做过", lang: lang), count: nil, isCorrect: false),
                UniversalChoiceDTO(id: 1, label: L10n.t("I Have", "我做过", lang: lang), count: nil, isCorrect: false)
            ]
            phase = .active

        case .roomSync:
            let card = expansionDeck[roundIndex % expansionDeck.count]
            interactionMode = "single_choice"
            publicPrompt = card.prompt.text(lang)
            publicSubtext = L10n.t("Pick one privately. The largest matching group scores.", "秘密选择一项，人数最多的匹配组得分。", lang: lang)
            choices = card.options.enumerated().map {
                UniversalChoiceDTO(id: $0.offset, label: $0.element.text(lang), count: nil, isCorrect: false)
            }
            phase = .active

        case .closestCall:
            interactionMode = "number_guess"
            let card = expansionDeck[roundIndex % max(1, expansionDeck.count)]
            currentTargetNumber = card.target ?? 0
            publicPrompt = card.prompt.text(lang)
            publicSubtext = L10n.t("Closest gets 1 point. An exact answer earns 2.", "最接近得 1 分，猜中得 2 分", lang: lang)
            phase = .active

        case .factDash:
            interactionMode = "single_choice"
            let card = expansionDeck[roundIndex % max(1, expansionDeck.count)]
            let shuffledIdx = Array(card.options.indices).shuffled()
            currentCorrectChoiceIndex = shuffledIdx.firstIndex(of: 0) ?? 0
            publicPrompt = card.prompt.text(lang)
            publicSubtext = L10n.t("A correct answer earns 1 point.", "答对得 1 分", lang: lang)
            choices = shuffledIdx.enumerated().map { pos, origIdx in
                UniversalChoiceDTO(id: pos, label: card.options[origIdx].text(lang), count: nil, isCorrect: false)
            }
            secondsLeft = ExpansionGame.factDash.timer ?? 12
            isTimerRunning = true
            phase = .active

        case .orderUp:
            interactionMode = "order_cards"
            let card = expansionDeck[roundIndex % max(1, expansionDeck.count)]
            var shuffledIdx = Array(card.options.indices).shuffled()
            if shuffledIdx == Array(card.options.indices), shuffledIdx.count > 1 {
                shuffledIdx.swapAt(0, 1)
            }
            currentOrderDisplayMapping = shuffledIdx
            currentOrderDisplayLabels = shuffledIdx.map { card.options[$0].text(lang) }
            // Solution in display indices: display index whose original index is 0, then 1, then 2...
            currentOrderSolution = card.options.indices.compactMap { orig in shuffledIdx.firstIndex(of: orig) }
            publicPrompt = card.prompt.text(lang)
            publicSubtext = L10n.t("Tap in order. Get all three right for 2 points.", "依次点选，顺序全对得 2 分", lang: lang)
            choices = currentOrderDisplayLabels.enumerated().map {
                UniversalChoiceDTO(id: $0.offset, label: $0.element, count: nil, isCorrect: false)
            }
            phase = .active

        case .flashMemory:
            let card = expansionDeck[roundIndex % max(1, expansionDeck.count)]
            let (fourIndices, vanishedOrigIdx, quizOrigIndices) = PartyRules.memoryQuiz(card)
            remainingItems = fourIndices.filter { $0 != vanishedOrigIdx }.map { card.options[$0].text(lang) }
            currentCorrectChoiceIndex = quizOrigIndices.firstIndex(of: vanishedOrigIdx) ?? 0
            studyItems = fourIndices.map { card.options[$0].text(lang) }
            choices = quizOrigIndices.enumerated().map { pos, orig in
                UniversalChoiceDTO(id: pos, label: card.options[orig].text(lang), count: nil, isCorrect: false)
            }
            interactionMode = "memory_study"
            publicPrompt = card.prompt.text(lang)
            publicSubtext = L10n.t("Memorize all 4 items in 8 seconds!", "全员 8 秒闪记这 4 个物品！", lang: lang)
            secondsLeft = ExpansionGame.flashMemory.timer ?? 8
            isTimerRunning = true
            phase = .study

        case .sketchRelay:
            relayGalleryIndex = 0
            relayStepIndex = 0
            relayChains = players.indices.map { index in
                LANRelayChain(
                    prompt: expansionDeck[index % expansionDeck.count].prompt.text(lang),
                    firstArtist: players[index].name,
                    interpreter: players[(index + 1) % players.count].name,
                    lastArtist: players[(index + 2) % players.count].name
                )
            }
            activatePartyStage(.relayDraw)

        case .drawAndGuess:
            interactionMode = "draw_canvas"
            nextDrawingWord()
            let guesser = players[PartyRules.drawingPartnerIndex(turn: roundIndex, players: players.count)]
            guesserID = guesser.id
            publicPrompt = L10n.t("\(spotlight.name) draws · \(guesser.name) guesses", "\(spotlight.name) 画 · \(guesser.name) 猜", lang: lang)
            publicSubtext = L10n.t("Keep going until time runs out.", "时间到才换画手。", lang: lang)
            secondsLeft = ExpansionGame.drawAndGuess.timer ?? 60
            isTimerRunning = true
            phase = .active

        default:
            break
        }

        publishBonjourMetadata()
    }

    private func handleTimerExpired() {
        if phase == .reveal && selectedGame == .drawAndGuess {
            nextRoundOrSummary()
        } else if phase == .study && selectedGame == .flashMemory {
            interactionMode = "single_choice"
            studyItems = remainingItems
            publicPrompt = L10n.t("What vanished?", "少了哪一个？", lang: lang)
            publicSubtext = studyItems.joined(separator: " · ")
            phase = .active
            SoundHapticsManager.shared.tap()
        } else if phase == .active {
            switch selectedGame {
            case .factDash, .drawAndGuess:
                revealRound()
            default:
                SoundHapticsManager.shared.timeUp()
            }
        }
    }

    // MARK: - Player Submissions & Live Drawing

    @discardableResult
    func submitAction(playerID: String, dto: UniversalSubmitDTO) -> String? {
        guard phase == .active, let idx = players.firstIndex(where: { $0.id == playerID }) else {
            return L10n.t("Not in active round.", "当前不在作答阶段。", lang: lang)
        }

        if usesPartyRounds {
            return submitPartyAction(dto, playerIndex: idx)
        }
        if selectedGame == .drawAndGuess {
            return submitDrawingAction(dto, index: idx)
        }
        guard dto.partyTurnID == partyTurnID else { return nil }
        if interactionMode == "final_guess" {
            guard playerID == spotlightPlayerID, dto.action == "final_guess" || dto.action == "pass_guess" else {
                return L10n.t("Wait for the last Imposter.", "请等待最后一名卧底猜词。", lang: lang)
            }
            if dto.action == "final_guess" {
                let guess = String((dto.textValue ?? "").prefix(100))
                guard !PromptTranslator.answerKey(guess).isEmpty else {
                    return L10n.t("Enter a guess.", "请输入猜测的词。", lang: lang)
                }
                stoleWin = PartyRules.guessedWord(guess, item: imposterDeck[roundIndex % imposterDeck.count],
                                                   displayed: currentImposterWord.word)
            }
            revealRound()
            return nil
        }
        let allowed: Bool
        switch interactionMode {
        case "imposter_vote", "player_vote": allowed = dto.action == "vote"
        case "ab_choice", "yes_no", "single_choice": allowed = dto.action == "choice"
        case "number_guess": allowed = dto.action == "number"
        case "order_cards": allowed = dto.action == "order"
        default: allowed = false
        }
        guard allowed else { return L10n.t("Wait for your turn.", "请等待你的回合。", lang: lang) }
        // A confirmed answer stays locked until the next round.
        if players[idx].hasSubmitted { return nil }

        switch dto.action {
        case "vote":
            guard let tid = dto.targetId,
                  players.contains(where: { $0.id == tid }),
                  (selectedGame != .imposter || (tid != playerID && tid != caughtImposterID && playerID != caughtImposterID && (revoteCandidateIDs == nil || revoteCandidateIDs!.contains(tid)))) else {
                return L10n.t("Invalid player selection.", "请选择有效玩家。", lang: lang)
            }
            players[idx].votedPlayerID = tid
            players[idx].hasSubmitted = true
            SoundHapticsManager.shared.tap()
            if players.allSatisfy({ $0.hasSubmitted || $0.id == caughtImposterID }) { revealRound() }

        case "choice":
            guard let cIdx = dto.choiceIndex, choices.contains(where: { $0.id == cIdx }) else {
                return L10n.t("Invalid choice.", "无效选项。", lang: lang)
            }
            players[idx].answerInt = cIdx
            players[idx].hasSubmitted = true
            SoundHapticsManager.shared.tap()
            if players.allSatisfy(\.hasSubmitted) { revealRound() }

        case "number":
            guard let num = dto.numberValue else {
                return L10n.t("Please enter a valid whole number.", "请输入有效的整数。", lang: lang)
            }
            players[idx].answerInt = num
            players[idx].hasSubmitted = true
            SoundHapticsManager.shared.tap()
            if players.allSatisfy(\.hasSubmitted) { revealRound() }

        case "order":
            guard let ord = dto.orderIndices, ord.count == choices.count, Set(ord) == Set(choices.map(\.id)) else {
                return L10n.t("Please rank all 3 items.", "请把 3 张卡都排好顺序。", lang: lang)
            }
            players[idx].answerOrder = ord
            players[idx].hasSubmitted = true
            SoundHapticsManager.shared.tap()
            if players.allSatisfy(\.hasSubmitted) { revealRound() }

        default:
            return "Unknown action"
        }
        return nil
    }

    private func nextDrawingWord() {
        drawingIndex = PartyRules.nextDrawingCard(&expansionDeck, after: drawingIndex)
        dealtCount = drawingIndex + 1
        currentSecretWord = expansionDeck[drawingIndex].prompt.text(lang)
        partyTurnID = UUID().uuidString
        strokes.removeAll()
        for i in players.indices { clearPlayerRoundState(index: i) }
    }

    private func submitDrawingAction(_ dto: UniversalSubmitDTO, index: Int) -> String? {
        guard dto.partyTurnID == partyTurnID else { return nil }
        let player = players[index]
        let correctGuesser: String?
        if player.id == spotlightPlayerID {
            switch dto.action {
            case "skip": correctGuesser = nil
            case "solved" where players.count == 2 && !strokes.isEmpty:
                correctGuesser = guesserID
            default: return nil
            }
        } else {
            guard player.id == guesserID, dto.action == "guess", let text = dto.textValue else { return nil }
            let guess = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
            guard !PromptTranslator.answerKey(guess).isEmpty else { return nil }
            players[index].answerText = guess
            let prompt = expansionDeck[drawingIndex].prompt
            guard PromptTranslator.acceptsDrawingAnswer(guess, english: prompt.en, chinese: prompt.zh,
                                                  displayed: currentSecretWord) else { return nil }
            correctGuesser = player.id
        }
        if let winner = players.first(where: { $0.id == correctGuesser }) {
            drawingsSolved += 1
            // In co-op, record each solved word once under its artist.
            for i in players.indices where players[i].id == spotlightPlayerID || (players.count > 2 && players[i].id == winner.id) {
                players[i].score += 1
            }
            publicSubtext = players.count == 2
                ? L10n.t("Team +1 · \(currentSecretWord)", "团队 +1 · \(currentSecretWord)", lang: lang)
                : L10n.t("\(winner.name) guessed \(currentSecretWord)! +1 each", "\(winner.name) 猜中「\(currentSecretWord)」！双方各 +1", lang: lang)
        } else {
            publicSubtext = L10n.t("Skipped: \(currentSecretWord)", "已跳过「\(currentSecretWord)」", lang: lang)
        }
        SoundHapticsManager.shared.roundResult(.drawAndGuess, feedback: correctGuesser == nil ? .miss : .success)
        nextDrawingWord()
        return nil
    }

    func applyDraw(playerID: String, dto: UniversalDrawDTO) {
        guard phase == .active, selectedGame == .drawAndGuess,
              playerID == spotlightPlayerID, dto.turnID == partyTurnID else { return }

        switch dto.op {
        case "stroke":
            if let stroke = dto.stroke, isValidRelayStroke(stroke) {
                strokes.append(stroke)
                if strokes.count > 120 { strokes.removeFirst(strokes.count - 120) }
            }
        case "undo":
            if !strokes.isEmpty { strokes.removeLast() }
        case "clear":
            strokes.removeAll()
        default:
            break
        }
    }

    // MARK: - Reveal & Scoring

    // A new ballot keeps the original word and roles, but invalidates delayed submissions.
    private func repeatBallot(prompt: String, revote: Bool, candidates: Set<String>? = nil) {
        for i in players.indices { clearPlayerRoundState(index: i) }
        partyTurnID = UUID().uuidString
        isRevote = revote
        revoteCandidateIDs = revote ? candidates : nil
        publicPrompt = prompt
        publicSubtext = revote
            ? L10n.t("Vote only among tied players. Another tie lets the Imposters escape.", "仅在平票玩家中重投一次，若再次平票则卧底获胜。", lang: lang)
            : L10n.t("Keep the same word. The caught player sits out.", "原题不变，已出局的玩家不再参与投票。", lang: lang)
        secondsLeft = 60
        isTimerRunning = true
        SoundHapticsManager.shared.tap()
    }

    func revealRound() {
        guard phase == .active || phase == .study else { return }
        isTimerRunning = false
        if usesPartyRounds {
            advancePartyStage()
            return
        }

        switch selectedGame {
        case .imposter:
            var tally: [String: Int] = [:]
            for p in players { if let v = p.votedPlayerID { tally[v, default: 0] += 1 } }
            let high = tally.values.max() ?? 0
            let leaders = players.filter { high > 0 && tally[$0.id] == high }
            let names = leaders.map(\.name).joined(separator: "、")
            let ballot = players.filter { $0.id != caughtImposterID }.map {
                "\($0.name) \(tally[$0.id, default: 0])"
            }.joined(separator: " · ")
            if leaders.count > 1 && !isRevote {
                previousBallot.append(L10n.t("Tie · \(ballot)", "平票 · \(ballot)", lang: lang))
                repeatBallot(prompt: L10n.t("Tie between \(names). Vote again.", "\(names) 并列最高票，请重新投票。", lang: lang), revote: true, candidates: Set(leaders.map(\.id)))
                return
            }
            let caught = leaders.count == 1 && imposterIDs.contains(leaders[0].id)
            if caught && imposterIDs.count > 1 && caughtImposterID == nil {
                caughtImposterID = leaders[0].id
                previousBallot.append(L10n.t("Caught \(names) · \(ballot)", "已抓到 \(names) · \(ballot)", lang: lang))
                repeatBallot(prompt: L10n.t("\(names) was an Imposter. Find the other one!", "\(names) 是卧底！请继续投出另一名卧底。", lang: lang), revote: false)
                return
            }
            if caught && allowImposterGuess && interactionMode != "final_guess" {
                spotlightPlayerID = leaders[0].id
                partyTurnID = UUID().uuidString
                interactionMode = "final_guess"
                publicPrompt = L10n.t("\(names) has one last guess", "\(names) 有一次猜词翻盘的机会", lang: lang)
                publicSubtext = L10n.t("Keep the word secret until the result.", "揭晓前不要说出题目。", lang: lang)
                secondsLeft = 0
                return
            }
            revealPositive = caught && !stoleWin
            if revealPositive {
                for i in players.indices where !imposterIDs.contains(players[i].id) { players[i].score += 1 }
                revealHeadline = L10n.t("Civilians Win!", "普通玩家获胜！", lang: lang)
                revealReason = imposterIDs.count > 1
                    ? L10n.t("You found both Imposters.", "两名卧底都被找到了。", lang: lang)
                    : L10n.t("You voted out \(names).", "大家成功找出了 \(names)。", lang: lang)
            } else {
                for i in players.indices where imposterIDs.contains(players[i].id) { players[i].score += 2 }
                let outcome = leaders.count > 1
                    ? L10n.t("Tied again. Nobody was voted out.", "再次平票，无人出局。", lang: lang)
                    : (names.isEmpty ? L10n.t("No one was voted out.", "无人出局。", lang: lang)
                       : L10n.t("You voted out \(names), a civilian.", "大家投出的 \(names) 是普通玩家。", lang: lang))
                revealHeadline = L10n.t(imposterIDs.count > 1 ? "Imposters Win!" : "Imposter Wins!", "卧底获胜！", lang: lang)
                revealReason = stoleWin
                    ? L10n.t("The last Imposter guessed the word!", "最后一名卧底猜中秘密词，成功翻盘！", lang: lang)
                    : outcome
            }
            revealLines = previousBallot + players.map { p in
                let role = imposterIDs.contains(p.id) ? L10n.t("Imposter", "卧底", lang: lang) : L10n.t("Civilian", "平民", lang: lang)
                let detail = p.id == caughtImposterID ? L10n.t("Already out", "已出局", lang: lang)
                    : "\(tally[p.id, default: 0]) \(L10n.t("votes", "票", lang: lang))"
                return "\(p.name)（\(role)）· \(detail)"
            }

        case .mostLikelyTo:
            let tally = PartyRules.tally(players.compactMap(\.votedPlayerID))
            let maxV = tally.values.max() ?? 0
            let winners = maxV > 0 ? players.filter { tally[$0.id, default: 0] == maxV } : []
            for i in players.indices { players[i].score += tally[players[i].id, default: 0] }
            let winNames = winners.map(\.name).joined(separator: "、")
            revealPositive = true
            revealHeadline = winNames.isEmpty ? L10n.t("No Votes Cast", "无人投票", lang: lang) : winNames
            revealReason = publicPrompt
            revealLines = players.sorted { tally[$0.id, default: 0] > tally[$1.id, default: 0] }.map {
                "\($0.name)：\(tally[$0.id, default: 0]) \(L10n.t("votes", "票", lang: lang))"
            }

        case .wouldYouRather:
            let countA = players.filter { $0.answerInt == 0 }.count
            let countB = players.filter { $0.answerInt == 1 }.count
            let namesA = players.filter { $0.answerInt == 0 }.map(\.name).joined(separator: "、")
            let namesB = players.filter { $0.answerInt == 1 }.map(\.name).joined(separator: "、")
            choices = [
                UniversalChoiceDTO(id: 0, label: choices[0].label, count: countA, isCorrect: countA >= countB),
                UniversalChoiceDTO(id: 1, label: choices[1].label, count: countB, isCorrect: countB >= countA)
            ]
            revealPositive = true
            revealHeadline = L10n.t("A: \(countA) vs B: \(countB)", "A 派 \(countA) 人 vs B 派 \(countB) 人", lang: lang)
            revealReason = L10n.t("See who stood on which side!", "看看大家各自站了哪一边！", lang: lang)
            revealLines = [
                "A · \(choices[0].label)（\(countA)）：\(namesA.isEmpty ? "—" : namesA)",
                "B · \(choices[1].label)（\(countB)）：\(namesB.isEmpty ? "—" : namesB)"
            ]

        case .neverHaveIEver:
            var confessors: [String] = []
            for i in players.indices {
                if players[i].answerInt == 1 {
                    players[i].fingers = PartyRules.fingersLeft(players[i].fingers, hasDoneIt: true)
                    confessors.append(players[i].name)
                }
            }
            revealPositive = true
            revealHeadline = confessors.isEmpty
                ? L10n.t("Nobody has", "大家都没做过", lang: lang)
                : L10n.t("\(confessors.count) Confessed!", "\(confessors.count) 人坦白做过！", lang: lang)
            revealReason = publicPrompt
            revealLines = players.map { p in
                guard p.hasSubmitted else { return "\(p.name) · " + L10n.t("No answer", "未作答", lang: lang) }
                let tag = p.answerInt == 1 ? L10n.t("🙋 Did it", "🙋 做过 (-1)", lang: lang) : L10n.t("🙅 Never", "🙅 没做过", lang: lang)
                return "\(p.name)：\(tag) · ✋ \(p.fingers)"
            }

        case .roomSync:
            let picks = players.compactMap(\.answerInt)
            let matches = PartyRules.matches(picks)
            let tiedTop = PartyRules.hasTiedPlurality(picks)
            let counts = PartyRules.tally(picks)
            choices = choices.map { c in
                UniversalChoiceDTO(id: c.id, label: c.label, count: counts[c.id, default: 0], isCorrect: matches.contains(c.id))
            }
            for i in players.indices {
                if let vote = players[i].answerInt, matches.contains(vote) { players[i].score += 1 }
            }
            revealPositive = !matches.isEmpty
            revealHeadline = revealPositive
                ? L10n.t("It’s a match!", "找到默契了！", lang: lang)
                : (tiedTop ? L10n.t("Top vote tied — 0 pts", "最高票平手，无人得分", lang: lang) : L10n.t("Everyone picked differently", "大家的答案都不同", lang: lang))
            revealReason = publicPrompt
            revealLines = choices.map { "\($0.label) · \($0.count ?? 0)" }

        case .closestCall:
            let submitted = players.compactMap { p -> (UniversalLANPlayer, Int, UInt)? in
                guard let v = p.answerInt else { return nil }
                return (p, v, ExpansionGame.estimateDistance(v, from: currentTargetNumber))
            }.sorted { $0.2 < $1.2 }

            let bestDist = submitted.first?.2
            var winners: [String] = []
            for entry in submitted where entry.2 == bestDist {
                let pts = PartyRules.estimatePoints(distance: entry.2, closest: bestDist)
                if let i = players.firstIndex(where: { $0.id == entry.0.id }) {
                    players[i].score += pts
                    winners.append("\(entry.0.name) (+\(pts))")
                }
            }
            revealPositive = !winners.isEmpty
            revealHeadline = L10n.t("Exact Answer: \(currentTargetNumber)", "真实答案：\(currentTargetNumber)", lang: lang)
            revealReason = winners.isEmpty
                ? L10n.t("No estimates submitted.", "没人提交数字。", lang: lang)
                : L10n.t("Closest: \(winners.joined(separator: ", "))", "最接近的是 \(winners.joined(separator: "、"))", lang: lang)
            revealLines = submitted.map { "\( $0.0.name )：\( $0.1 )（\(L10n.t("off by", "相差", lang: lang)) \( $0.2 )）" }

        case .factDash, .flashMemory:
            var winners: [String] = []
            for i in players.indices {
                if players[i].answerInt == currentCorrectChoiceIndex {
                    players[i].score += 1
                    winners.append(players[i].name)
                }
            }
            let rightLabel = choices.first(where: { $0.id == currentCorrectChoiceIndex })?.label ?? ""
            choices = choices.map { c in
                let cnt = players.filter { $0.answerInt == c.id }.count
                return UniversalChoiceDTO(id: c.id, label: c.label, count: cnt, isCorrect: c.id == currentCorrectChoiceIndex)
            }
            revealPositive = !winners.isEmpty
            revealHeadline = L10n.t("Answer: \(rightLabel)", "正确答案：\(rightLabel)", lang: lang)
            revealReason = winners.isEmpty
                ? L10n.t("Nobody got it right", "这题没人答对", lang: lang)
                : L10n.t("Correct (+1): \(winners.joined(separator: ", "))", "答对得分（+1）：\(winners.joined(separator: "、"))", lang: lang)
            revealLines = players.map { p in
                let ok = p.answerInt == currentCorrectChoiceIndex
                return "\(p.name)：\(ok ? "✅ +1" : "❌")"
            }

        case .orderUp:
            var winners: [String] = []
            for i in players.indices {
                if players[i].answerOrder == currentOrderSolution {
                    players[i].score += 2
                    winners.append(players[i].name)
                }
            }
            let correctText = currentOrderSolution.compactMap { idx in
                currentOrderDisplayLabels.indices.contains(idx) ? currentOrderDisplayLabels[idx] : nil
            }.joined(separator: " → ")
            revealPositive = !winners.isEmpty
            revealHeadline = L10n.t("Right Order", "正确顺序揭晓", lang: lang)
            revealReason = correctText
            revealLines = players.map { p in
                let ok = p.answerOrder == currentOrderSolution
                return "\(p.name)：\(ok ? "✅ +2" : "❌")"
            }

        case .drawAndGuess:
            revealPositive = drawingsSolved > 0
            revealHeadline = L10n.t("\(drawingsSolved) guessed", "猜中 \(drawingsSolved) 题", lang: lang)
            revealReason = L10n.t("Answer: \(currentSecretWord)", "答案是「\(currentSecretWord)」", lang: lang)
            if roundIndex + 1 < totalRounds {
                revealLines.append(L10n.t("Next artist: \(secondaryName)", "下一位画手是 \(secondaryName)", lang: lang))
            }
            secondsLeft = 3
            isTimerRunning = true

        default:
            break
        }

        let feedback: SoundHapticsManager.RoundFeedback
        if revealPositive {
            feedback = .success
        } else {
            switch selectedGame {
            case .imposter:
                feedback = .setback
            default:
                feedback = .miss
            }
        }
        SoundHapticsManager.shared.roundResult(selectedGame, feedback: feedback)
        phase = .reveal
        publishBonjourMetadata()
    }

    private var spotlightName: String {
        players.first(where: { $0.id == spotlightPlayerID })?.name ?? ""
    }

    private var secondaryName: String {
        players.first(where: { $0.id == secondaryPlayerID })?.name ?? ""
    }

    // MARK: - Parallel Relay

    private var totalRelaySteps: Int {
        max(3, relayChains.count)
    }

    private func activatePartyStage(_ stage: LANPartyStage) {
        for i in players.indices { clearPlayerRoundState(index: i) }
        partyTurnID = UUID().uuidString
        interactionMode = stage.rawValue
        secondsLeft = stage.seconds
        isTimerRunning = secondsLeft > 0
        phase = .active

        let stepNum = relayStepIndex + 1
        let total = totalRelaySteps
        switch stage {
        case .relayDraw:
            publicPrompt = L10n.t("\(stepNum) of \(total) · Draw your word", "\(stepNum) / \(total) · 画出你的题目", lang: lang)
            publicSubtext = L10n.t("Keep your prompt secret. The next player sees only your drawing.", "不要说出题目，下一位只能看到你的画。", lang: lang)
        case .relayGuess:
            publicPrompt = L10n.t("\(stepNum) of \(total) · Describe the drawing", "\(stepNum) / \(total) · 猜猜画了什么", lang: lang)
            publicSubtext = L10n.t("Write a short caption for the drawing you received.", "用一句短话描述你收到的画。", lang: lang)
        case .relayRedraw:
            publicPrompt = L10n.t("\(stepNum) of \(total) · Draw the caption", "\(stepNum) / \(total) · 把猜测再画一遍", lang: lang)
            publicSubtext = L10n.t("Draw the guess you received. Compare all versions at the end.", "只按上一位的猜测重画，最后一起回顾完整接力。", lang: lang)
        default:
            break
        }
    }

    private func relayChainIndex(for playerIndex: Int, stage: LANPartyStage) -> Int {
        guard !relayChains.isEmpty else { return 0 }
        let offset = relayStepIndex % relayChains.count
        return (playerIndex + relayChains.count - offset) % relayChains.count
    }

    private func submitPartyAction(_ dto: UniversalSubmitDTO, playerIndex: Int) -> String? {
        guard dto.partyTurnID == partyTurnID, let stage = LANPartyStage(rawValue: interactionMode) else {
            return L10n.t("That turn ended. Try the current one.", "这一环节已结束，请继续当前环节。", lang: lang)
        }
        guard !players[playerIndex].hasSubmitted else { return nil }

        switch (stage, dto.action) {
        case (.relayDraw, "relay_drawing"), (.relayRedraw, "relay_drawing"):
            guard let drawing = dto.drawing, !drawing.isEmpty,
                  drawing.count <= 80, drawing.allSatisfy(isValidRelayStroke) else {
                return L10n.t("Add a drawing before submitting.", "画好后再提交。", lang: lang)
            }
            let index = relayChainIndex(for: playerIndex, stage: stage)
            if relayStepIndex == 0 { relayChains[index].firstDrawing = drawing }
            else { relayChains[index].lastDrawing = drawing }
            relayChains[index].steps.append(LANRelayStep(id: relayStepIndex, author: players[playerIndex].name, kind: "drawing", drawing: drawing, caption: nil))

        case (.relayGuess, "relay_caption"):
            guard let caption = partyText(dto.textValue) else {
                return L10n.t("Enter a short caption.", "请写一句简短描述。", lang: lang)
            }
            let index = relayChainIndex(for: playerIndex, stage: stage)
            if relayStepIndex == 1 { relayChains[index].caption = caption }
            relayChains[index].steps.append(LANRelayStep(id: relayStepIndex, author: players[playerIndex].name, kind: "caption", drawing: nil, caption: caption))

        default:
            return L10n.t("That action is unavailable this turn.", "本环节不能进行这个操作。", lang: lang)
        }
        players[playerIndex].hasSubmitted = true
        SoundHapticsManager.shared.tap()
        if players.allSatisfy(\.hasSubmitted) {
            advancePartyStage()
        }
        return nil
    }

    private func partyText(_ input: String?) -> String? {
        let text = (input ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || text.count > 80 ? nil : text
    }

    private func isValidRelayStroke(_ stroke: LANDrawStroke) -> Bool {
        stroke.id.count <= 64
            && stroke.colorHex.first == "#"
            && stroke.colorHex.count == 7
            && stroke.colorHex.dropFirst().allSatisfy { "0123456789abcdefABCDEF".contains($0) }
            && (2...48).contains(stroke.points.count)
            && stroke.points.allSatisfy { $0.count == 2 && $0.allSatisfy { (0...1).contains($0) } }
            && (0.002...0.10).contains(stroke.width ?? 0.015)
    }

    private func advancePartyStage() {
        switch LANPartyStage(rawValue: interactionMode) {
        case .relayDraw, .relayGuess, .relayRedraw:
            guard relayChains.allSatisfy({ $0.steps.count > relayStepIndex }) else { return }
            if relayStepIndex + 1 < totalRelaySteps {
                relayStepIndex += 1
                activatePartyStage(relayStepIndex.isMultiple(of: 2) ? .relayRedraw : .relayGuess)
            } else {
                interactionMode = LANPartyStage.relayGallery.rawValue
                revealPositive = true
                revealHeadline = L10n.t("The Relay Gallery", "接力画廊", lang: lang)
                revealReason = L10n.t("See how each idea changed as it went around the table.", "一起看看每个题目传了一圈后变成了什么。", lang: lang)
                finishPartyRound()
            }
        default:
            break
        }
    }

    private func finishPartyRound() {
        isTimerRunning = false
        phase = .reveal
        SoundHapticsManager.shared.roundResult(selectedGame, feedback: revealPositive ? .success : .miss)
        publishBonjourMetadata()
    }

    func moveRelayGallery(by offset: Int) {
        guard phase == .reveal, selectedGame == .sketchRelay,
              relayChains.indices.contains(relayGalleryIndex + offset) else { return }
        relayGalleryIndex += offset
        SoundHapticsManager.shared.tap()
    }

    private func projectPartyRound(forPlayerID id: String?, hostDisplay: Bool) -> LANPartyRoundDTO? {
        guard usesPartyRounds, phase == .active || phase == .reveal || phase == .summary,
              let stage = LANPartyStage(rawValue: interactionMode) else { return nil }
        let playerIndex = players.firstIndex { $0.id == id }
        guard playerIndex != nil || hostDisplay else { return nil }
        if phase == .summary {
            return LANPartyRoundDTO(id: partyTurnID, stage: .complete)
        }

        var data = LANPartyRoundDTO(id: partyTurnID, stage: stage)
        if selectedGame == .sketchRelay {
            if phase == .reveal {
                data.chain = relayChains[relayGalleryIndex]
                data.galleryIndex = relayGalleryIndex
                data.galleryCount = relayChains.count
            } else if let playerIndex {
                let chain = relayChains[relayChainIndex(for: playerIndex, stage: stage)]
                switch stage {
                case .relayDraw: data.prompt = chain.prompt
                case .relayGuess: data.drawing = chain.steps.last(where: { $0.kind == "drawing" })?.drawing ?? chain.firstDrawing
                case .relayRedraw: data.prompt = chain.steps.last(where: { $0.kind == "caption" })?.caption ?? chain.caption
                default: break
                }
            }
        }
        return data
    }

    // MARK: - HTTP Router

    private func route(request: LANPartyServer.HTTPRequest) -> LANPartyServer.HTTPResponse {
        switch (request.method, request.path) {
        case ("GET", "/"):
            return .html(Self.universalMobileHTML)
        case ("GET", "/detective.png"):
            return .detectiveArt()
        case ("GET", "/host-avatar.png"):
            return .playerAvatar(hostAvatar)
        case ("GET", "/player-avatar.png"):
            guard let id = request.query["id"], let avatar = PlayerAvatar(rawValue: id) else { return .notFound() }
            return .playerAvatar(avatar)
        case ("POST", "/api/profile"):
            return LANProfiles.edit(request.body, inLobby: phase == .lobby, tokens: tokenToPlayerID,
                                    players: &players, lang: lang)

        case ("POST", "/api/join"):
            guard let dto = try? JSONDecoder().decode(JoinRequestDTO.self, from: request.body) else {
                return .badRequest("Invalid JSON")
            }
            return handleJoin(dto)

        case ("POST", "/api/leave"):
            if let dto = try? JSONDecoder().decode(LANLeaveRequestDTO.self, from: request.body),
               let playerID = tokenToPlayerID[dto.token] {
                removePlayer(id: playerID)
            }
            return .json(["ok": true])

        case ("GET", "/api/state"):
            let token = request.query["token"] ?? ""
            return .json(buildClientState(forToken: token))

        case ("POST", "/api/submit"):
            guard let dto = try? JSONDecoder().decode(UniversalSubmitDTO.self, from: request.body),
                  let pid = tokenToPlayerID[dto.token] else {
                return .badRequest("Invalid player")
            }
            if let err = submitAction(playerID: pid, dto: dto) {
                return .badRequest(err)
            }
            return .json(buildClientState(forToken: dto.token))

        case ("POST", "/api/draw"):
            guard let dto = try? JSONDecoder().decode(UniversalDrawDTO.self, from: request.body),
                  let pid = tokenToPlayerID[dto.token] else {
                return .badRequest("Invalid player")
            }
            applyDraw(playerID: pid, dto: dto)
            return .json(buildClientState(forToken: dto.token))

        default:
            return .notFound()
        }
    }

    private func handleJoin(_ dto: JoinRequestDTO) -> LANPartyServer.HTTPResponse {
        let cleanName = String(dto.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !cleanName.isEmpty else {
            return .badRequest(L10n.t("Please enter a nickname.", "请先输入昵称。", lang: lang))
        }
        let isApp = (dto.clientType == "app")

        if let existingToken = dto.token,
           let pid = tokenToPlayerID[existingToken],
           let idx = players.firstIndex(where: { $0.id == pid }) {
            players[idx].lastSeen = Date().timeIntervalSince1970
            if isApp { players[idx].isNativeApp = true }
            if phase == .lobby {
                let others = players.filter { $0.id != pid }.map(\.name)
                players[idx].name = LANProfiles.availableName(cleanName, among: others)
                if let avatar = dto.avatar { players[idx].avatar = avatar }
            }
            publishBonjourMetadata()
            return .json(JoinResponseDTO(token: existingToken, playerId: pid, name: players[idx].name))
        }

        guard phase == .lobby else {
            return .badRequest(L10n.t("Round in progress. Wait for lobby!", "本局游戏进行中，请等房主回到大厅再加入！", lang: lang))
        }
        guard players.count < 12 else {
            return .badRequest(L10n.t("Room is full (max 12).", "房间已满（最多 12 人）。", lang: lang))
        }

        let finalName = LANProfiles.availableName(cleanName, among: players.map(\.name))
        let avatar = dto.avatar ?? PlayerAvatar.allCases.first { option in
            !players.contains { $0.avatar == option }
        } ?? .king

        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let pid = "p-\(UUID().uuidString.prefix(8))"
        players.append(UniversalLANPlayer(
            id: pid,
            name: finalName,
            avatar: avatar,
            isHostDevice: false,
            isNativeApp: isApp,
            lastSeen: Date().timeIntervalSince1970
        ))
        tokenToPlayerID[token] = pid
        publishBonjourMetadata()
        SoundHapticsManager.shared.tap()
        return .json(JoinResponseDTO(token: token, playerId: pid, name: finalName))
    }

    func buildClientState(forToken token: String) -> UniversalClientStateDTO {
        let now = Date().timeIntervalSince1970
        let pid = tokenToPlayerID[token]
        if let pid, let idx = players.firstIndex(where: { $0.id == pid }) {
            players[idx].lastSeen = now
        }
        return projectClientState(forPlayerID: pid)
    }

    func buildClientStateForHost() -> UniversalClientStateDTO {
        projectClientState(forPlayerID: hostPlayerID, hostDisplay: true)
    }

    func buildPublicClientState() -> UniversalClientStateDTO {
        projectClientState(forPlayerID: nil, hostDisplay: true)
    }

    private func resultDetail(for player: UniversalLANPlayer) -> String? {
        if selectedGame == .imposter {
            return imposterIDs.contains(player.id) ? L10n.t("Imposter", "卧底", lang: lang) : L10n.t("Civilian", "平民", lang: lang)
        }
        let missed = L10n.t("No answer", "未作答", lang: lang)
        switch selectedGame {
        case .wouldYouRather:
            guard let index = player.answerInt else { return missed }
            return index == 0 ? "A" : "B"
        case .neverHaveIEver:
            guard let index = player.answerInt else { return missed }
            return index == 1 ? L10n.t("I have · −1", "做过 · −1", lang: lang) : L10n.t("Never", "没做过", lang: lang)
        case .roomSync:
            guard let choice = choices.first(where: { $0.id == player.answerInt }) else { return missed }
            return (choice.isCorrect ? "+1 · " : "") + choice.label
        case .closestCall:
            guard let number = player.answerInt else { return missed }
            let distance = ExpansionGame.estimateDistance(number, from: currentTargetNumber)
            return L10n.t("\(number) · off by \(distance)", "\(number) · 相差 \(distance)", lang: lang)
        case .factDash, .flashMemory:
            guard let index = player.answerInt else { return missed }
            return index == currentCorrectChoiceIndex ? "+1" : L10n.t("Incorrect", "答错", lang: lang)
        case .orderUp:
            guard player.hasSubmitted else { return missed }
            return player.answerOrder == currentOrderSolution ? "+2" : L10n.t("Incorrect", "顺序不对", lang: lang)
        default: return nil
        }
    }

    private func projectClientState(forPlayerID pid: String?, hostDisplay: Bool = false) -> UniversalClientStateDTO {
        let now = Date().timeIntervalSince1970
        let me = pid.flatMap { id in players.first(where: { $0.id == id }) }
        var voteCounts: [String: Int] = [:]
        if phase == .reveal {
            for p in players { if let tid = p.votedPlayerID { voteCounts[tid, default: 0] += 1 } }
        }

        let publicPlayers = players.map { p in
            UniversalPlayerDTO(
                id: p.id,
                name: p.name,
                isHost: p.isHostDevice,
                avatar: p.avatar,
                isNativeApp: p.isNativeApp,
                isOnline: p.isOnline(at: now),
                score: p.score,
                fingers: p.fingers,
                hasSubmitted: p.hasSubmitted,
                revealDetail: phase == .reveal ? resultDetail(for: p) : nil,
                votesReceived: voteCounts[p.id, default: 0],
                isHighlighted: (phase == .reveal && selectedGame == .imposter && imposterIDs.contains(p.id))
            )
        }

        // Private per-player secret fields
        var privBadge: String? = nil
        var privEvil = false
        var privTitle: String? = nil
        var privSub: String? = nil

        if let me, phase == .active, interactionMode != "final_guess" {
            if selectedGame == .imposter {
                if imposterIDs.contains(me.id) {
                    privBadge = L10n.t("IMPOSTER", "你是卧底", lang: lang)
                    privEvil = true
                    privTitle = L10n.t("Imposter", "你是卧底", lang: lang)
                    privSub = imposterShowHint
                        ? currentImposterWord.category
                        : L10n.t("No hint — listen carefully!", "无提示词，仔细听大家发言！", lang: lang)
                } else {
                    privBadge = L10n.t("CIVILIAN", "平民身份", lang: lang)
                    privEvil = false
                    privTitle = currentImposterWord.word
                    privSub = currentImposterWord.category
                }
            } else if me.id == spotlightPlayerID {
                switch selectedGame {
                case .drawAndGuess:
                    privBadge = L10n.t("DRAW THIS WORD", "只有画手能看的词", lang: lang)
                    privTitle = currentSecretWord
                    privSub = L10n.t("Draw on the canvas below — everyone watches live!", "在下方画板作画，大家手机上会实时看到！", lang: lang)
                default:
                    break
                }
            }
        }

        let isDraw = selectedGame == .drawAndGuess
        let canDraw = isDraw && phase == .active && (me?.id == spotlightPlayerID)
        let packObj = QuestionBank.packs(for: selectedGame).first(where: { $0.id == selectedPackID })
        let packTitle = packObj.map { $0.localizedTitle(lang) } ?? ""

        var mySel: String? = nil
        if let me, me.hasSubmitted {
            if let vid = me.votedPlayerID, let target = players.first(where: { $0.id == vid }) {
                mySel = target.name
            } else if let n = me.answerInt, selectedGame == .closestCall {
                mySel = String(n)
            } else if let c = me.answerInt, let ch = choices.first(where: { $0.id == c }) {
                mySel = ch.label
            } else if !me.answerOrder.isEmpty {
                mySel = me.answerOrder.compactMap { i in choices.first(where: { $0.id == i })?.label }.joined(separator: " → ")
            }
        }

        if isDraw, phase == .active, let me, !me.answerText.isEmpty { mySel = me.answerText }
        let revealingRoles = phase == .reveal && selectedGame == .imposter
        return UniversalClientStateDTO(
            cardHex: phase == .lobby ? nil : cardAvatar?.cardHex,
            secretWord: revealingRoles ? currentImposterWord.word : nil,
            ballotHistory: revealingRoles ? previousBallot : nil,
            phase: phase.rawValue,
            lang: lang.rawValue,
            roomCode: roomCode,
            gameId: selectedGame.rawValue,
            gameTitle: selectedGame.localizedTitle(lang),
            packId: selectedPackID,
            packTitle: packTitle,
            roundIndex: roundIndex + 1,
            totalRounds: usesPlayerTurns && phase == .lobby ? players.count * turnsPerPlayer : (phase == .reveal || phase == .summary) && isLastRound ? roundIndex + 1 : totalRounds,
            secondsLeft: secondsLeft,
            timerRunning: isTimerRunning,
            playerId: me?.id,
            playerName: me?.name,
            players: publicPlayers,
            interactionMode: interactionMode,
            spotlightPlayerId: spotlightPlayerID,
            spotlightPlayerName: spotlightName,
            secondaryPlayerName: secondaryName,
            publicPrompt: publicPrompt,
            publicSubtext: publicSubtext,
            choices: phase == .study ? [] : choices,
            studyItems: phase == .study || (phase == .active && selectedGame == .flashMemory) ? studyItems : [],
            privateBadge: privBadge,
            privateBadgeEvil: privEvil,
            privateTitle: privTitle,
            privateSubtitle: privSub,
            mySubmitted: phase == .active && interactionMode == "final_guess" ? false : (me?.hasSubmitted ?? false),
            mySelectionText: mySel,
            isDrawingGame: isDraw,
            canDraw: canDraw,
            guesserID: isDraw && phase == .active ? guesserID : nil,
            strokes: isDraw ? strokes : [],
            drawTurnID: isDraw ? partyTurnID : nil,
            standardTurnID: !isDraw && !usesPartyRounds && phase == .active ? partyTurnID : nil,
            caughtImposterID: phase == .active || revealingRoles ? caughtImposterID : nil,
            revoteCandidateIDs: phase == .active && isRevote ? revoteCandidateIDs.map(Array.init) : nil,
            isRepeatBallot: phase == .active && selectedGame == .imposter ? !previousBallot.isEmpty : nil,
            revealHeadline: phase == .reveal ? revealHeadline : nil,
            revealReason: phase == .reveal ? revealReason : nil,
            revealPositive: revealPositive,
            revealLines: phase == .reveal ? revealLines : [],
            partyRound: projectPartyRound(forPlayerID: pid, hostDisplay: hostDisplay)
        )
    }

    // MARK: - Browser room for players joining by QR code

    static let universalMobileHTML: String = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
    <title>TablePop — Local Room</title>
    <style>
      :root {
        --bg: #0E101C; --card: #191D2E; --stroke: rgba(255,255,255,0.11);
        --gold1: #FFD35E; --gold2: #FFA928; --goldInk: #1B1228;
        --text: #FFFFFF; --sub: rgba(255,255,255,0.68);
        --danger: #FF4D6D; --ok: #38E0A8;
      }
      * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
      body {
        margin: 0; padding: 0;
        background: radial-gradient(circle at 75% 8%, rgba(105,35,95,0.34), transparent 48%), var(--bg);
        color: var(--text);
        font-family: -apple-system, BlinkMacSystemFont, "SF Pro Rounded", "PingFang SC", sans-serif;
        min-height: 100vh; display: flex; flex-direction: column; align-items: center;
      }
      .wrap { width: 100%; max-width: 440px; padding: 16px 16px 36px; }
      .brand { text-align: center; font-weight: 900; font-size: 25px; letter-spacing: -0.4px; margin-bottom: 3px; }
      .brand span { color: var(--gold1); }
      .sub { text-align: center; color: var(--sub); font-size: 13px; margin-bottom: 14px; }
      #app[inert] { opacity: 0.55; }
      .card {
        background: var(--card); border: 1px solid var(--stroke); border-radius: 22px;
        padding: 17px; margin-bottom: 13px; box-shadow: 0 12px 28px rgba(0,0,0,0.34);
      }
      .title { font-size: 19px; font-weight: 800; margin: 0 0 8px; line-height: 1.3; }
      .muted { color: var(--sub); font-size: 13.5px; line-height: 1.45; margin: 0; }
      input[type="text"], input[type="number"] {
        width: 100%; padding: 14px 16px; border-radius: 16px;
        border: 1.5px solid rgba(255,211,94,0.45); background: rgba(255,255,255,0.07);
        color: #fff; font-size: 19px; font-weight: 800; text-align: center; outline: none; margin: 12px 0;
      }
      .btn {
        width: 100%; padding: 14px 18px; border-radius: 999px; border: none;
        background: linear-gradient(180deg, var(--gold1), var(--gold2)); color: var(--goldInk);
        font-size: 16.5px; font-weight: 900; box-shadow: 0 8px 20px rgba(255,211,94,0.26);
        cursor: pointer; margin-top: 6px;
      }
      .btn:disabled { opacity: 0.42; pointer-events: none; }
      .btn-ghost {
        width: 100%; padding: 12px 16px; border-radius: 999px;
        border: 1px solid var(--stroke); background: rgba(255,255,255,0.07);
        color: #fff; font-size: 15px; font-weight: 700; cursor: pointer; margin-top: 8px;
      }
      .btn-danger {
        width: 100%; padding: 13px 16px; border-radius: 999px; border: none;
        background: rgba(255,77,109,0.24); color: #FF8FA3; font-size: 15.5px; font-weight: 800; cursor: pointer; margin-top: 8px;
      }
      .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 9px; margin: 12px 0; }
      .stack { display: flex; flex-direction: column; gap: 9px; margin: 12px 0; }
      .choice {
        padding: 13px 12px; border-radius: 16px; background: rgba(255,255,255,0.06);
        border: 1.5px solid var(--stroke); color: #fff; font-weight: 800; font-size: 15px;
        text-align: center; cursor: pointer;
      }
      .choice.selected { background: rgba(255,211,94,0.20); border-color: var(--gold1); color: var(--gold1); }
      .choice.ok { background: rgba(56,224,168,0.20); border-color: var(--ok); color: #7AF5CA; }
      .pill { display: inline-block; padding: 4px 11px; border-radius: 999px; font-size: 12px; font-weight: 800; margin-bottom: 8px; }
      .pill-evil { background: rgba(255,77,109,0.22); color: #FF8599; border: 1px solid rgba(255,77,109,0.5); }
      .pill-ok { background: rgba(56,224,168,0.18); color: #6BF2C4; border: 1px solid rgba(56,224,168,0.45); }
      .pill-gold { background: rgba(255,211,94,0.18); color: #FFD35E; border: 1px solid rgba(255,211,94,0.45); }
      .wrap.voting { padding: 12px 18px env(safe-area-inset-bottom, 0px); }
      .voting .brand, .voting .sub { display:none; }
      .vote-screen { display:flex; flex-direction:column; min-height:calc(100vh - 12px); min-height:calc(100dvh - 12px - env(safe-area-inset-bottom, 0px)); }
      .vote-top { display:flex; align-items:center; gap:10px; min-height:44px; margin-bottom:22px; }
      .vote-top b { flex:1; overflow:hidden; white-space:nowrap; text-overflow:ellipsis; font-size:16px; }
      .vote-top strong { font-size:24px; font-variant-numeric:tabular-nums; }
      .vote-top button { width:44px; height:44px; border:none; border-radius:50%; color:white; background:#ffffff1a; font-size:28px; }
      .vote-card { display:flex; flex-direction:column; align-items:center; justify-content:center; gap:12px;
        background:var(--round); color:#111114; border-radius:32px; padding:22px; text-align:center; }
      .vote-hand { flex:none; height:clamp(312px, 56vh, 480px); height:clamp(312px, 56svh, 480px); }
      .vote-round,.vote-eye,.vote-category { padding:0 16px; border:0; border-radius:99px; background:#11111414;
        font-size:16px; font-weight:750; color:inherit; line-height:34px; }
      .vote-round { background:#111114; color:white; }
      .vote-eye { display:flex; background:#ffffffc2; gap:8px; align-items:center; justify-content:center; width:124px; height:46px; flex:none; }
      .vote-word { display:flex; flex-direction:column; justify-content:center; align-items:center; gap:16px;
        flex:1; min-height:0; max-width:100%; overflow:auto; overflow-wrap:anywhere; font-size:clamp(30px,10vw,44px); font-weight:900; }
      .vote-word.long { font-size:clamp(21px,6vw,30px); line-height:1.25; }
      .vote-word > div { margin:auto; }
      .vote-category { display:table; margin:14px auto 0; line-height:1.35; padding:7px 15px; }
      .vote-help { text-align:center; margin:20px 8px; line-height:1.45; font-weight:650; }
      .vote-help .muted { margin-top:8px; font-weight:400; }
      .vote-eye.review { width:auto; min-width:154px; }
      .vote-word.review-name { justify-content:flex-start; font-size:clamp(20px,6vw,28px); }
      .vote-word.review-name img { width:58px; height:58px; }
      .vote-word.review-name .vote-category { margin-top:6px; }
      .vote-grid { display:grid; gap:10px; margin:18px 0; }
      .vote-option { min-height:68px; display:flex; gap:14px; align-items:center; text-align:left;
        padding:9px 16px; border:1px solid #ffffff1a; border-radius:18px; color:white; background:var(--card);
        font-size:18px; font-weight:750; overflow-wrap:anywhere; }
      .vote-option span { flex:1; }
      .vote-option::after { content:""; display:grid; place-items:center; width:22px; height:22px;
        border-radius:50%; border:2px solid #ffffff52; flex:none; }
      .vote-option[aria-pressed=true] { background:#ffd35e24; border-color:var(--gold1); box-shadow:inset 0 0 0 1px var(--gold1); }
      .vote-option[aria-pressed=true]::after { content:'✓'; background:var(--gold1); color:#111114; border-color:var(--gold1); }
      .suspect,.finish { text-align:center; overflow-wrap:anywhere; }
      .suspect img,.finish img { display:block; margin:0 auto 12px; }
      .suspect h1,.finish h1 { font-size:28px; margin:0 0 10px; }
      .finish { padding:26px; border-radius:28px; background:var(--card); margin-bottom:20px; }
      .finish h1 { font-size:32px; color:var(--gold1); }
      .finish p { line-height:1.5; color:#ffffffcb; }
      .finish hr { border:0; border-top:1px solid var(--stroke); margin:18px 0; }
      .finish h2 { font-size:20px; margin:8px 0; }
      .finish .trophy { width:64px; height:64px; fill:var(--gold1); margin-bottom:14px; filter:drop-shadow(0 4px 14px #ffd35e66); }
      .finish .profile-pic { border:3px solid white; }
      details summary { font-size:17px; font-weight:750; cursor:pointer; padding:14px 6px; }
      .score { display:flex; align-items:center; gap:12px; text-align:left; padding:10px 14px;
        border-radius:16px; background:var(--card); margin-bottom:10px; font-weight:700; overflow-wrap:anywhere; }
      .score span { flex:1; }
      .score small { display:block; color:var(--sub); margin-top:3px; }
      .score b { max-width:54%; text-align:right; font-size:15px; }
      .score.best b,.suspect em { color:var(--gold1); font-style:normal; }
      .prompt { background:var(--round); color:#111114; border-radius:32px; padding:24px 20px; text-align:center;
        display:flex; flex-direction:column; justify-content:center; align-items:center; gap:16px; width:100%;
        font-size:16px; font-weight:600; border:0; margin-bottom:12px; min-height:180px; overflow-wrap:anywhere; }
      .prompt h2 { font-size:clamp(23px,7vw,32px); font-weight:900; line-height:1.2; margin:0; }
      .prompt .muted,.prompt .party-header,.prompt .party-target { color:#111114ad; margin:0; }
      .prompt .grid { width:100%; }
      .prompt .memory { display:grid; place-items:center; padding:12px; min-height:68px;
        background:#ffffffc2; border-radius:16px; font-size:19px; }
      .prompt .profile-pic { border:3px solid white; }
      .prompt.tall { min-height:50vh; }
      .prompt.side { min-height:31vh; font-size:26px; font-weight:850; }
      .prompt.side.dimmed { opacity:0.55; }
      .prompt.side[aria-pressed=true] { box-shadow:inset 0 0 0 4px white; }
      .answer .choice { color:white; font-size:18px; font-weight:750; background:var(--card); border:0;
        width:100%; padding:14px 16px; border-radius:18px; min-height:58px; text-align:left; overflow-wrap:anywhere; }
      .answer .grid .choice { text-align:center; border-radius:99px; }
      .answer .choice.selected { background:var(--round); color:#111114; }
      .game-stage .btn { background:white; color:#111114; }
      .game-stage { min-height:calc(100dvh - 76px); display:flex; flex-direction:column; }
      .game-stage .timer { font-size:24px; margin-bottom:12px; color:white; }
      .draw-word { background:var(--round); color:#111114; padding:16px; border-radius:22px; font-size:26px; font-weight:900; text-align:center; margin:12px 0; }
      .vote-footer { position:sticky; bottom:0; z-index:1; margin-top:auto; padding:8px 0 max(12px,env(safe-area-inset-bottom)); background:var(--bg); }
      .vote-footer .btn-ghost { margin:0 0 8px; }
      .vote-footer .btn { margin:0; min-height:54px; font-size:18px; box-shadow:none; }
      .list-row {
        display: flex; align-items: center; justify-content: space-between;
        padding: 10px 12px; border-radius: 14px; background: rgba(255,255,255,0.05); margin-bottom: 7px;
      }
      .badge { font-size: 11.5px; font-weight: 800; padding: 4px 9px; border-radius: 999px; background: rgba(255,255,255,0.10); }
      .timer { text-align: center; font-size: 36px; font-weight: 900; font-variant-numeric: tabular-nums; color: var(--gold1); margin: 4px 0; }
      .err { color: #FF758F; font-size: 13px; text-align: center; min-height: 18px; margin-top: 6px; }
      canvas.board {
        width: 100%; height: 270px; background: #FFFDF7; border-radius: 18px;
        border: 0; touch-action: none; display: block; margin: 10px 0;
      }
      #lanCanvas { height: auto; aspect-ratio: 10 / 7; }
      .colors { display: flex; gap: 8px; justify-content: center; margin-bottom: 8px; }
      .swatch { width: 28px; height: 28px; border-radius: 50%; border: 2px solid transparent; cursor: pointer; }
      .swatch.active { border-color: #fff; transform: scale(1.15); }
      .party-header, .spectrum-labels, .spectrum-result {
        display: flex; justify-content: space-between; gap: 12px; margin-bottom: 10px;
      }
      .party-header { color:var(--sub); }
      .relay-step { padding:4px 0 14px; text-align:center; }
      .relay-step h2 { font-size:22px; margin:10px 0 6px; }
      .prompt .party-header { width:100%; }
      .vote-round { display:inline-block; }
      .vote-word .profile-pic { display:block; margin:0 auto; }
      .vote-word .profile-pic + br { display:none; }
      .party-target { color: var(--gold1); }
      .spectrum-labels { font-weight: 700; }
      .spectrum-labels span:last-child { text-align: right; }
      .spectrum-track {
        height: 9px; position: relative; margin: 14px 8px;
        border-radius: 8px; background: linear-gradient(90deg, #6DA4FF, #E2D0F7, #FFAC85);
      }
      .spectrum-marker {
        position: absolute; width: 17px; height: 17px; top: -4px;
        border-radius: 50%; transform: translateX(-50%); border: 2px solid var(--card);
      }
      .spectrum-marker.target { background: var(--gold1); }
      .spectrum-marker.team { background: #fff; }
      .party-slider { display: block; width: 100%; min-height: 44px; accent-color: var(--gold1); }
      canvas.relay-canvas, canvas.relay-preview { height: auto; aspect-ratio: 1; }
      canvas.relay-preview { touch-action: pan-y; }
      .relay-tools { display: flex; flex-wrap: wrap; gap: 8px; align-items: flex-end; }
      .relay-tools label { flex: 1; font-size: 13px; color: var(--sub); }
      .relay-tools select, .relay-tools .btn-ghost {
        display: block; width: 100%; min-height: 44px; border: 1px solid var(--stroke);
        border-radius: 10px; padding: 8px; color: var(--text); background: var(--card); font: inherit;
      }
      .relay-tools .btn-ghost { flex: 1; margin: 0; }
      \(LANWebConnection.profileStyle)
    </style>
    </head>
    <body>
      <div class="wrap" id="roomWrap">
        <div class="brand">Table<span>Pop</span></div>
        <div class="sub" id="subtitle">Party LAN Room</div>
        \(LANWebConnection.markup)
        <div id="app"></div>
      </div>

    <script>
    const TOKEN_KEY = 'pc_uni_token_v2';
    const NAME_KEY = 'pc_uni_name_v2';
    let token = localStorage.getItem(TOKEN_KEY) || '';
    let state = null;
    let draftVote = '';
    let pickingVote = false;
    let draftChoice = null;
    let draftNumber = '';
    let draftOrder = [];
    let hideSecret = false;
    let reviewTimer = null;
    function closeVoteReview() {
      clearTimeout(reviewTimer);
      reviewTimer = null;
    }
    function reviewVote() {
      if (!state.mySubmitted || !state.mySelectionText || document.hidden) return;
      if (reviewTimer !== null) closeVoteReview();
      else reviewTimer = setTimeout(() => { closeVoteReview(); render(true); }, 5000);
      render(true);
    }
    document.addEventListener?.('visibilitychange', () => {
      if (document.hidden && (isBallot(state) || reviewTimer !== null)) {
        closeVoteReview();
        hideSecret = true;
        render(true);
      }
    });
    let lastPhaseKey = '';
    let lastRenderSig = '';
    let brushColor = '#1E1630';
    let drawingPts = [];
    let isDrawingNow = false;

    function t(en, zh) { return (state && (state.lang === 'zh' || state.lang === 'zh-Hant')) ? zh : en; }
    \(LANWebConnection.script)

    function esc(s) {
      return String(s == null ? '' : s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;').replace(/'/g,'&#39;');
    }

    function acceptState(next) {
      const pk = `${next.playerId}:${next.phase}:${next.gameId}:${next.roundIndex}:${next.interactionMode}:${next.standardTurnID || next.drawTurnID || next.partyRound?.id}`;
      if (pk !== lastPhaseKey) {
        if (document.scrollingElement) document.scrollingElement.scrollTop = 0;
        closeVoteReview();
        pickingVote = false;
        draftVote = ''; draftChoice = null; draftNumber = ''; draftOrder = [];
        hideSecret = Boolean(document.hidden || next.mySubmitted || next.isRepeatBallot);
        isDrawingNow = false; drawingPts = [];
        lastPhaseKey = pk;
      }
      state = next;
    }

    let submitting = false;
    async function submitPayload(payload) {
      if (submitting || state?.mySubmitted) return;
      submitting = true;
      const ballot = isBallot(state);
      if (ballot) {
        const confirm = document.getElementById('confirmVote');
        if (confirm) {
          confirm.disabled = true;
          confirm.textContent = t('Submitting…','提交中…');
        }
        document.getElementById('voteGrid')?.setAttribute('inert', '');
      }
      try {
        payload.partyTurnID = state.isDrawingGame ? state.drawTurnID : state.standardTurnID;
        acceptState(await api('/api/submit', Object.assign({ token }, payload)));
        if (state.mySubmitted) hideSecret = true;
        if (ballot && document.scrollingElement) document.scrollingElement.scrollTop = 0;
        render(true);
      } catch (e) {
        alert(e.message);
      } finally {
        submitting = false;
        if (ballot && pickingVote && !state.mySubmitted) render(true);
      }
    }

    let drawQueue = Promise.resolve();
    function sendDraw(op, stroke) {
      const turnID = state.drawTurnID;
      drawQueue = drawQueue.then(async () => {
        if (!state?.canDraw || state.drawTurnID !== turnID) return;
        const next = await api('/api/draw', { token, op, stroke: stroke || null, turnID });
        if (state?.drawTurnID !== turnID || state.phase !== 'active' || submitting) return;
        acceptState(next);
        render(false);
        redrawCanvas();
      }).catch(() => reportRoomConnection(false));
    }

    let polling = false;
    async function poll() {
      if (polling || partySending || submitting) return;
      polling = true;
      try {
        const requestedToken = token;
        const url = requestedToken ? `/api/state?token=${encodeURIComponent(requestedToken)}` : '/api/state';
        const requestedState = state;
        const next = await fetchRoomState(url);
        if (requestedToken !== token) return;
        if (partySending || submitting || requestedState !== state) return;
        reportRoomConnection(next !== null);
        if (!next) return;
        if (token && !next.playerId) {
          token = ''; localStorage.removeItem(TOKEN_KEY);
        }
        acceptState(next);
        render(false);
        if (state.isDrawingGame) redrawCanvas();
      } finally { polling = false; }
    }

    function submitEstimate() {
      const input = document.getElementById('estimateInput');
      const value = input.value.trim();
      if (!/^[+-]?[0-9]+$/.test(value) || !Number.isSafeInteger(Number(value))) {
        input.setCustomValidity(t('Enter a valid whole number.', '请输入有效的整数。'));
        input.reportValidity();
        return;
      }
      input.setCustomValidity('');
      submitPayload({action:'number',numberValue:Number(value)});
    }

    function toggleOrder(id) {
      if (draftOrder.includes(id)) draftOrder = draftOrder.filter(x => x !== id);
      else draftOrder.push(id);
      render(true);
    }

    function computeSig() {
      if (!state) return 'loading';
      if (!state.playerId) return `join:${state.phase}:${state.lang}:${state.roomCode}`;
      if (state.partyRound) {
        const round = state.partyRound;
        return [state.lang, state.phase, round.id, round.stage, round.galleryIndex, state.mySubmitted].join(':');
      }
      const pSig = state.players.map(p => `${p.id}:${p.name}:${p.avatar}:${p.score}:${p.hasSubmitted}:${p.isOnline}`).join(',');
      return [
        state.phase, state.lang, state.gameId, state.packId, state.roundIndex, state.interactionMode,
        state.publicPrompt, state.timerRunning, state.secondsLeft === 0, state.mySubmitted, state.mySelectionText || '', state.privateTitle || '',
        state.standardTurnID, state.drawTurnID, state.revealHeadline || '', pSig,
        pickingVote, draftVote, String(draftChoice), draftOrder.join(','), hideSecret, brushColor
      ].join('|');
    }

    function redrawCanvas() {
      const cv = document.getElementById('lanCanvas');
      if (!cv || !state) return;
      const ctx = cv.getContext('2d');
      const w = cv.width, h = cv.height;
      ctx.clearRect(0, 0, w, h);
      if (!state.canDraw && !state.strokes.length) {
        ctx.fillStyle = '#706B7E'; ctx.font = '500 24px sans-serif'; ctx.textAlign = 'center';
        ctx.fillText(t('Waiting for the first stroke…','等待画手落笔…'), w / 2, h / 2);
      }
      const confirm = document.getElementById('confirmDraw');
      if (confirm) confirm.disabled = !state.strokes.length;
      ctx.lineCap = 'round'; ctx.lineJoin = 'round'; ctx.lineWidth = 0.015 * Math.min(w, h);
      const all = (state.strokes || []).slice();
      if (isDrawingNow && drawingPts.length > 1) {
        all.push({ colorHex: brushColor, points: drawingPts });
      }
      for (const st of all) {
        if (!st.points || st.points.length < 2) continue;
        ctx.strokeStyle = st.colorHex || '#1E1630';
        ctx.beginPath();
        ctx.moveTo(st.points[0][0] * w, st.points[0][1] * h);
        for (let i = 1; i < st.points.length; i++) {
          ctx.lineTo(st.points[i][0] * w, st.points[i][1] * h);
        }
        ctx.stroke();
      }
    }

    function bindCanvas() {
      const cv = document.getElementById('lanCanvas');
      if (!cv || !state || !state.canDraw) return;
      const getPos = (e) => {
        const r = cv.getBoundingClientRect();
        const touch = e.touches ? e.touches[0] : e;
        return [
          Math.max(0, Math.min(1, (touch.clientX - r.left) / r.width)),
          Math.max(0, Math.min(1, (touch.clientY - r.top) / r.height))
        ];
      };
      const start = (e) => { e.preventDefault(); cv.setPointerCapture(e.pointerId); isDrawingNow = true; drawingPts = [getPos(e)]; redrawCanvas(); };
      const move = (e) => { if (!isDrawingNow) return; e.preventDefault(); drawingPts.push(getPos(e)); redrawCanvas(); };
      const end = () => {
        if (!isDrawingNow) return;
        isDrawingNow = false;
        if (drawingPts.length) {
          const count = Math.min(48, Math.max(2, drawingPts.length));
          const points = Array.from({length: count}, (_, i) =>
            drawingPts[Math.floor(i * (drawingPts.length - 1) / (count - 1))].map(v => Math.round(v * 1000) / 1000));
          sendDraw('stroke', { id: String(Date.now()), colorHex: brushColor, points, width: 0.015 });
        }
        drawingPts = [];
      };
      cv.onpointerdown = start; cv.onpointermove = move; cv.onpointerup = end; cv.onpointercancel = end;
    }

    let openedRelay = null;
    let relayDraft = null;
    let relayPointer = null;
    let relayInk = '#252133';
    let relayWidth = 0.014;
    let partySending = false;
    const RELAY_DRAFT_KEY = 'pc_uni_party_draft';

    function partyDraft(round) {
      if (relayDraft && relayDraft.id === round.id) return relayDraft;
      relayPointer = null;
      relayDraft = { id: round.id, strokes: [], text: '', guess: 50 };
      try {
        const saved = JSON.parse(sessionStorage.getItem(RELAY_DRAFT_KEY) || 'null');
        if (saved && saved.id === round.id) relayDraft = saved;
      } catch (_) {}
      return relayDraft;
    }

    function savePartyDraft() {
      try { sessionStorage.setItem(RELAY_DRAFT_KEY, JSON.stringify(relayDraft)); } catch (_) {}
    }

    function updatePartyText(value) {
      if (!state.partyRound) return;
      partyDraft(state.partyRound).text = value;
      savePartyDraft();
    }

    function updatePartyGuess(value) {
      if (!state.partyRound) return;
      partyDraft(state.partyRound).guess = Number(value);
      const output = document.getElementById('partyGuessValue');
      if (output) output.textContent = value;
      savePartyDraft();
    }

    async function sendPartyAction(action) {
      if (partySending || !state.partyRound || state.phase !== 'active') return;
      const round = state.partyRound;
      const draft = partyDraft(round);
      const payload = { token, action, partyTurnID: round.id };
      if (action === 'relay_drawing') {
        if (!draft.strokes.length) return;
        payload.drawing = draft.strokes;
      } else if (action === 'spectrum_guess') {
        payload.numberValue = draft.guess;
      } else {
        if (!draft.text.trim()) return;
        payload.textValue = draft.text;
      }

      partySending = true;
      const button = document.getElementById('partySubmit');
      if (button) button.disabled = true;
      try {
        acceptState(await api('/api/submit', payload));
        try { sessionStorage.removeItem(RELAY_DRAFT_KEY); } catch (_) {}
        relayDraft = null;
        render(true);
      } catch (error) {
        const message = document.getElementById('partyError');
        if (message) message.textContent = error.message;
        if (button) button.disabled = false;
      } finally {
        partySending = false;
      }
    }

    function paintRelay(canvas, strokes) {
      const ctx = canvas.getContext('2d');
      const w = canvas.width, h = canvas.height;
      ctx.clearRect(0, 0, w, h);
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      for (const stroke of strokes) {
        const points = stroke.points;
        if (!points.length) continue;
        const thickness = (stroke.width || 0.014) * Math.min(w, h);
        const x = points[0][0] * w, y = points[0][1] * h;
        ctx.beginPath();
        if (points.every(point => point[0] === points[0][0] && point[1] === points[0][1])) {
          ctx.arc(x, y, thickness / 2, 0, 2 * Math.PI);
          ctx.fillStyle = stroke.colorHex;
          ctx.fill();
        } else {
          ctx.strokeStyle = stroke.colorHex;
          ctx.lineWidth = thickness;
          ctx.moveTo(x, y);
          for (const point of points.slice(1)) ctx.lineTo(point[0] * w, point[1] * h);
          ctx.stroke();
        }
      }
    }

    function refreshRelayBoard() {
      const canvas = document.getElementById('relayBoard');
      if (!canvas || !state.partyRound) return;
      const strokes = partyDraft(state.partyRound).strokes;
      paintRelay(canvas, relayPointer ? strokes.concat(relayPointer.stroke) : strokes);
      const submit = document.getElementById('partySubmit');
      if (submit) submit.disabled = partySending || !strokes.length;
      const undo = document.getElementById('relayUndo');
      if (undo) undo.disabled = !strokes.length;
    }

    function undoRelayStroke() {
      partyDraft(state.partyRound).strokes.pop();
      savePartyDraft();
      refreshRelayBoard();
    }

    function bindRelayBoard() {
      const canvas = document.getElementById('relayBoard');
      if (!canvas) return;
      const draft = partyDraft(state.partyRound);
      function position(event) {
        const rect = canvas.getBoundingClientRect();
        const unit = value => Math.round(Math.min(1, Math.max(0, value)) * 1000) / 1000;
        return [unit((event.clientX - rect.left) / rect.width), unit((event.clientY - rect.top) / rect.height)];
      }

      canvas.onpointerdown = event => {
        if (partySending || draft.strokes.length >= 80 || relayPointer) return;
        canvas.setPointerCapture(event.pointerId);
        relayPointer = {
          id: event.pointerId,
          stroke: { id: String(Date.now()) + '-' + draft.strokes.length, colorHex: relayInk, width: relayWidth, points: [position(event)] }
        };
        refreshRelayBoard();
      };
      canvas.onpointermove = event => {
        if (!relayPointer || relayPointer.id !== event.pointerId) return;
        relayPointer.stroke.points.push(position(event));
        refreshRelayBoard();
      };
      function end(event) {
        if (!relayPointer || relayPointer.id !== event.pointerId) return;
        const stroke = relayPointer.stroke;
        relayPointer = null;
        const points = stroke.points;
        const count = Math.max(2, Math.min(48, points.length));
        stroke.points = Array.from({length: count}, (_, i) => points[Math.floor(i * (points.length - 1) / (count - 1))]);
        draft.strokes.push(stroke);
        savePartyDraft();
        refreshRelayBoard();
      }
      canvas.onpointerup = end;
      canvas.onpointercancel = end;
      refreshRelayBoard();
    }

    function partySpectrum(round) {
      function marker(value, cls) {
        return Number.isInteger(value) ? '<span class="spectrum-marker ' + cls + '" style="left:' + value + '%"></span>' : '';
      }
      const target = Number.isInteger(round.target)
        ? '<strong class="party-target">' + t('Target ', '目标 ') + round.target + '</strong>'
        : '';
      const guess = Number.isInteger(round.groupGuess)
        ? '<strong>' + t('Team ', '团队 ') + round.groupGuess + '</strong>'
        : '';
      return (
        '<div class="spectrum-labels"><span>' + esc(round.left) + '</span><span>' + esc(round.right) + '</span></div>' +
        '<div class="spectrum-track" aria-hidden="true">' + marker(round.groupGuess, 'team') + marker(round.target, 'target') + '</div>' +
        '<div class="spectrum-result">' + target + guess + '</div>'
      );
    }

    function partyTextForm(draft, label, action, submitLabel) {
      return '<form onsubmit="event.preventDefault();sendPartyAction(\\'' + action + '\\')">' +
        '<label for="partyText">' + label + '</label>' +
        '<input id="partyText" type="text" required maxlength="80" value="' + esc(draft.text) + '" oninput="updatePartyText(this.value)" />' +
        '<button class="btn" id="partySubmit">' + submitLabel + '</button></form>';
    }

    function partyProgressText(round) {
      const total = state.players.length - (round.stage === 'spectrumGuess' ? 1 : 0);
      const done = state.players.filter(p => p.hasSubmitted).length;
      return t(done + ' of ' + total + ' submitted', '已提交 ' + done + ' / ' + total);
    }

    function openRelayDrawing() {
      openedRelay = state.partyRound.id;
      render(true);
    }

    function renderPartyRound(root, round) {
      if (round.stage === 'complete') {
        const score = round.teamScore;
        root.innerHTML = '<div class="finish">' + portrait(state.gameId === 'sketchRelay' ? 'painter' : 'dj',104) + '<h2>' + t('Match Complete', '本局结束') + '</h2>' +
          (Number.isInteger(score) ? '<p>' + t('Team total · ', '团队总分 · ') + score + '</p>' : '') +
          '<p class="muted">' + t('Waiting for the host to play again.', '等待房主再来一局。') + '</p></div>';
        return;
      }

      const error = '<p class="err" id="partyError" role="alert"></p>';
      if (state.phase === 'reveal') {
        let result = '<section class="prompt"><h2 class="title">' + esc(state.revealHeadline) + '</h2>' +
          '<p class="muted">' + esc(state.revealReason) + '</p></section>';
        if (round.chain) {
          const chain = round.chain;
          const canvas = (id, label, strokes) => strokes
            ? '<canvas class="board relay-preview" id="' + id + '" width="480" height="480" role="img" aria-label="' + label + '"></canvas>'
            : '<p class="muted">' + t('No drawing submitted', '没有提交画稿') + '</p>';
          const steps = Array.isArray(chain.steps) && chain.steps.length ? chain.steps : [
            { id: 0, author: chain.firstArtist, kind: 'drawing', drawing: chain.firstDrawing },
            { id: 1, author: chain.interpreter, kind: 'caption', caption: chain.caption },
            { id: 2, author: chain.lastArtist, kind: 'drawing', drawing: chain.lastDrawing }
          ];
          const body = steps.map((step, idx) => {
            if (step.kind === 'drawing') {
              const title = idx === 0 ? t('First drawing', '第一张画') : t('Redraw', '按猜重画');
              return '<h3>' + title + ' · ' + esc(step.author) + '</h3>' + canvas('relayStep_' + idx, title, step.drawing);
            }
            return '<h3>' + t('Guess', '猜测') + ' · ' + esc(step.author) + '</h3><p>' + esc(step.caption || t('No description submitted', '没有提交描述')) + '</p>';
          }).join('');
          result += '<section class="card"><p class="muted">' + t('Chain ', '接力 ') + (round.galleryIndex + 1) + ' / ' + round.galleryCount + '</p>' +
            '<h2 class="title party-target">' + esc(chain.prompt) + '</h2>' + body + '</section>';
          root.innerHTML = result;
          steps.forEach((step, idx) => {
            if (step.kind === 'drawing' && step.drawing) paintRelay(document.getElementById('relayStep_' + idx), step.drawing);
          });
        } else {
          const guesses = (round.guesses || []).map(item => '<div class="list-row"><span>' + esc(item.name) + '</span><strong>' + item.position + '</strong></div>').join('');
          root.innerHTML = result + '<section class="card">' +
            (round.clue ? '<h2 class="title">' + esc(round.clue) + '</h2>' : '') +
            partySpectrum(round) + guesses + '<strong>' + t('Team total · ', '团队总分 · ') + round.teamScore + '</strong></section>';
        }
        return;
      }

      const stageInfo = state.gameId === 'sketchRelay'
        ? '<span>' + esc(state.packTitle) + '</span><strong class="party-target" id="relayProgress">' + partyProgressText(round) + '</strong>'
        : '<span>' + t('Round ', '轮次 ') + state.roundIndex + ' / ' + state.totalRounds +
          '</span><strong class="party-target" id="timerDisplay">' + state.secondsLeft + 's</strong>';
      const header = '<section class="' + (state.gameId === 'sketchRelay' ? 'relay-step' : 'prompt') + '"><div class="party-header">' + stageInfo + '</div>' +
        '<h2 class="title">' + esc(state.publicPrompt) + '</h2><p class="muted">' + esc(state.publicSubtext) + '</p></section>';
      const progress = '<p class="muted" id="partyProgress">' + partyProgressText(round) + '</p>';
      if (state.mySubmitted) {
        root.innerHTML = header + '<section class="card"><h2 class="title">' + t('Submitted', '已提交') + '</h2>' + (state.gameId === 'sketchRelay' ? t('Waiting for the other players…','等待其他玩家提交…') : progress) + '</section>';
        return;
      }

      const draft = partyDraft(round);
      if (round.stage === 'relayDraw' || round.stage === 'relayRedraw') {
        if (!round.prompt) {
          root.innerHTML = header + '<p class="muted">' + t('Receiving prompt…','正在接收题目…') + '</p>';
          return;
        }
        const redraw = round.stage === 'relayRedraw';
        const promptCard = '<section class="prompt" style="text-align:center;background:' + (redraw ? '#bce2ff' : '#ffd35e') +
          ';color:#1b1228;overflow-wrap:anywhere"><strong>' + (redraw ? t('Received guess','收到的猜测') : t('Your prompt','你的题目')) +
          '</strong><div style="font-size:24px;font-weight:900;margin-top:8px">' + esc(round.prompt) + '</div></section>';
        if (openedRelay !== round.id && !draft.strokes.length) {
          root.innerHTML = header + promptCard + '<button class="btn" onclick="openRelayDrawing()">' +
            (redraw ? t('Draw the guess','按猜测重画') : t('Start drawing','开始画')) + '</button>';
          return;
        }
        const options = [
          ['#252133', 'Ink', '墨黑'], ['#DF3C59', 'Red', '红色'], ['#D78800', 'Gold', '金黄'],
          ['#26784D', 'Green', '绿色'], ['#265AC7', 'Blue', '蓝色'], ['#783AC6', 'Purple', '紫色']
        ].map(ink => '<option value="' + ink[0] + '"' + (relayInk === ink[0] ? ' selected' : '') + '>' + t(ink[1], ink[2]) + '</option>').join('');
        const sizes = [[0.007, 'Fine', '细笔'], [0.014, 'Medium', '中笔'], [0.03, 'Bold', '粗笔']]
          .map(size => '<option value="' + size[0] + '"' + (relayWidth === size[0] ? ' selected' : '') + '>' + t(size[1], size[2]) + '</option>').join('');
        root.innerHTML = header + promptCard + '<section class="card">' +
          '<div class="relay-tools"><label>' + t('Color', '颜色') + '<select onchange="relayInk=this.value">' + options + '</select></label>' +
          '<label>' + t('Size', '粗细') + '<select onchange="relayWidth=Number(this.value)">' + sizes + '</select></label>' +
          '<button class="btn-ghost" id="relayUndo" onclick="undoRelayStroke()">' + t('Undo', '撤销') + '</button></div>' +
          '<canvas class="board relay-canvas" id="relayBoard" width="480" height="480" aria-label="' + t('Drawing board', '画板') + '"></canvas>' +
          '<button class="btn" id="partySubmit" onclick="sendPartyAction(\\'relay_drawing\\')">' + t('Send Drawing', '传出画稿') + '</button>' + error + '</section>';
        bindRelayBoard();
      } else if (round.stage === 'relayGuess') {
        if (!round.drawing?.length) {
          root.innerHTML = header + '<p class="muted">' + t('Receiving drawing…','正在接收画作…') + '</p>';
          return;
        }
        root.innerHTML = header + '<section class="card"><canvas class="board relay-preview" id="relayGuessImage" width="480" height="480"></canvas>' +
          partyTextForm(draft, t('What do you see?', '你看到的是什么？'), 'relay_caption', t('Pass the guess', '传出猜测')) + error + '</section>';
        paintRelay(document.getElementById('relayGuessImage'), round.drawing);
      } else if (round.stage === 'spectrumClue') {
        root.innerHTML = header + '<section class="card">' + partySpectrum(round) +
          (Number.isInteger(round.target) ? partyTextForm(draft, t('Your clue', '你的线索'), 'spectrum_clue', t('Send Clue', '提交线索'))
            : '<p class="muted">' + t('Wait for the clue giver.', '等待出题人给线索。') + '</p>') + error + '</section>';
      } else {
        root.innerHTML = header + '<section class="card"><h2 class="title party-target">' + esc(round.clue) + '</h2>' + partySpectrum(round) +
          (state.playerId === state.spotlightPlayerId ? progress :
            '<label for="partySlider">' + t('Your guess · ', '你的猜测 · ') + '<output id="partyGuessValue">' + draft.guess + '</output></label>' +
            '<input class="party-slider" id="partySlider" type="range" min="0" max="100" value="' + draft.guess + '" oninput="updatePartyGuess(this.value)" />' +
            '<button class="btn" id="partySubmit" onclick="sendPartyAction(\\'spectrum_guess\\')">' + t('Lock Guess', '锁定猜测') + '</button>') + error + '</section>';
      }
    }

    function isBallot(st) {
      return st?.phase === 'active' && st.playerId && ['imposter_vote','player_vote'].includes(st.interactionMode);
    }

    function changeVotePage(pick) {
      if (submitting || state.mySubmitted) return;
      pickingVote = pick;
      hideSecret = true;
      render(true);
      if (document.scrollingElement) document.scrollingElement.scrollTop = 0;
    }

    function clockText() {
      const n = state.secondsLeft;
      return String(Math.floor(n/60)).padStart(2,'0') + ':' + String(n%60).padStart(2,'0');
    }

    function clockColor() {
      return state.secondsLeft <= 5 ? 'var(--danger)' : state.secondsLeft <= 15 ? 'var(--gold1)' : 'white';
    }

    function voteEye(masked, size) {
      return '<svg aria-hidden="true" width="' + size + '" height="' + size + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M2 12Q12 -2 22 12Q12 26 2 12Z"/><circle cx="12" cy="12" r="3"/>' +
             (masked ? '<path d="M3 3L21 21"/>' : '') + '</svg>';
    }

    function renderBallot(root) {
      const me = state.players.find(p => p.id === state.playerId);
      const imposter = state.interactionMode === 'imposter_vote';
      const out = state.playerId === state.caughtImposterID;
      const locked = state.mySubmitted || out;
      const eligible = state.players.filter(p => p.id !== state.caughtImposterID);
      const pool = eligible.filter(p => (!imposter || p.id !== state.playerId) && (!state.revoteCandidateIDs || state.revoteCandidateIDs.includes(p.id)));
      const num = state.roundIndex + ' / ' + state.totalRounds;
      const round = '<div class="vote-round">' + t('Round ' + num,'第 ' + num + ' 轮') + '</div>';
      const back = pickingVote && !locked ? '<button aria-label="' + t('Back','返回') + '" onclick="changeVotePage(false)">‹</button>' : '';
      const timer = imposter && !locked ? '<strong id="timerDisplay" style="color:' + clockColor() + '">' + clockText() + '</strong>' : '';
      const top = '<div class="vote-top" id="voteTop">' + back + portrait(me.avatar,34) + '<b>' + esc(me.name) + '</b>' + timer + '</div>';
      let body = '';
      if (locked) {
        const count = eligible.filter(p => p.hasSubmitted).length + ' / ' + eligible.length;
        const reviewing = reviewTimer !== null && !document.hidden && !out;
        const target = reviewing && state.players.find(p => p.name === state.mySelectionText);
        const title = reviewing ? (target ? portrait(target.avatar,72) + '<br>' : '') + esc(state.mySelectionText)
          : out ? t('Spectating','已出局') : t('✓ Vote locked','✓ 已锁定');
        body = '<section class="vote-card vote-hand" role="status">' + round +
          '<div class="vote-word' + (reviewing ? ' review-name' : '') + '"><div>' + title +
          '<span class="vote-category">' + t('Votes in ' + count,'已投票 ' + count) + '</span></div></div>' +
          (!out && state.mySelectionText ? '<button class="vote-eye review" id="reviewVote" onclick="reviewVote()">' +
           voteEye(reviewing,20) + (reviewing ? t('Hide vote','隐藏选票') : t('View my vote','查看我的投票')) + '</button>' : '') +
          '</section><div class="vote-help">' + t('Waiting for the other players…','等待其他玩家投票…') + '</div>';
      } else if (pickingVote) {
        body = (imposter
          ? '<div class="suspect"><img src="/detective.png" height="108" alt=""><h1>' +
            t('Who is the <em>Imposter?</em>', '谁是<em>卧底？</em>') + '</h1>' +
            (state.isRepeatBallot ? esc(state.publicPrompt) : round) + '</div>'
          : '<section class="prompt">' + round + '<h2>' + esc(state.publicPrompt) + '</h2></section>') +
          '<div class="vote-grid" id="voteGrid">' + pool.map(p => '<button class="vote-option" data-player="' + esc(p.id) +
            '" aria-pressed="' + (p.id === draftVote) + '" onclick="if(!submitting){draftVote=this.dataset.player;render(true)}">' +
            portrait(p.avatar,50) + '<span>' + esc(p.name) + '</span></button>').join('') + '</div>' +
          '<div class="vote-footer"><button class="btn" id="confirmVote" ' +
          (pool.some(p => p.id === draftVote) ? '' : 'disabled') +
          ' onclick="submitPayload({action:\\'vote\\',targetId:draftVote})">' + t('Confirm vote','确认投票') + '</button></div>';
      } else {
        const masked = hideSecret || document.hidden;
        const word = masked ? voteEye(true,48) : '<div>' + esc(state.privateTitle || state.publicPrompt) +
          (state.privateSubtitle ? '<span class="vote-category">' + esc(state.privateSubtitle) + '</span>' : '') + '</div>';
        body = '<section class="vote-card vote-hand">' + round + '<div class="vote-word' + (imposter ? '' : ' long') + '">' + word + '</div>' +
          '<button class="vote-eye" onclick="hideSecret=!hideSecret;render(true)">' + voteEye(!masked,20) +
          (masked ? t('Show','显示') : t('Hide','隐藏')) + '</button></section>' +
          '<div class="vote-help">' + (imposter ? esc(state.publicPrompt) : '') + '<p class="muted">' + esc(state.publicSubtext) + '</p></div>' +
          '<div class="vote-footer"><button class="btn" id="openVote" onclick="changeVotePage(true)">' + t('Vote','去投票') + '</button></div>';
      }
      root.innerHTML = '<div class="vote-screen">' + top + body + '</div>';
    }

    function roundPill() {
      const n = state.roundIndex + ' / ' + state.totalRounds;
      return '<span class="vote-round">' + t('Round '+n,'第 '+n+' 轮') + '</span>';
    }

    function scoreRow(p, value, detail='', best=false) {
      return `<div class="score ${best?'best':''}">${portrait(p.avatar,36)}<span>${esc(p.name)}<small>${esc(detail)}</small></span><b>${esc(value)}</b></div>`;
    }

    function resultVote() {
      if (!state.mySubmitted || !state.mySelectionText) return '';
      const open = reviewTimer !== null && !document.hidden;
      const target = state.players.find(p=>p.name===state.mySelectionText);
      return `<button class="btn-ghost" id="reviewVote" onclick="reviewVote()">${open
        ? (target ? portrait(target.avatar,32) : '') + ' ' + esc(state.mySelectionText) + ' · ' + t('Hide vote','隐藏选票')
        : t('View my vote','查看我的投票')}</button>`;
    }

    function roundResult() {
      const players = state.players;
      const headline = esc(state.revealHeadline), reason = esc(state.revealReason);
      const votes = p => t(p.votesReceived+' votes', p.votesReceived+' 票');
      if (state.gameId === 'imposter' && state.secretWord) {
        const names = players.filter(p=>p.isHighlighted).map(p=>esc(p.name)).join(t(', ','、'));
        const trophy = '<svg class="trophy" viewBox="0 0 64 64" aria-hidden="true"><path fill-rule="evenodd" d="M15 5h34v5h12v7c0 12-7 19-18 20-2 3-4 5-8 6v9h10v7H19v-7h10v-9c-4-1-6-3-8-6C10 36 3 29 3 17v-7h12zm0 11H9q0 10 8 14zm34 0-2 14q8-4 8-14z"/></svg>';
        return `<section class="finish">${state.revealPositive ? trophy : '<img src="/detective.png" height="120" alt="">'}
          <h1 style="color:${state.revealPositive?'#ffd35e':'#ff788b'}">${headline}</h1>
          <p>${reason}</p><hr><h2>${t('Secret word: ','本轮秘密词：')}${esc(state.secretWord)}</h2>
          <div class="muted">${t('Imposter: ','卧底：')}${names}</div></section>
          ${resultVote()}<details><summary>${t('Vote breakdown','查看票数')}</summary>
          ${(state.ballotHistory||[]).map(l=>'<p class="muted">'+esc(l)+'</p>').join('')}
          ${players.map(p=>scoreRow(p,p.id===state.caughtImposterID?t('Out','已出局'):votes(p),p.revealDetail,p.isHighlighted)).join('')}</details>`;
      }
      if (state.gameId === 'mostLikelyTo') {
        const sorted = players.slice().sort((a,b)=>b.votesReceived-a.votesReceived);
        const best = sorted.filter(p=>p.votesReceived && p.votesReceived===sorted[0].votesReceived);
        return `<div class="finish">${best.length===1?portrait(best[0].avatar,100):''}
          <h2>${best.length>1?t('A tie!','并列最高票！'):t('Most votes','最高票')}</h2><h1>${headline}</h1><p>${reason}</p></div>` +
          resultVote() + sorted.map(p=>scoreRow(p,votes(p),'',best.includes(p))).join('');
      }
      if (state.gameId === 'wouldYouRather') return state.choices.map(c=>{
        const side = c.id===0?'A':'B';
        return `<section class="prompt" style="background:${c.id===0?'#ffe680':'#bce2ff'}">
          <span class="vote-round">${side} · ${c.count} ${t('votes','人')}</span><h2>${esc(c.label)}</h2>
          ${players.filter(p=>p.revealDetail===side).map(p=>esc(p.name)).join(t(', ','、'))}</section>`;
      }).join('');
      return `<section class="prompt">${roundPill()}<h2>${headline}</h2>${reason}</section>` +
        (state.isDrawingGame ? '<canvas class="board" id="lanCanvas" width="600" height="420"></canvas>' : '') +
        (players.some(p=>p.revealDetail) ? players.map(p=>scoreRow(p,p.revealDetail,
          state.gameId==='neverHaveIEver'?t(p.fingers+' left','剩 '+p.fingers+' 指'):'',p.revealDetail?.startsWith('+'))).join('') :
          state.revealLines.map(line=>'<p style="text-align:center">'+esc(line)+'</p>').join(''));
    }

    function render(force) {
      const root = document.getElementById('app');
      const sub = document.getElementById('subtitle');
      if (!state) { root.innerHTML = '<div class="card"><p class="muted" style="text-align:center">Connecting to Host...</p></div>'; return; }


      const timerEl = document.getElementById('timerDisplay');
      if (timerEl) {
        timerEl.textContent = isBallot(state) ? clockText() : state.secondsLeft + 's';
        if (!timerEl.closest('.prompt')) timerEl.style.color = clockColor();
      }

      if (editingPlayer && (state.phase !== 'lobby' || editingPlayer.id !== state.playerId)) closeEditor();
      const progress = document.getElementById('relayProgress') || document.getElementById('partyProgress');
      if (progress && state.partyRound) progress.textContent = partyProgressText(state.partyRound);
      const sig = computeSig();
      if (!force && sig === lastRenderSig) return;
      if (!force && state?.phase === 'active' && state.interactionMode === 'number_guess' && !state.mySubmitted && document.activeElement?.id === 'estimateInput') return;
      lastRenderSig = sig;

      sub.textContent = `${state.gameTitle} · #${state.roomCode}`;
      const ballot = Boolean(isBallot(state));
      root.style?.setProperty('--round', /^[0-9a-f]{6}$/i.test(state.cardHex) ? '#' + state.cardHex : '#bce2ff');
      const me = state.players.find(p => p.id === state.playerId);
      if (me && !ballot && state.phase !== 'lobby') {
        sub.innerHTML = '<b>' + esc(state.gameTitle) + '</b><span>' + esc(me.name) + '</span>';
      }
      document.getElementById('roomWrap')?.classList.toggle('in-play', Boolean(me && state.phase !== 'lobby'));
      document.getElementById('roomWrap')?.classList.toggle('voting', ballot);
      if (ballot) {
        renderBallot(root);
        return;
      }

      // 1. Join Screen
      if (!state.playerId) {
        if (state.phase !== 'lobby') {
          root.innerHTML = `<div class="card" style="text-align:center"><div class="title">${t('Round in Progress','本局游戏进行中')}</div><p class="muted">${t('Wait until the host returns to the lobby, then you can join automatically!','请稍候，房主回到大厅后这里会自动开放加入！')}</p></div>`;
          return;
        }
        root.innerHTML = joinCard();
        return;
      }

      // 2. Lobby
      if (state.phase === 'lobby') {
        const rows = state.players.map(playerRow).join('');
        root.innerHTML = `
          <div class="card">
            <div class="pill pill-gold">${esc(state.gameTitle)} · ${esc(state.packTitle)}</div>
            <div class="title">${t('Waiting for Host to Start','等待房主开始游戏')}</div>
            <p class="muted">${t(`${state.players.length} players ready. Keep this page open!`,`已有 ${state.players.length} 人入座，请保持页面开启`)}</p>
            <div style="margin-top:12px">${rows}</div>
          </div>`;
        return;
      }

      if (state.partyRound) {
        renderPartyRound(root, state.partyRound);
        return;
      }

      // 3. Flash Memory Study
      if (state.phase === 'study') {
        root.innerHTML = `
          <div class="timer" id="timerDisplay" style="color:${clockColor()}">${state.secondsLeft}s</div>
          <div class="prompt tall">
            ${roundPill()}
            <h2>${esc(state.publicPrompt)}</h2>
            <div class="grid">${state.studyItems.map(x => `<div class="memory">${esc(x)}</div>`).join('')}</div>
          </div>`;
        return;
      }

      // 4. Active Round
      if (state.phase === 'active') {
        if (state.interactionMode === 'final_guess') {
          const mine = state.playerId === state.spotlightPlayerId;
          root.innerHTML = '<section class="card"><h2>'+esc(state.publicPrompt)+'</h2><p>'+esc(state.publicSubtext)+'</p>' +
            (mine ? '<form id="lastGuess"><input id="lastWord" maxlength="100" autocomplete="off" required placeholder="'+t('Secret word','输入秘密词')+'"><button class="btn">'+t('Lock in guess','确认猜词')+'</button></form><button class="btn-ghost" id="giveUp">'+t('Skip guess','放弃猜词')+'</button>' : '') + '</section>';
          if (mine) {
            const form = document.getElementById('lastGuess');
            form.onsubmit = e => {
              e.preventDefault();
              const textValue = document.getElementById('lastWord').value.trim();
              if (textValue) submitPayload({action:'final_guess',textValue});
            };
            document.getElementById('giveUp').onclick = () => submitPayload({action:'pass_guess'});
          }
          return;
        }
        if (state.isDrawingGame) {
          const colors = ['#1E1630','#E53935','#1E88E5','#2E7D32','#FB8C00'];
          root.innerHTML = `<div>
            <div class="party-header">
              <strong style="color:var(--gold1)">${state.canDraw ? t('You draw','轮到你画') : state.playerId === state.guesserID ? t('You guess','轮到你猜') : t('Watching','观战中')} · ${state.roundIndex} / ${state.totalRounds}</strong>
              <strong id="timerDisplay">${state.secondsLeft}s</strong>
            </div>
            <div class="draw-word">${esc(state.canDraw ? state.privateTitle : state.publicPrompt)}</div>
            ${state.canDraw ? `<div class="colors">${colors.map(c => `<button class="swatch ${brushColor===c?'active':''}" style="background:${c}" onclick="brushColor='${c}';render(true)"></button>`).join('')}</div>` : ''}
            <p class="muted">${esc(state.publicSubtext)}</p>
            ${state.canDraw ? '<p class="muted">'+esc(state.publicPrompt)+'</p>' : ''}
            <canvas id="lanCanvas" class="board" width="600" height="420" style="touch-action:${state.canDraw ? 'none' : 'pan-y'}"></canvas>
            ${state.canDraw ? `
              <div class="grid">
                <button class="btn-ghost" onclick="sendDraw('undo')">${t('Undo','撤销')}</button>
                <button class="btn-ghost" onclick="sendDraw('clear')">${t('Clear','清空')}</button>
              </div>
              ${state.players.length === 2 ? `<button id="confirmDraw" class="btn" onclick="submitPayload({action:'solved'})">${t('They got it!', '对方猜对了')}</button>` : ''}
              <button class="btn-ghost" onclick="submitPayload({action:'skip'})">${t('Skip','跳过本题')}</button>
              ${state.roundIndex < state.totalRounds ? `<p class="muted">${t('Next artist: ', '下一位画手 · ')}${esc(state.secondaryPlayerName)}</p>` : ''}
            ` : state.playerId !== state.guesserID ? "" : `
              <form id="guessForm" style="display:flex;gap:10px;align-items:center">
                <input id="drawGuess" type="text" maxlength="60" autocomplete="off" placeholder="${t('Your guess','输入你猜的词')}" enterkeyhint="send" required>
                <button class="btn" style="width:auto;margin:0">${t('Guess','提交')}</button>
              </form>
              <p class="muted" role="status">${state.mySelectionText ? esc(state.mySelectionText) + t(' — try again!', ' · 没猜对，再试试') : ''}</p>
            `}
          </div>`;
          const form = document.getElementById('guessForm');
          if (form) form.onsubmit = e => {
            e.preventDefault();
            const textValue = document.getElementById('drawGuess').value.trim();
            if (textValue) submitPayload({action:'guess',textValue});
          };
          bindCanvas(); redrawCanvas();
          return;
        }
        const fingers = state.interactionMode === 'yes_no';
        const clock = state.secondsLeft > 0 || state.timerRunning ? `<div class="timer" id="timerDisplay" style="color:${clockColor()}">${state.secondsLeft}s</div>` : '';
        const header = state.interactionMode === 'ab_choice' || state.mySubmitted ? '' :
          `<section class="prompt ${fingers ? 'tall' : ''}">
             ${fingers ? portrait(me.avatar,96) : ''}${roundPill()}
             <h2>${esc(state.publicPrompt)}</h2>
             <div>${fingers ? t(me.fingers+' fingers left','还剩 '+me.fingers+' 指') : esc(state.publicSubtext)}</div>
           </section>`;

        let body = '';
        const mode = state.interactionMode;

        if (state.mySubmitted) {
          body = `<section class="prompt tall" role="status"><div class="vote-round">${t('Answer locked','已锁定')}</div>
            <h2>${esc(state.mySelectionText)}</h2>${t('Waiting for everyone else…','等待其他玩家提交…')}</section>`;
        } else if (mode === 'ab_choice' || mode === 'yes_no' || mode === 'single_choice') {
          const sides = mode === 'ab_choice';
          body = (sides ? '<div style="text-align:center;margin-bottom:12px">' + roundPill() + '</div>' : '') +
            `<div class="${fingers ? 'grid' : 'stack'}">${state.choices.map(c => sides
              ? `<button class="prompt side${draftChoice!==null && draftChoice!==c.id?' dimmed':''}" style="background:${c.id===0?'#ffe680':'#bce2ff'}" aria-pressed="${draftChoice===c.id}" onclick="draftChoice=${c.id};render(true)"><span class="vote-round">${c.id===0?'A':'B'}</span>${esc(c.label)}${draftChoice===c.id?' ✓':''}</button>`
              : `<button class="choice ${draftChoice===c.id?'selected':''}" onclick="draftChoice=${c.id};render(true)">${fingers ? (c.id===0?'× ':'✓ ') : ''}${esc(c.label)}</button>`).join('')}</div>
              <div class="vote-footer"><button class="btn" ${draftChoice===null?'disabled':''} onclick="submitPayload({action:'choice',choiceIndex:draftChoice})">${t('Confirm','确认提交')}</button></div>`;
        } else if (mode === 'number_guess') {
          body = `
            <div class="estimate">
              <input id="estimateInput" type="number" inputmode="numeric" placeholder="${t('Enter a number...','输入估算数字...')}" value="${esc(draftNumber)}" oninput="this.setCustomValidity('');draftNumber=this.value" />
            </div>
            <div class="vote-footer"><button class="btn" onclick="submitEstimate()">${t('Confirm','确认提交')}</button></div>`;
        } else if (mode === 'order_cards') {
          body = `
            <div>
              <div class="stack">${state.choices.map(c => {
                const pos = draftOrder.indexOf(c.id);
                return `<button class="choice ${pos>=0?'selected':''}" onclick="toggleOrder(${c.id})">${pos>=0 ? `<strong class="vote-round">${pos+1}</strong> ` : ''}${esc(c.label)}</button>`;
              }).join('')}</div>
            </div><div class="vote-footer">
              <button class="btn-ghost" onclick="draftOrder=[];render(true)">${t('Reset','重新排序')}</button>
              <button class="btn" ${draftOrder.length!==state.choices.length?'disabled':''} onclick="submitPayload({action:'order',orderIndices:draftOrder})">${t('Confirm','确认提交')}</button>
            </div>`;
        }

        root.innerHTML = '<div class="game-stage answer">' + clock + header + body + '</div>';
        return;
      }

      // 5. Reveal
      if (state.phase === 'reveal') {
        const waitingMessage = state.isDrawingGame ? t('Continuing automatically…', '即将自动继续…') : state.roundIndex >= state.totalRounds
          ? t('Waiting for the host to finish the match…', '最后一轮结束，等待房主结算本局…')
          : t('Waiting for the host to start the next round…', '等待房主进入下一轮…');
        root.innerHTML = roundResult() + `<p class="muted" style="text-align:center;margin-top:20px">${waitingMessage}</p>`;
        if (state.isDrawingGame) redrawCanvas();
        return;
      }

      // 6. Summary
      if (state.phase === 'summary') {
        if (state.gameId === 'wouldYouRather') {
          root.innerHTML = `<section class="card" style="text-align:center"><div class="title">${t('All done!', '本轮结束')}</div>
            <p>${t(`${state.totalRounds} dilemmas`, `共完成 ${state.totalRounds} 题`)}</p>
            <p class="muted">${t('Waiting for the host.', '等待房主继续。')}</p></section>`;
          return;
        }
        if (state.isDrawingGame && state.players.length === 2) {
          const total = state.players.reduce((sum,p)=>sum+p.score,0);
          root.innerHTML = '<div class="finish" id="duoTotal"><h2>'+t('Team score','双人协作')+'</h2><h1>'+total+'</h1></div>' +
            state.players.map(p=>scoreRow(p,p.score,t('As artist','担任画手时'),false)).join('') +
            '<p class="muted">'+t('Waiting for the host','等待房主继续')+'</p>';
          return;
        }
        const fingers = state.gameId === 'neverHaveIEver';
        const sorted = state.players.slice().sort((a,b) => fingers ? b.fingers - a.fingers : b.score - a.score);
        const value = p => fingers ? p.fingers : p.score;
        const winners = sorted.filter(p=>value(p)===value(sorted[0]));
        root.innerHTML = `<div class="finish">${winners.length===1?portrait(winners[0].avatar,100):''}
          <h2>${winners.length>1?t('A tie!','并列第一！'):t('Winner','本局获胜')}</h2>
          <h1>${winners.map(p=>esc(p.name)).join(t(', ','、'))}</h1></div>` +
          sorted.map(p=>scoreRow(p,value(p)+' '+(fingers?t('left','指'):state.gameId==='mostLikelyTo'?t('votes','票'):t('pts','分')),'',winners.includes(p))).join('') +
          '<p class="muted" style="text-align:center">'+t('Waiting for the host','等待房主继续')+'</p>';
      }
    }

    poll();
    setInterval(poll, 450);
    </script>
    </body>
    </html>
    """
}

// MARK: - Native iOS Universal LAN Client Controller

@MainActor
final class UniversalLANClientController: ObservableObject {
    @Published var baseURL: String = ""
    @Published var token: String = ""
    @Published var playerName: String = ""
    @Published var state: UniversalClientStateDTO?
    @Published var isConnecting: Bool = false
    @Published var errorMessage: String?
    @Published var isDisconnected: Bool = false

    private var pollTask: Task<Void, Never>?
    private var connectionID = UUID()
    private var consecutiveFailures = 0
    private var partySubmissionInFlight = false
    private var partyStateRevision = 0
    private var drawQueue: Task<Void, Never>?

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 4.0
        cfg.timeoutIntervalForResource = 6.0
        cfg.waitsForConnectivity = false
        return URLSession(configuration: cfg)
    }()

    func join(baseURL: String, playerName: String, avatar: PlayerAvatar, roomCode: String? = nil) async -> Bool {
        guard !isConnecting else { return false }
        let normalized = OneNightLANClientController.normalizeBaseURL(baseURL)
        let cleanName = String(playerName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !normalized.isEmpty, !cleanName.isEmpty else {
            errorMessage = "Invalid room address or nickname."
            return false
        }

        pollTask?.cancel()
        let connectionID = UUID()
        self.connectionID = connectionID
        isConnecting = true
        errorMessage = nil
        isDisconnected = false
        defer { if self.connectionID == connectionID { isConnecting = false } }

        do {
            let reqDTO = JoinRequestDTO(
                name: cleanName,
                token: LANSeat.resume(address: normalized, code: roomCode, oneNight: false),
                clientType: "app", avatar: avatar
            )
            let res: JoinResponseDTO = try await post(urlString: "\(normalized)/api/join", body: reqDTO)
            try Task.checkCancellation()
            guard self.connectionID == connectionID else { return false }
            self.baseURL = normalized
            token = res.token
            if let roomCode {
                LANSeat(address: normalized, roomCode: roomCode, oneNight: false, token: token, savedAt: Date()).save()
            }
            self.playerName = res.name
            consecutiveFailures = 0
            guard await fetchStateOnce() else {
                throw URLError(.networkConnectionLost)
            }
            try Task.checkCancellation()
            guard self.connectionID == connectionID else { return false }
            startPolling()
            SoundHapticsManager.shared.success()
            return true
        } catch {
            guard !Task.isCancelled, self.connectionID == connectionID else { return false }
            errorMessage = error.localizedDescription
            return false
        }
    }

    func updateProfile(name: String, avatar: PlayerAvatar) async throws {
        let connection = connectionID
        let dto = JoinRequestDTO(name: name, token: token, clientType: "app", avatar: avatar)
        let result: JoinResponseDTO = try await post(urlString: "\(baseURL)/api/profile", body: dto)
        guard connectionID == connection, result.token == token else { throw CancellationError() }
        playerName = result.name
        await fetchStateOnce()
    }

    func reconnect() async {
        guard isDisconnected, !isConnecting, !token.isEmpty else { return }
        let connectionID = self.connectionID
        pollTask?.cancel()
        isConnecting = true
        defer { if self.connectionID == connectionID { isConnecting = false } }
        await fetchStateOnce()
        guard self.connectionID == connectionID, !Task.isCancelled else { return }
        startPolling()
    }

    func submit(
        action: String,
        targetId: String? = nil,
        choiceIndex: Int? = nil,
        numberValue: Int? = nil,
        orderIndices: [Int]? = nil,
        textValue: String? = nil,
        partyTurnID: String? = nil,
        drawing: [LANDrawStroke]? = nil
    ) async {
        guard !baseURL.isEmpty, !token.isEmpty, !isDisconnected, !partySubmissionInFlight else { return }
        let connectionID = self.connectionID
        partySubmissionInFlight = true
        partyStateRevision += 1
        defer { if self.connectionID == connectionID { partySubmissionInFlight = false } }
        errorMessage = nil
        do {
            let dto = UniversalSubmitDTO(
                token: token,
                action: action,
                targetId: targetId,
                choiceIndex: choiceIndex,
                numberValue: numberValue,
                orderIndices: orderIndices,
                textValue: textValue,
                partyTurnID: partyTurnID,
                drawing: drawing
            )
            let next: UniversalClientStateDTO = try await post(urlString: "\(baseURL)/api/submit", body: dto)
            guard self.connectionID == connectionID else { return }
            self.state = next
            SoundHapticsManager.shared.tap()
        } catch {
            guard self.connectionID == connectionID else { return }
            self.errorMessage = error.localizedDescription
        }
    }

    // Preserve stroke, undo and clear order even when network responses arrive slowly.
    func enqueueDraw(_ action: UniversalDrawDTO) {
        let previous = drawQueue
        let connection = connectionID
        drawQueue = Task { [weak self] in
            await previous?.value
            guard !Task.isCancelled, let self, connection == self.connectionID,
                  self.state?.drawTurnID == action.turnID, self.state?.canDraw == true else { return }
            await self.sendDraw(op: action.op, stroke: action.stroke, turnID: action.turnID)
        }
    }

    private func sendDraw(op: String, stroke: LANDrawStroke?, turnID: String) async {
        guard !baseURL.isEmpty, !token.isEmpty, !isDisconnected else { return }
        let connectionID = self.connectionID
        do {
            let dto = UniversalDrawDTO(token: token, op: op, stroke: stroke, turnID: turnID)
            let next: UniversalClientStateDTO = try await post(urlString: "\(baseURL)/api/draw", body: dto)
            guard self.connectionID == connectionID,
                  next.drawTurnID == turnID, state?.drawTurnID == turnID, next.phase == state?.phase else { return }
            partyStateRevision += 1
            self.state = next
        } catch {
            guard self.connectionID == connectionID else { return }
            errorMessage = error.localizedDescription
        }
    }

    func leaveRoom() {
        let address = baseURL
        let leavingToken = token
        // Active seats cannot be removed without breaking turn order. Keep them resumable.
        let inLobby = state?.phase == "lobby"
        if inLobby { LANSeat.forget(token: token) }
        disconnect()
        guard inLobby else { return }
        guard !address.isEmpty, !leavingToken.isEmpty else { return }
        Task {
            let _: [String: Bool]? = try? await post(
                urlString: "\(address)/api/leave",
                body: LANLeaveRequestDTO(token: leavingToken)
            )
        }
    }

    func disconnect() {
        drawQueue?.cancel()
        drawQueue = nil
        connectionID = UUID()
        pollTask?.cancel()
        pollTask = nil
        state = nil
        token = ""
        baseURL = ""
        consecutiveFailures = 0
        isConnecting = false
        isDisconnected = false
        errorMessage = nil
        partySubmissionInFlight = false
        partyStateRevision += 1
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                let interval: UInt64 = (self?.state?.isDrawingGame == true) ? 350_000_000 : 700_000_000
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled, let self else { break }
                await self.fetchStateOnce()
            }
        }
    }

    @discardableResult
    private func fetchStateOnce() async -> Bool {
        guard !baseURL.isEmpty, !token.isEmpty, !partySubmissionInFlight,
              let url = URL(string: "\(baseURL)/api/state?token=\(token)") else { return false }
        let connectionID = self.connectionID
        let revision = partyStateRevision
        do {
            let (data, response) = try await session.data(from: url)
            guard !Task.isCancelled, !partySubmissionInFlight, self.connectionID == connectionID, revision == partyStateRevision else { return false }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(UniversalClientStateDTO.self, from: data)
            guard decoded.playerId != nil else {
                LANSeat.forget(token: token)
                isDisconnected = true
                return false
            }
            consecutiveFailures = 0
            isDisconnected = false
            state = decoded
            if let name = decoded.playerName, playerName != name { playerName = name }
            return true
        } catch {
            guard !Task.isCancelled, !partySubmissionInFlight, self.connectionID == connectionID, revision == partyStateRevision else { return false }
            consecutiveFailures += 1
            if consecutiveFailures >= 3 { isDisconnected = true }
            return false
        }
    }

    private func post<Req: Encodable, Res: Decodable>(urlString: String, body: Req) async throws -> Res {
        guard let url = URL(string: urlString) else {
            throw NSError(domain: "LANClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 500
        if status >= 400 {
            if let errMap = try? JSONDecoder().decode([String: String].self, from: data),
               let msg = errMap["error"] {
                throw NSError(domain: "LANClient", code: status, userInfo: [NSLocalizedDescriptionKey: msg])
            }
            throw NSError(domain: "LANClient", code: status, userInfo: [NSLocalizedDescriptionKey: "Request failed (\(status))"])
        }
        return try JSONDecoder().decode(Res.self, from: data)
    }
}
