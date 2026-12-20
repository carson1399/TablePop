import SwiftUI

struct NeverHaveIEverGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    enum PlayMode: String, CaseIterable {
        case freePlay  = "Free Play"
        case fingers   = "5 Fingers"
        case hostTally = "Host Tally"

        func localizedTitle(_ lang: AppLanguage) -> String {
            switch self {
            case .freePlay:  return L10n.t("Free Play", "自由模式", lang: lang)
            case .fingers:   return L10n.t("5 Fingers", "5 手指", lang: lang)
            case .hostTally: return L10n.t("Host Tally", "主持计票", lang: lang)
            }
        }
    }

    enum Phase {
        case setup
        case playing
        case summary
    }

    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var mode: PlayMode = .freePlay
    @State private var totalRounds: Int = 12
    @State private var prompts: [TextPromptItem] = []
    @State private var currentIndex: Int = 0
    @State private var activePlayerIndex = 0
    @State private var fingersLeft: [UUID: Int] = [:]
    @State private var iHaveCount: Int = 0
    @State private var neverCount: Int = 0
    @State private var showRules: Bool = false
    @State private var showPlayers = false
    @State private var deviceMode: GameDeviceMode = .singlePhone
    @State private var lanLaunchIntent: LANRoomLaunchIntent? = nil

    private var lang: AppLanguage { store.settings.language }
    private var currentPlayer: Player {
        let list = store.players
        guard !list.isEmpty else { return Player(name: L10n.t("Player 1", "玩家 1", lang: lang), avatar: .king) }
        return list[activePlayerIndex % list.count]
    }
    private var needsPlayers: Bool { mode != .freePlay }

    init(selectedPackId: String, initialDeviceMode: GameDeviceMode = .singlePhone) {
        _selectedPackId = State(initialValue: selectedPackId)
        _deviceMode = State(initialValue: initialDeviceMode)
    }

    private var immersive: Bool { phase == .playing }

    var body: some View {
        ZStack {
            if phase == .setup {
                GameSetupPalette.canvas.ignoresSafeArea()
            } else {
                GamePlayPalette.canvas.ignoresSafeArea()
            }

            VStack(spacing: 14) {
                if phase != .setup {
                    GameTopBar(
                        title: GameType.neverHaveIEver.localizedTitle(lang),
                        subtitle: phase == .playing
                            ? L10n.t("Question \(currentIndex + 1) of \(prompts.count)", "第 \(currentIndex + 1) / \(prompts.count) 题", lang: lang)
                            : GameType.neverHaveIEver.localizedTagline(lang),
                        onBack: {
                            phase = .setup
                        },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:   setupView
                case .playing: playingView
                case .summary: summaryView
                }
            }
        }
        .statusBarHidden(immersive)
        .fullScreenCover(isPresented: Binding(
            get: { lanLaunchIntent != nil },
            set: { if !$0 { lanLaunchIntent = nil } }
        )) {
            UniversalLANRoomView(
                initialGame: .neverHaveIEver,
                initialPackID: selectedPackId,
                launchIntent: lanLaunchIntent ?? .directHostUniversal
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .neverHaveIEver, showParallelLANRules: deviceMode == .multiPhoneLAN).environmentObject(store)
        }
        .sheet(isPresented: $showPlayers) { QuickPlayersSheet() }
    }

    private var setupView: some View {
        GameSetupView(
            game: .neverHaveIEver,
            deviceMode: deviceMode,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            PlayModeSwitchBar(mode: $deviceMode, game: .neverHaveIEver)

            if deviceMode == .singlePhone {
                GameSetupOptions {
                    SetupOptionRow(icon: "sparkles", label: L10n.t("Mode", "模式", lang: lang)) {
                        Picker(L10n.t("Mode", "玩法模式", lang: lang), selection: $mode) {
                            ForEach(PlayMode.allCases, id: \.self) { m in
                                Text(m.localizedTitle(lang)).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 225)
                    }
                    GameSetupDivider()
                    SetupOptionRow(icon: "list.number", label: L10n.t("Cards", "题目数量", lang: lang)) {
                        PCStepperControl(value: $totalRounds, range: 1...max(1, QuestionBank.cardCount(in: selectedPackId)), label: L10n.t("Cards", "题目数量", lang: lang))
                    }
                    if needsPlayers {
                        GameSetupDivider()
                        GamePlayerSetupRow(minimum: GameType.neverHaveIEver.minPlayers) { showPlayers = true }
                    }
                }
            } else {
                LANInlineSetupStrip { lanLaunchIntent = .finder }
            }

            PackPickerSection(packs: QuestionBank.packs(for: .neverHaveIEver), selectedPackId: $selectedPackId)
        } action: {
            Button {
                if deviceMode == .multiPhoneLAN {
                    SoundHapticsManager.shared.tap()
                    lanLaunchIntent = .directHostUniversal
                } else {
                    startGame()
                }
            } label: {
                HStack {
                    Text(deviceMode == .multiPhoneLAN
                         ? L10n.t("Host LAN Room", "创建联机房", lang: lang)
                         : L10n.t("Start Game", "开始游戏", lang: lang))
                    Image(systemName: deviceMode == .multiPhoneLAN ? "dot.radiowaves.left.and.right" : "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(!store.isPackPlayable(id: selectedPackId) || (deviceMode == .singlePhone && needsPlayers && store.players.count < GameType.neverHaveIEver.minPlayers))
        }
    }

    private var playingView: some View {
        let prompt = prompts[currentIndex]

        return GameRoundLayout { height in
            GamePromptCard(
                text: PromptTranslator.textPrompt(prompt, lang: lang),
                fill: needsPlayers ? currentPlayer.avatar.cardColor : GamePlayPalette.cleanWhite,
                minimumHeight: height
            ) {
                if needsPlayers {
                    let remaining = fingersLeft[currentPlayer.id, default: 5]
                    GamePlayerAvatarHero(avatar: currentPlayer.avatar, size: 96)
                    let playerLabel = mode == .fingers
                        ? L10n.t("\(currentPlayer.name) · \(remaining) left", "\(currentPlayer.name) · 剩 \(remaining) 指", lang: lang)
                        : "\(currentPlayer.name) · \(activePlayerIndex + 1)/\(store.players.count)"
                    GameRoundBadge(text: playerLabel)
                }
            } detail: {
                EmptyView()
            }
        } actions: {
            VStack(spacing: 6) {
                if mode == .hostTally || mode == .fingers {
                    Button(L10n.t("Skip", "跳过", lang: lang)) {
                        SoundHapticsManager.shared.tap()
                        nextCard()
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white.opacity(0.68))
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .buttonStyle(.plain)

                    HStack(spacing: 10) {
                        Button {
                            recordAnswer(hasDoneIt: false)
                        } label: {
                            Label(L10n.t("Never", "没做过", lang: lang), systemImage: "xmark")
                        }
                        .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                        Button {
                            recordAnswer(hasDoneIt: true)
                        } label: {
                            Label(L10n.t("I Have", "我做过", lang: lang), systemImage: "checkmark")
                        }
                        .buttonStyle(GameRoundButtonStyle(fill: .white))
                    }
                } else {
                    Button(currentIndex + 1 < prompts.count
                           ? L10n.t("Next", "下一题", lang: lang)
                           : L10n.t("Finish", "结束", lang: lang)) {
                        nextCard()
                    }
                    .buttonStyle(GameRoundButtonStyle())
                }
            }
        }
        .id(prompt.id)
    }

    private var summaryView: some View {
        let zeroPlayers = mode == .fingers
            ? store.players.filter { fingersLeft[$0.id, default: 5] == 0 }
            : []
        let sortedPlayers = mode == .fingers
            ? store.players.sorted { fingersLeft[$0.id, default: 5] > fingersLeft[$1.id, default: 5] }
            : store.players

        return ScrollView {
            VStack(spacing: 16) {
                if zeroPlayers.count == 1, let firstOut = zeroPlayers.first {
                    GamePlayerAvatarHero(avatar: firstOut.avatar, size: 96)
                } else if zeroPlayers.count > 1 {
                    HStack(spacing: -14) {
                        ForEach(Array(zeroPlayers.prefix(4))) { p in
                            GamePlayerAvatarHero(avatar: p.avatar, size: 78)
                        }
                    }
                } else {
                    Circle()
                        .fill(GamePlayPalette.cleanPink.opacity(0.16))
                        .overlay {
                            Circle().strokeBorder(GamePlayPalette.cleanPink.opacity(0.35), lineWidth: 1.5)
                        }
                        .overlay {
                            Image(systemName: "hand.raised.fill")
                                .font(.system(size: 38, weight: .bold))
                                .foregroundStyle(GamePlayPalette.cleanPink)
                        }
                        .frame(width: 88, height: 88)
                }
                Text(zeroPlayers.isEmpty
                     ? L10n.t("Round Over", "本轮结束", lang: lang)
                     : L10n.t("Out of Fingers!", "手指扣完了！", lang: lang))
                    .font(PCFont.display(28))
                    .foregroundStyle(.white)
                if !zeroPlayers.isEmpty {
                    Text(zeroPlayers.map(\.name).joined(separator: lang.usesChineseArtwork ? "、" : ", "))
                        .font(PCFont.display(22))
                        .foregroundStyle(GamePlayPalette.cleanPink)
                        .multilineTextAlignment(.center)
                }
                Text(L10n.t("\(currentIndex + 1) prompts", "共 \(currentIndex + 1) 题", lang: lang))
                    .font(PCFont.body(15))
                    .foregroundStyle(.white.opacity(0.65))

                if mode != .freePlay {
                    HStack(spacing: 24) {
                        VStack(spacing: 4) {
                            Text("\(iHaveCount)")
                                .font(PCFont.display(28))
                                .foregroundStyle(GamePlayPalette.cleanMint)
                            Text(L10n.t("I Have", "做过", lang: lang))
                                .font(PCFont.caption(13))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                        VStack(spacing: 4) {
                            Text("\(neverCount)")
                                .font(PCFont.display(28))
                                .foregroundStyle(PCColor.brightYellow)
                            Text(L10n.t("Never", "没做过", lang: lang))
                                .font(PCFont.caption(13))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }
                    .padding(.top, 4)
                }
                if mode == .fingers {
                    VStack(spacing: 8) {
                        ForEach(sortedPlayers) { player in
                            let remaining = fingersLeft[player.id, default: 5]
                            HStack(spacing: 12) {
                                PlayerAvatarView(avatar: player.avatar, size: 32)
                                Text(player.name)
                                    .foregroundStyle(.white)
                                Spacer()
                                Text(remaining == 0
                                     ? L10n.t("0 left · Out", "剩 0 指 · 出局", lang: lang)
                                     : L10n.t("\(remaining) left", "剩 \(remaining) 指", lang: lang))
                                    .foregroundStyle(remaining == 0 ? GamePlayPalette.cleanPink : PCColor.brightYellow)
                            }
                            .font(.headline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(remaining == 0 ? 0.12 : 0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 20)
        }
        .gameActionFooter {
            VStack(spacing: 8) {
                Button(L10n.t("Play Again", "再来一局", lang: lang)) { startGame() }
                    .buttonStyle(GameRoundButtonStyle(fill: PCColor.brightYellow))
                Button(L10n.t("Close", "关闭", lang: lang)) { dismiss() }
                    .font(PCFont.body(15))
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(minHeight: 40)
            }
        }
    }

    private func startGame() {
        guard store.isPackPlayable(id: selectedPackId),
              !needsPlayers || store.players.count >= GameType.neverHaveIEver.minPlayers else { return }
        SoundHapticsManager.shared.tap()
        let pool = QuestionBank.neverHaveIEverPrompts.filter { $0.packId == selectedPackId }
        prompts = store.drawUnseen(pool, count: totalRounds)
        guard let first = prompts.first else { return }
        store.markSeen(first.id)
        currentIndex = 0
        activePlayerIndex = 0
        fingersLeft = [:]
        iHaveCount = 0
        neverCount = 0
        phase = .playing
    }

    private func nextCard() {
        SoundHapticsManager.shared.tap()
        activePlayerIndex = 0
        if currentIndex + 1 < prompts.count {
            currentIndex += 1
            store.markSeen(prompts[currentIndex].id)
        } else {
            SoundHapticsManager.shared.roundResult(.neverHaveIEver)
            phase = .summary
        }
    }

    private func recordAnswer(hasDoneIt: Bool) {
        if hasDoneIt {
            iHaveCount += 1
            if mode == .fingers {
                let id = currentPlayer.id
                fingersLeft[id] = PartyRules.fingersLeft(fingersLeft[id, default: 5], hasDoneIt: hasDoneIt)
            }
        } else {
            neverCount += 1
        }
        if activePlayerIndex + 1 < store.players.count {
            activePlayerIndex += 1
        } else if mode == .fingers && store.players.contains(where: { fingersLeft[$0.id, default: 5] == 0 }) {
            SoundHapticsManager.shared.roundResult(.neverHaveIEver)
            phase = .summary
        } else {
            nextCard()
        }
    }
}
