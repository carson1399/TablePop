import SwiftUI
import Combine

@MainActor
final class AppStore: ObservableObject {
    @Published var players: [Player] {
        didSet { savePlayers() }
    }

    @Published var settings: AppSettings {
        didSet {
            saveSettings()
            SoundHapticsManager.shared.soundEnabled = settings.soundEnabled
            SoundHapticsManager.shared.hapticsEnabled = settings.hapticsEnabled
        }
    }

    private var lastSeenPromptID: String?

    // Cross-session anti-repeat tracking (stores seen prompt IDs)
    @Published var seenPromptIDs: Set<String> {
        didSet { saveSeenIDs() }
    }

    // StoreKit 2 Pro purchase & entitlement manager
    let storeKit = StoreKitManager()
    private var cancellables = Set<AnyCancellable>()

    #if DEBUG
    @Published var previewsFreeMembership = false
    #endif

    private let playersKey = "party_club_players_v1"
    private let settingsKey = "party_club_settings_v1"
    private let seenKey = "party_club_seen_ids_v1"
    private let lanHostUsageDayKey = "party_club_lan_host_day_v1"
    private let lanHostUsageCountKey = "party_club_lan_host_count_v1"

    static let dailyFreeLANMatches = 2
    @Published private(set) var lanHostMatchesUsedToday: Int = 0
    private var lanHostUsageDay: String = ""

    static let defaultPlayers: [Player] = [
        Player(name: "Alex",   colorTheme: .yellow, avatar: .king),
        Player(name: "Jamie",  colorTheme: .purple, avatar: .skater),
        Player(name: "Taylor", colorTheme: .pink,   avatar: .demon),
        Player(name: "Jordan", colorTheme: .mint,   avatar: .dj)
    ]

    static let sampleRandomNames: [String] = [
        "Sam", "Riley", "Morgan", "Casey", "Quinn", "Maya", "Leo",
        "Chloe", "Noah", "Zoe", "Liam", "Mia", "Kai", "Harper", "Jules"
    ]

    init() {
        if let data = UserDefaults.standard.data(forKey: playersKey),
           let decoded = try? JSONDecoder().decode([Player].self, from: data),
           !decoded.isEmpty {
            self.players = decoded
        } else {
            self.players = Self.defaultPlayers
        }

        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }

        if let savedIDs = UserDefaults.standard.array(forKey: seenKey) as? [String] {
            self.seenPromptIDs = Set(savedIDs)
        } else {
            self.seenPromptIDs = []
        }

        let today = Self.currentLocalDayStamp()
        let savedDay = UserDefaults.standard.string(forKey: lanHostUsageDayKey) ?? ""
        if savedDay == today {
            self.lanHostUsageDay = today
            self.lanHostMatchesUsedToday = max(0, UserDefaults.standard.integer(forKey: lanHostUsageCountKey))
        } else {
            self.lanHostUsageDay = today
            self.lanHostMatchesUsedToday = 0
        }

        SoundHapticsManager.shared.soundEnabled = settings.soundEnabled
        SoundHapticsManager.shared.hapticsEnabled = settings.hapticsEnabled

        storeKit.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    // MARK: - Player Operations

    static let maxPlayerNameLength = 24

    private var unusedAvatars: [PlayerAvatar] {
        let used = Set(players.map(\.avatar))
        return PlayerAvatar.allCases.filter { !used.contains($0) }
    }

    func canUsePlayerName(_ name: String, excluding playerID: UUID? = nil) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= Self.maxPlayerNameLength else { return false }
        return !players.contains {
            $0.id != playerID && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
    }

    func addPlayer(name: String, avatar: PlayerAvatar? = nil) {
        guard players.count < GameType.maxPlayers, canUsePlayerName(name) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let chosenAvatar = avatar ?? unusedAvatars.first ?? .king
        players.append(Player(name: trimmed, avatar: chosenAvatar))
        SoundHapticsManager.shared.tap()
    }

    func addRandomPlayer() {
        guard players.count < GameType.maxPlayers else { return }
        let existing = Set(players.map { $0.name.lowercased() })
        let candidates = Self.sampleRandomNames.filter { !existing.contains($0.lowercased()) }
        let name = candidates.randomElement() ?? "Player \(players.count + 1)"

        addPlayer(name: name, avatar: unusedAvatars.randomElement())
    }

    func removePlayer(_ player: Player) {
        guard players.count > 2 else { return }
        players.removeAll { $0.id == player.id }
        SoundHapticsManager.shared.tap()
    }

    func updatePlayer(_ updated: Player) {
        guard let index = players.firstIndex(where: { $0.id == updated.id }),
              canUsePlayerName(updated.name, excluding: updated.id) else { return }
        var player = updated
        player.name = player.name.trimmingCharacters(in: .whitespacesAndNewlines)
        players[index] = player
    }

    func resetDefaultPlayers() {
        players = Self.defaultPlayers
        SoundHapticsManager.shared.tap()
    }

    // MARK: - Pack & Deduplication Helpers

    var isPreviewingFreeMembership: Bool {
        #if DEBUG
        previewsFreeMembership
        #else
        false
        #endif
    }

    var isProUnlocked: Bool {
        if isPreviewingFreeMembership { return false }
        #if DEBUG
        return storeKit.hasActivePro
            || settings.isPremiumUnlocked
            || ProcessInfo.processInfo.arguments.contains("-previewProUnlocked")
        #else
        return storeKit.hasActivePro
        #endif
    }

    var isProPreviewEnabled: Bool {
        isProUnlocked
    }

    var freeLANMatchesRemainingToday: Int {
        if isProUnlocked { return Self.dailyFreeLANMatches }
        let used = lanHostUsageDay == Self.currentLocalDayStamp() ? lanHostMatchesUsedToday : 0
        return max(0, Self.dailyFreeLANMatches - used)
    }

    var canHostLANMatch: Bool {
        isProUnlocked || freeLANMatchesRemainingToday > 0
    }

    // Validate and launch synchronously on the main actor. A rejected launch is free.
    func performLANStart(_ start: () -> Bool, onLimit: () -> Void) {
        guard canHostLANMatch else {
            onLimit()
            return
        }
        guard start(), !isProUnlocked else { return }
        let today = Self.currentLocalDayStamp()
        if lanHostUsageDay != today {
            lanHostUsageDay = today
            lanHostMatchesUsedToday = 0
        }
        lanHostMatchesUsedToday += 1
        UserDefaults.standard.set(lanHostUsageDay, forKey: lanHostUsageDayKey)
        UserDefaults.standard.set(lanHostMatchesUsedToday, forKey: lanHostUsageCountKey)
    }

    private static func currentLocalDayStamp(for date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    var totalProPacksCount: Int {
        QuestionBank.allPacks.filter { isPackVisible($0) && $0.isPremium }.count
    }

    var totalFreePacksCount: Int {
        QuestionBank.allPacks.filter { isPackVisible($0) && !$0.isPremium }.count
    }

    func isPackVisible(_ pack: GamePack) -> Bool {
        pack.rating != .spicy || settings.allowSpicyContent
    }

    func isPackPlayable(_ pack: GamePack) -> Bool {
        isPackVisible(pack) && (!pack.isPremium || isProUnlocked) && pack.count > 0
    }

    func isPackPlayable(id: String) -> Bool {
        QuestionBank.allPacks.contains { $0.id == id && isPackPlayable($0) }
    }

    func drawTruthOrDare(packID: String, isTruth: Bool, excluding drawn: Set<String> = []) -> TruthOrDareItem? {
        guard isPackPlayable(id: packID) else { return nil }
        let pool = QuestionBank.truthOrDarePrompts.filter { $0.packId == packID && $0.isTruth == isTruth }
        let fresh = pool.filter { !drawn.contains($0.id) }
        guard let item = drawUnseen(fresh.isEmpty ? pool : fresh, count: 1).first else { return nil }
        markSeen(item.id)
        return item
    }

    func drawPlayableDare(replacing previous: String?) -> TruthOrDareItem? {
        let unlocked = Set(QuestionBank.packs(for: .truthOrDare).filter { isPackPlayable($0) }.map(\.id))
        let pool = QuestionBank.truthOrDarePrompts.filter { !$0.isTruth && unlocked.contains($0.packId) }
        let alternatives = pool.filter { $0.id != previous }
        guard let card = drawUnseen(alternatives.isEmpty ? pool : alternatives, count: 1).first else { return nil }
        markSeen(card.id)
        return card
    }

    func markSeen(_ id: String) {
        lastSeenPromptID = id
        guard !seenPromptIDs.contains(id) else { return }
        seenPromptIDs.insert(id)
    }

    func resetSeenHistory() {
        lastSeenPromptID = nil
        seenPromptIDs.removeAll()
        SoundHapticsManager.shared.tap()
    }

    /// Returns items prioritizing unseen ones first; resets gracefully if all were seen.
    func drawUnseen<T: Identifiable>(_ items: [T], count: Int, allowRepeats: Bool = false) -> [T] where T.ID == String {
        guard !items.isEmpty, count > 0 else { return [] }
        let unseen = items.filter { !seenPromptIDs.contains($0.id) }.shuffled()
        if unseen.count >= count {
            return Array(unseen.prefix(count))
        }
        var remainder = items.filter { seenPromptIDs.contains($0.id) }.shuffled()
        if unseen.isEmpty, remainder.count > 1, remainder.first?.id == lastSeenPromptID {
            remainder.swapAt(0, 1)
        }
        var drawn = Array((unseen + remainder).prefix(count))
        while allowRepeats && drawn.count < count {
            var nextCycle = items.shuffled()
            if nextCycle.first?.id == drawn.last?.id,
               let differentIndex = nextCycle.firstIndex(where: { $0.id != drawn.last?.id }) {
                nextCycle.swapAt(0, differentIndex)
            }
            drawn.append(contentsOf: nextCycle.prefix(count - drawn.count))
        }
        return drawn
    }

    // MARK: - Persistence

    private func savePlayers() {
        if let data = try? JSONEncoder().encode(players) {
            UserDefaults.standard.set(data, forKey: playersKey)
        }
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    private func saveSeenIDs() {
        UserDefaults.standard.set(Array(seenPromptIDs), forKey: seenKey)
    }
}
