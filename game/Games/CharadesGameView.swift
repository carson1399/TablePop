import SwiftUI
import Combine
import CoreMotion

final class CharadesMotionController: ObservableObject {
    private let manager = CMMotionManager()
    private var canTrigger = false
    var isAvailable: Bool { manager.isAccelerometerAvailable }

    func start(onCorrect: @escaping () -> Void, onPass: @escaping () -> Void) {
        guard manager.isAccelerometerAvailable else { return }
        manager.accelerometerUpdateInterval = 0.08
        canTrigger = false

        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let z = data?.acceleration.z else { return }
            if self.canTrigger {
                if z > 0.68 {
                    self.canTrigger = false
                    onCorrect()
                } else if z < -0.68 {
                    self.canTrigger = false
                    onPass()
                }
            } else if abs(z) < 0.30 {
                self.canTrigger = true
            }
        }
    }

    func stop() {
        manager.stopAccelerometerUpdates()
    }
}

struct CharadesResultItem: Identifiable {
    let id = UUID()
    let word: String
    let correct: Bool
}

struct CharadesGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Phase {
        case setup
        case countdown(Int)
        case playing
        case summary
    }

    @StateObject private var motion = CharadesMotionController()
    @State private var phase: Phase = .setup
    @State private var selectedPackId: String
    @State private var roundDuration: Int = 60
    @State private var teamMode: Bool = false
    @State private var tiltEnabled: Bool = true
    @State private var activeTeam: Int = 1
    @State private var teamAScore: Int = 0
    @State private var teamBScore: Int = 0

    @State private var words: [TextPromptItem] = []
    @State private var currentWordIndex: Int = 0
    @State private var timeRemaining: Int = 60
    @State private var deadline: TimeInterval = 0
    @State private var suspendedAt: TimeInterval?
    @State private var roundResults: [CharadesResultItem] = []
    @State private var flashColor: Color? = nil
    @State private var showRules: Bool = false

    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    private var lang: AppLanguage { store.settings.language }
    private var useTilt: Bool { tiltEnabled && motion.isAvailable }
    private var isCompact: Bool { verticalSizeClass == .compact }

    init(selectedPackId: String) {
        _selectedPackId = State(initialValue: selectedPackId)
    }

    private var isSetup: Bool {
        if case .setup = phase { return true }
        return false
    }

    private var immersive: Bool {
        if case .playing = phase { return true }
        return false
    }

    var body: some View {
        ZStack {
            backgroundSurface
                .ignoresSafeArea()

            VStack(spacing: 14) {
                if !isSetup {
                    GameTopBar(
                        title: GameType.charades.localizedTitle(lang),
                        subtitle: topSubtitle,
                        onBack: {
                            motion.stop()
                            phase = .setup
                        },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:
                    setupView
                case .countdown(let sec):
                    countdownView(sec)
                case .playing:
                    playingView
                case .summary:
                    summaryView
                }
            }
        }
        .statusBarHidden(immersive)
        .onReceive(timer) { _ in
            guard scenePhase == .active, !showRules else { return }
            let remaining = max(0, Int(ceil(deadline - ProcessInfo.processInfo.systemUptime)))
            switch phase {
            case .countdown(let sec):
                guard remaining != sec else { return }
                if remaining > 0 {
                    SoundHapticsManager.shared.tick()
                    phase = .countdown(remaining)
                } else {
                    SoundHapticsManager.shared.success()
                    beginPlayingRound()
                }
            case .playing:
                if remaining != timeRemaining {
                    timeRemaining = remaining
                    if timeRemaining <= 5 && timeRemaining > 0 {
                        SoundHapticsManager.shared.urgentTick()
                    } else if timeRemaining == 0 {
                        finishRound()
                    }
                }
            default:
                break
            }
        }
        .onChange(of: scenePhase) { _ in syncPause() }
        .onChange(of: showRules) { _ in syncPause() }
        .onDisappear { motion.stop() }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .charades).environmentObject(store)
        }
    }

    private var backgroundSurface: Color {
        isSetup ? GameSetupPalette.canvas : GamePlayPalette.canvas
    }

    private var topSubtitle: String? {
        switch phase {
        case .setup:   return GameType.charades.localizedTagline(lang)
        case .playing: return teamMode
            ? L10n.t("Team \(activeTeam == 1 ? "A" : "B")", "\(activeTeam == 1 ? "A" : "B") 队", lang: lang)
            : nil
        default:       return nil
        }
    }

    private var setupView: some View {
        GameSetupView(
            game: .charades,
            onBack: {
                motion.stop()
                dismiss()
            },
            onShowRules: { showRules = true }
        ) {
            GameSetupOptions {
                SetupOptionRow(icon: "timer", label: L10n.t("Round Timer", "单轮倒计时", lang: lang)) {
                    Picker(L10n.t("Round Timer", "单轮倒计时", lang: lang), selection: $roundDuration) {
                        Text(L10n.t("30s", "30 秒", lang: lang)).tag(30)
                        Text(L10n.t("60s", "60 秒", lang: lang)).tag(60)
                        Text(L10n.t("90s", "90 秒", lang: lang)).tag(90)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }
                GameSetupDivider()
                SetupOptionRow(icon: "person.3.fill", label: L10n.t("Team Mode (A vs B)", "团队对抗（A 队 vs B 队）", lang: lang)) {
                    Toggle(L10n.t("Team Mode", "分队模式", lang: lang), isOn: $teamMode)
                        .labelsHidden()
                        .tint(GameSetupPalette.toggle)
                }
                GameSetupDivider()
                SetupOptionRow(icon: "iphone.gen3.radiowaves.left.and.right", label: L10n.t("Tilt Motion Controls", "倾斜体感判定", lang: lang)) {
                    Toggle(L10n.t("Tilt Motion Controls", "倾斜体感判定", lang: lang),
                           isOn: motion.isAvailable ? $tiltEnabled : .constant(false))
                        .labelsHidden()
                        .tint(GameSetupPalette.toggle)
                        .disabled(!motion.isAvailable)
                }
            }

            if !motion.isAvailable {
                Text(L10n.t("Use the Correct and Pass buttons on this device.", "此设备可用「猜对了」和「跳过」按钮。", lang: lang))
                    .font(PCFont.caption(13))
                    .foregroundStyle(GameSetupPalette.secondaryText)
            }

            PackPickerSection(packs: QuestionBank.packs(for: .charades), selectedPackId: $selectedPackId)
        } action: {
            Button {
                activeTeam = 1
                teamAScore = 0
                teamBScore = 0
                prepareWords()
            } label: {
                HStack {
                    Text(L10n.t("Start Game", "开始游戏", lang: lang))
                    Image(systemName: "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(!store.isPackPlayable(id: selectedPackId))
        }
    }

    private func countdownView(_ sec: Int) -> some View {
        VStack(spacing: isCompact ? 10 : 22) {
            Spacer()
            Text(L10n.t("Hold on Forehead", "举在额头前", lang: lang))
                .font(PCFont.display(26))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Text("\(sec)")
                .font(PCFont.display(isCompact ? 72 : 108))
                .foregroundStyle(PCColor.brightYellow)
                .monospacedDigit()

            Text(L10n.t("Face screen to friends", "屏幕面向朋友", lang: lang))
                .font(PCFont.body(15))
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
    }

    private var playingView: some View {
        let currentWord = words.indices.contains(currentWordIndex)
            ? PromptTranslator.textPrompt(words[currentWordIndex], lang: lang)
            : L10n.t("ALL DONE!", "全部猜完！", lang: lang)

        return GameRoundLayout { height in
            GamePromptCard(text: currentWord, fill: flashColor ?? GamePlayPalette.cleanMint, minimumHeight: height, textScale: 1.35) {
                HStack(spacing: 8) {
                    GameRoundBadge(text: L10n.t("Score · \(roundResults.filter(\.correct).count)", "得分 · \(roundResults.filter(\.correct).count)", lang: lang))
                    Label(String(format: "%d:%02d", timeRemaining / 60, timeRemaining % 60), systemImage: "timer")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(timeRemaining <= 10 ? .white : GamePlayPalette.cardInk)
                        .monospacedDigit()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(timeRemaining <= 10 ? GamePlayPalette.dangerInk : GamePlayPalette.cardTileFill, in: Capsule())
                }
            } detail: {
                if useTilt && !isCompact {
                    Text(L10n.t("Tilt down: Correct · Tilt up: Pass", "下倾猜对 · 上仰跳过", lang: lang))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(GamePlayPalette.cardSubInk)
                }
            }
        } actions: {
            HStack(spacing: 10) {
                Button {
                    recordAnswer(correct: false)
                } label: {
                    Label(L10n.t("Pass", "跳过", lang: lang), systemImage: "forward.end")
                }
                .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                Button {
                    recordAnswer(correct: true)
                } label: {
                    Label(L10n.t("Correct", "猜对了", lang: lang), systemImage: "checkmark")
                }
                .buttonStyle(GameRoundButtonStyle(fill: .white))
            }
        }
        .id(currentWordIndex)
    }

    private var summaryView: some View {
        let correctCount = roundResults.filter(\.correct).count

        return VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(timeRemaining == 0 ? L10n.t("Time's Up!", "时间到！", lang: lang) : L10n.t("All Done!", "全部猜完！", lang: lang))
                    .font(PCFont.display(32))
                    .foregroundStyle(.white)
                Text(L10n.t("\(correctCount) Correct", "猜对 \(correctCount) 个", lang: lang))
                    .font(PCFont.heading(20))
                    .foregroundStyle(GamePlayPalette.cleanMint)

                if teamMode {
                    HStack(spacing: 20) {
                        Text(L10n.t("Team A: \(teamAScore)", "A 队：\(teamAScore)", lang: lang))
                            .font(PCFont.heading(16))
                            .foregroundStyle(PCColor.brightYellow)
                        Text(L10n.t("Team B: \(teamBScore)", "B 队：\(teamBScore)", lang: lang))
                            .font(PCFont.heading(16))
                            .foregroundStyle(GamePlayPalette.cleanPink)
                    }
                    .padding(.top, 4)
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    ForEach(roundResults) { item in
                        HStack {
                            Text(item.word)
                                .font(PCFont.heading(17))
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: item.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(item.correct ? GamePlayPalette.cleanMint : GamePlayPalette.cleanPink)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(.horizontal, 20)
            }

            VStack(spacing: 10) {
                Button(teamMode
                       ? L10n.t("Next Team", "换下一队", lang: lang)
                       : L10n.t("Play Again", "再来一轮", lang: lang)) {
                    if teamMode { activeTeam = activeTeam == 1 ? 2 : 1 }
                    prepareWords()
                }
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

    private func prepareWords() {
        guard store.isPackPlayable(id: selectedPackId) else { return }
        let pool = QuestionBank.charadesWords.filter { $0.packId == selectedPackId }
        words = store.drawUnseen(pool, count: pool.count)
        guard !words.isEmpty else { return }
        SoundHapticsManager.shared.tap()
        currentWordIndex = 0
        roundResults = []
        timeRemaining = roundDuration
        suspendedAt = nil
        deadline = ProcessInfo.processInfo.systemUptime + 3
        phase = .countdown(3)
    }

    private func beginPlayingRound() {
        deadline = ProcessInfo.processInfo.systemUptime + Double(roundDuration)
        store.markSeen(words[currentWordIndex].id)
        phase = .playing
        startMotion()
    }

    private func startMotion() {
        if useTilt {
            motion.start(
                onCorrect: { recordAnswer(correct: true) },
                onPass: { recordAnswer(correct: false) }
            )
        }
    }

    private func syncPause() {
        switch phase {
        case .countdown, .playing:
            let now = ProcessInfo.processInfo.systemUptime
            if scenePhase != .active || showRules {
                if suspendedAt == nil { suspendedAt = now }
                motion.stop()
            } else if let suspendedAt {
                deadline += now - suspendedAt
                self.suspendedAt = nil
                if case .playing = phase { startMotion() }
            }
        default:
            break
        }
    }

    private func recordAnswer(correct: Bool) {
        guard case .playing = phase, suspendedAt == nil, words.indices.contains(currentWordIndex) else { return }
        guard ProcessInfo.processInfo.systemUptime < deadline else {
            timeRemaining = 0
            finishRound()
            return
        }
        let wordItem = words[currentWordIndex]
        roundResults.append(CharadesResultItem(word: PromptTranslator.textPrompt(wordItem, lang: lang), correct: correct))

        triggerFlash(Color(hex: correct ? "6CE8A7" : "FF94AE"))

        if currentWordIndex + 1 < words.count {
            SoundHapticsManager.shared.roundResult(.charades, feedback: correct ? .success : .miss)
            currentWordIndex += 1
            store.markSeen(words[currentWordIndex].id)
        } else {
            finishRound()
        }
    }

    private func finishRound() {
        motion.stop()
        SoundHapticsManager.shared.timeUp(for: .charades)
        let pts = roundResults.filter(\.correct).count
        if teamMode {
            if activeTeam == 1 { teamAScore += pts } else { teamBScore += pts }
        }
        phase = .summary
    }

    private func triggerFlash(_ color: Color) {
        guard !reduceMotion else { return }
        withAnimation(.easeIn(duration: 0.12)) { flashColor = color }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.easeOut(duration: 0.2)) { flashColor = nil }
        }
    }
}
