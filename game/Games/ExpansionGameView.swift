import Combine
import SwiftUI

struct ExpansionGameView: View {
    enum Phase {
        case setup, handoff, study, play, result, summary
    }

    let mode: ExpansionGame
    private let game: GameType
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSize

    @State private var packID: String
    @State private var roundsPerPlayer = 1
    @State private var mixPlayablePacks = false
    @State private var userToggledMixPacks = false
    @State private var phase: Phase = .setup
    @State private var roster: [Player] = []
    @State private var deck: [ExpansionCard] = []
    @State private var turn = 0
    @State private var drawingIndex = 0
    @State private var drawingsSolved = 0
    @State private var teamDrawingsSolved = 0
    @State private var artistDrawingsSolved: [UUID: Int] = [:]
    @State private var groupPlayer = 0
    @State private var scores: [UUID: Int] = [:]
    @State private var answers: [Int] = []
    @State private var options: [Int] = []
    @State private var memorySet: [Int] = []
    @State private var correctOption = 0
    @State private var order: [Int] = []
    @State private var selectedOption: Int?
    @State private var estimate = ""
    @FocusState private var estimateFocused: Bool
    @State private var deadline: TimeInterval?
    @State private var pausedAt: TimeInterval?
    @State private var timeLeft = 0
    @State private var resultTitle = ""
    @State private var resultDetail = ""
    @State private var showRules = false
    @State private var showPlayers = false
    @State private var showExit = false
    @State private var deviceMode: GameDeviceMode = .singlePhone
    @State private var lanLaunchIntent: LANRoomLaunchIntent? = nil

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    init(mode: ExpansionGame, pack: GamePack, initialDeviceMode: GameDeviceMode? = nil) {
        self.mode = mode
        self.game = pack.game
        _packID = State(initialValue: pack.id)
        let preferred = initialDeviceMode ?? (pack.game.hasParallelLANRounds ? .multiPhoneLAN : .singlePhone)
        _deviceMode = State(initialValue: pack.game.supportsLAN ? preferred : .singlePhone)
    }

    private var lang: AppLanguage { store.settings.language }
    private var card: ExpansionCard { deck[mode == .drawAndGuess ? drawingIndex : turn] }
    private var player: Player { roster[mode.isGroupRound ? groupPlayer : turn % roster.count] }
    private var isNextDrawingCard: Bool { mode == .drawAndGuess && deadline != nil }
    private var isDrawingMode: Bool { mode == .drawAndGuess }
    private var isFixedAnswerTurnGame: Bool {
        mode == .factDash || mode == .orderUp || mode == .flashMemory || mode == .clueLimit || mode == .soundOff
    }
    private var singlePackCardCount: Int { QuestionBank.cardCount(in: packID) }
    private var totalPlayableCardCount: Int {
        QuestionBank.packs(for: game)
            .filter { store.isPackPlayable(id: $0.id) }
            .reduce(0) { $0 + QuestionBank.cardCount(in: $1.id) }
    }
    private var needsMoreCards: Bool {
        deviceMode == .singlePhone && mode != .drawAndGuess && roundCount > singlePackCardCount
    }
    private var shouldMixPacks: Bool {
        userToggledMixPacks ? mixPlayablePacks : (isFixedAnswerTurnGame && needsMoreCards)
    }
    private var isTwoPlayerCoopDraw: Bool { mode == .drawAndGuess && roster.count == 2 }
    private var drawingPartner: Player {
        roster[PartyRules.drawingPartnerIndex(turn: turn, players: roster.count)]
    }
    private var matchRoundCount: Int {
        mode == .drawAndGuess ? roundsPerPlayer * roster.count : deck.count
    }
    private var suspended: Bool { scenePhase != .active || showRules || showExit }
    private var immersive: Bool { phase != .setup && phase != .summary }
    private var ranking: [(player: Player, score: Int)] {
        roster.map { ($0, scores[$0.id, default: 0]) }.sorted {
            $0.score == $1.score ? $0.player.name.localizedStandardCompare($1.player.name) == .orderedAscending : $0.score > $1.score
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            if phase != .setup {
                GameTopBar(
                    title: game.localizedTitle(lang),
                    subtitle: subtitle,
                    onBack: {
                        if phase == .summary { phase = .setup } else { showExit = true }
                    },
                    onShowRules: {
                        coverSecretPrompt()
                        showRules = true
                    },
                    immersive: true
                )
            }

            switch phase {
            case .setup: setupView
            case .summary: summaryView
            case .play where mode == .sketchRelay:
                PassPhoneRelayView(prompt: card.prompt.text(lang), roster: roster, first: turn % roster.count,
                                   lang: lang, lastRound: turn + 1 == deck.count) {
                    if turn + 1 == deck.count { phase = .setup } else { advance() }
                }
                .id(turn)
            case .play where isDrawingMode: drawingRound
            default: roundView
            }
        }
        .background(backgroundSurface.ignoresSafeArea())
        .statusBarHidden(immersive)
        .onReceive(ticker) { _ in updateClock() }
        .onChange(of: suspended, perform: pauseClock)
        .onChange(of: scenePhase) { if $0 != .active { coverSecretPrompt() } }
        .fullScreenCover(isPresented: Binding(
            get: { lanLaunchIntent != nil },
            set: { if !$0 { lanLaunchIntent = nil } }
        )) {
            UniversalLANRoomView(
                initialGame: game,
                initialPackID: packID,
                launchIntent: lanLaunchIntent ?? .directHostUniversal
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: game, showParallelLANRules: deviceMode == .multiPhoneLAN)
        }
        .sheet(isPresented: $showPlayers) { QuickPlayersSheet() }
        .confirmationDialog(t("End this game?", "结束本局？"), isPresented: $showExit, titleVisibility: .visible) {
            Button(t("End Game", "结束游戏"), role: .destructive) {
                stopClock()
                phase = .setup
            }
            Button(t("Keep Playing", "继续游戏"), role: .cancel) {}
        }
    }

    private var backgroundSurface: Color {
        phase == .setup ? GameSetupPalette.canvas : GamePlayPalette.canvas
    }

    private var subtitle: String {
        switch phase {
        case .setup: return game.localizedTagline(lang)
        case .summary: return t("Final scores", "最终比分")
        default: return t("Round \(turn + 1) of \(matchRoundCount)", "第 \(turn + 1) / \(matchRoundCount) 轮")
        }
    }

    private var setupView: some View {
        GameSetupView(
            game: game,
            deviceMode: deviceMode,
            onBack: { dismiss() },
            onShowRules: {
                coverSecretPrompt()
                showRules = true
            }
        ) {
            PlayModeSwitchBar(mode: $deviceMode, game: game)
            if deviceMode == .singlePhone {
                GameSetupOptions {
                    GamePlayerSetupRow(minimum: game.minPlayers) { showPlayers = true }
                    GameSetupDivider()
                    SetupOptionRow(icon: "repeat", label: (mode.isGroupRound || mode == .sketchRelay) ? t("Rounds", "轮数") : t("Turns per player", "每人回合")) {
                        PCStepperControl(value: $roundsPerPlayer, range: 1...3, label: t("Rounds", "轮数"))
                    }
                    if needsMoreCards && totalPlayableCardCount > singlePackCardCount {
                        GameSetupDivider()
                        SetupOptionRow(icon: "square.stack.3d.up.fill", label: t("Mix Unlocked Packs", "混合可用题包")) {
                            Toggle(t("Mix Unlocked Packs", "混合可用题包"), isOn: Binding(
                                get: { shouldMixPacks },
                                set: {
                                    userToggledMixPacks = true
                                    mixPlayablePacks = $0
                                }
                            ))
                            .labelsHidden()
                            .tint(GameSetupPalette.toggle)
                        }
                    }
                }
            } else {
                if let description = game.parallelLANDescription(lang) {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(GameSetupPalette.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                LANInlineSetupStrip { lanLaunchIntent = .finder }
            }
            PackPickerSection(packs: QuestionBank.packs(for: game), selectedPackId: $packID)
            if needsMoreCards {
                let effectiveAvailable = shouldMixPacks ? totalPlayableCardCount : singlePackCardCount
                Text(shouldMixPacks
                     ? (effectiveAvailable >= roundCount
                        ? t("Drawing from unlocked packs so everyone gets a unique card (\(roundCount) needed).", "已混合当前可用题包，本局 \(roundCount) 题不重复。")
                        : t("Unlocked packs have \(effectiveAvailable) unique cards (\(roundCount) needed); extra turns will reshuffle.", "可用题包共 \(effectiveAvailable) 张不重复题卡（需 \(roundCount) 张），超出部分将洗牌。"))
                     : t("This pack has \(singlePackCardCount) cards (\(roundCount) needed). Enable Mix Unlocked Packs above to avoid repeating revealed answers.", "当前题包仅 \(singlePackCardCount) 题（需 \(roundCount) 题），开启上方「混合可用题包」可避免同局重题。"))
                    .font(.footnote)
                    .foregroundStyle(GameSetupPalette.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } action: {
            Button {
                if deviceMode == .multiPhoneLAN {
                    SoundHapticsManager.shared.tap()
                    lanLaunchIntent = .directHostUniversal
                } else {
                    startMatch()
                }
            } label: {
                Text(deviceMode == .multiPhoneLAN
                     ? t("Host LAN Room", "创建联机房")
                     : t("Start Game", "开始游戏"))
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled((deviceMode == .singlePhone && store.players.count < game.minPlayers) || !store.isPackPlayable(id: packID))
            .accessibilityIdentifier("expansion-start")
        }
    }

    private var roundCount: Int {
        (mode.isGroupRound || mode == .sketchRelay) ? roundsPerPlayer : roundsPerPlayer * store.players.count
    }

    private var activeCardFill: Color {
        switch phase {
        case .result: return GamePlayPalette.cleanWhite
        default:      return player.avatar.cardColor
        }
    }

    private var roundView: some View {
        GameRoundLayout { height in
            GamePromptCard(text: roundTitle, fill: activeCardFill, minimumHeight: height,
                           textScale: compactQuestion ? 0.68 : 0.88) {
                if phase == .handoff {
                    GamePlayerAvatarHero(avatar: player.avatar, size: 124)
                } else if mode == .drawAndGuess && phase != .result {
                    GamePlayerPill(player: player, detail: t("\(drawingPartner.name) guesses", "\(drawingPartner.name) 猜"))
                } else if phase != .result {
                    GamePlayerPill(player: player)
                }
                if deadline != nil {
                    Text(t("\(timeLeft)s", "\(timeLeft)s"))
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .foregroundStyle(GamePlayPalette.cardInk)
                        .monospacedDigit()
                        .accessibilityIdentifier("expansion-timer")
                }
            } detail: {
                roundDetail
            }
        } actions: {
            roundActions
        }
    }

    private var compactQuestion: Bool {
        (phase == .play && (mode == .closestCall || mode == .factDash)) || (phase == .study && mode == .flashMemory)
    }

    private var drawingRound: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                GamePlayerPill(
                    player: player,
                    detail: t("\(drawingPartner.name) guesses", "\(drawingPartner.name) 猜")
                )
                Spacer()
                Text(t("\(timeLeft)s", "\(timeLeft)s"))
                    .font(.headline.weight(.black).monospacedDigit())
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("expansion-timer")
            }
            .padding(.horizontal, 4)

            DrawingBoard(lang: lang)
                .id(card.id)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 8) {
                action(t("Pass", "跳过"), id: "expansion-pass", fill: GamePlayPalette.darkSurface, foreground: .white) {
                    continueDrawing(scored: false)
                }
                action(t("Correct", "猜中了"), id: "expansion-got-it", fill: .white) {
                    continueDrawing(scored: true)
                }
                action(t("End Turn", "结束"), id: "drawing-end-turn", fill: GamePlayPalette.cleanPink, perform: finishDrawingTurn)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
    }

    private var roundTitle: String {
        switch phase {
        case .handoff:
            return isNextDrawingCard
                ? t("Next Card", "下一题")
                : player.name
        case .study: return card.prompt.text(lang)
        case .result: return resultTitle
        case .play:
            switch mode {
            case .clueLimit: return t("Give Clues", "开始提示")
            case .soundOff: return t("Make the Sound", "开始模仿")
            case .flashMemory: return t("What vanished?", "少了哪一个？")
            default: return card.prompt.text(lang)
            }
        default: return ""
        }
    }

    @ViewBuilder
    private var roundDetail: some View {
        switch phase {
        case .handoff:
            Text(mode == .drawAndGuess
                 ? t("Pass to artist", "传给画手")
                 : t("Pass phone · Look away", "传手机 · 其他人回避"))
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(GamePlayPalette.cardSubInk)
        case .study:
            if mode == .clueLimit {
                Text(t("DO NOT SAY", "禁词（不能说）"))
                    .font(.system(.caption, design: .rounded).weight(.black))
                    .foregroundStyle(GamePlayPalette.dangerInk)
                blockedWordRows(card.options.map { $0.text(lang) })
            } else if mode == .flashMemory {
                memoryGrid(memorySet)
            } else {
                Text(t("Keep secret", "保密别被看到"))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(GamePlayPalette.cardSubInk)
            }
        case .play:
            playDetail
        case .result:
            Text(resultDetail)
                .font(.title3.weight(.semibold))
                .foregroundStyle(GamePlayPalette.cardSubInk)
                .accessibilityIdentifier("expansion-result-detail")
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var playDetail: some View {
        switch mode {
        case .sketchRelay, .drawAndGuess:
            EmptyView()
        case .clueLimit, .soundOff:
            GamePlayerAvatarHero(avatar: player.avatar, size: 96)
            Text(mode == .clueLimit
                 ? t("No blocked words", "别说禁词")
                 : t("Sounds only", "只用声音"))
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(GamePlayPalette.cardSubInk)
        case .closestCall:
            let placeholder = t("Your estimate", "输入数字")
            TextField(placeholder, text: $estimate,
                      prompt: Text(placeholder).foregroundColor(GamePlayPalette.cardSubInk))
                .keyboardType(.numberPad)
                .focused($estimateFocused)
                .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                .textFieldStyle(.plain)
                .foregroundStyle(GamePlayPalette.cardInk)
                .tint(GamePlayPalette.cardInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(GamePlayPalette.cardTileFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityIdentifier("expansion-estimate")
                .onChange(of: estimate) { newValue in
                    let digits = newValue.compactMap(\.wholeNumberValue).filter { $0 < 10 }
                    let cleaned = digits.prefix(6).map(String.init).joined()
                    if cleaned != newValue { estimate = cleaned }
                }
        case .factDash:
            EmptyView()
        case .flashMemory:
            VStack(spacing: 10) {
                Label(t("Still here", "场上还剩这 3 个"), systemImage: "eye.fill")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(GamePlayPalette.cardSubInk)
                    .padding(.top, 4)

                remainingClueChips(memorySet.filter { $0 != correctOption }.map { card.options[$0].text(lang) })
            }
        case .roomSync, .orderUp:
            VStack(spacing: 8) {
                Text(mode == .orderUp
                     ? t("Tap in order: 1 → 2 → 3", "按顺序依次点选 1 → 2 → 3")
                     : t("Choose one answer", "点选一个答案"))
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(GamePlayPalette.cardSubInk)
                ForEach(options, id: \.self) { index in
                    choiceButton(index, inFooter: false)
                }
            }
        }
    }

    private func memoryGrid(_ indices: [Int]) -> some View {
        let labels = indices.map { card.options[$0].text(lang) }
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(Array(labels.prefix(2)), id: \.self) { memoryTile($0) }
            }
            HStack(spacing: 8) {
                ForEach(Array(labels.suffix(2)), id: \.self) { memoryTile($0) }
            }
        }
    }

    private func memoryTile(_ text: String) -> some View {
        Text(text)
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(GamePlayPalette.cardInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(GamePlayPalette.cardChipFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func remainingClueChips(_ items: [String]) -> some View {
        HStack(spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(GamePlayPalette.cardSubInk)
                    Text(item)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(GamePlayPalette.cardInk)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(GamePlayPalette.cardChipFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(GamePlayPalette.cardInk.opacity(0.12), lineWidth: 1)
                }
            }
        }
    }

    private func blockedWordRows(_ items: [String]) -> some View {
        VStack(spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 8) {
                    Image(systemName: "xmark.octagon.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(GamePlayPalette.dangerInk)
                    Text(item)
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(GamePlayPalette.dangerInk)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(GamePlayPalette.dangerInk.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(GamePlayPalette.dangerInk.opacity(0.28), lineWidth: 1)
                }
            }
        }
    }

    private func choiceButton(_ index: Int, inFooter: Bool) -> some View {
        let position = order.firstIndex(of: index)
        let selected = selectedOption == index || position != nil
        let displayPos = options.firstIndex(of: index) ?? 0
        let letter = ["A", "B", "C", "D"][min(displayPos, 3)]

        return Button {
            choose(index)
        } label: {
            HStack(spacing: 10) {
                if mode == .orderUp {
                    if let position {
                        Text("\(position + 1)")
                            .font(.system(.subheadline, design: .rounded).weight(.black).monospacedDigit())
                            .foregroundStyle(GamePlayPalette.cardInk)
                            .frame(width: 26, height: 26)
                            .background(Color.white, in: Circle())
                    } else {
                        Image(systemName: "circle.dashed")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(GamePlayPalette.cardSubInk)
                            .frame(width: 26, height: 26)
                    }
                } else if mode == .roomSync {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(selected ? .white : GamePlayPalette.cardSubInk)
                } else {
                    Text(letter)
                        .font(.system(.footnote, design: .rounded).weight(.black))
                        .foregroundStyle(inFooter ? .white : GamePlayPalette.cardInk)
                        .frame(width: 26, height: 26)
                        .background(
                            inFooter ? GamePlayPalette.cardInk : GamePlayPalette.cardChipFill,
                            in: Circle()
                        )
                }

                Text(card.options[index].text(lang))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if inFooter {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(GamePlayPalette.cardSubInk)
                }
            }
            .padding(.horizontal, 16)
        }
        .buttonStyle(GameRoundButtonStyle(
            fill: selected ? GamePlayPalette.cardInk : .white,
            foreground: selected ? .white : GamePlayPalette.cardInk
        ))
        .overlay {
            if !inFooter && !selected {
                Capsule()
                    .strokeBorder(GamePlayPalette.cardInk.opacity(0.16), lineWidth: 1.2)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("expansion-choice-\(index)")
    }

    @ViewBuilder
    private var roundActions: some View {
        switch phase {
        case .handoff:
            let label = isNextDrawingCard ? t("Peek", "看下一题") : t("Ready", "准备好了")
            action(label, id: "expansion-ready", perform: reveal)
        case .study:
            if mode != .flashMemory {
                let isDrawing = mode == .drawAndGuess
                action(isDrawing ? t("Start Drawing", "开始画") : t("Start", "开始"),
                       id: "expansion-begin") {
                    guard !timeIsUp() else { return }
                    startPlay(timed: deadline == nil)
                }
            }
        case .play:
            playActions
        case .result:
            action(turn + 1 == matchRoundCount ? t("Scores", "看比分") : t("Next", "下一轮"),
                   id: "expansion-next", perform: advance)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var playActions: some View {
        switch mode {
        case .sketchRelay, .drawAndGuess:
            EmptyView()
        case .factDash, .flashMemory:
            VStack(spacing: 8) {
                if mode == .flashMemory {
                    Text(t("Tap the missing one", "点选消失的那一项"))
                        .font(.system(.footnote, design: .rounded).weight(.bold))
                        .foregroundStyle(.white.opacity(0.68))
                }
                let layout = verticalSize == .compact ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
                layout {
                    ForEach(options, id: \.self) { choiceButton($0, inFooter: true) }
                }
            }
        case .clueLimit, .soundOff:
            HStack(spacing: 10) {
                action(mode == .clueLimit ? t("Pass / Foul", "跳过 / 犯规") : t("Pass", "跳过"),
                       id: "expansion-pass", fill: GamePlayPalette.darkSurface, foreground: .white) {
                    finish(success: false)
                }
                action(t("Got It", "猜中了"), id: "expansion-got-it", fill: .white) {
                    if timeIsUp() { return }
                    finish(success: true, points: mode == .clueLimit ? 2 : 1)
                }
            }
        case .roomSync:
            action(t("Lock In", "确认"), id: "expansion-submit") {
                if let selectedOption { submitGroupAnswer(selectedOption) }
            }
            .disabled(selectedOption == nil)
        case .closestCall:
            action(t("Done", "确认"), id: "expansion-submit") {
                if let value = Int(estimate) { submitGroupAnswer(value) }
            }
            .disabled(Int(estimate) == nil)
        case .orderUp:
            HStack(spacing: 10) {
                action(t("Reset", "重排"), id: "expansion-reset", fill: GamePlayPalette.darkSurface, foreground: .white) {
                    order = []
                }
                .disabled(order.isEmpty)

                action(t("Done", "确认"), id: "expansion-submit") {
                    let solution = card.options.map { $0.text(lang) }.joined(separator: " → ")
                    finish(success: order == Array(card.options.indices), points: 2, detail: solution)
                }
                .disabled(order.count != card.options.count)
            }
        }
    }

    private var summaryView: some View {
        let highestScore = ranking.first?.score ?? 0
        let leaders = highestScore > 0 ? ranking.filter { $0.score == highestScore } : []

        return ScrollView {
            VStack(spacing: 14) {
                if isTwoPlayerCoopDraw {
                    HStack(spacing: -14) {
                        ForEach(roster) { member in
                            GamePlayerAvatarHero(avatar: member.avatar, size: 88)
                        }
                    }
                    Text(t("Team Score · \(teamDrawingsSolved)", "双人协作 · 共猜中 \(teamDrawingsSolved) 题"))
                        .font(.system(.title, design: .rounded, weight: .black))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("expansion-summary")
                    Text(t("Co-op mode · every guessed word counts once for the team", "双人合作模式，共同累计猜中题数"))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.68))
                        .multilineTextAlignment(.center)
                    ForEach(roster) { member in
                        let drew = artistDrawingsSolved[member.id, default: 0]
                        HStack(spacing: 12) {
                            PlayerAvatarView(avatar: member.avatar, size: 36)
                            Text(t("\(member.name) drew", "\(member.name) 作画"))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(t("\(drew) guessed", "猜中 \(drew) 题"))
                                .monospacedDigit()
                                .foregroundStyle(PCColor.brightYellow)
                        }
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minHeight: 52)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                } else {
                    if leaders.count == 1, let winner = leaders.first?.player {
                        GamePlayerAvatarHero(avatar: winner.avatar, size: 100)
                    } else if leaders.count > 1 {
                        HStack(spacing: -14) {
                            ForEach(Array(leaders.prefix(4)), id: \.player.id) { entry in
                                GamePlayerAvatarHero(avatar: entry.player.avatar, size: 78)
                            }
                        }
                    } else {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(PCColor.brightYellow)
                            .accessibilityHidden(true)
                    }
                    Text(leaders.count > 1 ? t("A Tie!", "并列第一！") : t("Final Scores", "最终比分"))
                        .font(.system(.largeTitle, design: .rounded, weight: .black))
                        .foregroundStyle(.white)
                        .accessibilityIdentifier("expansion-summary")
                    if !leaders.isEmpty {
                        Text(leaders.map(\.player.name).joined(separator: lang.usesChineseArtwork ? "、" : ", "))
                            .font(PCFont.display(22))
                            .foregroundStyle(PCColor.brightYellow)
                            .multilineTextAlignment(.center)
                    }
                    ForEach(ranking, id: \.player.id) { entry in
                        HStack(spacing: 12) {
                            PlayerAvatarView(avatar: entry.player.avatar, size: 36)
                            Text(entry.player.name)
                                .foregroundStyle(.white)
                            Spacer()
                            Text(entry.score, format: .number)
                                .monospacedDigit()
                                .foregroundStyle(PCColor.brightYellow)
                        }
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minHeight: 52)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: 580)
            .frame(maxWidth: .infinity)
        }
        .gameActionFooter {
            Button(t("Play Again", "再来一局")) { phase = .setup }
                .buttonStyle(GameRoundButtonStyle(fill: PCColor.brightYellow))
        }
    }

    private func action(_ label: String, id: String, fill: Color = .white, foreground: Color = GamePlayPalette.cardInk,
                        perform: @escaping () -> Void) -> some View {
        Button(label, action: perform)
            .buttonStyle(GameRoundButtonStyle(fill: fill, foreground: foreground))
            .accessibilityIdentifier(id)
    }

    private func t(_ english: String, _ chinese: String) -> String {
        L10n.t(english, chinese, lang: lang)
    }

    private func startMatch() {
        guard store.players.count >= game.minPlayers, store.isPackPlayable(id: packID) else { return }
        let selectedPool = ExpansionQuestionBank.cards(in: packID)
        let targetCount = mode == .drawAndGuess ? selectedPool.count : roundCount
        let cards: [ExpansionCard]
        if shouldMixPacks && targetCount > selectedPool.count {
            let primary = store.drawUnseen(selectedPool, count: selectedPool.count, allowRepeats: false)
            let extraPool = QuestionBank.packs(for: game)
                .filter { $0.id != packID && store.isPackPlayable(id: $0.id) }
                .flatMap { ExpansionQuestionBank.cards(in: $0.id) }
            let extraNeeded = max(0, targetCount - primary.count)
            let secondary = extraPool.isEmpty ? [] : store.drawUnseen(extraPool, count: min(extraNeeded, extraPool.count), allowRepeats: false)
            var combined = primary + secondary
            if combined.count < targetCount {
                let remaining = targetCount - combined.count
                let allPlayable = selectedPool + extraPool
                combined += store.drawUnseen(allPlayable, count: remaining, allowRepeats: true)
            }
            cards = combined
        } else {
            cards = store.drawUnseen(selectedPool, count: targetCount, allowRepeats: true)
        }
        guard !cards.isEmpty else { return }
        roster = store.players
        deck = cards
        scores = [:]
        teamDrawingsSolved = 0
        artistDrawingsSolved = [:]
        turn = 0
        drawingIndex = 0
        prepareTurn()
    }

    private func prepareTurn() {
        if mode == .drawAndGuess {
            if turn > 0 { advanceDrawingCard() }
            drawingsSolved = 0
        }
        groupPlayer = 0
        answers = []
        options = Array(card.options.indices).shuffled()
        if mode == .orderUp, options == Array(card.options.indices), options.count > 1 {
            options.swapAt(0, 1)
        }
        memorySet = []
        correctOption = 0
        order = []
        selectedOption = nil
        estimate = ""
        if mode == .flashMemory {
            (memorySet, correctOption, options) = PartyRules.memoryQuiz(card)
        }
        if mode != .drawAndGuess { store.markSeen(card.id) }
        phase = mode == .sketchRelay ? .play : .handoff
    }

    private func reveal() {
        switch mode {
        case .drawAndGuess:
            store.markSeen(card.id)
            phase = .study
        case .clueLimit, .soundOff:
            phase = .study
        case .flashMemory:
            phase = .study
            startClock()
        default:
            startPlay(timed: mode == .factDash)
        }
    }

    private func coverSecretPrompt() {
        guard phase == .study,
              isDrawingMode || mode == .clueLimit || mode == .soundOff else { return }
        phase = .handoff
    }

    private func startPlay(timed: Bool) {
        phase = .play
        if timed { startClock() }
    }

    private func choose(_ index: Int) {
        switch mode {
        case .orderUp:
            if let position = order.firstIndex(of: index) { order.remove(at: position) }
            else { order.append(index) }
        case .roomSync:
            selectedOption = index
        default:
            if timeIsUp() { return }
            finish(success: index == correctOption)
        }
    }

    private func startClock() {
        guard let duration = mode.timer else { return }
        timeLeft = duration
        deadline = ProcessInfo.processInfo.systemUptime + Double(duration)
    }

    private func stopClock() {
        deadline = nil
        pausedAt = nil
    }

    private func pauseClock(_ isPaused: Bool) {
        guard let deadline else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if isPaused {
            pausedAt = now
        } else if let pausedAt {
            self.deadline = deadline + now - pausedAt
            self.pausedAt = nil
        }
    }

    private func timeIsUp() -> Bool {
        guard let deadline, !suspended, pausedAt == nil else { return false }
        return ProcessInfo.processInfo.systemUptime >= deadline
    }

    private func updateClock() {
        guard let deadline, !suspended, pausedAt == nil else { return }
        let seconds = max(0, Int(ceil(deadline - ProcessInfo.processInfo.systemUptime)))
        if seconds != timeLeft { timeLeft = seconds }
        guard seconds == 0 else { return }
        if mode == .flashMemory {
            stopClock()
            startPlay(timed: false)
        } else if mode == .drawAndGuess {
            finishDrawingTurn()
        } else {
            finish(success: false, title: t("Time’s up!", "时间到！"))
        }
    }

    private func continueDrawing(scored: Bool) {
        guard !timeIsUp() else { return }
        if scored {
            drawingsSolved += 1
            teamDrawingsSolved += 1
            artistDrawingsSolved[player.id, default: 0] += 1
            if !isTwoPlayerCoopDraw {
                scores[player.id, default: 0] += 1
                scores[drawingPartner.id, default: 0] += 1
            }
        }
        SoundHapticsManager.shared.roundResult(game, feedback: scored ? .success : .miss)
        advanceDrawingCard()
        phase = .handoff
    }

    private func advanceDrawingCard() {
        drawingIndex = PartyRules.nextDrawingCard(&deck, after: drawingIndex)
    }

    private func finishDrawingTurn() {
        stopClock()
        SoundHapticsManager.shared.roundResult(game, feedback: drawingsSolved > 0 ? .success : .miss)
        resultTitle = t("\(drawingsSolved) guessed", "猜中 \(drawingsSolved) 题")
        resultDetail = isTwoPlayerCoopDraw
            ? t("Team solved \(drawingsSolved) this turn (total \(teamDrawingsSolved)).", "本轮双人协作猜中 \(drawingsSolved) 题（累计 \(teamDrawingsSolved) 题）。")
            : t("\(player.name) and \(drawingPartner.name) each scored \(drawingsSolved).", "\(player.name) 和 \(drawingPartner.name) 各得 \(drawingsSolved) 分。")
        phase = .result
    }

    private func finish(success: Bool, points: Int = 1, title: String? = nil, detail: String? = nil) {
        stopClock()
        if success {
            scores[player.id, default: 0] += points
        }
        SoundHapticsManager.shared.roundResult(game, feedback: success ? .success : .miss)
        resultTitle = title ?? (success ? t("Nice work! +\(points)", "答对了！+\(points)") : t("No point this turn", "本轮未得分"))
        let answer = mode == .flashMemory || mode == .factDash ? card.options[correctOption] : card.prompt
        resultDetail = detail ?? answer.text(lang)
        phase = .result
    }

    private func submitGroupAnswer(_ answer: Int) {
        estimateFocused = false
        answers.append(answer)
        selectedOption = nil
        estimate = ""
        guard answers.count == roster.count else {
            groupPlayer += 1
            phase = .handoff
            return
        }
        if mode == .roomSync { finishMatchVote() }
        else { finishEstimate() }
        phase = .result
    }

    private func finishMatchVote() {
        let matches = PartyRules.matches(answers)
        let tiedTop = PartyRules.hasTiedPlurality(answers)
        let rows = zip(roster, answers).map { person, pick in
            let scored = matches.contains(pick)
            if scored { scores[person.id, default: 0] += 1 }
            return "\(person.name) · \(card.options[pick].text(lang))\(scored ? "  +1" : "")"
        }
        SoundHapticsManager.shared.roundResult(game, feedback: !matches.isEmpty ? .success : .miss)
        resultTitle = !matches.isEmpty
            ? t("It’s a match!", "找到默契了！")
            : (tiedTop ? t("Top vote tied — 0 pts", "最高票平手，无人得分") : t("Everyone picked differently", "大家的答案都不同"))
        resultDetail = rows.joined(separator: "\n")
    }

    private func finishEstimate() {
        guard let target = card.target else { return }
        let closest = answers.map { ExpansionGame.estimateDistance($0, from: target) }.min()
        let rows = zip(roster, answers).map { person, guess in
            let points = PartyRules.estimatePoints(distance: ExpansionGame.estimateDistance(guess, from: target), closest: closest)
            if points > 0 { scores[person.id, default: 0] += points }
            return "\(person.name) · \(guess)\(points > 0 ? "  +\(points)" : "")"
        }
        SoundHapticsManager.shared.roundResult(game)
        resultTitle = t("Answer: \(target)", "答案是 \(target)")
        resultDetail = rows.joined(separator: "\n")
    }

    private func advance() {
        if turn + 1 == matchRoundCount {
            phase = .summary
        } else {
            turn += 1
            prepareTurn()
        }
    }
}


private struct PassPhoneRelayView: View {
    let roster: [Player]
    let first: Int
    let lang: AppLanguage
    let lastRound: Bool
    let onFinish: () -> Void
    @State private var chain: PassPhoneRelay
    @State private var handedOff = false
    @State private var guess = ""

    init(prompt: String, roster: [Player], first: Int, lang: AppLanguage, lastRound: Bool, onFinish: @escaping () -> Void) {
        self.roster = roster
        self.first = first
        self.lang = lang
        self.lastRound = lastRound
        self.onFinish = onFinish
        _chain = State(initialValue: PassPhoneRelay(prompt: prompt, playerCount: roster.count))
    }

    private func player(_ step: Int) -> Player { roster[(first + step) % roster.count] }
    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }

    var body: some View {
        let step = chain.entries.count
        let current = player(step)
        if chain.complete {
            gallery
        } else if !handedOff {
            GameRoundLayout { height in
                GamePromptCard(text: current.name, fill: current.avatar.cardColor, minimumHeight: height) {
                    GamePlayerAvatarHero(avatar: current.avatar, size: 124)
                    GameRoundBadge(text: t("Pass to", "请交给"))
                } detail: {
                    Text(t("Only this player should look", "其他玩家请回避"))
                }
            } actions: {
                Button(t("I'm ready", "准备好了")) { handedOff = true }
                    .buttonStyle(GameRoundButtonStyle())
            }
        } else {
            ScrollView {
                VStack(spacing: 12) {
                    GamePlayerPill(player: current, detail: "\(step + 1) / \(roster.count)")
                    switch chain.received {
                    case .text(let prompt):
                        SketchRelayDrawingStep(prompt: prompt, redraw: step > 0, lang: lang, sending: false) {
                            pass(.drawing($0))
                        }
                    case .drawing(let drawing):
                        Text(t("What do you see?", "你看到的是什么？")).font(.title2.bold())
                        PartyDrawingPreview(strokes: drawing, label: t("Received drawing", "收到的画"))
                        TextField(t("Write your guess", "写下你的猜测"), text: $guess)
                            .submitLabel(.send)
                            .onSubmit { pass(.text(guess)) }
                            .onChange(of: guess) { if $0.count > 80 { guess = String($0.prefix(80)) } }
                            .padding(14)
                            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                        Button(t("Pass the guess", "传出猜测")) { pass(.text(guess)) }
                            .buttonStyle(GameRoundButtonStyle())
                            .disabled(guess.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .frame(maxWidth: 520)
                .padding(16)
            }
            .privacySensitive()
            .foregroundStyle(.white)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func pass(_ entry: PassPhoneRelay.Entry) {
        guard handedOff else { return }
        let previous = chain.entries.count
        chain.add(entry)
        guard previous < chain.entries.count else { return }
        handedOff = false
        guess = ""
        if chain.complete { SoundHapticsManager.shared.roundResult(.sketchRelay) }
        else { SoundHapticsManager.shared.tap() }
    }

    private var gallery: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(t("Original prompt", "最初的题目")).foregroundStyle(.white.opacity(0.72))
                Text(chain.prompt).font(.title.bold()).foregroundStyle(PCColor.brightYellow)
                ForEach(chain.entries.indices, id: \.self) { index in
                    GamePlayerPill(player: player(index))
                    switch chain.entries[index] {
                    case .drawing(let drawing):
                        PartyDrawingPreview(strokes: drawing, label: player(index).name).frame(maxWidth: 300)
                    case .text(let caption):
                        Text(caption).font(.title2.bold()).multilineTextAlignment(.center)
                            .padding().frame(maxWidth: .infinity)
                            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 18))
                    }
                }
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .padding(16)
        }
        .foregroundStyle(.white)
        .gameActionFooter {
            Button(lastRound ? t("Finish", "完成") : t("Next round", "下一轮"), action: onFinish)
                .buttonStyle(GameRoundButtonStyle())
        }
    }
}
