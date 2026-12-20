import Foundation
import SwiftUI
import UIKit

// MARK: - Gold Rush Party Models & Wire DTOs (1–2 Player Single Phone + 2–3 Player LAN)

// Keep legacy maps decodable when a guest joins an older host.
enum GoldRushMapMode: String, Codable {
    case classic
    case diamond
    case tntChaos

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .classic:  return L10n.t("Classic Mine", "经典金矿", lang: lang)
        case .diamond:  return L10n.t("Diamond Rush", "钻石深渊", lang: lang)
        case .tntChaos: return L10n.t("TNT Chaos", "炸药狂欢", lang: lang)
        }
    }
}

enum GoldRushDifficulty: String, Codable {
    case easy, normal, hard

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .easy: return L10n.t("Easy", "简单", lang: lang)
        case .normal: return L10n.t("Normal", "标准", lang: lang)
        case .hard: return L10n.t("Hard", "困难", lang: lang)
        }
    }

}

enum GoldRushLocalCourse: CaseIterable, Hashable {
    case classic, easy

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .classic: return L10n.t("Classic", "经典闯关", lang: lang)
        case .easy: return L10n.t("Easy", "简单随机", lang: lang)
        }
    }
}

enum GoldRushPerk: String, Codable, CaseIterable {
    case dynamite, strength, clover, diamondPolish, rockBook

    func price(level: Int, players: Int) -> Int {
        let range: ClosedRange<Int>
        switch self {
        case .dynamite: range = 45...220
        case .strength: range = 120...320
        case .clover: range = 60...210
        case .diamondPolish: range = 160...360
        case .rockBook: range = 40...150
        }
        return (Int.random(in: range) + min(480, (level - 1) * 25)) * players
    }
}

struct GoldRushOffer: Codable {
    let id: GoldRushPerk
    let price: Int
    var bought = false
}

struct GoldRushStage: Codable {
    let number: Int
    let goal: Int
    let earned: Int
    let balance: Int
    var cleared: Bool { balance >= goal }
}

struct GoldRushShop: Codable {
    let offers: [GoldRushOffer]
    let balance: Int
    let nextGoal: Int
}

enum GoldRushItemKind: String, Codable {
    case goldSmall
    case goldMedium
    case goldLarge
    case diamond
    case ruby
    case rockSmall
    case rockLarge
    case mysteryBag
    case coin
    case tnt
    case pig
    case diamondPig
    case mouse

    /// Scaled generously to match the reference Gold Miner proportions:
    /// massive blocking gold tiers (r=40 / 70 / 108), chunky rocks (r=44 / 72), plump ? bag (r=52), $1 coin decoy (r=22), tiny diamond (r=18).
    var radius: Double {
        switch self {
        case .goldSmall:  return 40
        case .goldMedium: return 70
        case .goldLarge:  return 108
        case .diamond:    return 18
        case .ruby:       return 20
        case .rockSmall:  return 44
        case .rockLarge:  return 72
        case .mysteryBag: return 52
        case .coin:       return 22
        case .tnt:        return 50
        case .pig:        return 34
        case .diamondPig: return 36
        case .mouse:      return 30
        }
    }

    /// Authentic 2003 classic Gold Miner item values ($50/$100/$500 gold, $11/$20 rocks, $1 decoy coin, $2 mouse/pig, $602 diamond pig, $600 diamond).
    var value: Int {
        switch self {
        case .goldSmall:  return 50
        case .goldMedium: return 100
        case .goldLarge:  return 500
        case .diamond:    return 600
        case .ruby:       return 800
        case .rockSmall:  return 11
        case .rockLarge:  return 20
        case .mysteryBag: return 100
        case .coin:       return 1
        case .tnt:        return 0
        case .pig:        return 2
        case .diamondPig: return 602
        case .mouse:      return 2
        }
    }

    /// Frame-measured against the 3 reference gameplay recordings (baseLoadedRetract = 440, emptyRetract = 920):
    /// - Empty hook: 920 px/s (~1.0s — snappy miss recovery)
    /// - Tiny $600 Diamond: 210 px/s (~3.3s from deep — matches v2 00:09→00:12.5!)
    /// - $1 Coin decoy: 238 px/s (~1.5–2s — matches v1 00:21→00:22!)
    /// - $2 Running Mouse/Gopher: 232 px/s (~1.5–2s — matches v3 00:20→00:22!)
    /// - Small $50 Gold: 180 px/s (~2.3s from mid — matches v2 00:15→00:17.3!)
    /// - Medium $100 Gold: 140 px/s (~3.2–4.5s — matches v1 00:48→00:51!)
    /// - Huge $500 Gold: 100 px/s (~8.0–8.8s from deep — matches v1 00:36→00:45 & v2 00:20→00:28!)
    /// - Small $11 Rock: 82 px/s (~3.5s shallow / ~5.5s mid — matches v1 00:04.5→00:08!)
    /// - Big $20 Rock: 64 px/s (~4.3s shallow / ~8–10s mid-deep — matches v2 00:01→00:05.5!)
    var weight: Double {
        switch self {
        case .goldSmall:  return 2.44
        case .goldMedium: return 3.14
        case .goldLarge:  return 4.40
        case .diamond:    return 2.10
        case .ruby:       return 2.15
        case .rockSmall:  return 5.36
        case .rockLarge:  return 6.88
        case .mysteryBag: return 2.65
        case .coin:       return 1.85
        case .tnt:        return 1.00
        case .pig:        return 1.95
        case .diamondPig: return 1.95
        case .mouse:      return 1.90
        }
    }
}

enum GoldRushHookState: String, Codable {
    case swinging
    case extending
    case retracting
}

enum GoldRushPhase: String, Codable {
    case lobby
    case playing
    case shop
    case result
}

struct GoldRushItem: Identifiable, Codable, Equatable {
    let id: Int
    let kind: GoldRushItemKind
    var x: Double
    var y: Double
    var radius: Double
    var value: Int
    var weight: Double
    var alive: Bool = true
    var grabbedBy: String? = nil
    var rotation: Double = 0
    var dir: Double = 1
    var speed: Double = 0
    var patrol: ClosedRange<Double>? = nil
}

struct GoldRushMiner: Identifiable, Codable, LANProfileSeat, Equatable {
    let id: String
    var name: String
    var avatar: PlayerAvatar
    var isHostDevice: Bool
    var isNativeApp: Bool
    var lastSeen: TimeInterval

    var anchorX: Double
    var angle: Double       // radians, 0 = straight down, -maxAngle...+maxAngle
    var swingDir: Double    // +1 or -1
    var hookLength: Double  // current rope length from (anchorX, railY)
    var hookState: GoldRushHookState
    var caughtItemID: Int?
    var score: Int
    var dynamite: Int
    var boostLeft: Double   // seconds remaining of Turbo Winch
    var startingDynamite = 0
    var cast = 0

    func isOnline(at now: TimeInterval) -> Bool {
        isHostDevice || (now - lastSeen) < 12
    }

    var tipPosition: (x: Double, y: Double) {
        let x = anchorX + sin(angle) * hookLength
        let y = GoldRushEngine.railY + cos(angle) * hookLength
        return (x, y)
    }
}

struct GoldRushEffect: Identifiable, Codable, Equatable {
    let id: Int
    let kind: String // "blast", "score", "boost", "tntDrop"
    let x: Double
    let y: Double
    let text: String
    let colorHex: String
    var age: Double
    let duration: Double
}

struct GoldRushActionDTO: Codable {
    let token: String
    let action: String
    let attempt: Int
    let cast: Int
    let angle: Double?
}

struct GoldRushMinerDTO: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let avatar: PlayerAvatar
    let isHost: Bool
    let isOnline: Bool
    let cast: Int
    var anchorX: Double
    var angle: Double
    var swingDir: Double
    var hookLength: Double
    var hookState: GoldRushHookState
    var caughtItemID: Int?
    var score: Int
    var dynamite: Int
    var boostLeft: Double
    var retractSpeed: Double?
}

// Send only visible data. Physics and prices stay authoritative on the host.
struct GoldRushItemDTO: Codable {
    let id: Int
    let kind: GoldRushItemKind
    let x: Int
    let y: Int
    let radius: Double
    let rotation: Double
    let dir: Double?
    let grabbedBy: String?
    let weight: Double?

    init(_ item: GoldRushItem) {
        id = item.id
        kind = item.kind
        x = Int(item.x.rounded())
        y = Int(item.y.rounded())
        radius = item.radius
        rotation = (item.rotation * 1000).rounded() / 1000
        dir = item.speed == 0 ? nil : item.dir
        grabbedBy = item.grabbedBy
        weight = item.grabbedBy == nil ? nil : item.weight
    }
}

struct GoldRushStateDTO: Codable {
    let gameKey: String
    let roomCode: String
    let lang: String
    let phase: GoldRushPhase
    let livesRemaining: Int?
    let mapMode: GoldRushMapMode
    let difficulty: GoldRushDifficulty
    let stage: GoldRushStage
    let shop: GoldRushShop?
    let sharedScreen: Bool
    let isLAN: Bool
    let perks: [GoldRushPerk]
    let attempt: Int
    let readyIn: Double
    let swingSpeed: Double
    let duration: Int
    let timeLeft: Double
    let isFrenzy: Bool // Older LAN guests still require this field when decoding.
    let shakeIntensity: Double
    let playerId: String?
    let miners: [GoldRushMinerDTO]
    let items: [GoldRushItemDTO]
    let effects: [GoldRushEffect]
}

// MARK: - Authoritative 60Hz Gold Rush Physics + LAN Party Engine

@MainActor
final class GoldRushEngine: ObservableObject {
    // Normalized mine coordinate space (identical across iPhone Canvas & Android HTML5 Canvas)
    static let worldWidth: Double  = 1000
    static let worldHeight: Double = 1380
    nonisolated static let railY: Double       = 278
    static let baseHookLen: Double = 48
    static let maxSwingAngle: Double = 80 * .pi / 180
    static let extendSpeed: Double   = 580
    static let emptyRetractSpeed: Double = 920
    static let baseLoadedRetract: Double = 440
    static let maxLoadedRetractSpeed = emptyRetractSpeed * 0.85
    static let tntBlastRadius: Double    = 215
    nonisolated static let maxPlayers: Int = 3

    @Published var phase: GoldRushPhase = .lobby
    nonisolated static let teamLives = 3

    private(set) var difficulty: GoldRushDifficulty = .easy
    private var localCourse: GoldRushLocalCourse = .classic
    private(set) var livesRemaining = 1
    @Published private(set) var stageNumber = 1
    private(set) var readyIn: Double = 0
    private var attempt = 0
    // Authentic 2003 classic Gold Miner cumulative goal increments:
    // 650 -> 1200 -> 2000 -> 3100 -> 4450 -> 6100 -> 8000 -> 10150 -> 12600 -> 15400 (+270 quadratic climb!)
    private static let quotas = [650, 550, 800, 1100, 1350, 1650, 1900, 2150, 2450, 2800]

    private var stageGoal: Int?
    private var carriedBalance = 0
    private var activePerks: [GoldRushPerk] = []
    @Published private(set) var shop: GoldRushShop?

    // Compute the target before purchases. Shopping lowers cash, never the target.
    // Classic Gold Miner quadratic acceleration (+270 per stage after Stage 10, uncapped).
    private func quota(_ level: Int) -> Int {
        let seats = Double(min(2, miners.count)) + (miners.count == 3 ? 0.65 : 0)
        let base: Int
        if level <= Self.quotas.count {
            base = Self.quotas[max(1, level) - 1]
        } else {
            base = (Self.quotas.last ?? 4750) + (level - Self.quotas.count) * 270
        }
        return Int((Double(base) * max(1, seats) / 50).rounded()) * 50
    }

    var stage: GoldRushStage {
        let earned = miners.reduce(0) { $0 + $1.score }
        return GoldRushStage(number: stageNumber, goal: stageGoal ?? quota(stageNumber),
                             earned: earned, balance: carriedBalance + earned)
    }

    // Swing stays steady on opening stages (1–3), then scales smoothly as stages deepen.
    var swingSpeed: Double {
        if stageNumber <= 3 { return 1.55 }
        if stageNumber <= 10 {
            return 1.55 + Double(stageNumber - 3) * 0.035
        }
        return min(2.35, 1.795 + Double(stageNumber - 10) * 0.045)
    }

    let roundDuration = 60
    var timeLeft: Double = 60
    var shakeIntensity: Double = 0
    // Publish one snapshot per display update, not every property write in the physics loop.
    @Published private var frameRevision = 0
    private var lastFrameTime: TimeInterval = 0
    var miners: [GoldRushMiner] = [] {
        didSet {
            if phase == .lobby { frameRevision &+= 1 }
        }
    }
    var items: [GoldRushItem] = []
    var effects: [GoldRushEffect] = []

    // LAN server state
    @Published var roomCode: String = String(format: "%04d", Int.random(in: 1000...9999))
    @Published var hostPlayerName: String = "Host"
    @Published var joinURL: String = ""
    @Published var serverRunning: Bool = false
    @Published var serverError: String? = nil
    @Published var heartbeatNow: TimeInterval = Date().timeIntervalSince1970

    private(set) var hostPlayerID: String?
    private var hostAvatar: PlayerAvatar = .king
    private var lang: AppLanguage = .chinese
    private var tokenToPlayerID: [String: String] = [:]
    private var server: LANPartyServer?
    private var avatarPNGCache: [String: Data] = [:]
    private var isLANMode: Bool = false

    private var tickTimer: Timer?
    private var heartbeatTimer: Timer?
    private var lastTickTime: TimeInterval = 0
    private var nextItemID: Int = 1
    private var nextEffectID: Int = 1
    private var stageStartedWithValuables: Bool = false
    private(set) var isPaused: Bool = false

    func setPaused(_ paused: Bool) {
        isPaused = paused
        if !paused {
            lastTickTime = ProcessInfo.processInfo.systemUptime
        }
    }

    static func isValuable(_ kind: GoldRushItemKind) -> Bool {
        switch kind {
        case .goldSmall, .goldMedium, .goldLarge, .diamond, .ruby, .mysteryBag, .diamondPig:
            return true
        case .rockSmall, .rockLarge, .tnt, .pig, .coin, .mouse:
            return false
        }
    }

    var hostMiner: GoldRushMiner? {
        miners.first { $0.id == hostPlayerID }
    }

    var onlineCount: Int {
        let now = Date().timeIntervalSince1970
        return miners.filter { $0.isOnline(at: now) }.count
    }

    var canStartLANMatch: Bool {
        miners.count >= 2 && onlineCount == miners.count
    }

    // Single-phone and LAN use the same host simulation and shop.
    func startLocal(players: [Player], course: GoldRushLocalCourse, lang: AppLanguage) {
        guard (1...2).contains(players.count) else { return }
        stopHosting()
        isLANMode = false
        self.lang = lang
        self.localCourse = course
        self.difficulty = course == .easy ? .easy : .normal
        let now = Date().timeIntervalSince1970
        miners = players.enumerated().map { index, player in
            makeMiner(id: "p\(index + 1)", name: player.name, avatar: player.avatar,
                      isHost: index == 0, isNative: true, now: now, anchorX: 500,
                      initialDir: index == 0 ? 1 : -1)
        }
        hostPlayerID = miners.first?.id
        returnToLobby()
        beginMatch()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-shotGoldRushShop") {
            miners[0].score = stage.goal
            finishMatch()
        }
        #endif
    }

    func stopLocalGame() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    // MARK: - 2. Multi-Phone LAN Hosting (2–3 Players)

    func startHosting(
        hostName: String,
        avatar: PlayerAvatar,
        language: AppLanguage
    ) {
        self.isLANMode = true
        self.lang = language
        self.difficulty = .easy
        let clean = String(hostName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        self.hostPlayerName = clean.isEmpty ? L10n.t("Host", "房主", lang: language) : clean
        self.hostAvatar = avatar
        preloadAvatarCache()
        seatHost()
        launchServer()
        startHeartbeat()
    }

    func stopHosting() {
        tickTimer?.invalidate()
        tickTimer = nil
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        server?.stop()
        server = nil
        serverRunning = false
        joinURL = ""
    }

    func ensureServerHealthy() {
        guard isLANMode else { return }
        if server == nil || !(server?.isRunning ?? false) {
            launchServer()
        } else {
            refreshAddress()
        }
    }

    func updateLanguage(_ newLang: AppLanguage) {
        lang = newLang
    }

    func updateHostProfile(name: String, avatar: PlayerAvatar) {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !clean.isEmpty else { return }
        hostPlayerName = clean
        hostAvatar = avatar
        if let id = hostPlayerID, let idx = miners.firstIndex(where: { $0.id == id }) {
            miners[idx].name = clean
            miners[idx].avatar = avatar
        }
        publishBonjourMetadata()
    }

    func removePlayer(id: String) {
        guard phase == .lobby, id != hostPlayerID else { return }
        miners.removeAll { $0.id == id }
        tokenToPlayerID = tokenToPlayerID.filter { $0.value != id }
        layoutMiners()
        publishBonjourMetadata()
    }

    func returnToLobby() {
        tickTimer?.invalidate()
        tickTimer = nil
        phase = .lobby
        resetRun()
        publishBonjourMetadata()
    }

    private func resetRun() {
        stageNumber = 1
        shop = nil
        stageGoal = nil
        carriedBalance = 0
        activePerks = []
        readyIn = 0
        for i in miners.indices {
            miners[i].score = 0
            miners[i].startingDynamite = 0
            miners[i].dynamite = 0
        }
        items = []
        effects = []
        timeLeft = Double(roundDuration)
        livesRemaining = miners.count > 1 ? Self.teamLives : 1
    }

    @discardableResult
    func startLANMatch() -> Bool {
        guard isLANMode, phase == .lobby, canStartLANMatch else { return false }
        resetRun()
        beginMatch()
        publishBonjourMetadata()
        return true
    }

    // A fresh LAN run needs a host quota check. Shop purchases and retries
    // with lives left continue the same run via the ordinary advance action.
    var needsLANRestart: Bool { isLANMode && phase == .result && livesRemaining == 0 }

    func canRestartLANRun(playerID: String, attempt: Int) -> Bool {
        needsLANRestart && playerID == hostPlayerID && self.attempt == attempt && onlineCount >= 2
    }

    func restartLANRun(playerID: String, attempt: Int) -> Bool {
        guard canRestartLANRun(playerID: playerID, attempt: attempt) else { return false }
        return advanceRun(revision: 0)
    }

    private func advanceRun(revision: Int) -> Bool {
        guard phase == .shop || phase == .result else { return false }
        let next = shop
        if let next, revision != next.offers.filter(\.bought).count { return false }
        if isLANMode && !canStartLANMatch {
            guard onlineCount >= 2 else { return false }
            let now = Date().timeIntervalSince1970
            let offline = Set(miners.filter { !$0.isOnline(at: now) }.map(\.id))
            miners.removeAll { offline.contains($0.id) }
            tokenToPlayerID = tokenToPlayerID.filter { !offline.contains($0.value) }
        }
        if let next {
            stageGoal = next.nextGoal
            carriedBalance = next.balance
            activePerks = next.offers.filter(\.bought).map(\.id)
            stageNumber += 1
            for i in miners.indices {
                let count = miners[i].dynamite + (activePerks.contains(.dynamite) ? 1 : 0)
                miners[i].startingDynamite = count
            }
        } else if livesRemaining == 0 {
            resetRun()
        }
        // Retries retain the original gear and wallet, never loot from a failed attempt.
        shop = nil
        beginMatch()
        if isLANMode { publishBonjourMetadata() }
        return true
    }

    private func purchase(_ id: GoldRushPerk) -> Bool {
        guard phase == .shop, let current = shop,
              let i = current.offers.firstIndex(where: { $0.id == id }),
              !current.offers[i].bought, current.offers[i].price <= current.balance else { return false }
        var offers = current.offers
        offers[i].bought = true
        shop = GoldRushShop(offers: offers, balance: current.balance - offers[i].price, nextGoal: current.nextGoal)
        return true
    }

    #if DEBUG
    func debugSeatFakePlayers(_ names: [String]) {
        guard phase == .lobby else { return }
        let now = Date().timeIntervalSince1970
        let avatars: [PlayerAvatar] = [.demon, .detective, .painter, .dj, .magician]
        for (i, n) in names.prefix(Self.maxPlayers - miners.count).enumerated() {
            let id = "debug_\(i)"
            if !miners.contains(where: { $0.id == id }) {
                miners.append(makeMiner(id: id, name: n, avatar: avatars[i % avatars.count], isHost: false, isNative: true, now: now, anchorX: 500, initialDir: i % 2 == 0 ? 1 : -1))
            }
        }
        layoutMiners()
    }
    #endif

    // MARK: - Player Actions (Local Tap / LAN Post)

    func triggerDrop(playerID: String, angle: Double? = nil) {
        guard phase == .playing, readyIn == 0,
              let idx = miners.firstIndex(where: { $0.id == playerID }) else { return }
        guard miners[idx].hookState == .swinging else { return }
        // Accept the visible angle within a short network window. The host still simulates every hit.
        if let angle, angle.isFinite, abs(angle) <= Self.maxSwingAngle + 0.0001,
           abs(angle - miners[idx].angle) <= swingSpeed * 0.18 {
            miners[idx].angle = angle
        }
        miners[idx].hookState = .extending
        miners[idx].lastSeen = Date().timeIntervalSince1970
    }

    func triggerDynamite(playerID: String) {
        guard phase == .playing,
              let idx = miners.firstIndex(where: { $0.id == playerID }) else { return }
        guard miners[idx].dynamite > 0 else { return }
        guard miners[idx].hookState == .retracting, let itemID = miners[idx].caughtItemID else { return }

        miners[idx].dynamite -= 1
        miners[idx].caughtItemID = nil
        miners[idx].lastSeen = Date().timeIntervalSince1970

        if let itemIdx = items.firstIndex(where: { $0.id == itemID }) {
            let pos = miners[idx].tipPosition
            items[itemIdx].alive = false
            items[itemIdx].grabbedBy = nil
            spawnEffect(kind: "blast", x: pos.x, y: pos.y, text: "BOOM!", colorHex: "FF6B4A", duration: 0.55)
            shakeIntensity = max(shakeIntensity, 10)
        }
    }

    // MARK: - Core 60Hz Authoritative Simulation

    private func beginMatch() {
        tickTimer?.invalidate()
        attempt += 1
        if stageGoal == nil { stageGoal = quota(stageNumber) }
        readyIn = isLANMode ? 2 : 0
        nextItemID = 1
        nextEffectID = 1
        shakeIntensity = 0
        timeLeft = Double(roundDuration)
        effects = []

        layoutMiners()
        for i in miners.indices {
            miners[i].angle = (i % 2 == 0 ? -0.45 : 0.45)
            miners[i].swingDir = (i % 2 == 0 ? 1 : -1)
            miners[i].hookLength = Self.baseHookLen
            miners[i].hookState = .swinging
            miners[i].caughtItemID = nil
            miners[i].score = 0
            miners[i].cast = 0
            let stock = miners[i].startingDynamite
            miners[i].dynamite = stock
            miners[i].boostLeft = 0
        }

        items = generateMinefield()
        stageStartedWithValuables = items.contains { Self.isValuable($0.kind) }
        isPaused = false
        phase = .playing
        lastTickTime = ProcessInfo.processInfo.systemUptime

        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepPhysics()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stepPhysics() {
        guard phase == .playing, !isPaused else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - lastTickTime
        lastTickTime = now
        // Bound individual physics steps so a dropped frame cannot skip a small gem.
        var remaining = min(elapsed, 0.25)
        while remaining > 0 && phase == .playing {
            let dt = min(remaining, 1.0 / 60)
            advance(dt)
            remaining -= dt
        }
        if now - lastFrameTime >= 0.030 {
            lastFrameTime = now
            frameRevision &+= 1
        }
    }

    private func advance(_ dt: Double) {
        if readyIn > 0 {
            readyIn = max(0, readyIn - dt)
            return
        }
        timeLeft = max(0, timeLeft - dt)
        if shakeIntensity > 0 {
            shakeIntensity = max(0, shakeIntensity - dt * 28)
        }

        // Authored boards can give each moving prize its own lane.
        for j in items.indices where items[j].alive && items[j].grabbedBy == nil && items[j].speed > 0 {
            let patrol = items[j].patrol ?? 75...(Self.worldWidth - 75)
            items[j].x += items[j].dir * items[j].speed * dt
            if items[j].x > patrol.upperBound {
                items[j].x = patrol.upperBound
                items[j].dir = -1
            } else if items[j].x < patrol.lowerBound {
                items[j].x = patrol.lowerBound
                items[j].dir = 1
            }
        }

        // Advance visual FX
        for i in effects.indices {
            effects[i].age += dt
        }
        effects.removeAll { $0.age >= $0.duration }

        let speed = swingSpeed
        let hasStrength = activePerks.contains(.strength)

        for i in miners.indices {
            if miners[i].boostLeft > 0 {
                miners[i].boostLeft = max(0, miners[i].boostLeft - dt)
            }

            switch miners[i].hookState {
            case .swinging:
                miners[i].angle += miners[i].swingDir * speed * dt
                if miners[i].angle >= Self.maxSwingAngle {
                    miners[i].angle = 2 * Self.maxSwingAngle - miners[i].angle
                    miners[i].swingDir = -1
                } else if miners[i].angle <= -Self.maxSwingAngle {
                    miners[i].angle = -2 * Self.maxSwingAngle - miners[i].angle
                    miners[i].swingDir = 1
                }
                miners[i].hookLength = Self.baseHookLen

            case .extending:
                let boost = miners[i].boostLeft > 0 ? 1.35 : 1.0
                miners[i].hookLength += Self.extendSpeed * boost * dt
                let tip = miners[i].tipPosition

                // Boundary hit -> retract empty
                if tip.x <= 24 || tip.x >= Self.worldWidth - 24 || tip.y >= Self.worldHeight - 24 {
                    miners[i].hookState = .retracting
                    continue
                }

                // Check collision against alive, ungrabbed mine items (tight visual-edge hitbox — no magnetic suction!)
                var hitIndex: Int?
                var bestDist = Double.greatestFiniteMagnitude
                for j in items.indices {
                    guard items[j].alive && items[j].grabbedBy == nil else { continue }
                    let dx = tip.x - items[j].x
                    let dy = tip.y - items[j].y
                    let hitPad: Double = (items[j].kind == .diamond || items[j].kind == .ruby || items[j].kind == .coin) ? 5 : 2
                    let hitR = items[j].radius * 0.90 + hitPad
                    let d2 = dx * dx + dy * dy
                    if d2 <= hitR * hitR && d2 < bestDist {
                        bestDist = d2
                        hitIndex = j
                    }
                }

                if let hitIdx = hitIndex {
                    let item = items[hitIdx]
                    if item.kind == .tnt {
                        detonateTNT(atIndex: hitIdx, triggeredBy: miners[i].id)
                        miners[i].hookState = .retracting
                        miners[i].caughtItemID = nil
                    } else {
                        items[hitIdx].grabbedBy = miners[i].id
                        miners[i].caughtItemID = item.id
                        miners[i].hookState = .retracting
                    }
                }

            case .retracting:
                let load = heldItemIndex(for: miners[i])
                let speed = Self.retractionSpeed(
                    weight: load.map { items[$0].weight },
                    hasWinchBoost: miners[i].boostLeft > 0,
                    hasStrength: hasStrength
                )
                miners[i].hookLength = max(Self.baseHookLen, miners[i].hookLength - speed * dt)
                if let itemIdx = load {
                    let tip = miners[i].tipPosition
                    items[itemIdx].x = tip.x
                    items[itemIdx].y = tip.y + items[itemIdx].radius * 0.45
                } else {
                    miners[i].caughtItemID = nil
                }

                if miners[i].hookLength <= Self.baseHookLen + 0.5 {
                    miners[i].hookLength = Self.baseHookLen
                    miners[i].hookState = .swinging
                    miners[i].cast += 1
                    if let itemIdx = load {
                        collectItem(itemIdx: itemIdx, byMinerIdx: i)
                    }
                    miners[i].caughtItemID = nil
                }
            }
        }

        let valuablesLeft = items.contains { $0.alive && Self.isValuable($0.kind) }
        let holdingValuable = miners.contains { miner in
            guard let idx = heldItemIndex(for: miner) else { return false }
            return Self.isValuable(items[idx].kind)
        }
        let remainingMinorValue = items.reduce(0) { sum, item in
            guard item.alive && !Self.isValuable(item.kind) else { return sum }
            let mult = (item.kind == .rockSmall || item.kind == .rockLarge) && activePerks.contains(.rockBook) ? 3 : 1
            return sum + item.value * mult
        }
        let earlyFail = !stage.cleared && timeLeft < Double(roundDuration) - 1.5 && (stage.balance + remainingMinorValue < stage.goal)
        let nothingWorthDigging = stageStartedWithValuables && !items.isEmpty && !valuablesLeft && !holdingValuable &&
            (stage.cleared || earlyFail)
        if timeLeft <= 0 || nothingWorthDigging {
            finishMatch()
        }
    }

    private func heldItemIndex(for miner: GoldRushMiner) -> Int? {
        guard let id = miner.caughtItemID else { return nil }
        return items.firstIndex { $0.id == id && $0.alive }
    }

    static func retractionSpeed(weight: Double?, hasWinchBoost: Bool, hasStrength: Bool) -> Double {
        guard let weight else { return Self.emptyRetractSpeed }
        let winchBoost = hasWinchBoost ? 2.15 : 1.0
        let strength = hasStrength ? 2.0 : 1.0
        let boostedSpeed = Self.baseLoadedRetract / max(0.55, weight) * winchBoost * strength
        return min(Self.maxLoadedRetractSpeed, boostedSpeed)
    }

    private func collectItem(itemIdx: Int, byMinerIdx minerIdx: Int) {
        let item = items[itemIdx]
        items[itemIdx].alive = false
        items[itemIdx].grabbedBy = nil

        let x = miners[minerIdx].anchorX
        let y = Self.railY + 34

        switch item.kind {
        case .mysteryBag:
            let clover = activePerks.contains(.clover)
            let roll = Int.random(in: 0..<100)
            if roll < (clover ? 65 : 60) {
                let bonus = clover ? Int.random(in: 120...320) : ([20, 40, 60, 100, 150, 200].randomElement() ?? 100)
                let roundedBonus = (bonus / 5) * 5
                miners[minerIdx].score += roundedBonus
                spawnEffect(kind: "score", x: x, y: y, text: "+$\(roundedBonus)!", colorHex: "FFD35E", duration: 1.1)
            } else if roll < (clover ? 85 : 80) {
                miners[minerIdx].boostLeft = max(miners[minerIdx].boostLeft, 12.0)
                spawnEffect(kind: "boost", x: x, y: y, text: L10n.t("⚡ STRENGTH!", "⚡ 大力加持!", lang: lang), colorHex: "38E0A8", duration: 1.2)
            } else {
                miners[minerIdx].dynamite += 1
                spawnEffect(kind: "boost", x: x, y: y, text: L10n.t("🧨 +1 TNT", "🧨 +1 炸药", lang: lang), colorHex: "FF785A", duration: 1.1)
            }

        default:
            let earned: Int
            switch item.kind {
            case .diamond, .diamondPig:
                earned = activePerks.contains(.diamondPolish) ? (item.kind == .diamond ? 900 : 902) : item.value
            case .rockSmall, .rockLarge:
                earned = item.value * (activePerks.contains(.rockBook) ? 3 : 1)
            default: earned = item.value
            }
            miners[minerIdx].score += earned
            let color = (item.kind == .diamond || item.kind == .ruby) ? "5CE1FF" : (earned >= 250 ? "FFD35E" : "E2E2EA")
            spawnEffect(kind: "score", x: x, y: y, text: "+$\(earned)", colorHex: color, duration: 1.0)
        }
    }

    private func detonateTNT(atIndex tntIndex: Int, triggeredBy actorID: String) {
        guard items[tntIndex].alive else { return }
        let cx = items[tntIndex].x
        let cy = items[tntIndex].y
        items[tntIndex].alive = false
        items[tntIndex].grabbedBy = nil

        spawnEffect(kind: "blast", x: cx, y: cy, text: "BOOM!", colorHex: "FF5C4D", duration: 0.72)
        shakeIntensity = 18

        var chainIndices: [Int] = []
        let r2 = Self.tntBlastRadius * Self.tntBlastRadius

        for j in items.indices {
            guard items[j].alive else { continue }
            let dx = items[j].x - cx
            let dy = items[j].y - cy
            if dx * dx + dy * dy <= r2 {
                if items[j].kind == .tnt {
                    chainIndices.append(j)
                } else {
                    // Sabotage! If a rival was reeling this item in, blast shakes it loose!
                    if let ownerID = items[j].grabbedBy,
                       let mIdx = miners.firstIndex(where: { $0.id == ownerID }) {
                        miners[mIdx].caughtItemID = nil
                        spawnEffect(
                            kind: "tntDrop",
                            x: items[j].x,
                            y: items[j].y,
                            text: L10n.t("BLASTED!", "被炸飞!", lang: lang),
                            colorHex: "FF788B",
                            duration: 1.0
                        )
                    }
                    items[j].alive = false
                    items[j].grabbedBy = nil
                }
            }
        }

        for chainIdx in chainIndices {
            detonateTNT(atIndex: chainIdx, triggeredBy: actorID)
        }
    }

    private func finishMatch() {
        guard phase == .playing else { return }
        tickTimer?.invalidate()
        tickTimer = nil
        let completed = stage
        if completed.cleared {
            // Classic Gold Miner shop: every item rolls independently (~42–55%), so Strength Drink
            // is NOT guaranteed every stage and stock count genuinely varies from 1 to 5 items!
            var stocked: [GoldRushPerk] = []
            for perk in GoldRushPerk.allCases {
                let chance: Int
                switch perk {
                case .dynamite: chance = 55
                case .strength: chance = 42
                case .clover, .diamondPolish, .rockBook: chance = 45
                }
                if Int.random(in: 0..<100) < chance {
                    stocked.append(perk)
                }
            }
            if stocked.isEmpty {
                stocked = [GoldRushPerk.allCases.randomElement() ?? .dynamite]
            }
            stocked.shuffle()
            let offers = stocked.map {
                GoldRushOffer(id: $0, price: $0.price(level: stageNumber, players: miners.count))
            }
            shop = GoldRushShop(offers: offers, balance: completed.balance,
                                nextGoal: completed.goal + quota(stageNumber + 1))
            phase = .shop
        } else {
            livesRemaining = max(0, livesRemaining - 1)
            phase = .result
        }
        if isLANMode {
            publishBonjourMetadata()
        }
    }

    private func spawnEffect(kind: String, x: Double, y: Double, text: String, colorHex: String, duration: Double) {
        let fx = GoldRushEffect(id: nextEffectID, kind: kind, x: x, y: y, text: text, colorHex: colorHex, age: 0, duration: duration)
        nextEffectID += 1
        effects.append(fx)
        if effects.count > 18 {
            effects.removeFirst(effects.count - 18)
        }
    }

    // MARK: - Fixed and Procedural Minefields

    private func generateMinefield() -> [GoldRushItem] {
        if !isLANMode && localCourse == .classic {
            return GoldRushClassicCourse.placements(for: stageNumber, sharedScreen: miners.count == 2)
                .map { placement in
                    makeItem(kind: placement.kind, x: placement.x, y: placement.y,
                             rotation: 0, direction: placement.direction, patrol: placement.patrol)
                }
        }

        var specs = randomStageItems()
        for _ in 1..<miners.count {
            specs += [.goldLarge, .goldMedium, .goldSmall, .mysteryBag, .rockSmall]
        }
        var placed: [GoldRushItem] = []
        for kind in specs {
            if let item = placeNonOverlapping(kind: kind, existing: placed) {
                placed.append(item)
            }
        }
        return placed
    }

    private func randomStageItems() -> [GoldRushItemKind] {
        // Authentic classic cadence for LAN / quick mode: heavy rocks, huge $500 gold, rare diamonds.
        let gold: [GoldRushItemKind] = [
            .goldLarge, .goldLarge, .goldMedium, .goldMedium,
            .goldSmall, .goldSmall, .goldSmall, .mysteryBag
        ]
        switch stageNumber {
        case 1:
            return gold + [.rockSmall, .rockSmall, .rockLarge, .rockLarge]
        case 2:
            return gold + [.goldLarge, .mouse, .rockSmall, .rockSmall, .rockLarge, .rockLarge, .rockLarge]
        case 3:
            return gold + [.goldLarge, .mouse, .diamond, .diamond, .rockSmall, .rockSmall, .rockLarge, .rockLarge]
        case 4:
            return gold + [.goldLarge, .mysteryBag, .mouse, .mouse, .pig, .rockSmall, .rockSmall, .rockLarge, .rockLarge]
        default:
            // Progressive escalation for Stage 5+: deeper tiers add denser rocks, TNT, scurrying mice & tiny diamonds.
            let tier = max(0, (stageNumber - 5) / 3)
            let obstacleSets: [[GoldRushItemKind]] = [
                [.tnt, .rockSmall, .rockLarge, .rockLarge, .rockLarge, .diamond, .diamond, .diamondPig, .mouse],
                [.tnt, .tnt, .rockSmall, .rockSmall, .rockLarge, .rockLarge, .diamond, .diamond, .mouse, .mouse],
                [.rockSmall, .rockSmall, .rockLarge, .rockLarge, .rockLarge, .diamond, .diamondPig, .mysteryBag, .mouse]
            ]
            var specs = gold + [.goldLarge] + obstacleSets[(stageNumber - 5) % obstacleSets.count]
            if tier >= 1 {
                specs += Array(repeating: .diamond, count: min(4, tier))
                specs += Array(repeating: .rockLarge, count: min(3, tier))
                specs += Array(repeating: .tnt, count: min(2, (tier + 1) / 2))
            }
            if tier >= 2 {
                specs += [.diamondPig, .mouse]
            }
            return specs
        }
    }

    private func placeNonOverlapping(kind: GoldRushItemKind, existing: [GoldRushItem]) -> GoldRushItem? {
        let r = kind.radius
        let minY: Double
        let maxY: Double
        switch kind {
        case .goldSmall, .rockSmall, .coin:
            minY = 415; maxY = 950
        case .pig, .diamondPig, .mouse:
            minY = 510; maxY = 1040
        case .goldMedium, .mysteryBag, .tnt:
            minY = 470; maxY = 1150
        case .goldLarge, .rockLarge:
            minY = 640; maxY = 1280
        case .diamond, .ruby:
            minY = 700; maxY = 1295
        }

        let depthOffset: Double
        switch kind {
        case .goldSmall, .goldMedium, .goldLarge:
            depthOffset = -75
        default:
            depthOffset = 0
        }
        let depthRange = (minY + depthOffset)...min(maxY + depthOffset, Self.worldHeight - r - 15)
        for _ in 0..<45 {
            let x = Double.random(in: (65 + r)...(Self.worldWidth - 65 - r))
            let y = Double.random(in: depthRange)
            // Leave both same-screen inventory buttons clear, even at 320 pt.
            if !isLANMode && miners.count == 2 && y - r < 475 && (x - r < 230 || x + r > 770) { continue }
            let ok = existing.allSatisfy { other in
                let dx = x - other.x
                let dy = y - other.y
                let minDist = r + other.radius + 18
                return dx * dx + dy * dy >= minDist * minDist
            }
            if ok {
                let isMover = (kind == .pig || kind == .diamondPig || kind == .mouse)
                return makeItem(kind: kind, x: x, y: y,
                                rotation: isMover ? 0 : Double.random(in: -0.45...0.45),
                                direction: Bool.random() ? 1 : -1)
            }
        }
        return nil
    }

    private func makeItem(kind: GoldRushItemKind, x: Double, y: Double,
                          rotation: Double, direction: Double, patrol: ClosedRange<Double>? = nil) -> GoldRushItem {
        defer { nextItemID += 1 }
        let speedScale = 1.0 + min(0.85, Double(max(0, stageNumber - 6)) * 0.065)
        let speed: Double
        switch kind {
        case .pig: speed = 115 * speedScale
        case .mouse: speed = 155 * speedScale
        case .diamondPig: speed = 145 * speedScale
        default: speed = 0
        }
        return GoldRushItem(id: nextItemID, kind: kind, x: x, y: y, radius: kind.radius,
                            value: kind.value, weight: kind.weight, rotation: rotation,
                            dir: direction, speed: speed, patrol: patrol)
    }

    private func layoutMiners() {
        let count = miners.count
        guard count > 0 else { return }
        if count == 1 {
            miners[0].anchorX = 500
        } else if count == 2 {
            miners[0].anchorX = 350
            miners[1].anchorX = 650
        } else {
            let left = 135.0
            let right = Self.worldWidth - 135.0
            let step = (right - left) / Double(count - 1)
            for i in 0..<count {
                miners[i].anchorX = left + Double(i) * step
            }
        }
    }

    private func makeMiner(id: String, name: String, avatar: PlayerAvatar, isHost: Bool, isNative: Bool, now: TimeInterval, anchorX: Double, initialDir: Double) -> GoldRushMiner {
        GoldRushMiner(
            id: id,
            name: name,
            avatar: avatar,
            isHostDevice: isHost,
            isNativeApp: isNative,
            lastSeen: now,
            anchorX: anchorX,
            angle: initialDir * -0.45,
            swingDir: initialDir,
            hookLength: Self.baseHookLen,
            hookState: .swinging,
            caughtItemID: nil,
            score: 0,
            dynamite: 0,
            boostLeft: 0
        )
    }

    // MARK: - LAN Server Lifecycle & Routing

    private func seatHost() {
        let now = Date().timeIntervalSince1970
        let id = hostPlayerID ?? UUID().uuidString
        hostPlayerID = id
        if let idx = miners.firstIndex(where: { $0.id == id }) {
            miners[idx].name = hostPlayerName
            miners[idx].avatar = hostAvatar
            miners[idx].lastSeen = now
        } else {
            miners.insert(makeMiner(id: id, name: hostPlayerName, avatar: hostAvatar, isHost: true, isNative: true, now: now, anchorX: 500, initialDir: 1), at: 0)
        }
        layoutMiners()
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
            preferredPort: 8090,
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

    private func refreshAddress() {
        guard let srv = server, srv.isRunning else { return }
        let addr = LANPartyServer.localIPv4Addresses()
        if addr.primary == "127.0.0.1" {
            joinURL = ""
            serverError = L10n.t("Connect to Wi-Fi or a hotspot to invite players.", "连上 Wi-Fi 或热点后就能邀请玩家。", lang: lang)
        } else {
            joinURL = "http://\(addr.primary):\(srv.port)"
            serverError = nil
        }
        publishBonjourMetadata()
    }

    private func currentBonjourMetadata() -> [String: String] {
        [
            "room": roomCode,
            "host": hostPlayerName,
            "game": GameType.goldRush.rawValue,
            "players": String(miners.count),
            "max": String(Self.maxPlayers),
            "phase": phase.rawValue
        ]
    }

    private func publishBonjourMetadata() {
        server?.updateBonjourMetadata(currentBonjourMetadata())
    }

    private func startHeartbeat() {
        heartbeatTimer?.invalidate()
        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.heartbeatNow = Date().timeIntervalSince1970
                if let id = self.hostPlayerID, let idx = self.miners.firstIndex(where: { $0.id == id }) {
                    self.miners[idx].lastSeen = self.heartbeatNow
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        heartbeatTimer = timer
    }

    private static var cachedAvatarDataURLs: [String: String] = [:]

    /// Cached base64 PNG data URLs of all TablePop 3D characters for offline WKWebView rendering.
    static func avatarBase64DataURLs() -> [String: String] {
        if !cachedAvatarDataURLs.isEmpty { return cachedAvatarDataURLs }
        var map: [String: String] = [:]
        for av in PlayerAvatar.allCases {
            if let img = UIImage(named: av.assetName),
               let data = Self.resizedPNG(img, maxDimension: 148) {
                map[av.rawValue] = "data:image/png;base64," + data.base64EncodedString()
            }
        }
        cachedAvatarDataURLs = map
        return map
    }

    private func preloadAvatarCache() {
        guard avatarPNGCache.isEmpty else { return }
        for av in PlayerAvatar.allCases {
            if let img = UIImage(named: av.assetName),
               let data = Self.resizedPNG(img, maxDimension: 140) {
                avatarPNGCache[av.rawValue] = data
            }
        }
    }

    private static func resizedPNG(_ image: UIImage, maxDimension: CGFloat) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image.pngData() }
        let scale = min(1, maxDimension / max(size.width, size.height))
        let target = CGSize(width: round(size.width * scale), height: round(size.height * scale))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).pngData { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    private func route(request: LANPartyServer.HTTPRequest) -> LANPartyServer.HTTPResponse {
        switch (request.method, request.path) {
        case ("GET", "/"), ("GET", "/index.html"):
            return .html(Self.webClientHTML(roomCode: roomCode))
        case ("GET", let path) where path.hasPrefix("/art/") && path.hasSuffix(".png"):
            let key = String(path.dropFirst(5).dropLast(4))
            if let data = avatarPNGCache[key] {
                var resp = LANPartyServer.HTTPResponse.png(data)
                resp.cachePolicy = "public, max-age=3600"
                return resp
            }
            return .notFound()
        case ("GET", "/api/state"):
            let token = request.query["token"] ?? ""
            let playerID = tokenToPlayerID[token]
            if let pid = playerID, let idx = miners.firstIndex(where: { $0.id == pid }) {
                miners[idx].lastSeen = Date().timeIntervalSince1970
            }
            return .json(buildStateDTO(forPlayerID: playerID))
        case ("POST", "/api/join"):
            return handleJoin(body: request.body)
        case ("POST", "/api/profile"):
            let resp = LANProfiles.edit(request.body, inLobby: phase == .lobby, tokens: tokenToPlayerID, players: &miners, lang: lang)
            publishBonjourMetadata()
            return resp
        case ("POST", "/api/leave"):
            guard phase == .lobby else { return .json(["ok": false]) }
            if let dto = try? JSONDecoder().decode(LANLeaveRequestDTO.self, from: request.body),
               let pid = tokenToPlayerID[dto.token],
               pid != hostPlayerID {
                tokenToPlayerID.removeValue(forKey: dto.token)
                miners.removeAll { $0.id == pid }
                layoutMiners()
                publishBonjourMetadata()
            }
            return .json(["ok": true])
        case ("POST", "/api/action"):
            return handleAction(body: request.body)
        default:
            return .notFound()
        }
    }

    private func handleJoin(body: Data) -> LANPartyServer.HTTPResponse {
        guard let dto = try? JSONDecoder().decode(JoinRequestDTO.self, from: body) else {
            return .badRequest(L10n.t("Invalid request.", "请求格式错误。", lang: lang))
        }
        let now = Date().timeIntervalSince1970
        if let existingToken = dto.token,
           let pid = tokenToPlayerID[existingToken],
           let idx = miners.firstIndex(where: { $0.id == pid }) {
            miners[idx].lastSeen = now
            return .json(JoinResponseDTO(token: existingToken, playerId: pid, name: miners[idx].name))
        }
        guard phase == .lobby else {
            return .badRequest(L10n.t("Match is already in progress.", "游戏已经开始，请等下一局。", lang: lang))
        }
        guard miners.count < Self.maxPlayers else {
            return .badRequest(L10n.t("Room is full (max 3).", "房间已满（最多 3 人）。", lang: lang))
        }
        let rawName = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = (lang.usesChineseArtwork ? LANProfiles.nicknamesZH : LANProfiles.nicknamesEN).randomElement() ?? "Miner"
        let chosen = rawName.isEmpty ? fallback : String(rawName.prefix(18))
        let uniqueName = LANProfiles.availableName(chosen, among: miners.map(\.name))

        let usedAvatars = Set(miners.map(\.avatar))
        let fallbackAvatar = PlayerAvatar.allCases.first { !usedAvatars.contains($0) } ?? .demon
        let avatar = dto.avatar ?? fallbackAvatar

        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let pid = UUID().uuidString
        let miner = makeMiner(id: pid, name: uniqueName, avatar: avatar, isHost: false, isNative: dto.clientType == "ios", now: now, anchorX: 500, initialDir: miners.count % 2 == 0 ? 1 : -1)
        miners.append(miner)
        tokenToPlayerID[token] = pid
        layoutMiners()
        publishBonjourMetadata()
        SoundHapticsManager.shared.tap()
        return .json(JoinResponseDTO(token: token, playerId: pid, name: uniqueName))
    }

    private func handleAction(body: Data) -> LANPartyServer.HTTPResponse {
        guard let dto = try? JSONDecoder().decode(GoldRushActionDTO.self, from: body),
              let pid = tokenToPlayerID[dto.token] else {
            return .badRequest(L10n.t("Please rejoin.", "请重新加入房间。", lang: lang))
        }
        return applyAction(dto.action, playerID: pid, attempt: dto.attempt, cast: dto.cast, angle: dto.angle)
    }

    @discardableResult
    func applyAction(_ action: String, playerID pid: String, attempt: Int, cast: Int, angle: Double?) -> LANPartyServer.HTTPResponse {
        guard attempt == self.attempt, let miner = miners.first(where: { $0.id == pid }) else {
            return .json(["ok": false])
        }
        if action == "advance" {
            return .json(["ok": pid == hostPlayerID && !needsLANRestart && advanceRun(revision: cast)])
        }
        if action.hasPrefix("buy:"), let perk = GoldRushPerk(rawValue: String(action.dropFirst(4))) {
            return .json(["ok": purchase(perk)])
        }
        guard phase == .playing, readyIn == 0, miner.cast == cast else {
            return .json(["ok": false])
        }
        switch action {
        case "drop":
            guard miner.hookState == .swinging else { return .json(["ok": false]) }
            triggerDrop(playerID: pid, angle: angle)
        case "dynamite":
            guard miner.dynamite > 0, miner.caughtItemID != nil else { return .json(["ok": false]) }
            triggerDynamite(playerID: pid)
        default:
            return .json(["ok": false])
        }
        return .json(["ok": true])
    }

    func buildStateDTO(forPlayerID playerID: String?) -> GoldRushStateDTO {
        let now = Date().timeIntervalSince1970
        let hasStrength = activePerks.contains(.strength)
        let minerDTOs = miners.map { m in
            let speed: Double?
            if m.hookState == .retracting {
                speed = Self.retractionSpeed(
                    weight: heldItemIndex(for: m).map { items[$0].weight },
                    hasWinchBoost: m.boostLeft > 0,
                    hasStrength: hasStrength
                )
            } else {
                speed = nil
            }
            return GoldRushMinerDTO(
                id: m.id,
                name: m.name,
                avatar: m.avatar,
                isHost: m.isHostDevice,
                isOnline: !isLANMode || m.isOnline(at: now),
                cast: m.cast,
                anchorX: m.anchorX,
                angle: m.angle,
                swingDir: m.swingDir,
                hookLength: m.hookLength,
                hookState: m.hookState,
                caughtItemID: m.caughtItemID,
                score: m.score,
                dynamite: m.dynamite,
                boostLeft: m.boostLeft,
                retractSpeed: speed
            )
        }
        return GoldRushStateDTO(
            gameKey: GameType.goldRush.rawValue,
            roomCode: roomCode,
            lang: lang.usesChineseArtwork ? "zh" : "en",
            phase: phase,
            livesRemaining: phase == .lobby && isLANMode ? Self.teamLives : livesRemaining,
            mapMode: .classic,
            difficulty: difficulty,
            stage: stage,
            shop: shop,
            sharedScreen: !isLANMode && miners.count == 2,
            isLAN: isLANMode,
            perks: activePerks,
            attempt: attempt,
            readyIn: readyIn,
            swingSpeed: swingSpeed,
            duration: roundDuration,
            timeLeft: timeLeft,
            isFrenzy: false,
            shakeIntensity: shakeIntensity,
            playerId: playerID,
            miners: minerDTOs,
            items: phase == .playing ? items.filter(\.alive).map(GoldRushItemDTO.init) : [],
            effects: phase == .playing ? effects : []
        )
    }

    // MARK: - Bundled Open-Source Gold Miner HTML (Shared by WKWebView & Android LAN Guests!)

    static func bundledClassicHTML() -> String {
        if let url = Bundle.main.url(forResource: "GoldMinerClassic", withExtension: "html"),
           let html = try? String(contentsOf: url, encoding: .utf8) {
            return html
        }
        return "<!doctype html><html><body><h2>GoldMinerClassic.html missing from bundle</h2></body></html>"
    }

    private static func webClientHTML(roomCode: String) -> String {
        let base = bundledClassicHTML()
        let injection = "<script>window.__LAN_ROOM_CODE__ = \"\(roomCode)\";</script>\n</head>"
        return base.replacingOccurrences(of: "</head>", with: injection)
    }
}

// MARK: - Native iOS LAN Client Controller (Canvas interpolates between snapshots)

@MainActor
final class GoldRushLANClientController: ObservableObject {
    @Published var state: GoldRushStateDTO?
    @Published var isConnecting: Bool = false
    @Published var isDisconnected: Bool = false
    @Published var errorMessage: String?

    private var baseURL: String = ""
    private var token: String = ""
    private var pollTask: Task<Void, Never>?
    private var failureCount: Int = 0

    func join(baseURL: String, playerName: String, avatar: PlayerAvatar, roomCode: String?) async -> Bool {
        disconnect()
        self.baseURL = OneNightLANClientController.normalizeBaseURL(baseURL)
        guard !self.baseURL.isEmpty, let url = URL(string: "\(self.baseURL)/api/join") else {
            errorMessage = "Invalid room address."
            return false
        }
        isConnecting = true
        defer { isConnecting = false }

        do {
            var req = URLRequest(url: url, timeoutInterval: 4)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let dto = JoinRequestDTO(name: playerName, token: LANSeat.resume(address: self.baseURL, code: roomCode, oneNight: false), clientType: "ios", avatar: avatar)
            req.httpBody = try JSONEncoder().encode(dto)
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let err = obj["error"] as? String {
                    errorMessage = err
                } else {
                    errorMessage = "Couldn't join room."
                }
                return false
            }
            try Task.checkCancellation()
            let joined = try JSONDecoder().decode(JoinResponseDTO.self, from: data)
            self.token = joined.token
            self.isDisconnected = false
            self.failureCount = 0
            if let roomCode {
                LANSeat(address: self.baseURL, roomCode: roomCode, oneNight: false, token: joined.token, savedAt: Date()).save()
            }
            startPolling()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func updateProfile(name: String, avatar: PlayerAvatar) async throws {
        guard let url = URL(string: "\(baseURL)/api/profile") else { return }
        var req = URLRequest(url: url, timeoutInterval: 4)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(JoinRequestDTO(name: name, token: token, clientType: "ios", avatar: avatar))
        let (data, resp) = try await URLSession.shared.data(for: req)
        if (resp as? HTTPURLResponse)?.statusCode != 200 {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String ?? "Failed to update profile."
            throw NSError(domain: "GoldRush", code: 400, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }

    func sendAction(_ action: String, attempt: Int, cast: Int, angle: Double?) {
        guard !token.isEmpty, let url = URL(string: "\(baseURL)/api/action") else { return }
        let token = self.token
        let gen = UIImpactFeedbackGenerator(style: action == "dynamite" ? .heavy : .light)
        gen.impactOccurred()
        Task {
            var req = URLRequest(url: url, timeoutInterval: 2)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONEncoder().encode(GoldRushActionDTO(token: token, action: action, attempt: attempt, cast: cast, angle: angle))
            _ = try? await URLSession.shared.data(for: req)
        }
    }

    func reconnect() async {
        guard !isConnecting, !token.isEmpty else { return }
        isConnecting = true
        pollTask?.cancel()
        await fetchStateOnce()
        isConnecting = false
        if !Task.isCancelled && !token.isEmpty { startPolling() }
    }

    func leaveRoom() {
        let leaveToken = token
        let leaveURL = baseURL
        let inLobby = state?.phase == .lobby
        disconnect()
        guard inLobby else { return }
        if !leaveToken.isEmpty, let url = URL(string: "\(leaveURL)/api/leave") {
            Task {
                var req = URLRequest(url: url, timeoutInterval: 2)
                req.httpMethod = "POST"
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                req.httpBody = try? JSONEncoder().encode(LANLeaveRequestDTO(token: leaveToken))
                // A stale lobby snapshot must not lose the seat after the host starts.
                if let (data, _) = try? await URLSession.shared.data(for: req),
                   let reply = try? JSONDecoder().decode([String: Bool].self, from: data), reply["ok"] == true {
                    LANSeat.forget(token: leaveToken)
                }
            }
        }
    }

    func disconnect() {
        pollTask?.cancel()
        pollTask = nil
        state = nil
        token = ""
        isDisconnected = false
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, !self.token.isEmpty else { return }
                await self.fetchStateOnce()
                let ms: UInt64 = self.state?.phase == .playing ? 65 : (self.state?.phase == .shop ? 220 : 400)
                try? await Task.sleep(nanoseconds: ms * 1_000_000)
            }
        }
    }

    private func fetchStateOnce() async {
        guard let url = URL(string: "\(baseURL)/api/state?token=\(token)") else { return }
        do {
            var req = URLRequest(url: url, timeoutInterval: 2.5)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let decoded = try JSONDecoder().decode(GoldRushStateDTO.self, from: data)
            guard !Task.isCancelled else { return }
            guard decoded.playerId != nil else {
                LANSeat.forget(token: token)
                state = nil
                isDisconnected = true
                pollTask?.cancel()
                return
            }
            self.state = decoded
            self.failureCount = 0
            self.isDisconnected = false
        } catch {
            guard !Task.isCancelled else { return }
            self.failureCount += 1
            if self.failureCount >= 2 {
                self.isDisconnected = true
            }
        }
    }
}
