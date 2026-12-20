import SwiftUI

struct MostLikelyToGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    enum PlayMode: String, CaseIterable {
        case quickPoint = "Quick Point"
        case voteScore  = "Vote & Score"

        func localizedTitle(_ lang: AppLanguage) -> String {
            switch self {
            case .quickPoint: return L10n.t("Quick Point", "快速指向", lang: lang)
            case .voteScore:  return L10n.t("Vote & Score", "投票计分", lang: lang)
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
    @State private var totalRounds: Int = 8
    @State private var mode: PlayMode = .voteScore
    @State private var prompts: [TextPromptItem] = []
    @State private var currentIndex: Int = 0
    @State private var roundVotes: [UUID] = []
    @State private var scores: [UUID: Int] = [:]
    @State private var showRules: Bool = false
    @State private var showPlayersSheet: Bool = false
    @State private var deviceMode: GameDeviceMode = .singlePhone
    @State private var lanLaunchIntent: LANRoomLaunchIntent? = nil

    private var lang: AppLanguage { store.settings.language }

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
                        title: GameType.mostLikelyTo.localizedTitle(lang),
                        subtitle: phase == .playing
                            ? L10n.t("Question \(currentIndex + 1) of \(prompts.count)", "第 \(currentIndex + 1) / \(prompts.count) 题", lang: lang)
                            : GameType.mostLikelyTo.localizedTagline(lang),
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
                initialGame: .mostLikelyTo,
                initialPackID: selectedPackId,
                launchIntent: lanLaunchIntent ?? .directHostUniversal
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .mostLikelyTo, showParallelLANRules: deviceMode == .multiPhoneLAN).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet().environmentObject(store)
        }
    }

    private var setupView: some View {
        GameSetupView(
            game: .mostLikelyTo,
            deviceMode: deviceMode,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            PlayModeSwitchBar(mode: $deviceMode, game: .mostLikelyTo)

            if deviceMode == .singlePhone {
                GameSetupOptions {
                    GamePlayerSetupRow(minimum: GameType.mostLikelyTo.minPlayers) { showPlayersSheet = true }
                    GameSetupDivider()
                    SetupOptionRow(icon: "list.number", label: L10n.t("Questions", "题目数量", lang: lang)) {
                        PCStepperControl(value: $totalRounds, range: 1...max(1, QuestionBank.cardCount(in: selectedPackId)), label: L10n.t("Questions", "题目数量", lang: lang))
                    }
                    GameSetupDivider()
                    SetupOptionRow(icon: "hand.point.up.left.fill", label: L10n.t("Mode", "玩法模式", lang: lang)) {
                        Picker(L10n.t("Mode", "玩法模式", lang: lang), selection: $mode) {
                            ForEach(PlayMode.allCases, id: \.self) { m in
                                Text(m.localizedTitle(lang)).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 190)
                    }
                }
            } else {
                LANInlineSetupStrip { lanLaunchIntent = .finder }
            }

            PackPickerSection(packs: QuestionBank.packs(for: .mostLikelyTo), selectedPackId: $selectedPackId)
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
            .disabled((deviceMode == .singlePhone && store.players.count < GameType.mostLikelyTo.minPlayers) || !store.isPackPlayable(id: selectedPackId))
        }
    }

    private var playingView: some View {
        let prompt = prompts[currentIndex]

        return GameRoundLayout { height in
            VStack(spacing: 12) {
                GamePromptCard(text: PromptTranslator.textPrompt(prompt, lang: lang),
                               fill: GamePlayPalette.cleanWhite, minimumHeight: mode == .quickPoint ? height : min(height, 210)) {
                    EmptyView()
                } detail: {
                    if mode == .quickPoint {
                        GameRoundBadge(text: L10n.t("3, 2, 1 — Point!", "3、2、1 指人！", lang: lang))
                    }
                }

                if mode == .voteScore {
                    ForEach(store.players) { player in
                        let votes = roundVotes.filter { $0 == player.id }.count
                        Button {
                            guard roundVotes.count < store.players.count else { return }
                            SoundHapticsManager.shared.tap()
                            roundVotes.append(player.id)
                        } label: {
                            HStack(spacing: 12) {
                                PlayerAvatarView(avatar: player.avatar, size: 36)
                                Text(player.name)
                                    .font(.system(.headline, design: .rounded).weight(.bold))
                                Spacer()
                                Text(L10n.t("\(votes)", "\(votes) 票", lang: lang))
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                            }
                            .foregroundStyle(votes > 0 ? GamePlayPalette.cardInk : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .frame(minHeight: 52)
                            .background(votes > 0 ? player.avatar.cardColor : GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PCPressButtonStyle())
                        .accessibilityLabel(player.name)
                        .accessibilityValue(L10n.t("\(votes) \(votes == 1 ? "vote" : "votes") this question", "本题 \(votes) 票", lang: lang))
                        .accessibilityHint(L10n.t("Adds one vote", "给这位玩家加一票", lang: lang))
                    }
                }
            }
        } actions: {
            if mode == .voteScore {
                let allVotesIn = roundVotes.count >= store.players.count
                VStack(spacing: 8) {
                    Text(L10n.t("\(roundVotes.count) / \(store.players.count) voted", "已投 \(roundVotes.count) / \(store.players.count) 票", lang: lang))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.68))
                    HStack(spacing: 10) {
                        Button(L10n.t("Undo", "撤销", lang: lang)) { _ = roundVotes.popLast() }
                            .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))
                            .disabled(roundVotes.isEmpty)
                        Button(L10n.t("Done", "确认", lang: lang)) {
                            for (id, count) in PartyRules.tally(roundVotes) { scores[id, default: 0] += count }
                            advanceQuestion()
                        }
                        .buttonStyle(GameRoundButtonStyle())
                        .disabled(!allVotesIn)
                    }
                    if !roundVotes.isEmpty && !allVotesIn {
                        Button(L10n.t("Finish Early (Rest Abstain)", "提前结算（其余弃权）", lang: lang)) {
                            for (id, count) in PartyRules.tally(roundVotes) { scores[id, default: 0] += count }
                            advanceQuestion()
                        }
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white.opacity(0.68))
                        .frame(minHeight: 34)
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Button(currentIndex + 1 < prompts.count
                       ? L10n.t("Next", "下一题", lang: lang)
                       : L10n.t("Finish", "结束", lang: lang)) {
                    advanceQuestion()
                }
                .buttonStyle(GameRoundButtonStyle())
            }
        }
        .id(prompt.id)
    }

    private var summaryView: some View {
        let ranked = store.players.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }

        let highestScore = ranked.first.map { scores[$0.id, default: 0] } ?? 0
        let winners = highestScore > 0 ? ranked.filter { scores[$0.id, default: 0] == highestScore } : []
        let isTie = winners.count > 1

        return ScrollView {
            VStack(spacing: 14) {
                if mode == .voteScore && winners.count == 1, let topPlayer = winners.first {
                    GamePlayerAvatarHero(avatar: topPlayer.avatar, size: 100)
                } else if mode == .voteScore && winners.count > 1 {
                    HStack(spacing: -14) {
                        ForEach(Array(winners.prefix(4))) { player in
                            GamePlayerAvatarHero(avatar: player.avatar, size: 78)
                        }
                    }
                } else {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(PCColor.brightYellow)
                        .accessibilityHidden(true)
                }

                Text(mode == .voteScore
                     ? (winners.isEmpty
                        ? L10n.t("No Votes Cast", "无人投票", lang: lang)
                        : (isTie ? L10n.t("A Tie!", "并列第一！", lang: lang) : L10n.t("Most Votes", "最高票", lang: lang)))
                     : L10n.t("All Done!", "本轮结束", lang: lang))
                    .font(PCFont.display(28))
                    .foregroundStyle(.white)

                if mode == .voteScore {
                    if !winners.isEmpty {
                        Text(winners.map(\.name).joined(separator: lang.usesChineseArtwork ? "、" : ", "))
                            .font(PCFont.display(24))
                            .foregroundStyle(PCColor.brightYellow)
                            .multilineTextAlignment(.center)
                    }

                    ForEach(ranked) { player in
                        HStack(spacing: 12) {
                            PlayerAvatarView(avatar: player.avatar, size: 36)
                            Text(player.name)
                                .font(PCFont.heading(16))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(L10n.t("\(scores[player.id] ?? 0) votes", "\(scores[player.id] ?? 0) 票", lang: lang))
                                .font(PCFont.heading(15))
                                .foregroundStyle(PCColor.brightYellow)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minHeight: 52)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                } else {
                    Text(L10n.t("\(prompts.count) prompts finished", "共完成 \(prompts.count) 题", lang: lang))
                        .font(PCFont.body(16))
                        .foregroundStyle(.white.opacity(0.68))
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
        guard store.players.count >= GameType.mostLikelyTo.minPlayers, store.isPackPlayable(id: selectedPackId) else { return }
        SoundHapticsManager.shared.tap()
        let pool = QuestionBank.mostLikelyToPrompts.filter { $0.packId == selectedPackId }
        prompts = store.drawUnseen(pool, count: totalRounds)
        guard let first = prompts.first else { return }
        store.markSeen(first.id)
        currentIndex = 0
        roundVotes = []
        scores = [:]
        phase = .playing
    }

    private func advanceQuestion() {
        SoundHapticsManager.shared.roundResult(.mostLikelyTo)
        roundVotes = []
        if currentIndex + 1 < prompts.count {
            currentIndex += 1
            store.markSeen(prompts[currentIndex].id)
        } else {
            phase = .summary
        }
    }
}
