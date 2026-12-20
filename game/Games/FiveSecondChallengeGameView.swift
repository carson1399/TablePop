import SwiftUI
import Combine

struct FiveSecondChallengeGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Phase {
        case setup
        case ready
        case running
        case judge
        case summary
    }

    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var timerSeconds: Int = 5
    @State private var roundsPerPlayer: Int = 2

    @State private var prompts: [TextPromptItem] = []
    @State private var currentPromptIndex: Int = 0
    @State private var currentPlayerIndex: Int = 0
    @State private var timeRemaining: Int = 5
    @State private var deadline: TimeInterval = 0
    @State private var pausedAt: TimeInterval?
    @State private var finishedEarly = false
    @State private var scores: [UUID: Int] = [:]
    @State private var showRules: Bool = false
    @State private var showPlayersSheet: Bool = false

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    private var lang: AppLanguage { store.settings.language }

    private var currentPlayer: Player {
        let list = store.players
        guard !list.isEmpty else { return Player(name: "Player 1", colorTheme: .purple, avatar: .king) }
        return list[currentPlayerIndex % list.count]
    }

    init(selectedPackId: String) {
        _selectedPackId = State(initialValue: selectedPackId)
    }

    private var immersive: Bool { phase == .ready || phase == .running || phase == .judge }
    private var timerSuspended: Bool { scenePhase != .active || showRules }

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
                        title: GameType.fiveSecondChallenge.localizedTitle(lang),
                        subtitle: topSubtitle,
                        onBack: {
                            phase = .setup
                        },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:   setupView
                case .ready, .running, .judge: playView
                case .summary: summaryView
                }
            }
        }
        .statusBarHidden(immersive)
        .onReceive(ticker) { _ in
            guard phase == .running, !timerSuspended, pausedAt == nil else { return }
            let remaining = max(0, Int(ceil(deadline - ProcessInfo.processInfo.systemUptime)))
            guard remaining != timeRemaining else { return }
            timeRemaining = remaining
            if remaining > 0 {
                SoundHapticsManager.shared.urgentTick()
            } else {
                SoundHapticsManager.shared.timeUp(for: .fiveSecondChallenge)
                phase = .judge
            }
        }
        .onChange(of: timerSuspended, perform: pauseClock)
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .fiveSecondChallenge).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet().environmentObject(store)
        }
    }

    private var topSubtitle: String? {
        switch phase {
        case .setup:   return GameType.fiveSecondChallenge.localizedTagline(lang)
        case .summary: return L10n.t("Final Scores", "最终排行榜", lang: lang)
        default:       return L10n.t("Card \(currentPromptIndex + 1) of \(prompts.count)", "第 \(currentPromptIndex + 1) / \(prompts.count) 题", lang: lang)
        }
    }

    private var setupView: some View {
        GameSetupView(
            game: .fiveSecondChallenge,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            GameSetupOptions {
                GamePlayerSetupRow(minimum: GameType.fiveSecondChallenge.minPlayers) { showPlayersSheet = true }
                GameSetupDivider()
                SetupOptionRow(icon: "stopwatch.fill", label: L10n.t("Timer", "倒计时", lang: lang)) {
                    Picker(L10n.t("Timer", "倒计时", lang: lang), selection: $timerSeconds) {
                        Text(L10n.t("5 sec", "5 秒", lang: lang)).tag(5)
                        Text(L10n.t("7 sec", "7 秒", lang: lang)).tag(7)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                }
                GameSetupDivider()
                SetupOptionRow(icon: "repeat", label: L10n.t("Rounds / Player", "每人轮数", lang: lang)) {
                    PCStepperControl(value: $roundsPerPlayer, range: 1...4, label: L10n.t("Rounds per Player", "每人轮数", lang: lang))
                }
            }

            PackPickerSection(packs: QuestionBank.packs(for: .fiveSecondChallenge), selectedPackId: $selectedPackId)
            if QuestionBank.cardCount(in: selectedPackId) < store.players.count * roundsPerPlayer {
                Text(L10n.t("Cards repeat after the pack runs out.", "题包用完后会重新洗牌，每人仍有相同回合数。", lang: lang))
                    .font(PCFont.caption(13))
                    .foregroundStyle(GameSetupPalette.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } action: {
            Button {
                startGame()
            } label: {
                HStack {
                    Text(L10n.t("Start Game", "开始游戏", lang: lang))
                    Image(systemName: "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(store.players.count < GameType.fiveSecondChallenge.minPlayers || !store.isPackPlayable(id: selectedPackId))
        }
    }

    private var playView: some View {
        let prompt = prompts[currentPromptIndex]

        return GameRoundLayout { height in
            GamePromptCard(text: PromptTranslator.textPrompt(prompt, lang: lang),
                           fill: currentPlayer.avatar.cardColor, minimumHeight: height) {
                GamePlayerPill(player: currentPlayer)
                if phase == .judge {
                    Text(finishedEarly ? L10n.t("Done!", "提前完成", lang: lang) : L10n.t("Time’s up!", "时间到！", lang: lang))
                        .font(.system(.title2, design: .rounded).weight(.heavy))
                        .foregroundStyle(finishedEarly ? GamePlayPalette.successInk : GamePlayPalette.dangerInk)
                } else {
                    countdownDial
                }
            } detail: {
                if phase == .judge {
                    Text(L10n.t("Got 3?", "说出 3 个了吗？", lang: lang))
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(GamePlayPalette.cardSubInk)
                }
            }
        } actions: {
            if phase == .ready {
                Button(L10n.t("Start \(timerSeconds)s", "开始 \(timerSeconds) 秒", lang: lang)) {
                    SoundHapticsManager.shared.urgentTick()
                    timeRemaining = timerSeconds
                    finishedEarly = false
                    pausedAt = nil
                    deadline = ProcessInfo.processInfo.systemUptime + Double(timerSeconds)
                    phase = .running
                }
                .buttonStyle(GameRoundButtonStyle())
            } else if phase == .running {
                Button(L10n.t("Got 3!", "说完了！", lang: lang)) {
                    guard !timerSuspended, pausedAt == nil else { return }
                    guard ProcessInfo.processInfo.systemUptime < deadline else {
                        timeRemaining = 0
                        SoundHapticsManager.shared.timeUp(for: .fiveSecondChallenge)
                        phase = .judge
                        return
                    }
                    SoundHapticsManager.shared.tap()
                    finishedEarly = true
                    phase = .judge
                }
                .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.cleanMint))
            } else if phase == .judge {
                HStack(spacing: 10) {
                    Button {
                        SoundHapticsManager.shared.roundResult(.fiveSecondChallenge, feedback: .miss)
                        nextTurn()
                    } label: {
                        Label(L10n.t("Fail", "失败", lang: lang), systemImage: "xmark")
                    }
                    .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                    Button {
                        scores[currentPlayer.id, default: 0] += 1
                        SoundHapticsManager.shared.roundResult(.fiveSecondChallenge)
                        nextTurn()
                    } label: {
                        Label(L10n.t("Success", "通过", lang: lang), systemImage: "checkmark")
                    }
                    .buttonStyle(GameRoundButtonStyle(fill: .white))
                }
            }
        }
        .id(prompt.id)
    }

    private var countdownDial: some View {
        let progress = Double(timeRemaining) / Double(max(timerSeconds, 1))
        return ZStack {
            Circle().stroke(GamePlayPalette.cardInk.opacity(0.14), lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(timeRemaining <= 2 && phase == .running ? GamePlayPalette.dangerInk : GamePlayPalette.cardInk,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .linear(duration: 0.25), value: timeRemaining)
            Text("\(timeRemaining)")
                .font(PCFont.display(34))
                .foregroundStyle(GamePlayPalette.cardInk)
                .monospacedDigit()
        }
        .frame(width: 74, height: 74)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("\(timeRemaining) seconds", "\(timeRemaining) 秒", lang: lang))
    }

    private var summaryView: some View {
        let ranked = store.players.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }
        let highestScore = ranked.first.map { scores[$0.id, default: 0] } ?? 0
        let leaders = highestScore > 0 ? ranked.filter { scores[$0.id, default: 0] == highestScore } : []

        return ScrollView {
            VStack(spacing: 14) {
                if leaders.count == 1, let winner = leaders.first {
                    GamePlayerAvatarHero(avatar: winner.avatar, size: 100)
                } else if leaders.count > 1 {
                    HStack(spacing: -14) {
                        ForEach(Array(leaders.prefix(4))) { leader in
                            GamePlayerAvatarHero(avatar: leader.avatar, size: 78)
                        }
                    }
                } else {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(PCColor.brightYellow)
                        .accessibilityHidden(true)
                }

                Text(leaders.count > 1
                     ? L10n.t("A Tie!", "并列第一！", lang: lang)
                     : L10n.t("Final Scores", "最终比分", lang: lang))
                    .font(PCFont.display(28))
                    .foregroundStyle(.white)

                if !leaders.isEmpty {
                    Text(leaders.map(\.name).joined(separator: lang.usesChineseArtwork ? "、" : ", "))
                        .font(PCFont.display(22))
                        .foregroundStyle(PCColor.brightYellow)
                        .multilineTextAlignment(.center)
                }

                ForEach(ranked) { player in
                    HStack(spacing: 12) {
                        PlayerAvatarView(avatar: player.avatar, size: 36)
                            .accessibilityHidden(true)
                        Text(player.name)
                            .font(PCFont.heading(16))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(L10n.t("\(scores[player.id] ?? 0) pts", "\(scores[player.id] ?? 0) 分", lang: lang))
                            .font(PCFont.heading(16))
                            .foregroundStyle(PCColor.brightYellow)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .frame(minHeight: 52)
                    .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(20)
        }
        .gameActionFooter {
            VStack(spacing: 6) {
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
        guard store.isPackPlayable(id: selectedPackId) else { return }
        SoundHapticsManager.shared.tap()
        let totalCards = store.players.count * roundsPerPlayer
        let pool = QuestionBank.fiveSecondPrompts.filter { $0.packId == selectedPackId }
        prompts = store.drawUnseen(pool, count: totalCards, allowRepeats: true)
        guard let first = prompts.first else { return }
        store.markSeen(first.id)
        currentPromptIndex = 0
        currentPlayerIndex = 0
        timeRemaining = timerSeconds
        scores = [:]
        phase = .ready
    }

    private func nextTurn() {
        if currentPromptIndex + 1 < prompts.count {
            currentPromptIndex += 1
            store.markSeen(prompts[currentPromptIndex].id)
            currentPlayerIndex = (currentPlayerIndex + 1) % max(store.players.count, 1)
            timeRemaining = timerSeconds
            phase = .ready
        } else {
            phase = .summary
        }
    }

    private func pauseClock(_ suspended: Bool) {
        guard phase == .running else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if suspended {
            pausedAt = now
        } else if let pausedAt {
            deadline += now - pausedAt
            self.pausedAt = nil
        }
    }
}
