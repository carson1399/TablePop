import SwiftUI
import Combine

struct ImposterGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    enum Phase {
        case setup
        case passPhone(index: Int)
        case revealRole(index: Int)
        case discuss
        case vote
        case imposterGuess(caughtPlayer: Player)
        case result(civiliansWon: Bool, reason: String)
    }

    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var imposterCount: Int = 1
    @State private var totalRounds: Int = 3
    @State private var currentRound: Int = 1
    @State private var discussionSeconds: Int = 120
    @State private var showCategoryHint: Bool = true
    @State private var allowImposterGuess: Bool = true

    @State private var currentWord: ImposterWordItem = QuestionBank.imposterWords[0]
    @State private var imposterIDs: Set<UUID> = []
    @State private var caughtImposterIDs: Set<UUID> = []
    @State private var startingPlayer: Player?
    @State private var timeRemaining: Int = 120
    @State private var isTimerRunning: Bool = false
    @State private var selectedSuspectID: UUID?
    @State private var isRevote: Bool = false
    @State private var revoteCandidateIDs: Set<UUID>? = nil
    @State private var isTieSelectionMode: Bool = false
    @State private var tiedSuspectIDs: Set<UUID> = []
    @State private var guessText: String = ""
    @State private var showRules: Bool = false
    @State private var showPlayersSheet: Bool = false
    @State private var showExitAlert: Bool = false
    @State private var deviceMode: GameDeviceMode = .singlePhone
    @State private var lanLaunchIntent: LANRoomLaunchIntent? = nil

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private var lang: AppLanguage { store.settings.language }

    private var activePlayers: [Player] { store.players }
    private var maxImposters: Int { PartyRules.maxImposters(activePlayers.count) }
    private var localizedWordPair: (word: String, category: String) {
        PromptTranslator.imposterWord(currentWord, lang: lang)
    }

    // Showcase pack order matching design handoff
    private static let showcasePackOrder: [String] = [
        "imp_general", "imp_food", "imp_ocean", "imp_fair",
        "imp_kitchen", "imp_pop", "imp_transport", "imp_music",
        "imp_wardrobe", "imp_sports", "imp_weather"
    ]

    private var orderedPacks: [GamePack] {
        let visible = QuestionBank.packs(for: .imposter).filter(store.isPackVisible)
        return visible.sorted { lhs, rhs in
            let lIdx = Self.showcasePackOrder.firstIndex(of: lhs.id) ?? 999
            let rIdx = Self.showcasePackOrder.firstIndex(of: rhs.id) ?? 999
            return lIdx < rIdx
        }
    }

    // Clean pure-black in-game canvas tokens
    private let bgCanvas = Color.black
    private let panelFill = Color(hex: "18181C")
    private let panelStroke = Color.white.opacity(0.10)
    private let goldStart = Color(hex: "FFD35E")
    private let goldEnd = Color(hex: "FFA928")
    private let goldInk = Color(hex: "1B1228")

    init(selectedPackId: String, initialDeviceMode: GameDeviceMode = .singlePhone) {
        _selectedPackId = State(initialValue: selectedPackId)
        _deviceMode = State(initialValue: initialDeviceMode)
    }

    private var isSetup: Bool {
        if case .setup = phase { return true }
        return false
    }

    private var isImmersive: Bool {
        if case .revealRole = phase { return true }
        return false
    }

    var body: some View {
        ZStack {
            (isSetup ? GameSetupPalette.canvas : bgCanvas).ignoresSafeArea()

            if !isSetup {
                Color.black.ignoresSafeArea()
            }

            VStack(spacing: 0) {
                if !isSetup {
                    inGameTopBar
                }
                contentView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(isImmersive)
        .onReceive(timer) { _ in
            if case .discuss = phase, isTimerRunning, timeRemaining > 0,
               scenePhase == .active, !showRules, !showExitAlert {
                timeRemaining -= 1
                if timeRemaining <= 10 && timeRemaining > 0 {
                    SoundHapticsManager.shared.tick()
                } else if timeRemaining == 0 {
                    isTimerRunning = false
                    SoundHapticsManager.shared.timeUp()
                }
            }
        }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-openImposterLAN") {
                deviceMode = .multiPhoneLAN
            }
            if let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-shotImposter=") })?
                .replacingOccurrences(of: "-shotImposter=", with: "") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    startNewRound(resetRoundNumber: true)
                    switch raw {
                    case "pass":    phase = .passPhone(index: 0)
                    case "reveal":
                        let idx = activePlayers.firstIndex(where: { !imposterIDs.contains($0.id) }) ?? 0
                        phase = .revealRole(index: idx)
                    case "revealImposter":
                        let idx = activePlayers.firstIndex(where: { imposterIDs.contains($0.id) }) ?? 0
                        phase = .revealRole(index: idx)
                    case "discuss":
                        timeRemaining = discussionSeconds
                        isTimerRunning = false
                        phase = .discuss
                    case "vote":
                        selectedSuspectID = activePlayers.last?.id
                        phase = .vote
                    case "guess":
                        if let p = activePlayers.first(where: { imposterIDs.contains($0.id) }) {
                            phase = .imposterGuess(caughtPlayer: p)
                        }
                    case "result":
                        phase = .result(civiliansWon: true, reason: L10n.t("You caught the Imposter!", "你们成功抓出了卧底！", lang: lang))
                    default: break
                    }
                }
            }
            #endif
        }
        .onChange(of: scenePhase) { status in
            if status != .active, case .revealRole(let index) = phase {
                phase = .passPhone(index: index)
            }
        }
        .onChange(of: activePlayers.count) { _ in
            if imposterCount > maxImposters {
                imposterCount = maxImposters
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { lanLaunchIntent != nil },
            set: { if !$0 { lanLaunchIntent = nil } }
        )) {
            UniversalLANRoomView(
                initialGame: .imposter,
                initialPackID: selectedPackId,
                launchIntent: lanLaunchIntent ?? .directHostUniversal
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .imposter, showParallelLANRules: deviceMode == .multiPhoneLAN).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet().environmentObject(store)
        }
        .alert(L10n.t("Leave Imposter?", "退出谁是卧底？", lang: lang), isPresented: $showExitAlert) {
            Button(L10n.t("Keep Playing", "继续游戏", lang: lang), role: .cancel) {}
            Button(L10n.t("Exit Game", "确认退出", lang: lang), role: .destructive) { dismiss() }
        } message: {
            Text(L10n.t("Current round progress will be lost.", "当前回合进度将会丢失。", lang: lang))
        }
    }

    // MARK: - Top Controls

    private func circleIconButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.10), in: Circle())
                .overlay { Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1) }
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(label)
    }

    private var inGameTopBar: some View {
        HStack {
            circleIconButton(systemName: "chevron.left", label: L10n.t("Back", "返回", lang: lang)) {
                showExitAlert = true
            }
            Spacer()
            VStack(spacing: 2) {
                Text(GameType.imposter.localizedTitle(lang))
                    .font(PCFont.heading(17))
                    .foregroundStyle(.white)
                Text(L10n.t("Round \(currentRound) of \(totalRounds)", "第 \(currentRound) / \(totalRounds) 轮", lang: lang))
                    .font(PCFont.caption(12))
                    .foregroundStyle(Color.white.opacity(0.62))
            }
            Spacer()
            circleIconButton(systemName: "questionmark", label: L10n.t("How to Play", "玩法说明", lang: lang)) {
                if case .revealRole(let idx) = phase { phase = .passPhone(index: idx) }
                showRules = true
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var contentView: some View {
        switch phase {
        case .setup:
            setupView
        case .passPhone(let idx):
            passPhoneView(player: activePlayers[idx], index: idx)
        case .revealRole(let idx):
            revealRoleView(player: activePlayers[idx], index: idx)
        case .discuss:
            discussView
        case .vote:
            voteView
        case .imposterGuess(let caught):
            imposterGuessView(caught: caught)
        case .result(let civiliansWon, let reason):
            resultView(civiliansWon: civiliansWon, reason: reason)
        }
    }

    // MARK: - 1. Setup and Word Packs

    private var setupView: some View {
        GameSetupView(
            game: .imposter,
            deviceMode: deviceMode,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            PlayModeSwitchBar(mode: $deviceMode, game: .imposter)

            if deviceMode == .singlePhone {
                settingsCard
            } else {
                LANInlineSetupStrip { lanLaunchIntent = .finder }
            }

            PackPickerSection(packs: orderedPacks, selectedPackId: $selectedPackId)
        } action: {
            Button {
                if deviceMode == .multiPhoneLAN {
                    SoundHapticsManager.shared.tap()
                    lanLaunchIntent = .directHostUniversal
                } else {
                    startNewRound(resetRoundNumber: true)
                }
            } label: {
                Text(deviceMode == .multiPhoneLAN
                     ? L10n.t("Host LAN Room", "创建联机房", lang: lang)
                     : L10n.t("Start Game", "开始游戏", lang: lang))
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled((deviceMode == .singlePhone && activePlayers.count < GameType.imposter.minPlayers) || !store.isPackPlayable(id: selectedPackId))
            .accessibilityIdentifier("imposter-start-game")
        }
    }

    private var settingsCard: some View {
        let imposters = L10n.t("Imposters", "卧底人数", lang: lang)
        let rounds = L10n.t("Rounds", "游戏轮数", lang: lang)
        let discussion = L10n.t("Discussion", "讨论时长", lang: lang)
        let hint = L10n.t("Hint for Imposter", "卧底类别提示", lang: lang)
        let guess = L10n.t("Imposter Guess Chance", "卧底猜词翻盘", lang: lang)

        return GameSetupOptions {
            GamePlayerSetupRow(minimum: GameType.imposter.minPlayers) { showPlayersSheet = true }
            GameSetupDivider()
            SetupOptionRow(icon: "theatermasks.fill", label: imposters) {
                PCStepperControl(value: $imposterCount, range: 1...maxImposters, label: imposters)
            }
            GameSetupDivider()
            SetupOptionRow(icon: "arrow.triangle.2.circlepath", label: rounds) {
                PCStepperControl(value: $totalRounds, range: 1...5, label: rounds)
            }
            GameSetupDivider()
            SetupOptionRow(icon: "ellipsis.message.fill", label: discussion) {
                Menu {
                    Picker(discussion, selection: $discussionSeconds) {
                        Text(L10n.t("1 min", "1 分钟", lang: lang)).tag(60)
                        Text(L10n.t("2 min", "2 分钟", lang: lang)).tag(120)
                        Text(L10n.t("3 min", "3 分钟", lang: lang)).tag(180)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(L10n.t("\(discussionSeconds / 60) min", "\(discussionSeconds / 60) 分钟", lang: lang))
                            .font(.subheadline)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(GameSetupPalette.secondaryText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
            }
            GameSetupDivider()
            SetupOptionRow(icon: "lightbulb.fill", label: hint) {
                Toggle(hint, isOn: $showCategoryHint)
                    .labelsHidden()
                    .tint(GameSetupPalette.toggle)
            }
            GameSetupDivider()
            SetupOptionRow(icon: "target", label: guess) {
                Toggle(guess, isOn: $allowImposterGuess)
                    .labelsHidden()
                    .tint(GameSetupPalette.toggle)
            }
        }
    }

    // MARK: - 2. Pass Phone (Clean 3D Character Card)

    private func passPhoneView(player: Player, index: Int) -> some View {
        VStack(spacing: 16) {
            // Subtle progress dots
            HStack(spacing: 6) {
                ForEach(0..<activePlayers.count, id: \.self) { i in
                    Capsule()
                        .fill(i <= index ? Color.white : Color.white.opacity(0.18))
                        .frame(height: 4)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)

            GameRoundLayout { height in
                GamePromptCard(
                    text: player.name,
                    fill: player.avatar.cardColor,
                    minimumHeight: height,
                    textScale: 1.0
                ) {
                    GamePlayerAvatarHero(avatar: player.avatar, size: 136)
                } detail: {
                    Text(L10n.t("Tap to reveal", "点击查看身份", lang: lang))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(GamePlayPalette.cardSubInk)
                }
                .onTapGesture {
                    SoundHapticsManager.shared.tap()
                    phase = .revealRole(index: index)
                }
            } actions: {
                Button(L10n.t("Reveal", "查看身份", lang: lang)) {
                    SoundHapticsManager.shared.tap()
                    phase = .revealRole(index: index)
                }
                .buttonStyle(GameRoundButtonStyle())
            }
        }
    }

    // MARK: - 3. Reveal Role

    private func revealRoleView(player: Player, index: Int) -> some View {
        let isImposter = imposterIDs.contains(player.id)
        let isLastPlayer = index == activePlayers.count - 1
        let wordPair = localizedWordPair

        return GameRoundLayout { height in
            ImposterRoleCard(avatar: player.avatar, badge: "\(player.name) · \(index + 1)/\(activePlayers.count)",
                             isImposter: isImposter, word: wordPair.word,
                             category: !isImposter || showCategoryHint ? wordPair.category : nil,
                             lang: lang, height: height)
        } actions: {
            Button(
                isLastPlayer
                ? L10n.t("Start Discussion", "开始讨论", lang: lang)
                : L10n.t("Next · \(activePlayers[index + 1].name)", "传给 \(activePlayers[index + 1].name)", lang: lang)
            ) {
                SoundHapticsManager.shared.tap()
                if isLastPlayer {
                    timeRemaining = discussionSeconds
                    isTimerRunning = true
                    phase = .discuss
                } else {
                    phase = .passPhone(index: index + 1)
                }
            }
            .buttonStyle(GameRoundButtonStyle())
        }
        .id(index)
    }

    // MARK: - 4. Discussion

    private var discussView: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 8)

            VStack(spacing: 16) {
                Image(decorative: "imposter-detective-3d")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 112)
                    .accessibilityHidden(true)

                Text(L10n.t("Time to Discuss!", "开始讨论！", lang: lang))
                    .font(PCFont.display(28))
                    .foregroundStyle(.white)

                Text(L10n.t("Give a short clue without making the word too obvious.", "每人轮流用一句话描述词语，找出谁在装懂！", lang: lang))
                    .font(PCFont.body(14.5))
                    .foregroundStyle(Color.white.opacity(0.70))
                    .multilineTextAlignment(.center)

                if let starter = startingPlayer {
                    HStack(spacing: 8) {
                        PlayerAvatarView(avatar: starter.avatar, size: 32)
                        Text(L10n.t("\(starter.name) goes first!", "由 \(starter.name) 先发言！", lang: lang))
                            .font(PCFont.heading(15))
                            .foregroundStyle(goldStart)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(goldStart.opacity(0.14), in: Capsule())
                    .overlay { Capsule().strokeBorder(goldStart.opacity(0.40), lineWidth: 1) }
                }

                HStack(spacing: 10) {
                    Image(systemName: "clock.fill")
                    Text(formattedTime(timeRemaining))
                        .monospacedDigit()
                }
                .font(PCFont.display(36))
                .foregroundStyle(timeRemaining <= 15 ? Color(hex: "FF6B84") : .white)
                .padding(.horizontal, 26)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.08), in: Capsule())

                HStack(spacing: 12) {
                    Button(isTimerRunning ? L10n.t("Pause", "暂停", lang: lang) : L10n.t("Resume", "继续", lang: lang)) {
                        SoundHapticsManager.shared.tap()
                        isTimerRunning.toggle()
                    }
                    .font(PCFont.title(14))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color.white.opacity(0.10), in: Capsule())
                    .disabled(timeRemaining == 0)
                    .opacity(timeRemaining == 0 ? 0.4 : 1)

                    Button("+30s") {
                        SoundHapticsManager.shared.tap()
                        timeRemaining += 30
                    }
                    .font(PCFont.title(14))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color.white.opacity(0.10), in: Capsule())
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(panelFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(panelStroke, lineWidth: 1) }
            .padding(.horizontal, 20)

            Spacer(minLength: 8)

            primaryGoldButton(L10n.t("Vote Out the Imposter", "开始投票指认卧底", lang: lang)) {
                SoundHapticsManager.shared.tap()
                isTimerRunning = false
                selectedSuspectID = nil
                isRevote = false
                revoteCandidateIDs = nil
                isTieSelectionMode = false
                tiedSuspectIDs = []
                phase = .vote
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    // MARK: - 5. Vote (Dark 3D Reference Flow Panel 4)

    private var voteCandidates: [Player] {
        let alive = activePlayers.filter { !caughtImposterIDs.contains($0.id) }
        if isRevote, let allowed = revoteCandidateIDs {
            return alive.filter { allowed.contains($0.id) }
        }
        return alive
    }

    private var voteView: some View {
        let candidates = voteCandidates
        return VStack(spacing: 14) {
            Image(decorative: "imposter-detective-3d")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 100)
                .shadow(color: Color(hex: "FF783B").opacity(0.28), radius: 16, y: 4)
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text(isRevote
                         ? L10n.t("Tie", "平票", lang: lang)
                         : L10n.t("Who is the", "谁是", lang: lang))
                        .foregroundStyle(.white)
                    Text(isRevote
                         ? L10n.t("Revote", "重投", lang: lang)
                         : L10n.t("Imposter?", "卧底？", lang: lang))
                        .foregroundStyle(goldStart)
                }
                .font(PCFont.display(28))

                Text(voteInstructionText)
                    .font(PCFont.body(14))
                    .foregroundStyle(Color.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(candidates) { player in
                        let isSelected = isTieSelectionMode
                            ? tiedSuspectIDs.contains(player.id)
                            : selectedSuspectID == player.id
                        Button {
                            SoundHapticsManager.shared.tap()
                            if isTieSelectionMode {
                                if tiedSuspectIDs.contains(player.id) {
                                    tiedSuspectIDs.remove(player.id)
                                } else {
                                    tiedSuspectIDs.insert(player.id)
                                }
                            } else {
                                selectedSuspectID = player.id
                            }
                        } label: {
                            SuspectRow(name: player.name, avatar: player.avatar, isSelected: isSelected)
                        }
                        .buttonStyle(ImposterPressStyle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }

            VStack(spacing: 10) {
                if isTieSelectionMode {
                    primaryGoldButton(L10n.t("Confirm Tie · Revote", "确认平票，重投一次", lang: lang)) {
                        beginRevoteForTie()
                    }
                    .disabled(tiedSuspectIDs.count < 2)
                    .opacity(tiedSuspectIDs.count < 2 ? 0.45 : 1.0)

                    Button(L10n.t("Back to Single Suspect", "返回单选投票", lang: lang)) {
                        SoundHapticsManager.shared.tap()
                        isTieSelectionMode = false
                        tiedSuspectIDs = []
                    }
                    .font(PCFont.body(14.5))
                    .foregroundStyle(Color.white.opacity(0.68))
                    .frame(minHeight: 36)
                } else {
                    primaryGoldButton(L10n.t("Confirm Vote", "确认投票", lang: lang)) {
                        submitVote()
                    }
                    .disabled(selectedSuspectID == nil)
                    .opacity(selectedSuspectID == nil ? 0.45 : 1.0)

                    if isRevote {
                        Button(L10n.t("Still Tied · Imposters Escape", "再次平票（卧底获胜）", lang: lang)) {
                            resolveSecondTie()
                        }
                        .font(PCFont.heading(14.5))
                        .foregroundStyle(Color(hex: "FF788B"))
                        .frame(minHeight: 38)
                    } else if candidates.count >= 2 {
                        Button(L10n.t("Tie Vote? Pick Tied Players", "出现平票？选择并列最高票重投", lang: lang)) {
                            SoundHapticsManager.shared.tap()
                            selectedSuspectID = nil
                            tiedSuspectIDs = []
                            isTieSelectionMode = true
                        }
                        .font(PCFont.body(14.5))
                        .foregroundStyle(Color.white.opacity(0.72))
                        .frame(minHeight: 36)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
    }

    private var voteInstructionText: String {
        if isTieSelectionMode {
            return L10n.t("Select all players tied for the most votes, then revote once.", "勾选所有并列最高票的玩家，然后只在这几人中重投一次。", lang: lang)
        }
        if isRevote {
            return L10n.t("Revote only between the tied players. Another tie lets the Imposter escape.", "仅在平票候选人中重投一次；若再次平票，卧底逃脱获胜。", lang: lang)
        }
        return caughtImposterIDs.isEmpty
            ? L10n.t("The discussion is over. Cast your vote!", "讨论结束，选出最高票怀疑的玩家！", lang: lang)
            : L10n.t("One Imposter caught. Vote for the remaining one.", "已找出一名卧底，继续投出另一名。", lang: lang)
    }

    // MARK: - 6. Imposter Guess

    private func imposterGuessView(caught: Player) -> some View {
        let wordPair = localizedWordPair
        return VStack(spacing: 18) {
            Spacer()

            VStack(spacing: 14) {
                Image(decorative: "imposter-detective-3d")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 118)

                Text(L10n.t("\(caught.name) WAS the Imposter!", "\(caught.name) 确实是卧底！", lang: lang))
                    .font(PCFont.display(26))
                    .foregroundStyle(goldStart)
                    .multilineTextAlignment(.center)

                Text(L10n.t("Last chance to steal the win! Can \(caught.name) guess the secret word?", "最后翻盘机会！\(caught.name) 能猜出普通玩家的秘密词吗？", lang: lang))
                    .font(PCFont.body(14.5))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .multilineTextAlignment(.center)

                TextField(L10n.t("Type secret word...", "输入猜测的词语...", lang: lang), text: $guessText)
                    .font(PCFont.heading(20))
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.characters)
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                    .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(goldStart.opacity(0.45), lineWidth: 1.5) }
            }
            .padding(24)
            .background(panelFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(panelStroke, lineWidth: 1) }
            .padding(.horizontal, 20)

            Spacer()

            VStack(spacing: 10) {
                primaryGoldButton(L10n.t("Lock In Guess", "确认猜词", lang: lang)) {
                    if PartyRules.guessedWord(guessText, item: currentWord, displayed: wordPair.word) {
                        SoundHapticsManager.shared.roundResult(.imposter, feedback: .setback)
                        phase = .result(
                            civiliansWon: false,
                            reason: L10n.t(
                                "\(caught.name) guessed '\(wordPair.word)' and stole the win!",
                                "\(caught.name) 猜中了「\(wordPair.word)」，卧底成功翻盘！",
                                lang: lang
                            )
                        )
                    } else {
                        SoundHapticsManager.shared.roundResult(.imposter)
                        phase = .result(
                            civiliansWon: true,
                            reason: L10n.t(
                                "\(caught.name) missed the guess — Civilians win!",
                                "\(caught.name) 猜错了，普通玩家获胜！",
                                lang: lang
                            )
                        )
                    }
                }
                .disabled(PromptTranslator.answerKey(guessText).isEmpty)
                .opacity(PromptTranslator.answerKey(guessText).isEmpty ? 0.45 : 1.0)

                Button(L10n.t("Skip Guess (Civilians Win)", "放弃猜词（普通玩家胜）", lang: lang)) {
                    SoundHapticsManager.shared.roundResult(.imposter)
                    phase = .result(civiliansWon: true, reason: L10n.t("You caught the Imposter!", "你们成功抓出了卧底！", lang: lang))
                }
                .font(PCFont.body(14.5))
                .foregroundStyle(Color.white.opacity(0.65))
                .padding(.vertical, 6)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    // MARK: - 7. Result

    private func resultView(civiliansWon: Bool, reason: String) -> some View {
        let imposters = activePlayers.filter { imposterIDs.contains($0.id) }
        let wordPair = localizedWordPair

        return VStack(spacing: 20) {
            Spacer()

            ImposterResultCard(civiliansWon: civiliansWon, reason: reason, word: wordPair.word,
                               imposters: imposters.map(\.name), lang: lang)
            .padding(.horizontal, 20)

            Spacer()

            VStack(spacing: 10) {
                if currentRound < totalRounds {
                    primaryGoldButton(L10n.t("Next Round (\(currentRound + 1)/\(totalRounds))", "下一轮（\(currentRound + 1)/\(totalRounds)）", lang: lang)) {
                        currentRound += 1
                        startNewRound(resetRoundNumber: false)
                    }
                } else {
                    primaryGoldButton(L10n.t("Play Again", "再来一局", lang: lang)) {
                        startNewRound(resetRoundNumber: true)
                    }
                }

                Button(L10n.t("Close Game", "关闭游戏", lang: lang)) {
                    SoundHapticsManager.shared.tap()
                    dismiss()
                }
                .font(PCFont.heading(16))
                .foregroundStyle(.white.opacity(0.85))
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.white.opacity(0.08), in: Capsule())
                .overlay { Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1) }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    private func primaryGoldButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(PCFont.display(19))
                .foregroundStyle(goldInk)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(
                    LinearGradient(colors: [goldStart, goldEnd], startPoint: .top, endPoint: .bottom),
                    in: Capsule()
                )
                .overlay { Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1.2) }
                .shadow(color: goldStart.opacity(0.32), radius: 14, y: 5)
        }
        .buttonStyle(ImposterPressStyle())
    }

    // MARK: - Logic

    private func startNewRound(resetRoundNumber: Bool) {
        guard activePlayers.count >= GameType.imposter.minPlayers, store.isPackPlayable(id: selectedPackId) else { return }
        let pool = QuestionBank.imposterWords.filter { $0.packId == selectedPackId }
        guard let chosen = store.drawUnseen(pool, count: 1).first else { return }
        SoundHapticsManager.shared.tap()
        if resetRoundNumber { currentRound = 1 }
        currentWord = chosen
        store.markSeen(chosen.id)
        caughtImposterIDs = []

        let safeImposterCount = min(imposterCount, maxImposters)
        let shuffled = activePlayers.shuffled()
        imposterIDs = Set(shuffled.prefix(safeImposterCount).map(\.id))
        startingPlayer = activePlayers.randomElement()
        guessText = ""
        selectedSuspectID = nil
        isRevote = false
        revoteCandidateIDs = nil
        isTieSelectionMode = false
        tiedSuspectIDs = []
        phase = .passPhone(index: 0)
    }

    private func beginRevoteForTie() {
        guard tiedSuspectIDs.count >= 2 else { return }
        SoundHapticsManager.shared.tap()
        revoteCandidateIDs = tiedSuspectIDs
        isRevote = true
        isTieSelectionMode = false
        tiedSuspectIDs = []
        selectedSuspectID = nil
    }

    private func resolveSecondTie() {
        SoundHapticsManager.shared.roundResult(.imposter, feedback: .setback)
        phase = .result(
            civiliansWon: false,
            reason: L10n.t(
                "Tied again! Nobody was voted out — the Imposter escaped.",
                "再次平票无人出局，卧底成功逃脱！",
                lang: lang
            )
        )
    }

    private func submitVote() {
        guard let suspectID = selectedSuspectID,
              let suspect = voteCandidates.first(where: { $0.id == suspectID }) else { return }

        if imposterIDs.contains(suspect.id) {
            guard caughtImposterIDs.insert(suspect.id).inserted else { return }
            SoundHapticsManager.shared.roundResult(.imposter)
            if caughtImposterIDs != imposterIDs {
                selectedSuspectID = nil
                isRevote = false
                revoteCandidateIDs = nil
                isTieSelectionMode = false
                tiedSuspectIDs = []
                return
            }
            if allowImposterGuess {
                phase = .imposterGuess(caughtPlayer: suspect)
            } else {
                phase = .result(
                    civiliansWon: true,
                    reason: L10n.t("You voted out every Imposter!", "你们找出了所有卧底！", lang: lang)
                )
            }
        } else {
            SoundHapticsManager.shared.roundResult(.imposter, feedback: .setback)
            phase = .result(
                civiliansWon: false,
                reason: L10n.t("\(suspect.name) was innocent! The Imposter fooled everyone.", "\(suspect.name) 是无辜的！卧底骗过了全场。", lang: lang)
            )
        }
    }

    private func formattedTime(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }


}

private struct ImposterPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.72), value: configuration.isPressed)
    }
}


struct ImposterRoleCard: View {
    let avatar: PlayerAvatar
    let badge: String
    let isImposter: Bool
    let word: String
    let category: String?
    let lang: AppLanguage
    let height: CGFloat

    var body: some View {
        GamePromptCard(
            text: isImposter ? L10n.t("Imposter", "你是卧底", lang: lang) : word,
            fill: isImposter ? GamePlayPalette.cleanPink : avatar.cardColor,
            minimumHeight: height,
            textScale: isImposter ? 0.96 : 1.12
        ) {
            Image(systemName: isImposter ? "theatermasks.fill" : "text.bubble.fill")
                .font(.system(size: 68, weight: .bold))
                .foregroundStyle(GamePlayPalette.cardInk)
                .frame(width: 120, height: 120)
                .accessibilityHidden(true)
            GameRoundBadge(text: badge)
        } detail: {
            if let category {
                Text(category)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(GamePlayPalette.cardInk)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(GamePlayPalette.cardTileFill, in: Capsule())
            }
        }
    }
}

/// The same reveal in pass-the-phone and personal rooms.
struct ImposterResultCard: View {
    let civiliansWon: Bool
    let reason: String
    let word: String
    let imposters: [String]
    let lang: AppLanguage
    private let goldStart = Color(hex: "FFD35E")
    private let panelFill = GamePlayPalette.darkSurface
    private let panelStroke = GamePlayPalette.darkBorder

    var body: some View {
        VStack(spacing: 16) {
            if civiliansWon {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(goldStart)
                    .shadow(color: goldStart.opacity(0.45), radius: 14, y: 4)
            } else {
                Image(decorative: "imposter-detective-3d")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 120)
            }
            Text(civiliansWon
                 ? L10n.t("Civilians Win!", "普通玩家获胜！", lang: lang)
                 : L10n.t("Imposter Wins!", "卧底获胜！", lang: lang))
                .font(PCFont.display(32))
                .foregroundStyle(civiliansWon ? goldStart : Color(hex: "FF788B"))
            Text(reason)
                .font(PCFont.body(15.5))
                .foregroundStyle(Color.white.opacity(0.80))
                .multilineTextAlignment(.center)
            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 1)
            VStack(spacing: 8) {
                Text(L10n.t("Secret Word: \(word)", "本轮秘密词：\(word)", lang: lang))
                    .font(PCFont.heading(20))
                    .foregroundStyle(.white)
                Text(L10n.t("Imposter\(imposters.count > 1 ? "s" : ""): \(imposters.joined(separator: ", "))",
                            "卧底：\(imposters.joined(separator: "、"))", lang: lang))
                    .font(PCFont.body(14.5))
                    .foregroundStyle(Color.white.opacity(0.68))
            }
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(panelFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(panelStroke, lineWidth: 1) }
        .multilineTextAlignment(.center)
    }
}

struct SuspectRow: View {
    let name: String
    let avatar: PlayerAvatar
    let isSelected: Bool
    private let goldStart = Color(hex: "FFD35E")
    private let panelFill = GamePlayPalette.darkSurface
    private let panelStroke = GamePlayPalette.darkBorder

    var body: some View {
        HStack(spacing: 14) {
            PlayerAvatarView(avatar: avatar, size: 42)
            Text(name)
                .font(PCFont.heading(18))
                .foregroundStyle(.white)
            Spacer()
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(isSelected ? goldStart : Color.white.opacity(0.32))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            isSelected ? goldStart.opacity(0.14) : panelFill,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isSelected ? goldStart : panelStroke, lineWidth: isSelected ? 2 : 1)
        }
    }
}
