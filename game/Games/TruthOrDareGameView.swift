import SwiftUI

struct TruthOrDareGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    enum TurnOrder: String, CaseIterable {
        case sequential = "In Order"
        case random     = "Random"

        func localizedTitle(_ lang: AppLanguage) -> String {
            switch self {
            case .sequential: return L10n.t("In Order", "顺序轮流", lang: lang)
            case .random:     return L10n.t("Random", "随机抽取", lang: lang)
            }
        }
    }

    enum Phase {
        case setup
        case choose
        case prompt(TruthOrDareItem)
    }

    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var turnOrder: TurnOrder = .sequential
    @State private var currentPlayerIndex: Int = 0
    @State private var remainingRandomTurns: [Int] = []
    @State private var completedCount: Int = 0
    @State private var showRules: Bool = false
    @State private var showPlayersSheet: Bool = false

    private var lang: AppLanguage { store.settings.language }

    private var currentPlayer: Player {
        let list = store.players
        guard !list.isEmpty else {
            return Player(name: "Player 1", colorTheme: .pink, avatar: .demon)
        }
        return list[currentPlayerIndex % list.count]
    }

    init(selectedPackId: String) {
        _selectedPackId = State(initialValue: selectedPackId)
    }

    private var isSetup: Bool {
        if case .setup = phase { return true }
        return false
    }

    private var immersive: Bool {
        if case .prompt = phase { return true }
        return false
    }

    var body: some View {
        ZStack {
            if isSetup {
                GameSetupPalette.canvas.ignoresSafeArea()
            } else {
                GamePlayPalette.canvas.ignoresSafeArea()
            }

            VStack(spacing: 14) {
                if !isSetup {
                    GameTopBar(
                        title: GameType.truthOrDare.localizedTitle(lang),
                        subtitle: topSubtitle,
                        onBack: {
                            phase = .setup
                        },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:
                    setupView
                case .choose:
                    chooseView
                case .prompt(let item):
                    promptView(item)
                }
            }
        }
        .statusBarHidden(immersive)
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .truthOrDare).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet().environmentObject(store)
        }
    }

    private var topSubtitle: String? {
        switch phase {
        case .setup: return GameType.truthOrDare.localizedTagline(lang)
        default:     return L10n.t("\(completedCount) completed", "已完成 \(completedCount) 轮", lang: lang)
        }
    }

    private var setupView: some View {
        GameSetupView(
            game: .truthOrDare,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            GameSetupOptions {
                GamePlayerSetupRow(minimum: GameType.truthOrDare.minPlayers) { showPlayersSheet = true }
                GameSetupDivider()
                SetupOptionRow(icon: "shuffle", label: L10n.t("Turn Order", "出场顺序", lang: lang)) {
                    Picker(L10n.t("Turn Order", "出场顺序", lang: lang), selection: $turnOrder) {
                        ForEach(TurnOrder.allCases, id: \.self) { order in
                            Text(order.localizedTitle(lang)).tag(order)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 175)
                }
            }

            PackPickerSection(packs: QuestionBank.packs(for: .truthOrDare), selectedPackId: $selectedPackId)
        } action: {
            Button {
                SoundHapticsManager.shared.tap()
                remainingRandomTurns = turnOrder == .random ? store.players.indices.shuffled() : []
                currentPlayerIndex = remainingRandomTurns.popLast() ?? 0
                completedCount = 0
                phase = .choose
            } label: {
                HStack {
                    Text(L10n.t("Start Game", "开始游戏", lang: lang))
                    Image(systemName: "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(store.players.count < GameType.truthOrDare.minPlayers || !store.isPackPlayable(id: selectedPackId))
        }
    }

    private var chooseView: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 14) {
                GamePlayerAvatarHero(avatar: currentPlayer.avatar, size: 120)

                Text(currentPlayer.name)
                    .font(PCFont.display(34))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }

            TruthOrDareChoices(lang: lang, onPick: pickPrompt)
            .padding(.horizontal, 18)

            Spacer()
        }
    }

    private func promptView(_ item: TruthOrDareItem) -> some View {
        GameRoundLayout { height in
            TruthOrDareCard(name: currentPlayer.name, avatar: currentPlayer.avatar,
                            prompt: PromptTranslator.truthOrDare(item, lang: lang),
                            isTruth: item.isTruth, lang: lang, height: height)
        } actions: {
            HStack(spacing: 10) {
                Button(L10n.t("Skip", "跳过", lang: lang)) {
                    SoundHapticsManager.shared.tap()
                    advancePlayer()
                }
                .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                Button(L10n.t("Next", "下一位", lang: lang)) {
                    SoundHapticsManager.shared.roundResult(.truthOrDare)
                    completedCount += 1
                    advancePlayer()
                }
                .buttonStyle(GameRoundButtonStyle())
            }
        }
        .id(item.id)
    }

    private func pickPrompt(isTruth: Bool) {
        SoundHapticsManager.shared.tap()
        if let chosen = store.drawTruthOrDare(packID: selectedPackId, isTruth: isTruth) {
            phase = .prompt(chosen)
        }
    }

    private func advancePlayer() {
        let count = max(store.players.count, 1)
        if turnOrder == .random && count > 1 {
            if remainingRandomTurns.isEmpty {
                remainingRandomTurns = store.players.indices.shuffled()
                if remainingRandomTurns.last == currentPlayerIndex {
                    remainingRandomTurns.swapAt(0, remainingRandomTurns.count - 1)
                }
            }
            currentPlayerIndex = remainingRandomTurns.removeLast()
        } else {
            currentPlayerIndex = (currentPlayerIndex + 1) % count
        }
        phase = .choose
    }
}


struct TruthOrDareChoices: View {
    let lang: AppLanguage
    let onPick: (Bool) -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button {
                onPick(true)
            } label: {
                VStack(spacing: 14) {
                    Image(systemName: "bubble.left.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(GamePlayPalette.cardInk)
                    Text(L10n.t("Truth", "真心话", lang: lang))
                        .font(PCFont.display(26))
                        .foregroundStyle(GamePlayPalette.cardInk)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 190)
                .background(GamePlayPalette.cleanLavender, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            }
            .buttonStyle(PCPressButtonStyle())

            Button {
                onPick(false)
            } label: {
                VStack(spacing: 14) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(Color(hex: "E85426"))
                    Text(L10n.t("Dare", "大冒险", lang: lang))
                        .font(PCFont.display(26))
                        .foregroundStyle(GamePlayPalette.cardInk)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 190)
                .background(GamePlayPalette.cleanYellow, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            }
            .buttonStyle(PCPressButtonStyle())
        }
    }
}

struct TruthOrDareCard: View {
    let name: String
    let avatar: PlayerAvatar
    let prompt: String
    let isTruth: Bool
    let lang: AppLanguage
    let height: CGFloat

    var body: some View {
        GamePromptCard(text: prompt, fill: avatar.cardColor, minimumHeight: height) {
            GamePlayerAvatarHero(avatar: avatar, size: 108)
            GameRoundBadge(text: "\(name) · " + (isTruth
                ? L10n.t("Truth", "真心话", lang: lang)
                : L10n.t("Dare", "大冒险", lang: lang)))
        } detail: {
            EmptyView()
        }
    }
}
