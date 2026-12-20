import SwiftUI
import Combine

struct HotPotatoGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum DurationPreset: String, CaseIterable {
        case fast   = "10–25s"
        case medium = "15–40s"
        case long   = "20–60s"

        var range: ClosedRange<Double> {
            switch self {
            case .fast:   return 10...25
            case .medium: return 15...40
            case .long:   return 20...60
            }
        }
    }

    enum Phase {
        case setup
        case ticking
        case exploded
    }

    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var durationPreset: DurationPreset = .fast
    @State private var currentPrompt: TextPromptItem = QuestionBank.hotPotatoPrompts[0]

    @State private var totalHiddenDuration: Double = 15
    @State private var elapsed: Double = 0
    @State private var startedAt: TimeInterval = 0
    @State private var pausedAt: TimeInterval?
    @State private var passCount: Int = 0
    @State private var bounceToggle: Bool = false
    @State private var caughtPlayerID: UUID?
    @State private var caughtCounts: [UUID: Int] = [:]
    @State private var showRules: Bool = false
    @State private var showPlayersSheet = false

    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()
    @State private var tickStep: Int = 0

    private var lang: AppLanguage { store.settings.language }

    private var urgencyRatio: Double {
        guard totalHiddenDuration > 0 else { return 0 }
        return min(max(elapsed / totalHiddenDuration, 0), 1)
    }

    init(selectedPackId: String) {
        _selectedPackId = State(initialValue: selectedPackId)
    }

    private var immersive: Bool { phase == .ticking }
    private var shouldPauseTimer: Bool { scenePhase != .active || showRules }
    private var isTimerRunning: Bool { phase == .ticking && !shouldPauseTimer && pausedAt == nil }

    var body: some View {
        ZStack {
            backgroundSurface
                .ignoresSafeArea()

            VStack(spacing: 14) {
                if phase != .setup {
                    GameTopBar(
                        title: GameType.hotPotato.localizedTitle(lang),
                        subtitle: nil,
                        onBack: {
                            phase = .setup
                        },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:    setupView
                case .ticking:  tickingView
                case .exploded: explodedView
                }
            }
        }
        .statusBarHidden(immersive)
        .onReceive(ticker) { _ in
            guard isTimerRunning else { return }
            elapsed = ProcessInfo.processInfo.systemUptime - startedAt
            if elapsed >= totalHiddenDuration {
                explode()
                return
            }
            tickStep += 1

            let intervalSteps = urgencyRatio > 0.72 ? 1 : (urgencyRatio > 0.42 ? 2 : 4)
            if tickStep % intervalSteps == 0 {
                if !reduceMotion {
                    withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) {
                        bounceToggle.toggle()
                    }
                }
                if urgencyRatio > 0.72 {
                    SoundHapticsManager.shared.urgentTick()
                } else {
                    SoundHapticsManager.shared.tick()
                }
            }
        }
        .onChange(of: shouldPauseTimer, perform: updateTimerPause)
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .hotPotato).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet()
        }
    }

    private var backgroundSurface: Color {
        switch phase {
        case .exploded: return GamePlayPalette.canvas
        case .ticking:  return GamePlayPalette.canvas
        case .setup:    return GameSetupPalette.canvas
        }
    }

    private var setupView: some View {
        GameSetupView(
            game: .hotPotato,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            GameSetupOptions {
                GamePlayerSetupRow(minimum: GameType.hotPotato.minPlayers) { showPlayersSheet = true }
                GameSetupDivider()
                SetupOptionRow(icon: "timer", label: L10n.t("Random Fuse", "随机引线时长", lang: lang)) {
                    Picker(L10n.t("Fuse", "引线时长", lang: lang), selection: $durationPreset) {
                        ForEach(DurationPreset.allCases, id: \.self) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 195)
                }
            }

            PackPickerSection(packs: QuestionBank.packs(for: .hotPotato), selectedPackId: $selectedPackId)

            Text(L10n.t(
                "Exact countdown is hidden — listen to the heartbeat and pass fast!",
                "准确剩余时间已隐藏 —— 听心跳声越来越快，赶紧传走手机！",
                lang: lang
            ))
                .font(PCFont.caption(13))
                .foregroundStyle(GameSetupPalette.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        } action: {
            Button {
                startRound(resetCounts: true)
            } label: {
                HStack {
                    Text(L10n.t("Start Round", "开始本轮", lang: lang))
                    Image(systemName: "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(store.players.count < GameType.hotPotato.minPlayers || !store.isPackPlayable(id: selectedPackId))
        }
    }

    private var tickingView: some View {
        let urgent = urgencyRatio > 0.72

        return GameRoundLayout { height in
            GamePromptCard(text: PromptTranslator.textPrompt(currentPrompt, lang: lang),
                           fill: urgent ? GamePlayPalette.cleanPink : GamePlayPalette.cleanMint,
                           minimumHeight: height) {
                Image(systemName: urgent ? "flame.fill" : "timer")
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(urgent ? GamePlayPalette.dangerInk : GamePlayPalette.cardInk)
                    .scaleEffect(reduceMotion ? 1 : (bounceToggle ? 1.12 : 0.94))
                    .accessibilityHidden(true)
                GameRoundBadge(text: L10n.t("Passes · \(passCount)", "已传 \(passCount) 次", lang: lang))
            } detail: {
                Text(urgent
                     ? L10n.t("About to blow!", "马上要炸了！", lang: lang)
                     : L10n.t("Say one & pass", "说一个，快传", lang: lang))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(urgent ? GamePlayPalette.dangerInk : GamePlayPalette.cardSubInk)
            }
        } actions: {
            Button {
                guard isTimerRunning else { return }
                guard ProcessInfo.processInfo.systemUptime - startedAt < totalHiddenDuration else {
                    explode()
                    return
                }
                SoundHapticsManager.shared.tap()
                passCount += 1
            } label: {
                Label(L10n.t("Pass", "传给下一位", lang: lang), systemImage: "arrow.right")
            }
            .buttonStyle(GameRoundButtonStyle())
        }
    }

    private var explodedView: some View {
        let promptText = PromptTranslator.textPrompt(currentPrompt, lang: lang)
        return VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text(L10n.t("BOOM!", "砰！炸了！", lang: lang))
                    .font(PCFont.display(48))
                    .foregroundStyle(GamePlayPalette.cleanPink)

                Text(L10n.t("Who got caught?", "在谁手里炸了？", lang: lang))
                    .font(PCFont.heading(18))
                    .foregroundStyle(.white)

                Text(L10n.t("\(passCount) passes · \(promptText)", "传递 \(passCount) 次 · \(promptText)", lang: lang))
                    .font(PCFont.caption(14))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .padding(.top, 6)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 9) {
                    ForEach(store.players) { player in
                        let selected = caughtPlayerID == player.id
                        Button {
                            SoundHapticsManager.shared.tap()
                            guard !selected else { return }
                            if let previous = caughtPlayerID {
                                caughtCounts[previous, default: 1] -= 1
                            }
                            caughtCounts[player.id, default: 0] += 1
                            caughtPlayerID = player.id
                        } label: {
                            HStack(spacing: 12) {
                                PlayerAvatarView(avatar: player.avatar, size: 38, isCaught: selected)
                                Text(player.name)
                                    .font(PCFont.heading(17))
                                    .foregroundStyle(selected ? GamePlayPalette.cardInk : .white)
                                Spacer()
                                if let losses = caughtCounts[player.id], losses > 0 {
                                    Text(L10n.t("\(losses)x", "中招 \(losses) 次", lang: lang))
                                        .font(PCFont.caption(12))
                                        .foregroundStyle(selected ? GamePlayPalette.cardInk : GamePlayPalette.cleanPink)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(selected ? GamePlayPalette.cardTileFill : GamePlayPalette.cleanPink.opacity(0.18)))
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(selected ? player.avatar.cardColor : GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
            }

            VStack(spacing: 10) {
                Button(L10n.t("Next Round", "再来一轮", lang: lang)) { startRound(resetCounts: false) }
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

    private func startRound(resetCounts: Bool = false) {
        guard store.players.count >= GameType.hotPotato.minPlayers, store.isPackPlayable(id: selectedPackId) else { return }
        let pool = QuestionBank.hotPotatoPrompts.filter { $0.packId == selectedPackId }
        guard let chosen = store.drawUnseen(pool, count: 1).first else { return }
        SoundHapticsManager.shared.tap()
        if resetCounts { caughtCounts = [:] }
        currentPrompt = chosen
        store.markSeen(chosen.id)
        totalHiddenDuration = Double.random(in: durationPreset.range)
        startedAt = ProcessInfo.processInfo.systemUptime
        pausedAt = shouldPauseTimer ? startedAt : nil
        elapsed = 0
        bounceToggle = false
        passCount = 0
        tickStep = 0
        phase = .ticking
    }

    private func updateTimerPause(_ isPaused: Bool) {
        guard phase == .ticking else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if isPaused {
            pausedAt = pausedAt ?? now
        } else if let pausedAt {
            startedAt += now - pausedAt
            self.pausedAt = nil
        }
    }

    private func explode() {
        SoundHapticsManager.shared.roundImpact(.hotPotato)
        caughtPlayerID = nil
        phase = .exploded
    }
}
