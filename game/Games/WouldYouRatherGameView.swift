import SwiftUI

struct WouldYouRatherGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSize

    enum Phase {
        case setup
        case playing
        case summary
    }

    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var totalRounds: Int = 10
    @State private var recordRoomVotes: Bool = true

    @State private var prompts: [WouldYouRatherItem] = []
    @State private var currentIndex: Int = 0
    @State private var votes: [String] = []
    @State private var showRules: Bool = false
    @State private var showPlayers = false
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
                        title: GameType.wouldYouRather.localizedTitle(lang),
                        subtitle: phase == .playing
                            ? L10n.t("Card \(currentIndex + 1) of \(prompts.count)", "第 \(currentIndex + 1) / \(prompts.count) 题", lang: lang)
                            : GameType.wouldYouRather.localizedTagline(lang),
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
                initialGame: .wouldYouRather,
                initialPackID: selectedPackId,
                launchIntent: lanLaunchIntent ?? .directHostUniversal
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .wouldYouRather, showParallelLANRules: deviceMode == .multiPhoneLAN).environmentObject(store)
        }
        .sheet(isPresented: $showPlayers) { QuickPlayersSheet() }
    }

    private var setupView: some View {
        GameSetupView(
            game: .wouldYouRather,
            deviceMode: deviceMode,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            PlayModeSwitchBar(mode: $deviceMode, game: .wouldYouRather)

            if deviceMode == .singlePhone {
                GameSetupOptions {
                    SetupOptionRow(icon: "list.number", label: L10n.t("Cards", "题目数量", lang: lang)) {
                        PCStepperControl(value: $totalRounds, range: 1...max(1, QuestionBank.cardCount(in: selectedPackId)), label: L10n.t("Cards", "题目数量", lang: lang))
                    }
                    GameSetupDivider()
                    SetupOptionRow(icon: "hand.thumbsup.fill", label: L10n.t("Record Room Votes", "记录现场票数", lang: lang)) {
                        Toggle(L10n.t("Record Votes", "记录票数", lang: lang), isOn: $recordRoomVotes)
                            .labelsHidden()
                            .tint(GameSetupPalette.toggle)
                    }
                    if recordRoomVotes {
                        GameSetupDivider()
                        GamePlayerSetupRow(minimum: GameType.wouldYouRather.minPlayers) { showPlayers = true }
                    }
                }
            } else {
                LANInlineSetupStrip { lanLaunchIntent = .finder }
            }

            PackPickerSection(packs: QuestionBank.packs(for: .wouldYouRather), selectedPackId: $selectedPackId)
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
            .disabled(!store.isPackPlayable(id: selectedPackId))
        }
    }

    private var playingView: some View {
        let item = prompts[currentIndex]
        let pair = PromptTranslator.wouldYouRather(item, lang: lang)

        return GameRoundLayout { height in
            let horizontal = verticalSize == .compact
            let stack = horizontal ? AnyLayout(HStackLayout(alignment: .top, spacing: 10)) : AnyLayout(VStackLayout(spacing: 10))
            let cardHeight = horizontal ? height : max(0, (height - 10) / 2)
            stack {
                optionCard("A", text: pair.a, fill: GamePlayPalette.cleanYellow, height: cardHeight)
                optionCard("B", text: pair.b, fill: GamePlayPalette.cleanSky, height: cardHeight)
            }
        } actions: {
            let allVotesIn = !recordRoomVotes || votes.count >= store.players.count
            VStack(spacing: 6) {
                if recordRoomVotes {
                    HStack(spacing: 8) {
                        Text("\(votes.count) / \(store.players.count)")
                            .monospacedDigit()
                        Spacer(minLength: 0)
                        Button(L10n.t("Undo", "撤销", lang: lang)) { _ = votes.popLast() }
                            .frame(minHeight: 40)
                            .disabled(votes.isEmpty)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.76))
                }
                Button(currentIndex + 1 < prompts.count
                       ? L10n.t("Next", "下一题", lang: lang)
                       : L10n.t("Finish", "结束", lang: lang)) {
                    advancePrompt()
                }
                .buttonStyle(GameRoundButtonStyle())
                .disabled(!allVotesIn)

                if recordRoomVotes && !allVotesIn {
                    Button(votes.isEmpty
                           ? L10n.t("Skip Question", "跳过本题", lang: lang)
                           : L10n.t("Continue Early", "提前进入下一题", lang: lang)) {
                        advancePrompt()
                    }
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white.opacity(0.68))
                    .frame(minHeight: 34)
                    .buttonStyle(.plain)
                }
            }
        }
        .id(item.id)
    }

    private func advancePrompt() {
        SoundHapticsManager.shared.tap()
        if currentIndex + 1 < prompts.count {
            currentIndex += 1
            store.markSeen(prompts[currentIndex].id)
            votes = []
        } else {
            SoundHapticsManager.shared.roundResult(.wouldYouRather)
            phase = .summary
        }
    }

    @ViewBuilder
    private func optionCard(_ letter: String, text: String, fill: Color, height: CGFloat) -> some View {
        let count = votes.filter { $0 == letter }.count
        let card = GamePromptCard(text: text, fill: fill, minimumHeight: height, textScale: 0.88) {
            GameRoundBadge(text: recordRoomVotes
                ? L10n.t("\(letter) · \(count) \(count == 1 ? "vote" : "votes")", "\(letter) · \(count) 票", lang: lang)
                : letter)
        } detail: {
            EmptyView()
        }

        if recordRoomVotes {
            Button {
                guard votes.count < store.players.count else { return }
                SoundHapticsManager.shared.tap()
                votes.append(letter)
            } label: { card }
                .buttonStyle(PCPressButtonStyle())
                .accessibilityIdentifier("round-option-\(letter)")
        } else {
            card
        }
    }

    private var summaryView: some View {
        VStack(spacing: 20) {
            Spacer()
            VStack(spacing: 14) {
                Circle()
                    .fill(PCColor.brightYellow.opacity(0.16))
                    .overlay {
                        Circle().strokeBorder(PCColor.brightYellow.opacity(0.35), lineWidth: 1.5)
                    }
                    .overlay {
                        Image(systemName: "sparkles")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(PCColor.brightYellow)
                    }
                    .frame(width: 88, height: 88)
                Text(L10n.t("All Done!", "本轮结束", lang: lang))
                    .font(PCFont.display(30))
                    .foregroundStyle(.white)
                Text(L10n.t("\(prompts.count) dilemmas", "共完成 \(prompts.count) 题", lang: lang))
                    .font(PCFont.body(16))
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
            }
            .padding(26)
            .frame(maxWidth: .infinity)
            .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 20)
            Spacer()

            VStack(spacing: 10) {
                Button(L10n.t("Play Again", "再来一局", lang: lang)) { startGame() }
                    .buttonStyle(GameRoundButtonStyle(fill: PCColor.brightYellow))
                Button(L10n.t("Close", "关闭", lang: lang)) { dismiss() }
                    .font(PCFont.body(15))
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(minHeight: 40)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    private func startGame() {
        guard store.isPackPlayable(id: selectedPackId) else { return }
        SoundHapticsManager.shared.tap()
        let pool = QuestionBank.wouldYouRatherPrompts.filter { $0.packId == selectedPackId }
        prompts = store.drawUnseen(pool, count: totalRounds)
        guard let first = prompts.first else { return }
        store.markSeen(first.id)
        currentIndex = 0
        votes = []
        phase = .playing
    }
}
