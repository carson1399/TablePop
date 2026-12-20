import Foundation
import Combine
import UIKit

// MARK: - Roles & Teams

enum OneNightRole: String, CaseIterable, Codable, Identifiable {
    case demon      // Werewolf team
    case cleric     // Seer
    case detective  // Robber
    case magician   // Troublemaker
    case king       // Drunk
    case dj         // Insomniac
    case painter    // Villager
    case skater     // Villager

    var id: String { rawValue }
    var isEvil: Bool { self == .demon }
    var assetName: String { "role-\(rawValue)" }

    /// Distinct roles shown in the Rules sheet (deduplicating the two Villager slots).
    static let distinctRoles: [OneNightRole] = [.demon, .cleric, .detective, .magician, .king, .dj, .painter]

    var symbolName: String {
        switch self {
        case .demon:     return "flame.fill"
        case .cleric:    return "eye.fill"
        case .detective: return "theatermasks.fill"
        case .magician:  return "arrow.left.arrow.right"
        case .king:      return "dice.fill"
        case .dj:        return "moon.stars.fill"
        case .painter, .skater: return "shield.fill"
        }
    }

    static func symbolName(for roleID: String) -> String {
        OneNightRole(rawValue: roleID)?.symbolName ?? "questionmark.circle.fill"
    }

    static func accentHex(for roleID: String) -> String {
        OneNightRole(rawValue: roleID)?.accentHex ?? "#A68BFF"
    }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .demon:     return L10n.t("Little Devil", "小恶魔", lang: lang)
        case .cleric:    return L10n.t("Seer", "预言家", lang: lang)
        case .detective: return L10n.t("Robber", "窃贼", lang: lang)
        case .magician:  return L10n.t("Swapper", "换牌师", lang: lang)
        case .king:      return L10n.t("Drunk", "糊涂蛋", lang: lang)
        case .dj:        return L10n.t("Insomniac", "失眠者", lang: lang)
        case .painter, .skater: return L10n.t("Villager", "村民", lang: lang)
        }
    }

    func shortTitle(_ lang: AppLanguage) -> String {
        title(lang)
    }

    func teamName(_ lang: AppLanguage) -> String {
        isEvil ? L10n.t("Evil Team", "恶魔阵营", lang: lang) : L10n.t("Town Team", "好人阵营", lang: lang)
    }

    func abilityDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .demon:
            return L10n.t("Find your fellow Devil. If you're alone, peek at 1 center card.", "确认恶魔同伙；若是孤狼，可偷看 1 张桌心底牌。", lang: lang)
        case .cleric:
            return L10n.t("Peek at 1 other player's card OR 2 center cards.", "查验 1 名其他玩家的初始牌，或同时查验 2 张桌心底牌。", lang: lang)
        case .detective:
            return L10n.t("Steal another player's card (or skip) and immediately see your new role!", "偷走 1 名玩家的身份牌与自己互换（也可跳过），并立刻知道新身份！", lang: lang)
        case .magician:
            return L10n.t("Secretly swap the cards of 2 other players (or skip).", "悄悄将另外 2 名玩家的身份牌互换（也可跳过，他们不会知道）。", lang: lang)
        case .king:
            return L10n.t("Must blindly swap your card with 1 mystery center card (without peeking!).", "必须盲选 1 张桌心底牌与自己互换，且不知道换来了什么！", lang: lang)
        case .dj:
            return L10n.t("At dawn, you'll automatically see your final role after all swaps.", "天亮前自动醒来，确认自己被偷换后的最终真实身份。", lang: lang)
        case .painter, .skater:
            return L10n.t("No night power. Listen closely and vote out a Little Devil!", "无夜晚技能。白天认真听发言，找出隐藏的小恶魔！", lang: lang)
        }
    }

    var accentHex: String {
        switch self {
        case .demon:     return "#FF4D6D"
        case .cleric:    return "#A68BFF"
        case .detective: return "#FF9642"
        case .magician:  return "#C45CFF"
        case .king:      return "#FFD35E"
        case .dj:        return "#40BFFF"
        case .painter, .skater: return "#38E0A8"
        }
    }
}

// MARK: - Player & Night Action Models

struct LANRoomPlayer: Identifiable, Codable, Equatable, LANProfileSeat {
    let id: String
    var name: String
    var avatar: PlayerAvatar = .king
    let isHostDevice: Bool
    var isNativeApp: Bool = false
    var lastSeen: TimeInterval
    var initialRole: OneNightRole?
    var finalRole: OneNightRole?
    var stolenRoleKnown: OneNightRole?
    var nightSubmitted: Bool = false
    var nightNote: String = ""
    var votedTargetID: String?

    func isOnline(at now: TimeInterval = Date().timeIntervalSince1970) -> Bool {
        isHostDevice || (now - lastSeen <= 6.0)
    }
}

struct PendingNightAction {
    enum Kind {
        case none
        case demonPeekCenter(Int)
        case clericPeekPlayer(String)
        case clericPeekCenters(Int, Int)
        case detectiveSteal(String)
        case magicianSwap(String, String)
        case kingSwapCenter(Int)
    }
    let playerID: String
    let kind: Kind
}

struct NightTimelineEvent: Identifiable, Codable, Equatable {
    let id: String
    let role: String
    let summary: String
}

enum OneNightPhase: String, Codable {
    case lobby
    case night
    case discuss
    case result
}

// MARK: - Shared API DTOs (Used by BOTH Native iOS App Clients & Mobile Web H5 Clients!)

struct JoinRequestDTO: Codable {
    let name: String
    let token: String?
    let clientType: String? // "app" | "web"
    var avatar: PlayerAvatar? = nil
}

struct JoinResponseDTO: Codable {
    let token: String
    let playerId: String
    let name: String
}

struct ActionRequestDTO: Codable {
    let token: String
    let actionType: String
    let targetIds: [String]?
    let centerIndices: [Int]?
}

struct VoteRequestDTO: Codable {
    let token: String
    let targetId: String
}

struct PublicPlayerDTO: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let isHost: Bool
    var avatar: PlayerAvatar? = nil
    let isNativeApp: Bool
    let isOnline: Bool
    let nightDone: Bool
    let hasVoted: Bool
    let initialRole: String?
    let initialRoleTitle: String?
    let finalRole: String?
    let finalRoleTitle: String?
    let finalIsEvil: Bool?
    let votesReceived: Int
}

struct PlayerClientStateDTO: Codable, Equatable {
    let phase: String
    let lang: String
    let roomCode: String
    let playerId: String?
    let playerName: String?
    let players: [PublicPlayerDTO]
    let rolesInPlay: [RoleSummaryDTO]
    let discussSecondsLeft: Int
    let nightElapsedSeconds: Int
    // Private player-only fields
    let myInitialRole: RoleDetailDTO?
    let myFinalRoleIfKnown: RoleDetailDTO?
    let fellowDemons: [String]
    let isLoneDemon: Bool
    let nightSubmitted: Bool
    let nightNote: String
    let myVoteTargetId: String?
    // Result fields (only populated in .result phase)
    let resultBanner: String?
    let resultReason: String?
    let townWon: Bool?
    let eliminatedNames: [String]
    let centerFinalRoles: [RoleSummaryDTO]
    let timeline: [NightTimelineEvent]
}

struct RoleSummaryDTO: Codable, Equatable {
    let id: String
    let title: String
    let isEvil: Bool
    let accent: String
}

struct RoleDetailDTO: Codable, Equatable {
    let id: String
    let title: String
    let team: String
    let isEvil: Bool
    let ability: String
    let accent: String
}

// MARK: - Authoritative LAN Game Engine (Host iPhone)

@MainActor
final class OneNightLANEngine: ObservableObject {
    @Published var phase: OneNightPhase = .lobby
    @Published var players: [LANRoomPlayer] = []
    @Published var centerInitialRoles: [OneNightRole] = []
    @Published var centerFinalRoles: [OneNightRole] = []
    @Published var rolesDeck: [OneNightRole] = []
    @Published var timeline: [NightTimelineEvent] = []
    @Published var discussDuration: Int = 180
    @Published var discussSecondsLeft: Int = 180
    @Published var nightElapsedSeconds: Int = 0
    @Published var isTimerRunning: Bool = false
    @Published var heartbeatNow: TimeInterval = Date().timeIntervalSince1970

    @Published var townWon: Bool = true
    @Published var resultBanner: String = ""
    @Published var resultReason: String = ""
    @Published var eliminatedIDs: [String] = []

    @Published var serverRunning: Bool = false
    @Published var joinURL: String = ""
    @Published var networkSource: String = "Wi-Fi"
    @Published var serverError: String?
    private var hostAvatar: PlayerAvatar = .king
    @Published var hostPlayerName: String = "Host"

    let roomCode: String
    var lang: AppLanguage = .english

    private var server: LANPartyServer?
    private var tokenToPlayerID: [String: String] = [:]
    private var pendingActions: [String: PendingNightAction] = [:]
    private var roleImageCache: [String: Data] = [:]
    private var timerCancellable: AnyCancellable?
    private(set) var hostPlayerID: String?

    init() {
        self.roomCode = String(format: "%04d", Int.random(in: 1000...9999))
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.heartbeatNow = Date().timeIntervalSince1970
                if self.phase == .night {
                    self.nightElapsedSeconds += 1
                } else if self.phase == .discuss && self.isTimerRunning && self.discussSecondsLeft > 0 {
                    self.discussSecondsLeft -= 1
                    if self.discussSecondsLeft <= 10 && self.discussSecondsLeft > 0 {
                        SoundHapticsManager.shared.tick()
                    } else if self.discussSecondsLeft == 0 {
                        self.isTimerRunning = false
                        SoundHapticsManager.shared.timeUp()
                    }
                }
            }
    }

    // MARK: - Server Lifecycle + Bonjour Advertising

    func startHosting(hostName: String, avatar: PlayerAvatar, language: AppLanguage) {
        self.lang = language
        let clean = String(hostName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        self.hostPlayerName = clean.isEmpty ? L10n.t("Host", "房主", lang: language) : clean
        preloadRoleArtCache()
        hostAvatar = avatar
        seatHost()
        launchServer()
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
            "max": "10",
            "phase": phase.rawValue,
            "game": "onenight"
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
        players.insert(LANRoomPlayer(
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
    /// Screenshot-only helper: seat fake joined players for the One-Night lobby / dashboards.
    func debugSeatFakePlayers(_ names: [String]) {
        let now = Date().timeIntervalSince1970
        for (offset, name) in names.enumerated() {
            let pid = "fake-\(offset)-\(UUID().uuidString.prefix(4))"
            players.append(LANRoomPlayer(
                id: pid, name: name, isHostDevice: false,
                isNativeApp: offset % 2 == 0, lastSeen: now
            ))
            tokenToPlayerID["faketoken\(offset)"] = pid
        }
        publishBonjourMetadata()
    }

    func debugSubmitFakeVotes() {
        let now = Date().timeIntervalSince1970
        let targets = players.map(\.id)
        for i in players.indices where !players[i].isHostDevice {
            players[i].lastSeen = now
            players[i].nightSubmitted = true
            let others = targets.filter { $0 != players[i].id }
            players[i].votedTargetID = others[i % max(1, others.count)]
        }
    }
    #endif

    var hostPlayer: LANRoomPlayer? {
        guard let id = hostPlayerID else { return nil }
        return players.first { $0.id == id }
    }

    // MARK: - Game Flow

    /// Balanced deck: N players + 3 center cards.
    /// 3–6P uses 2 Devils; 7–10P upgrades to 3 Devils so Evil stays competitive against 4 strong info/swap roles.
    static func recommendedDeck(for playerCount: Int) -> [OneNightRole] {
        let totalCards = max(6, playerCount + 3)
        var deck: [OneNightRole] = [.demon, .demon, .cleric, .detective, .magician, .dj]
        let extras: [OneNightRole] = [.king, .painter, .skater, .demon, .painter, .skater, .painter]
        var idx = 0
        while deck.count < totalCards {
            deck.append(extras[idx % extras.count])
            idx += 1
        }
        return deck
    }

    var hasOfflinePlayers: Bool {
        players.contains { !$0.isOnline(at: heartbeatNow) }
    }

    var canStartMatch: Bool {
        hostPlayer != nil && (phase == .lobby || phase == .result) &&
        (3...10).contains(players.count) && !hasOfflinePlayers
    }

    @discardableResult
    func startGame() -> Bool {
        guard canStartMatch else { return false }
        SoundHapticsManager.shared.tap()

        let deck = Self.recommendedDeck(for: players.count)
        self.rolesDeck = deck
        let shuffled = deck.shuffled()

        pendingActions.removeAll()
        timeline.removeAll()
        eliminatedIDs.removeAll()

        for i in players.indices {
            let role = shuffled[i]
            players[i].initialRole = role
            players[i].finalRole = role
            players[i].stolenRoleKnown = nil
            players[i].nightSubmitted = false
            players[i].nightNote = ""
            players[i].votedTargetID = nil
        }
        centerInitialRoles = Array(shuffled.suffix(3))
        centerFinalRoles = centerInitialRoles
        discussSecondsLeft = discussDuration
        nightElapsedSeconds = 0
        isTimerRunning = false
        phase = .night
        publishBonjourMetadata()
        return true
    }

    /// Returns `nil` on success, or an error string if the submitted action payload is invalid.
    @discardableResult
    func submitNightAction(playerID: String, actionType: String, targetIds: [String], centerIndices: [Int]) -> String? {
        guard phase == .night else {
            return L10n.t("Night phase has ended.", "夜晚阶段已结束。", lang: lang)
        }
        guard let idx = players.firstIndex(where: { $0.id == playerID }),
              let role = players[idx].initialRole else {
            return L10n.t("Player not found.", "未找到该玩家。", lang: lang)
        }
        guard !players[idx].nightSubmitted else { return nil }

        var note = ""
        var pendingKind: PendingNightAction.Kind = .none

        switch role {
        case .demon:
            let otherDemons = players.filter { $0.id != playerID && $0.initialRole == .demon }
            if otherDemons.isEmpty && actionType == "skip" {
                note = L10n.t("You chose not to peek.", "你选择不查看底牌。", lang: lang)
            } else if otherDemons.isEmpty {
                guard actionType == "demon_peek", centerIndices.count == 1, let cIdx = centerIndices.first, (0..<3).contains(cIdx) else {
                    return L10n.t("Please choose 1 center card to peek.", "请选择 1 张桌心底牌偷看。", lang: lang)
                }
                let peeked = centerInitialRoles[cIdx]
                note = L10n.t("You peeked Center #\(cIdx + 1): \(peeked.title(lang)).", "你偷看了桌心底牌 #\(cIdx + 1)：\(peeked.title(lang))。", lang: lang)
                pendingKind = .demonPeekCenter(cIdx)
            } else {
                let names = otherDemons.map(\.name).joined(separator: ", ")
                note = L10n.t("Your fellow Little Devil: \(names).", "你的恶魔同伙：\(names)。", lang: lang)
            }

        case .cleric:
            if actionType == "skip" {
                note = L10n.t("You chose not to inspect any cards.", "你选择不查验任何牌。", lang: lang)
            } else if actionType == "peek_player" {
                guard let tid = targetIds.first,
                      let target = players.first(where: { $0.id == tid && $0.id != playerID }),
                      let targetRole = target.initialRole else {
                    return L10n.t("Please pick 1 other player to inspect.", "请选择 1 名其他玩家查验。", lang: lang)
                }
                note = L10n.t("\(target.name)'s initial card is: \(targetRole.title(lang)).", "你查验了 \(target.name)，初始身份是：\(targetRole.title(lang))。", lang: lang)
                pendingKind = .clericPeekPlayer(tid)
            } else if actionType == "peek_center" {
                guard centerIndices.count == 2,
                      (0..<3).contains(centerIndices[0]),
                      (0..<3).contains(centerIndices[1]),
                      centerIndices[0] != centerIndices[1] else {
                    return L10n.t("Please pick 2 different center cards.", "请选择 2 张不同的桌心底牌。", lang: lang)
                }
                let c1 = centerIndices[0], c2 = centerIndices[1]
                let r1 = centerInitialRoles[c1], r2 = centerInitialRoles[c2]
                note = L10n.t("Center #\(c1 + 1): \(r1.title(lang)) · Center #\(c2 + 1): \(r2.title(lang)).", "底牌 #\(c1 + 1)：\(r1.title(lang)) · 底牌 #\(c2 + 1)：\(r2.title(lang))。", lang: lang)
                pendingKind = .clericPeekCenters(c1, c2)
            } else {
                return L10n.t("Invalid Seer action.", "无效的预言家查验操作。", lang: lang)
            }

        case .detective:
            if actionType == "skip" {
                note = L10n.t("You chose not to steal any card. You remain Robber (Town).", "你今晚选择不偷牌，仍保持窃贼（好人阵营）。", lang: lang)
            } else {
                guard let tid = targetIds.first,
                      let target = players.first(where: { $0.id == tid && $0.id != playerID }),
                      let targetRole = target.initialRole else {
                    return L10n.t("Pick 1 player to steal from, or tap Skip.", "请选择 1 位玩家偷牌，或点击跳过。", lang: lang)
                }
                players[idx].stolenRoleKnown = targetRole
                if targetRole.isEvil {
                    note = L10n.t("You stole \(target.name)'s card! You are NOW Little Devil (Evil Team!) unless swapped later.", "你偷走了 \(target.name) 的牌！你现在变成了【小恶魔（恶魔阵营！）】除非后续被换牌师换走。", lang: lang)
                } else {
                    note = L10n.t("You stole \(target.name)'s card! Your new role is: \(targetRole.title(lang)).", "你偷走了 \(target.name) 的牌！你现在变成了：\(targetRole.title(lang))。", lang: lang)
                }
                pendingKind = .detectiveSteal(tid)
            }

        case .magician:
            if actionType == "skip" {
                note = L10n.t("You chose not to swap anyone's cards tonight.", "你今晚选择按兵不动，没有互换任何人的牌。", lang: lang)
            } else {
                guard targetIds.count >= 2,
                      let t1 = players.first(where: { $0.id == targetIds[0] && $0.id != playerID }),
                      let t2 = players.first(where: { $0.id == targetIds[1] && $0.id != playerID && $0.id != t1.id }) else {
                    return L10n.t("Pick 2 different other players to swap, or tap Skip.", "请选择 2 名不同的其他玩家互换，或点击跳过。", lang: lang)
                }
                note = L10n.t("You secretly swapped \(t1.name) and \(t2.name)!", "你悄悄把 \(t1.name) 和 \(t2.name) 的身份牌互换了！", lang: lang)
                pendingKind = .magicianSwap(t1.id, t2.id)
            }

        case .king:
            guard let cIdx = centerIndices.first, (0..<3).contains(cIdx) else {
                return L10n.t("Drunk must pick 1 center card to blind-swap.", "糊涂蛋必须选择 1 张桌心底牌盲换。", lang: lang)
            }
            note = L10n.t("You blindly swapped your card with Center #\(cIdx + 1) (you don't know what you became)!", "你盲换了桌心底牌 #\(cIdx + 1)（不知道自己现在变成了什么身份）！", lang: lang)
            pendingKind = .kingSwapCenter(cIdx)

        case .dj:
            note = L10n.t("Resting until dawn... your final card will reveal at sunrise.", "等待黎明……天亮时你将立刻看到自己最终的身份牌。", lang: lang)

        case .painter, .skater:
            note = L10n.t("You slept peacefully while chaos unfolded.", "你安稳入睡，等待天亮抓出小恶魔。", lang: lang)
        }

        players[idx].nightSubmitted = true
        players[idx].nightNote = note
        pendingActions[playerID] = PendingNightAction(playerID: playerID, kind: pendingKind)
        SoundHapticsManager.shared.tap()

        if players.allSatisfy(\.nightSubmitted) {
            resolveNightAndStartDay()
        }
        return nil
    }

    func forceStartDay() {
        guard phase == .night else { return }
        // A forced sunrise can skip optional actions, but the Drunk must swap.
        if let king = players.first(where: { $0.initialRole == .king && !$0.nightSubmitted }) {
            _ = submitNightAction(playerID: king.id, actionType: "drunk", targetIds: [],
                                  centerIndices: [Int.random(in: 0..<3)])
            if phase != .night { return }
        }
        resolveNightAndStartDay()
    }

    /// Authoritative classic One-Night resolution order:
    /// 1. Demons -> 2. Cleric -> 3. Detective (Robber) -> 4. Magician (Troublemaker) -> 5. Party King (Drunk) -> 6. Curly DJ (Insomniac)
    private func resolveNightAndStartDay() {
        var events: [NightTimelineEvent] = []

        // 1. Demons
        let demons = players.filter { $0.initialRole == .demon }
        if demons.count > 1 {
            let names = demons.map(\.name).joined(separator: " & ")
            events.append(.init(id: UUID().uuidString, role: OneNightRole.demon.rawValue, summary: L10n.t("\(names) recognized each other as Little Devils.", "\(names) 在黑夜中相认了恶魔身份。", lang: lang)))
        } else if let lone = demons.first, let act = pendingActions[lone.id], case .demonPeekCenter(let cIdx) = act.kind {
            events.append(.init(id: UUID().uuidString, role: OneNightRole.demon.rawValue, summary: L10n.t("\(lone.name) (lone Devil) peeked at Center #\(cIdx + 1) (\(centerInitialRoles[cIdx].title(lang))).", "孤狼恶魔 \(lone.name) 偷看了底牌 #\(cIdx + 1)（\(centerInitialRoles[cIdx].title(lang))）。", lang: lang)))
        }

        // 2. Seer
        for p in players where p.initialRole == .cleric {
            if let act = pendingActions[p.id] {
                switch act.kind {
                case .clericPeekPlayer(let tid):
                    if let target = players.first(where: { $0.id == tid }), let r = target.initialRole {
                        events.append(.init(id: UUID().uuidString, role: OneNightRole.cleric.rawValue, summary: L10n.t("Seer \(p.name) inspected \(target.name) (\(r.title(lang))).", "预言家 \(p.name) 查验了 \(target.name)（\(r.title(lang))）。", lang: lang)))
                    }
                case .clericPeekCenters(let c1, let c2):
                    events.append(.init(id: UUID().uuidString, role: OneNightRole.cleric.rawValue, summary: L10n.t("Seer \(p.name) checked Center #\(c1 + 1) (\(centerInitialRoles[c1].title(lang))) & #\(c2 + 1) (\(centerInitialRoles[c2].title(lang))).", "预言家 \(p.name) 查验了底牌 #\(c1 + 1)（\(centerInitialRoles[c1].title(lang))）和 #\(c2 + 1)（\(centerInitialRoles[c2].title(lang))）。", lang: lang)))
                default: break
                }
            }
        }

        // 3. Robber — steals & swaps finalRole
        for i in players.indices where players[i].initialRole == .detective {
            if let act = pendingActions[players[i].id], case .detectiveSteal(let tid) = act.kind,
               let tIdx = players.firstIndex(where: { $0.id == tid }) {
                let stolen = players[tIdx].finalRole
                let detRole = players[i].finalRole
                players[i].finalRole = stolen
                players[tIdx].finalRole = detRole
                if let stolen {
                    events.append(.init(id: UUID().uuidString, role: OneNightRole.detective.rawValue, summary: L10n.t("Robber \(players[i].name) stole \(players[tIdx].name)'s card and became \(stolen.title(lang))!", "窃贼 \(players[i].name) 偷走了 \(players[tIdx].name) 的牌，变成了\(stolen.title(lang))！", lang: lang)))
                }
            }
        }

        // 4. Swapper — swaps 2 other players' finalRoles
        for p in players where p.initialRole == .magician {
            if let act = pendingActions[p.id], case .magicianSwap(let id1, let id2) = act.kind,
               let i1 = players.firstIndex(where: { $0.id == id1 }),
               let i2 = players.firstIndex(where: { $0.id == id2 }) {
                let tmp = players[i1].finalRole
                players[i1].finalRole = players[i2].finalRole
                players[i2].finalRole = tmp
                events.append(.init(id: UUID().uuidString, role: OneNightRole.magician.rawValue, summary: L10n.t("Swapper \(p.name) swapped \(players[i1].name) ↔ \(players[i2].name)!", "换牌师 \(p.name) 悄悄互换了 \(players[i1].name) 和 \(players[i2].name) 的身份！", lang: lang)))
            }
        }

        // 5. Drunk — swaps finalRole with center card blindly
        for i in players.indices where players[i].initialRole == .king {
            if let act = pendingActions[players[i].id], case .kingSwapCenter(let cIdx) = act.kind, (0..<3).contains(cIdx) {
                let fromCenter = centerFinalRoles[cIdx]
                if let old = players[i].finalRole {
                    centerFinalRoles[cIdx] = old
                }
                players[i].finalRole = fromCenter
                events.append(.init(id: UUID().uuidString, role: OneNightRole.king.rawValue, summary: L10n.t("Drunk \(players[i].name) blindly swapped with Center #\(cIdx + 1) and became \(fromCenter.title(lang))!", "糊涂蛋 \(players[i].name) 盲换了底牌 #\(cIdx + 1)，竟然变成了\(fromCenter.title(lang))！", lang: lang)))
            }
        }

        // 6. Insomniac — wakes up at dawn and learns true finalRole
        for i in players.indices where players[i].initialRole == .dj {
            if let final = players[i].finalRole {
                let changed = final != .dj
                if final.isEvil {
                    players[i].nightNote = L10n.t("Dawn Check: You were swapped into Little Devil! You are NOW Evil Team!", "黎明醒来：你被换成了【小恶魔】！你现在属于恶魔阵营，千万别暴露自己！", lang: lang)
                } else {
                    players[i].nightNote = changed
                        ? L10n.t("Dawn Check: Someone swapped you! You are NOW: \(final.title(lang)).", "黎明醒来：你昨晚被换牌了！你现在其实是：\(final.title(lang))！", lang: lang)
                        : L10n.t("Dawn Check: Safe! You are still Insomniac (Town).", "黎明醒来：安全！你的牌没被换，依然是失眠者（好人）。", lang: lang)
                }
                events.append(.init(id: UUID().uuidString, role: OneNightRole.dj.rawValue, summary: L10n.t("Insomniac \(players[i].name) woke up at dawn and saw: \(final.title(lang)).", "失眠者 \(players[i].name) 天亮前醒来，确认自己最终是\(final.title(lang))。", lang: lang)))
            }
        }

        if events.isEmpty {
            events.append(.init(id: UUID().uuidString, role: OneNightRole.painter.rawValue, summary: L10n.t("A suspiciously quiet night — no cards moved!", "昨晚风平浪静，居然没人换牌！", lang: lang)))
        }

        self.timeline = events
        self.discussSecondsLeft = discussDuration
        self.isTimerRunning = true
        self.phase = .discuss
        publishBonjourMetadata()
        SoundHapticsManager.shared.success()
    }

    func submitVote(playerID: String, targetID: String) {
        guard phase == .discuss,
              let idx = players.firstIndex(where: { $0.id == playerID }),
              players.contains(where: { $0.id == targetID && $0.id != playerID }) else { return }
        players[idx].votedTargetID = targetID
        SoundHapticsManager.shared.tap()

        if players.allSatisfy({ $0.votedTargetID != nil }) {
            revealResults()
        }
    }

    func revealResults() {
        guard phase == .discuss else { return }
        isTimerRunning = false

        var tally: [String: Int] = [:]
        for p in players {
            if let tid = p.votedTargetID {
                tally[tid, default: 0] += 1
            }
        }
        let maxVotes = tally.values.max() ?? 0
        // Classic One-Night rule: if everyone gets at most 1 vote, nobody is eliminated!
        // If multiple players tie for maxVotes (>= 2), ALL tied players are eliminated.
        let eliminated = maxVotes >= 2 ? tally.filter { $0.value == maxVotes }.map(\.key) : []
        eliminatedIDs = eliminated

        let anyDemonInPlay = players.contains { $0.finalRole == .demon }
        let demonEliminated = eliminated.contains { id in
            players.first(where: { $0.id == id })?.finalRole == .demon
        }

        if anyDemonInPlay {
            if demonEliminated {
                townWon = true
                resultBanner = L10n.t("Town Team Wins!", "好人阵营获胜！", lang: lang)
                resultReason = L10n.t("You caught a Little Devil in the vote!", "你们成功投出了隐藏的小恶魔！", lang: lang)
            } else {
                townWon = false
                resultBanner = L10n.t("Little Devils Win!", "恶魔阵营获胜！", lang: lang)
                resultReason = eliminated.isEmpty
                    ? L10n.t("Split vote (max 1 vote each) — nobody was eliminated, so the Devils escaped!", "票数分散（没人满 2 票）无人出局，小恶魔顺利逃脱！", lang: lang)
                    : L10n.t("You voted out an innocent friend! The Devils fooled everyone.", "你们错投了好人！小恶魔成功骗过全场。", lang: lang)
            }
        } else {
            if eliminated.isEmpty {
                townWon = true
                resultBanner = L10n.t("Town Team Wins!", "好人阵营获胜！", lang: lang)
                resultReason = L10n.t("All Devils were in the center cards — zero eliminations = Town victory!", "所有恶魔都在桌心底牌里！无人出局，全体好人获胜！", lang: lang)
            } else {
                townWon = false
                resultBanner = L10n.t("Nobody Wins!", "好人内讧翻车！", lang: lang)
                resultReason = L10n.t("There were NO Devils among you, yet you still voted someone out!", "全场根本没有恶魔，结果大家还是误杀了自己人！", lang: lang)
            }
        }

        SoundHapticsManager.shared.oneNightResult(townWon: townWon)
        phase = .result
        publishBonjourMetadata()
    }

    func returnToLobby() {
        isTimerRunning = false
        phase = .lobby
        for i in players.indices {
            players[i].initialRole = nil
            players[i].finalRole = nil
            players[i].stolenRoleKnown = nil
            players[i].nightSubmitted = false
            players[i].nightNote = ""
            players[i].votedTargetID = nil
        }
        timeline.removeAll()
        eliminatedIDs.removeAll()
        publishBonjourMetadata()
    }

    // MARK: - HTTP Router for Native iOS App Clients & LAN Web Clients

    private func route(request: LANPartyServer.HTTPRequest) -> LANPartyServer.HTTPResponse {
        switch (request.method, request.path) {
        case ("GET", "/"):
            return .html(Self.mobileClientHTML)
        case ("GET", "/host-avatar.png"):
            return .playerAvatar(hostAvatar)
        case ("GET", "/player-avatar.png"):
            guard let id = request.query["id"], let avatar = PlayerAvatar(rawValue: id) else { return .notFound() }
            return .playerAvatar(avatar)
        case ("POST", "/api/profile"):
            return LANProfiles.edit(request.body, inLobby: phase == .lobby, tokens: tokenToPlayerID,
                                    players: &players, lang: lang)

        case ("GET", let p) where p.hasPrefix("/role-art/"):
            let key = String(p.dropFirst("/role-art/".count)).replacingOccurrences(of: ".png", with: "")
            if let data = roleImageCache[key] {
                return .png(data)
            }
            return .notFound()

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

        case ("POST", "/api/action"):
            guard let dto = try? JSONDecoder().decode(ActionRequestDTO.self, from: request.body),
                  let pid = tokenToPlayerID[dto.token] else {
                return .badRequest("Invalid player")
            }
            if let err = submitNightAction(
                playerID: pid,
                actionType: dto.actionType,
                targetIds: dto.targetIds ?? [],
                centerIndices: dto.centerIndices ?? []
            ) {
                return .badRequest(err)
            }
            return .json(buildClientState(forToken: dto.token))

        case ("POST", "/api/vote"):
            guard let dto = try? JSONDecoder().decode(VoteRequestDTO.self, from: request.body),
                  let pid = tokenToPlayerID[dto.token] else {
                return .badRequest("Invalid player")
            }
            submitVote(playerID: pid, targetID: dto.targetId)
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

        // Reconnect existing player by saved token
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
            return .badRequest(L10n.t("Game already started. Wait for next round!", "游戏已开始，请等下一局加入！", lang: lang))
        }
        guard players.count < 10 else {
            return .badRequest(L10n.t("Room is full (max 10).", "房间已满（最多 10 人）。", lang: lang))
        }

        // Deduplicate name cleanly
        let finalName = LANProfiles.availableName(cleanName, among: players.map(\.name))
        let avatar = dto.avatar ?? PlayerAvatar.allCases.first { option in
            !players.contains { $0.avatar == option }
        } ?? .king

        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let pid = "p-\(UUID().uuidString.prefix(8))"
        let newPlayer = LANRoomPlayer(
            id: pid,
            name: finalName,
            avatar: avatar,
            isHostDevice: false,
            isNativeApp: isApp,
            lastSeen: Date().timeIntervalSince1970
        )
        players.append(newPlayer)
        tokenToPlayerID[token] = pid
        publishBonjourMetadata()
        SoundHapticsManager.shared.tap()
        return .json(JoinResponseDTO(token: token, playerId: pid, name: finalName))
    }

    func buildClientState(forToken token: String) -> PlayerClientStateDTO {
        let now = Date().timeIntervalSince1970
        let pid = tokenToPlayerID[token]
        let me = pid.flatMap { id in players.first(where: { $0.id == id }) }
        if let pid, let idx = players.firstIndex(where: { $0.id == pid }) {
            players[idx].lastSeen = now
        }

        var voteCounts: [String: Int] = [:]
        if phase == .result {
            for p in players {
                if let tid = p.votedTargetID { voteCounts[tid, default: 0] += 1 }
            }
        }

        let publicPlayers = players.map { p in
            PublicPlayerDTO(
                id: p.id,
                name: p.name,
                isHost: p.isHostDevice,
                avatar: p.avatar,
                isNativeApp: p.isNativeApp,
                isOnline: p.isOnline(at: now),
                nightDone: p.nightSubmitted,
                hasVoted: p.votedTargetID != nil,
                initialRole: phase == .result ? p.initialRole?.rawValue : nil,
                initialRoleTitle: phase == .result ? p.initialRole?.title(lang) : nil,
                finalRole: phase == .result ? p.finalRole?.rawValue : nil,
                finalRoleTitle: phase == .result ? p.finalRole?.title(lang) : nil,
                finalIsEvil: phase == .result ? p.finalRole?.isEvil : nil,
                votesReceived: voteCounts[p.id, default: 0]
            )
        }

        let deckToShow = rolesDeck.isEmpty ? Self.recommendedDeck(for: max(3, players.count)) : rolesDeck
        let roleSummaries = deckToShow.map {
            RoleSummaryDTO(id: $0.rawValue, title: $0.shortTitle(lang), isEvil: $0.isEvil, accent: $0.accentHex)
        }

        let myInitDTO = me?.initialRole.map {
            RoleDetailDTO(id: $0.rawValue, title: $0.title(lang), team: $0.teamName(lang), isEvil: $0.isEvil, ability: $0.abilityDescription(lang), accent: $0.accentHex)
        }

        // Known latest role:
        // - Result phase: true finalRole for everyone
        // - Discuss phase: true finalRole for Curly DJ, OR stolenRoleKnown for Detective who stole
        var myFinalDTO: RoleDetailDTO? = nil
        if let me {
            let knownRole: OneNightRole?
            if phase == .result {
                knownRole = me.finalRole
            } else if phase == .discuss && me.initialRole == .dj {
                knownRole = me.finalRole
            } else if (phase == .discuss || (phase == .night && me.nightSubmitted)), me.initialRole == .detective {
                knownRole = me.stolenRoleKnown
            } else {
                knownRole = nil
            }
            if let r = knownRole {
                myFinalDTO = RoleDetailDTO(id: r.rawValue, title: r.title(lang), team: r.teamName(lang), isEvil: r.isEvil, ability: r.abilityDescription(lang), accent: r.accentHex)
            }
        }

        var fellowDemons: [String] = []
        var isLoneDemon = false
        if let me, me.initialRole == .demon, phase != .lobby {
            fellowDemons = players.filter { $0.id != me.id && $0.initialRole == .demon }.map(\.name)
            isLoneDemon = fellowDemons.isEmpty
        }

        let eliminatedNames = eliminatedIDs.compactMap { id in players.first(where: { $0.id == id })?.name }
        let centerFinalDTOs = phase == .result
            ? centerFinalRoles.map { RoleSummaryDTO(id: $0.rawValue, title: $0.title(lang), isEvil: $0.isEvil, accent: $0.accentHex) }
            : []

        return PlayerClientStateDTO(
            phase: phase.rawValue,
            lang: lang.rawValue,
            roomCode: roomCode,
            playerId: me?.id,
            playerName: me?.name,
            players: publicPlayers,
            rolesInPlay: roleSummaries,
            discussSecondsLeft: discussSecondsLeft,
            nightElapsedSeconds: nightElapsedSeconds,
            myInitialRole: myInitDTO,
            myFinalRoleIfKnown: myFinalDTO,
            fellowDemons: fellowDemons,
            isLoneDemon: isLoneDemon,
            nightSubmitted: me?.nightSubmitted ?? false,
            nightNote: me?.nightNote ?? "",
            myVoteTargetId: me?.votedTargetID,
            resultBanner: phase == .result ? resultBanner : nil,
            resultReason: phase == .result ? resultReason : nil,
            townWon: phase == .result ? townWon : nil,
            eliminatedNames: eliminatedNames,
            centerFinalRoles: centerFinalDTOs,
            timeline: phase == .result ? timeline : []
        )
    }

    private func preloadRoleArtCache() {
        for role in OneNightRole.allCases {
            if let img = UIImage(named: role.assetName), let data = img.pngData() {
                roleImageCache[role.rawValue] = data
            }
        }
    }

    // MARK: - Embedded Dark 3D Mobile Web Client (Android & No-App Fallback)

    static let mobileClientHTML: String = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
    <title>TablePop — One-Night</title>
    <style>
      :root {
        --bg: #0E101C;
        --card: #191D2E;
        --stroke: rgba(255,255,255,0.11);
        --gold1: #FFD35E;
        --gold2: #FFA928;
        --goldInk: #1B1228;
        --text: #FFFFFF;
        --sub: rgba(255,255,255,0.68);
        --danger: #FF4D6D;
        --ok: #38E0A8;
      }
      * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
      body {
        margin: 0; padding: 0;
        background: radial-gradient(circle at 75% 8%, rgba(130,45,35,0.34), transparent 46%), var(--bg);
        color: var(--text);
        font-family: -apple-system, BlinkMacSystemFont, "SF Pro Rounded", "PingFang SC", sans-serif;
        min-height: 100vh;
        display: flex; flex-direction: column; align-items: center;
      }
      .wrap { width: 100%; max-width: 440px; padding: 18px 16px 36px; }
      .brand { text-align: center; font-weight: 900; font-size: 26px; letter-spacing: -0.5px; margin-bottom: 4px; }
      .brand span { color: var(--gold1); }
      .sub { text-align: center; color: var(--sub); font-size: 13.5px; margin-bottom: 16px; }
      #app[inert] { opacity: 0.55; }
      .card {
        background: var(--card);
        border: 1px solid var(--stroke);
        border-radius: 22px;
        padding: 18px;
        margin-bottom: 14px;
        box-shadow: 0 12px 30px rgba(0,0,0,0.35);
      }
      .title { font-size: 19px; font-weight: 800; margin: 0 0 8px; }
      .muted { color: var(--sub); font-size: 13.5px; line-height: 1.45; margin: 0; }
      input[type="text"] {
        width: 100%; padding: 14px 16px; border-radius: 16px;
        border: 1.5px solid rgba(255,211,94,0.45);
        background: rgba(255,255,255,0.07); color: #fff;
        font-size: 18px; font-weight: 700; text-align: center; outline: none;
        margin: 12px 0;
      }
      .btn {
        width: 100%; padding: 15px 18px; border-radius: 999px; border: none;
        background: linear-gradient(180deg, var(--gold1), var(--gold2));
        color: var(--goldInk); font-size: 17px; font-weight: 900;
        box-shadow: 0 8px 22px rgba(255,211,94,0.28);
        cursor: pointer; transition: transform .12s;
      }
      .btn:active { transform: scale(0.97); }
      .btn:disabled { opacity: 0.42; pointer-events: none; }
      .btn-ghost {
        width: 100%; padding: 12px 16px; border-radius: 999px;
        border: 1px solid var(--stroke); background: rgba(255,255,255,0.07);
        color: #fff; font-size: 15px; font-weight: 700; cursor: pointer;
      }
      .private-night, .private-day { overflow: auto; overflow-wrap: anywhere; }
      .private-night { height: 330px; }
      .private-day { height: 270px; margin-top: 14px; text-align: center; }
      .card-back { display: grid; place-items: center; font-weight: 800; }
      .role-card {
        text-align:center; padding:26px 22px; border-radius:32px; color:#111114;
        background:#e2d6ff; margin-bottom:14px;
      }
      .role-card .muted { color:#111114bd; font-size:16px; }
      .role-card .pill { background:#111114; color:white; border:0; font-size:15px; }
      .role-img { display:inline-flex; align-items:center; justify-content:center; border-radius:20px; margin:0 auto 12px; }
      .role-badge { display:inline-flex; align-items:center; justify-content:center; flex-shrink:0; }
      .night-result { background:var(--card); text-align:center; padding:26px; border-radius:28px; margin-bottom:14px; }
      .night-vote { display:flex; flex-direction:column; gap:10px; margin:16px 0; }
      .night-vote .choice { text-align:left; padding:10px 14px; border-radius:18px; font-size:17px; }
      .night-vote .choice.selected,.night-vote .choice.voted { background:#ffd35e24; border:2px solid var(--gold1); color:white; }
      .pill {
        display: inline-block; padding: 5px 12px; border-radius: 999px;
        font-size: 12px; font-weight: 800; margin-bottom: 8px;
      }
      .pill-evil { background: rgba(255,77,109,0.22); color: #FF8599; border: 1px solid rgba(255,77,109,0.5); }
      .pill-town { background: rgba(56,224,168,0.18); color: #6BF2C4; border: 1px solid rgba(56,224,168,0.45); }
      .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 9px; margin: 12px 0; }
      .grid-3 { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 8px; margin: 12px 0; }
      .choice {
        padding: 13px 10px; border-radius: 16px;
        background: rgba(255,255,255,0.06); border: 1.5px solid var(--stroke);
        color: #fff; font-weight: 800; font-size: 15px; text-align: center; cursor: pointer;
      }
      .choice.selected {
        background: rgba(255,211,94,0.18); border-color: var(--gold1); color: var(--gold1);
      }
      .choice.voted {
        background: rgba(56,224,168,0.18); border-color: var(--ok); color: #7AF5CA;
      }
      .list-row {
        display: flex; align-items: center; justify-content: space-between;
        padding: 11px 12px; border-radius: 14px;
        background: rgba(255,255,255,0.05); margin-bottom: 8px;
      }
      .badge { font-size: 11.5px; font-weight: 800; padding: 4px 9px; border-radius: 999px; background: rgba(255,255,255,0.10); }
      .badge-ok { background: rgba(56,224,168,0.22); color: #7AF5CA; }
      .badge-app { background: rgba(255,211,94,0.20); color: #FFD35E; }
      .note-box {
        background: rgba(255,211,94,0.12); border: 1px solid rgba(255,211,94,0.4);
        border-radius: 16px; padding: 14px; font-size: 14.5px; font-weight: 700;
        color: #FFE499; line-height: 1.45; margin: 10px 0;
      }
      .danger-box {
        background: rgba(255,77,109,0.16); border: 1.5px solid rgba(255,77,109,0.55);
        border-radius: 16px; padding: 14px; font-size: 14.5px; font-weight: 800;
        color: #FF8FA3; line-height: 1.45; margin: 10px 0; text-align: center;
      }
      .deck-strip {
        display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px;
      }
      .deck-chip {
        display: inline-flex; align-items: center; gap: 5px;
        padding: 4px 9px 4px 5px; border-radius: 999px;
        background: rgba(255,255,255,0.06); border: 1px solid var(--stroke);
        font-size: 12px; font-weight: 700;
      }
      .deck-chip img { width: 20px; height: 20px; border-radius: 6px; }
      .center-card {
        background: rgba(255,255,255,0.05); border: 1px solid var(--stroke);
        border-radius: 16px; padding: 10px 6px; text-align: center;
      }
      .center-card img { width: 52px; height: 52px; border-radius: 13px; margin-bottom: 6px; }
      .timer { text-align: center; font-size: 38px; font-weight: 900; font-variant-numeric: tabular-nums; margin: 6px 0; }
      .err { color: #FF758F; font-size: 13.5px; text-align: center; min-height: 20px; margin-top: 6px; }
      .timeline-item {
        display: flex; gap: 10px; align-items: center; padding: 10px 12px;
        border-radius: 14px; background: rgba(255,255,255,0.05); margin-bottom: 8px;
        font-size: 13.5px; line-height: 1.4;
      }
      .timeline-item img { width: 34px; height: 34px; border-radius: 10px; flex-shrink: 0; }
      \(LANWebConnection.profileStyle)
    </style>
    </head>
    <body>
      <div class="wrap" id="roomWrap">
        <div class="brand">Table<span>Pop</span></div>
        <div class="sub" id="subtitle">One-Night LAN Room</div>
        \(LANWebConnection.markup)
        <div id="app"></div>
      </div>

    <script>
    const TOKEN_KEY = 'pc_lan_token_v1';
    const NAME_KEY = 'pc_lan_name_v1';
    let token = localStorage.getItem(TOKEN_KEY) || '';
    let state = null;
    let selectedTargets = [];
    let selectedCenters = [];
    let draftVoteTargetId = '';
    let clericMode = 'player';
    let hideDaySecret = true;
    let hideNightSecret = true;
    document.addEventListener?.('visibilitychange', () => {
      if (document.hidden && state) {
        hideNightSecret = true;
        hideDaySecret = true;
        render(true);
      }
    });
    let showDeck = false;
    let lastPhase = '';
    let lastRenderSig = '';

    function t(en, zh) { return (state && (state.lang === 'zh' || state.lang === 'zh-Hant')) ? zh : en; }
    \(LANWebConnection.script)

    function esc(str) {
      return String(str == null ? '' : str)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
    }


    let sendingAction = false;
    async function submitNight(actionType) {
      if (sendingAction) return;
      sendingAction = true;
      try {
        state = await api('/api/action', {
          token,
          actionType,
          targetIds: selectedTargets,
          centerIndices: selectedCenters
        });
        render(true);
      } catch (e) {
        alert(e.message);
      } finally {
        sendingAction = false;
      }
    }

    function pickVote(targetId) {
      draftVoteTargetId = targetId;
      render(true);
    }

    async function confirmVote() {
      if (!draftVoteTargetId || sendingAction) return;
      sendingAction = true;
      try {
        state = await api('/api/vote', { token, targetId: draftVoteTargetId });
        render(true);
      } catch (e) {
        alert(e.message);
      } finally {
        sendingAction = false;
      }
    }

    let polling = false;
    async function poll() {
      if (polling || sendingAction) return;
      polling = true;
      try {
        const requestedToken = token;
        const requestedState = state;
        const url = requestedToken ? `/api/state?token=${encodeURIComponent(requestedToken)}` : '/api/state';
        const next = await fetchRoomState(url);
        if (requestedToken !== token || requestedState !== state || sendingAction) return;
        reportRoomConnection(next !== null);
        if (!next) return;
        if (next.phase !== lastPhase) {
          selectedTargets = [];
          selectedCenters = [];
          draftVoteTargetId = next.myVoteTargetId || '';
          clericMode = 'player';
          hideNightSecret = true;
          hideDaySecret = true;
          lastPhase = next.phase;
        }
        if (token && !next.playerId) {
          token = '';
          localStorage.removeItem(TOKEN_KEY);
        }
        state = next;
        render(false);
      } finally { polling = false; }
    }

    function toggleTarget(id, max) {
      if (selectedTargets.includes(id)) {
        selectedTargets = selectedTargets.filter(x => x !== id);
      } else {
        if (max === 1) selectedTargets = [id];
        else if (selectedTargets.length < max) selectedTargets.push(id);
      }
      render(true);
    }

    function toggleCenter(idx, max) {
      if (selectedCenters.includes(idx)) {
        selectedCenters = selectedCenters.filter(x => x !== idx);
      } else {
        if (max === 1) selectedCenters = [idx];
        else if (selectedCenters.length < max) selectedCenters.push(idx);
      }
      render(true);
    }

    function fmtTime(sec) {
      const m = Math.floor(sec / 60), s = sec % 60;
      return String(m).padStart(2,'0') + ':' + String(s).padStart(2,'0');
    }

    function roleBadgeHTML(roleId, size, extraClass) {
      const accents = { demon:'#FF4D6D', cleric:'#A68BFF', detective:'#FF9642', magician:'#C45CFF', king:'#FFD35E', dj:'#40BFFF', painter:'#38E0A8', skater:'#38E0A8' };
      const devilPath = '<path fill-rule="evenodd" d="M12 6.8H14.3Q17.8 5.2 19.6 2.2Q20.6 6.4 18.6 9.6C20 12.2 19.4 16.4 16.8 19Q14.5 21.2 12 21.2Q9.5 21.2 7.2 19C4.6 16.4 4 12.2 5.4 9.6Q3.4 6.4 4.4 2.2Q6.2 5.2 9.7 6.8ZM7.2 11.4L11 13Q9.5 14.9 7.4 13.9Q6.7 12.7 7.2 11.4ZM16.8 11.4L13 13Q14.5 14.9 16.6 13.9Q17.3 12.7 16.8 11.4ZM8.6 16.2Q12 18 15.4 16.2Q15.8 16.8 15 17.5Q12 19.6 9 17.5Q8.2 16.8 8.6 16.2Z"/>';
      const icons = {
        demon: devilPath,
        cleric: '<path d="M12 5C6.5 5 2.2 8.7 1 12c1.2 3.3 5.5 7 11 7s9.8-3.7 11-7c-1.2-3.3-5.5-7-11-7zm0 11a4 4 0 1 1 0-8 4 4 0 0 1 0 8zm0-6.2a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4z"/>',
        detective: '<path d="M3 7c0-1.1.9-2 2-2h14a2 2 0 0 1 2 2v5c0 4.4-3.8 8-9 8s-9-3.6-9-8V7zm5.5 3.2a1.7 1.7 0 1 0 0 3.4 1.7 1.7 0 0 0 0-3.4zm7 0a1.7 1.7 0 1 0 0 3.4 1.7 1.7 0 0 0 0-3.4z"/>',
        magician: '<path d="M7 7h11l-2.6-2.6 1.4-1.4L21.8 8l-5 5-1.4-1.4L18 9H7V7zm10 10H6l2.6 2.6-1.4 1.4-5-5 5-5 1.4 1.4L6 15h11v2z"/>',
        king: '<g><ellipse cx="12" cy="4.4" rx="5.7" ry="1.5" fill="none" stroke="currentColor" stroke-width="1.5" transform="rotate(-10 12 4.4)"/><path fill-rule="evenodd" d="M12 7.8A7.4 6.8 0 1 0 12 21.4A7.4 6.8 0 1 0 12 7.8ZM9 11.55A2.05 2.05 0 1 0 9 15.65A2.05 2.05 0 1 0 9 11.55ZM9.5 12.4A.8 .8 0 1 0 9.5 14A.8 .8 0 1 0 9.5 12.4ZM15.1 11.5A1.5 1.5 0 1 0 15.1 14.5A1.5 1.5 0 1 0 15.1 11.5ZM14.7 12.7A.6 .6 0 1 0 14.7 13.9A.6 .6 0 1 0 14.7 12.7ZM8.5 17.5C9.5 16.1 10.8 18.6 12 17.4C13.2 16.2 14.5 18.5 15.5 17.3Q16.1 17.8 15.7 18.4C14.5 19.8 13.2 17.4 12 18.6C10.8 19.8 9.5 17.4 8.3 18.5Q7.9 18 8.5 17.5Z"/></g>',
        dj: '<path d="M14.5 3.2a8.8 8.8 0 1 0 6.3 13.7A7.2 7.2 0 0 1 14.5 3.2z"/><circle cx="18.5" cy="6.5" r="1.4"/>',
        painter: '<path d="M12 2.5 4.5 5.6v5.9c0 4.8 3.2 9.1 7.5 10 4.3-.9 7.5-5.2 7.5-10V5.6L12 2.5z"/>',
        skater: '<path d="M12 2.5 4.5 5.6v5.9c0 4.8 3.2 9.1 7.5 10 4.3-.9 7.5-5.2 7.5-10V5.6L12 2.5z"/>'
      };
      const color = accents[roleId] || '#A68BFF';
      const svg = icons[roleId] || icons.painter;
      const r = Math.round(size * 0.28);
      const ic = Math.round(size * 0.56);
      const cls = extraClass ? `role-badge ${extraClass}` : 'role-badge';
      return `<span class="${cls}" style="width:${size}px;height:${size}px;border-radius:${r}px;background:${color}24;color:${color};border:1.5px solid ${color}4d"><svg width="${ic}" height="${ic}" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">${svg}</svg></span>`;
    }

    function teamBadgeHTML(townWon, size) {
      const color = townWon ? '#FFD35E' : '#FF4D6D';
      const svg = townWon
        ? '<path d="M6 4h12v3a6 6 0 0 1-5 5.9V16h3v2H8v-2h3v-3.1A6 6 0 0 1 6 7V4zm-3 1h2v3a3 3 0 0 1-2-2.8V5zm16 0h2v.2A3 3 0 0 1 19 8V5z"/>'
        : '<path fill-rule="evenodd" d="M12 6.8H14.3Q17.8 5.2 19.6 2.2Q20.6 6.4 18.6 9.6C20 12.2 19.4 16.4 16.8 19Q14.5 21.2 12 21.2Q9.5 21.2 7.2 19C4.6 16.4 4 12.2 5.4 9.6Q3.4 6.4 4.4 2.2Q6.2 5.2 9.7 6.8ZM7.2 11.4L11 13Q9.5 14.9 7.4 13.9Q6.7 12.7 7.2 11.4ZM16.8 11.4L13 13Q14.5 14.9 16.6 13.9Q17.3 12.7 16.8 11.4ZM8.6 16.2Q12 18 15.4 16.2Q15.8 16.8 15 17.5Q12 19.6 9 17.5Q8.2 16.8 8.6 16.2Z"/>';
      const ic = Math.round(size * 0.52);
      return `<span class="role-badge" style="width:${size}px;height:${size}px;border-radius:999px;background:${color}24;color:${color};border:2px solid ${color}55;margin:0 auto"><svg width="${ic}" height="${ic}" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">${svg}</svg></span>`;
    }

    function deckSectionHTML() {
      if (!state || !state.rolesInPlay || !state.rolesInPlay.length) return '';
      const chips = state.rolesInPlay.map(r => `
        <span class="deck-chip" style="border-color:${esc(r.accent)}66">
          ${roleBadgeHTML(r.id, 22)}
          <span>${esc(r.title)}</span>
        </span>`).join('');
      return `
        <div class="card" style="padding:13px 16px">
          <div style="display:flex;justify-content:space-between;align-items:center;cursor:pointer" onclick="showDeck=!showDeck;render(true)">
            <strong style="font-size:14px">${t(`Roles in Deck (${state.rolesInPlay.length})`, `本局牌堆角色（共 ${state.rolesInPlay.length} 张含 3 张底牌）`)}</strong>
            <span class="badge">${showDeck ? t('Hide','收起') : t('Show','展开')}</span>
          </div>
          ${showDeck ? `<div class="deck-strip">${chips}</div>` : ''}
        </div>`;
    }

    function computeSig() {
      if (!state) return 'loading';
      if (!state.playerId) return `join:${state.phase}:${state.lang}:${state.roomCode}`;
      const pSig = state.players.map(p => `${p.id}:${p.name}:${p.avatar}:${p.isOnline}:${p.nightDone}:${p.hasVoted}:${p.votesReceived}`).join(',');
      return [
        state.phase, state.lang, state.playerId, state.nightSubmitted, state.nightNote,
        state.myVoteTargetId || '', draftVoteTargetId, pSig,
        selectedTargets.join(','), selectedCenters.join(','),
        clericMode, hideNightSecret, hideDaySecret, showDeck, state.resultBanner || ''
      ].join('|');
    }

    function render(force) {
      const root = document.getElementById('app');
      const sub = document.getElementById('subtitle');
      if (!state) {
        root.innerHTML = '<div class="card"><p class="muted" style="text-align:center">Connecting to Host...</p></div>';
        return;
      }
      const timerEl = document.getElementById('timerDisplay');
      if (timerEl && state.phase === 'discuss') {
        timerEl.textContent = fmtTime(state.discussSecondsLeft);
        timerEl.style.color = state.discussSecondsLeft <= 5 ? '#ff5964' : state.discussSecondsLeft <= 15 ? 'var(--gold1)' : 'white';
      }

      if (editingPlayer && (state.phase !== 'lobby' || editingPlayer.id !== state.playerId)) closeEditor();
      const sig = computeSig();
      if (!force && sig === lastRenderSig) return;
      lastRenderSig = sig;
      sub.textContent = t(`One-Night · Room #${state.roomCode}`, `一夜恶魔局 · 房间 #${state.roomCode}`);

      const mine = state.players.find(p => p.id === state.playerId);
      document.getElementById('roomWrap')?.classList.toggle('in-play', Boolean(mine && state.phase !== 'lobby'));
      if (mine && state.phase !== 'lobby') sub.innerHTML = '<b>'+t('One-Night Mafia','一夜恶魔局')+'</b><span>'+esc(mine.name)+'</span>';


      // 1. Not joined yet
      if (!state.playerId) {
        if (state.phase !== 'lobby') {
          root.innerHTML = `
            <div class="card" style="text-align:center">
              ${roleBadgeHTML('demon', 72, 'role-img')}
              <div class="title">${t('Round in Progress', '本局游戏正在进行中')}</div>
              <p class="muted">${t('Hang tight! As soon as the host returns to the lobby, you can join automatically.', '请稍候！房主结束本局返回大厅后，这里会自动开放入座。')}</p>
            </div>`;
          return;
        }
        root.innerHTML = joinCard();
        return;
      }

      // 2. Lobby Waiting Room
      if (state.phase === 'lobby') {
        const rows = state.players.map(playerRow).join('');
        root.innerHTML = `
          <div class="card">
            <div class="title">${t('Waiting for Host to Start', '等待房主发牌开局')}</div>
            <p class="muted">${t(`${state.players.length} players at the table (3–10 needed). Keep this page open!`, `当前已有 ${state.players.length} 人入座（3–10 人可开局），请保持页面开启！`)}</p>
            <div style="margin-top:12px">${rows}</div>
          </div>
          ${deckSectionHTML()}`;
        return;
      }

      // 3. Night Phase
      if (state.phase === 'night') {
        const toggle = `<button class="btn-ghost" onclick="hideNightSecret=!hideNightSecret;render(true)">${hideNightSecret ? t('Show my card','显示手牌') : t('Hide my card','隐藏手牌')}</button>`;
        if (hideNightSecret) {
          root.innerHTML = toggle + `<div class="role-card private-night card-back">${t('Role hidden','身份已隐藏')}</div>` + deckSectionHTML();
          return;
        }
        const initial = state.myInitialRole;
        const r = state.nightSubmitted ? (state.myFinalRoleIfKnown || initial) : initial;
        const others = state.players.filter(p => p.id !== state.playerId);
        let actionUI = '';

        if (state.nightSubmitted) {
          const doneCount = state.players.filter(p => p.nightDone).length;
          const known = state.myFinalRoleIfKnown;
          actionUI = `
            ${known && known.isEvil ? `<div class="danger-box">${t('You are NOW Evil Team (Little Devil)!', '注意：你现在已变成【恶魔阵营（小恶魔）】！')}</div>` : ''}
            <div class="note-box">${esc(state.nightNote)}</div>
            <div class="card" style="text-align:center">
              <div class="title">${t('Night Action Locked', '夜晚行动已完成')}</div>
              <p class="muted">${t(`Waiting for others... (${doneCount}/${state.players.length})`, `等待其他玩家完成夜晚操作（${doneCount}/${state.players.length}）`)}</p>
            </div>`;
        } else if (r.id === 'demon') {
          if (state.isLoneDemon) {
            actionUI = `
              <div class="card">
                <div class="title">${t('Lone Devil Bonus', '孤狼恶魔福利')}</div>
                <p class="muted">${t('You are the only Devil among the players. Pick 1 of the 3 undealt cards.', '你是唯一拿到恶魔牌的玩家。桌上还有 3 张没发给玩家的底牌，你可以偷看其中 1 张。')}</p>
                <div class="grid-3">
                  ${[0,1,2].map(i => `<div class="choice ${selectedCenters.includes(i)?'selected':''}" onclick="toggleCenter(${i},1)">${t('Center','底牌')} #${i+1}</div>`).join('')}
                </div>
                <button class="btn" ${selectedCenters.length===1?'':'disabled'} onclick="submitNight('demon_peek')">${t('Peek Card', '偷看这张底牌')}</button>
                <button class="btn-ghost" style="margin-top:9px" onclick="submitNight('skip')">${t('Skip','跳过不看')}</button>
              </div>`;
          } else {
            actionUI = `
              <div class="note-box">${t('Your fellow Devil: ', '你的恶魔同伙：')}${esc(state.fellowDemons.join(', '))}</div>
              <button class="btn" onclick="submitNight('confirm')">${t('Got It · Hide', '记住了，确认入睡')}</button>`;
          }
        } else if (r.id === 'cleric') {
          actionUI = `
            <div class="card">
              <div class="grid" style="margin-top:0">
                <div class="choice ${clericMode==='player'?'selected':''}" onclick="clericMode='player';selectedCenters=[];render(true)">${t('1 Player', '查 1 位玩家')}</div>
                <div class="choice ${clericMode==='center'?'selected':''}" onclick="clericMode='center';selectedTargets=[];render(true)">${t('2 Center Cards', '查 2 张底牌')}</div>
              </div>
              ${clericMode === 'player' ? `
                <div class="grid">${others.map(p => `<div class="choice ${selectedTargets.includes(p.id)?'selected':''}" onclick="toggleTarget('${esc(p.id)}',1)">${portrait(p.avatar,28)} ${esc(p.name)}</div>`).join('')}</div>
                <button class="btn" ${selectedTargets.length===1?'':'disabled'} onclick="submitNight('peek_player')">${t('Inspect Player', '查验身份')}</button>
              ` : `
                <div class="grid-3">${[0,1,2].map(i => `<div class="choice ${selectedCenters.includes(i)?'selected':''}" onclick="toggleCenter(${i},2)">${t('Center','底牌')} #${i+1}</div>`).join('')}</div>
                <button class="btn" ${selectedCenters.length===2?'':'disabled'} onclick="submitNight('peek_center')">${t('Inspect 2 Cards', '查验这 2 张')}</button>
              `}
                <button class="btn-ghost" style="margin-top:9px" onclick="submitNight('skip')">${t('Skip','跳过不看')}</button>
            </div>`;
        } else if (r.id === 'detective') {
          actionUI = `
            <div class="card">
              <div class="title">${t('Choose a Card to Steal', '选择你要偷牌的目标')}</div>
              <div class="grid">${others.map(p => `<div class="choice ${selectedTargets.includes(p.id)?'selected':''}" onclick="toggleTarget('${esc(p.id)}',1)">${portrait(p.avatar,28)} ${esc(p.name)}</div>`).join('')}</div>
              <button class="btn" ${selectedTargets.length===1?'':'disabled'} onclick="submitNight('steal')">${t('Steal & Swap', '偷走并互换身份')}</button>
              <button class="btn-ghost" style="margin-top:9px" onclick="submitNight('skip')">${t('Skip (Keep Robber)', '跳过（今晚不偷牌）')}</button>
            </div>`;
        } else if (r.id === 'magician') {
          actionUI = `
            <div class="card">
              <div class="title">${t('Pick 2 Players to Swap', '选择 2 位玩家互换身份')}</div>
              <div class="grid">${others.map(p => `<div class="choice ${selectedTargets.includes(p.id)?'selected':''}" onclick="toggleTarget('${esc(p.id)}',2)">${portrait(p.avatar,28)} ${esc(p.name)}</div>`).join('')}</div>
              <button class="btn" ${selectedTargets.length===2?'':'disabled'} onclick="submitNight('swap')">${t('Swap Their Cards', '悄悄互换两人')}</button>
              <button class="btn-ghost" style="margin-top:9px" onclick="submitNight('skip')">${t('Skip (Do Not Swap)', '跳过（今晚不换牌）')}</button>
            </div>`;
        } else if (r.id === 'king') {
          actionUI = `
            <div class="card">
              <div class="title">${t('Blind Swap with Center', '盲换 1 张桌心底牌（必选）')}</div>
              <div class="grid-3">${[0,1,2].map(i => `<div class="choice ${selectedCenters.includes(i)?'selected':''}" onclick="toggleCenter(${i},1)">${t('Center','底牌')} #${i+1}</div>`).join('')}</div>
              <button class="btn" ${selectedCenters.length===1?'':'disabled'} onclick="submitNight('drunk')">${t('Swap Blindly', '确认盲换')}</button>
            </div>`;
        } else {
          actionUI = `
            <div class="card" style="text-align:center">
              <p class="muted" style="margin-bottom:14px">${t('Tap below to stay disguised so nobody knows your role!', '点击确认入睡，保持动作和其他有技能的玩家一致！')}</p>
              <button class="btn" onclick="submitNight('sleep')">${t('Confirm & Sleep', '确认入睡')}</button>
            </div>`;
        }

        root.innerHTML = toggle + `
          <div class="role-card private-night" style="border-color:${esc(r.accent)}">
            ${roleBadgeHTML(r.id, 68, 'role-img')}
            <div><span class="pill ${r.isEvil?'pill-evil':'pill-town'}">${esc(r.team)}</span></div>
            <div class="title" style="font-size:23px">${esc(r.title)}</div>
            ${r.id !== initial.id ? `<p class="muted">${t('Started as: ','初始身份：')}${esc(initial.title)}</p>` : state.nightSubmitted ? '' : `<p class="muted">${esc(r.ability)}</p>` }
          </div>
          ${actionUI}
          ${deckSectionHTML()}`;
        return;
      }

      // 4. Day Discussion & Two-Step Confirmed Secret Voting
      if (state.phase === 'discuss') {
        const r = state.myInitialRole;
        const known = state.myFinalRoleIfKnown;
        const displayRole = known || r;
        const others = state.players.filter(p => p.id !== state.playerId);
        const votedCount = state.players.filter(p => p.hasVoted).length;
        const pickedName = others.find(p => p.id === draftVoteTargetId)?.name || '';
        const lockedName = others.find(p => p.id === state.myVoteTargetId)?.name || '';
        const isAlreadyLockedSame = draftVoteTargetId && draftVoteTargetId === state.myVoteTargetId;

        root.innerHTML = `
          <div class="card" style="text-align:center">
            <div class="muted">${t('Sunrise! Discuss & Vote', '天亮了！自由辩论并秘密投票')}</div>
            <div class="timer" id="timerDisplay" style="color:${state.discussSecondsLeft<=5?'#ff5964':state.discussSecondsLeft<=15?'#ffd35e':'white'}">${fmtTime(state.discussSecondsLeft)}</div>
            <div class="muted">${t(`Votes cast: ${votedCount} / ${state.players.length}`, `已锁定投票：${votedCount} / ${state.players.length}`)}</div>
          </div>

          <div class="card">
            <button class="btn-ghost" onclick="hideDaySecret=!hideDaySecret;render(true)">
              ${hideDaySecret ? t('Peek My Private Role & Clue', '查看身份和线索') : t('Hide My Private Info', '隐藏身份和线索')}
            </button>
            ${hideDaySecret ? `<div class="private-day card-back">${t('Role and clue hidden','身份和线索已隐藏')}</div>` : `
              <div class="private-day">
                ${roleBadgeHTML(displayRole.id, 64, 'role-img')}
                <div><span class="pill ${displayRole.isEvil?'pill-evil':'pill-town'}">${esc(displayRole.team)}</span></div>
                <div class="title" style="font-size:18px">${known && known.id !== r.id ? t('Current Known: ','当前已知身份：') : t('Started as: ','初始身份：')}${esc(displayRole.title)}</div>
                ${known && known.id !== r.id ? `<div class="muted" style="margin-bottom:6px">${t('Started as: ','初始是：')}${esc(r.title)}</div>` : ''}
                <div class="note-box">${esc(state.nightNote)}</div>
              </div>
            `}
          </div>

          ${deckSectionHTML()}

          <div class="card">
            <div class="title">${t('Cast Your Secret Vote', '谁是小恶魔？')}</div>
            <p class="muted">${t('Rule: Highest votes (≥2) are eliminated (ties eliminate all). Max 1 vote each = NOBODY out (wins if 0 Devils).', '规则：最高票且 ≥2 票出局（平票全出局）；若每人最多 1 票（如顺时针轮投）= 无人出局（全场无恶魔时好人胜）。')}</p>
            ${lockedName ? `<div class="note-box" style="text-align:center">${t('Locked vote: ','当前已锁定投给：')}${esc(lockedName)}</div>` : ''}
            <div class="night-vote">
              ${others.map(p => {
                const cls = state.myVoteTargetId === p.id && (!draftVoteTargetId || draftVoteTargetId === p.id)
                  ? 'voted'
                  : (draftVoteTargetId === p.id ? 'selected' : '');
                return `<div class="choice ${cls}" onclick="pickVote('${esc(p.id)}')">${portrait(p.avatar,42)} ${esc(p.name)}</div>`;
              }).join('')}
            </div>
            <button class="btn" ${(!draftVoteTargetId || isAlreadyLockedSame) ? 'disabled' : ''} onclick="confirmVote()">
              ${isAlreadyLockedSame
                ? t(`✓ Voted for ${esc(lockedName)}`, `✓ 已确认投给 ${esc(lockedName)}`)
                : (pickedName ? t(`Confirm Vote: ${esc(pickedName)}`, `确认锁定投给：${esc(pickedName)}`) : t('Select a Player Above', '请先点选上方一名玩家'))}
            </button>
          </div>`;
        return;
      }

      // 5. Result + 3 Center Cards + Night Truth Timeline
      if (state.phase === 'result') {
        const timelineHTML = state.timeline.map(ev => `
          <div class="timeline-item">
            ${roleBadgeHTML(ev.role, 36)}
            <div>${esc(ev.summary)}</div>
          </div>`).join('');
        const centersHTML = (state.centerFinalRoles || []).map((c, idx) => `
          <div class="center-card" style="border-color:${c.isEvil ? 'rgba(255,77,109,0.55)' : 'var(--stroke)'}">
            <div style="display:flex;justify-content:center;margin-bottom:6px">${roleBadgeHTML(c.id, 46)}</div>
            <div class="muted" style="font-size:11px">${t('Center','底牌')} #${idx+1}</div>
            <div style="font-size:12.5px;font-weight:800;color:${c.isEvil ? '#FF8599' : '#fff'};margin-top:2px">${esc(c.title)}</div>
          </div>`).join('');
        const playersHTML = state.players.map(p => `
          <div class="list-row">
            <div style="display:flex;align-items:center;gap:10px">
              ${portrait(p.avatar, 36)}
              <div>
                <strong>${esc(p.name)}</strong>
                <div class="muted" style="font-size:12.5px">${esc(p.initialRoleTitle)} → <span style="color:${p.finalIsEvil?'#FF758F':'#6BF2C4'}">${esc(p.finalRoleTitle)}</span></div>
              </div>
            </div>
            <span class="badge">${p.votesReceived} ${t('votes','票')}</span>
          </div>`).join('');

        root.innerHTML = `
          <div class="night-result">
            ${teamBadgeHTML(state.townWon, 84)}
            <div class="title" style="margin-top:14px;font-size:30px;color:${state.townWon ? '#ffd35e' : '#ff788b'}">${esc(state.resultBanner)}</div>
            <p class="muted">${esc(state.resultReason)}</p>
            ${state.eliminatedNames.length ? `<div class="note-box">${t('Eliminated: ','被投出局：')}${esc(state.eliminatedNames.join(', '))}</div>` : ''}
          </div>
          ${centersHTML ? `
            <div class="card">
              <div class="title">${t('3 Center Cards (Final)', '桌心底牌')}</div>
              <div class="grid-3">${centersHTML}</div>
            </div>` : ''}
          <div class="card">
            <div class="title">${t('What Really Happened', '夜间行动')}</div>
            ${timelineHTML}
          </div>
          <div class="card">
            <div class="title">${t('Final Identities', '全员最终身份')}</div>
            ${playersHTML}
          </div>`;
      }
    }

    poll();
    setInterval(poll, 750);
    </script>
    </body>
    </html>
    """
}

// MARK: - Native iOS LAN Client Controller (For Friends Who Installed TablePop)

@MainActor
final class OneNightLANClientController: ObservableObject {
    @Published var baseURL: String = ""
    @Published var token: String = ""
    @Published var playerName: String = ""
    @Published var state: PlayerClientStateDTO?
    @Published var isConnecting: Bool = false
    @Published var errorMessage: String?
    @Published var isDisconnected: Bool = false

    private var pollTask: Task<Void, Never>?
    private var connectionID = UUID()
    private var consecutiveFailures = 0
    private var sendingAction = false
    private var actionRevision = 0

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 4.0
        cfg.timeoutIntervalForResource = 6.0
        cfg.waitsForConnectivity = false
        return URLSession(configuration: cfg)
    }()

    func join(baseURL: String, playerName: String, avatar: PlayerAvatar, roomCode: String? = nil) async -> Bool {
        guard !isConnecting else { return false }
        let normalized = Self.normalizeBaseURL(baseURL)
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
                token: LANSeat.resume(address: normalized, code: roomCode, oneNight: true),
                clientType: "app", avatar: avatar
            )
            let res: JoinResponseDTO = try await post(urlString: "\(normalized)/api/join", body: reqDTO)
            try Task.checkCancellation()
            guard self.connectionID == connectionID else { return false }
            self.baseURL = normalized
            token = res.token
            if let roomCode {
                LANSeat(address: normalized, roomCode: roomCode, oneNight: true, token: token, savedAt: Date()).save()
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

    func submitNightAction(actionType: String, targetIds: [String], centerIndices: [Int]) async {
        guard !baseURL.isEmpty, !token.isEmpty, !isDisconnected, !sendingAction else { return }
        let connectionID = self.connectionID
        sendingAction = true
        actionRevision += 1
        defer { if self.connectionID == connectionID { sendingAction = false } }
        errorMessage = nil
        do {
            let dto = ActionRequestDTO(
                token: token,
                actionType: actionType,
                targetIds: targetIds,
                centerIndices: centerIndices
            )
            let next: PlayerClientStateDTO = try await post(urlString: "\(baseURL)/api/action", body: dto)
            guard self.connectionID == connectionID else { return }
            self.state = next
            SoundHapticsManager.shared.tap()
        } catch {
            guard self.connectionID == connectionID else { return }
            self.errorMessage = error.localizedDescription
        }
    }

    func submitVote(targetId: String) async {
        guard !baseURL.isEmpty, !token.isEmpty, !isDisconnected, !sendingAction else { return }
        let connectionID = self.connectionID
        sendingAction = true
        actionRevision += 1
        defer { if self.connectionID == connectionID { sendingAction = false } }
        errorMessage = nil
        do {
            let dto = VoteRequestDTO(token: token, targetId: targetId)
            let next: PlayerClientStateDTO = try await post(urlString: "\(baseURL)/api/vote", body: dto)
            guard self.connectionID == connectionID else { return }
            self.state = next
            SoundHapticsManager.shared.tap()
        } catch {
            guard self.connectionID == connectionID else { return }
            self.errorMessage = error.localizedDescription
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
        sendingAction = false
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
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                let interval: UInt64 = 750_000_000
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled, let self else { break }
                await self.fetchStateOnce()
            }
        }
    }

    @discardableResult
    private func fetchStateOnce() async -> Bool {
        let revision = actionRevision
        guard !baseURL.isEmpty, !token.isEmpty, !sendingAction,
              let url = URL(string: "\(baseURL)/api/state?token=\(token)") else { return false }
        let connectionID = self.connectionID
        do {
            let (data, response) = try await session.data(from: url)
            guard !Task.isCancelled, self.connectionID == connectionID, revision == actionRevision else { return false }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(PlayerClientStateDTO.self, from: data)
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
            guard !Task.isCancelled, self.connectionID == connectionID, revision == actionRevision else { return false }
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

    static func normalizeBaseURL(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            return ""
        }
        let address = trimmed.contains("://") ? trimmed : "http://\(trimmed)"
        guard var components = URLComponents(string: address),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              components.path.isEmpty || components.path == "/" else {
            return ""
        }

        let port = components.port ?? 8088
        guard (1...65_535).contains(port) else { return "" }
        components.scheme = scheme
        components.port = port
        components.path = ""
        return components.url?.absoluteString ?? ""
    }
}
