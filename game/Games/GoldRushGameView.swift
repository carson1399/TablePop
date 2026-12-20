import AVFoundation
import SwiftUI
import WebKit

// MARK: - Gold Rush Main Entry (Solo Open-Source + 2P Same-Screen + 2–3P LAN)

struct GoldRushGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    enum LocalPlayStyle: String, CaseIterable, Identifiable {
        case solo
        case shared
        var id: String { rawValue }
    }

    @State private var isPlayingLocal: Bool = false
    @StateObject private var local = GoldRushEngine()
    @State private var deviceMode: GameDeviceMode
    @State private var localStyle: LocalPlayStyle = .solo
    @State private var course: GoldRushLocalCourse = .classic
    @State private var showRules: Bool = false
    @State private var pickingSeat: Int? = nil
    @State private var selectedP1Avatar: PlayerAvatar? = nil
    @State private var selectedP1Name: String? = nil
    @State private var selectedP2Avatar: PlayerAvatar? = nil
    @State private var selectedP2Name: String? = nil
    @State private var showExitConfirm: Bool = false
    @State private var lanLaunchIntent: LANRoomLaunchIntent? = nil

    private var lang: AppLanguage { store.settings.language }

    init(initialDeviceMode: GameDeviceMode = .singlePhone) {
        _deviceMode = State(initialValue: initialDeviceMode)
    }

    private var defaultP1: Player {
        store.players.first ?? Player(name: L10n.t("Player 1", "玩家 1", lang: lang), avatar: .king)
    }

    private var defaultP2: Player {
        if store.players.count >= 2 { return store.players[1] }
        return Player(name: L10n.t("Player 2", "玩家 2", lang: lang), avatar: .demon)
    }

    private var p1: Player {
        Player(name: selectedP1Name ?? defaultP1.name, avatar: selectedP1Avatar ?? defaultP1.avatar)
    }

    private var p2: Player {
        Player(name: selectedP2Name ?? defaultP2.name, avatar: selectedP2Avatar ?? defaultP2.avatar)
    }

    var body: some View {
        ZStack {
            (isPlayingLocal ? Color(hex: "3D2411") : GameSetupPalette.canvas)
                .ignoresSafeArea()

            if isPlayingLocal {
                GoldRushHostCanvas(engine: local) {
                    local.setPaused(true)
                    showExitConfirm = true
                }
                .onDisappear { local.stopLocalGame() }
            } else {
                setupView
            }
        }
        .statusBarHidden(isPlayingLocal)
        .fullScreenCover(isPresented: Binding(
            get: { lanLaunchIntent != nil },
            set: { if !$0 { lanLaunchIntent = nil } }
        )) {
            UniversalLANRoomView(
                initialGame: .goldRush,
                launchIntent: lanLaunchIntent ?? .directHostGoldRush
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .goldRush, showParallelLANRules: deviceMode == .multiPhoneLAN)
                .environmentObject(store)
        }
        .sheet(isPresented: Binding(
            get: { pickingSeat != nil },
            set: { if !$0 { pickingSeat = nil } }
        )) {
            let seat = pickingSeat ?? 1
            GoldRushMinerPickerSheet(
                title: localStyle == .solo
                    ? L10n.t("Choose Miner", "选择出战角色", lang: lang)
                    : (seat == 1 ? L10n.t("Choose 1P Miner", "选择 1P 角色", lang: lang) : L10n.t("Choose 2P Miner", "选择 2P 角色", lang: lang)),
                selectedAvatar: seat == 1 ? p1.avatar : p2.avatar,
                selectedName: seat == 1 ? p1.name : p2.name,
                roster: store.players,
                lang: lang
            ) { newName, newAvatar in
                if seat == 1 {
                    selectedP1Name = newName
                    selectedP1Avatar = newAvatar
                } else {
                    selectedP2Name = newName
                    selectedP2Avatar = newAvatar
                }
                pickingSeat = nil
            }
        }
        .alert(L10n.t("Leave Current Run?", "退出当前对局？", lang: lang), isPresented: $showExitConfirm) {
            Button(L10n.t("Keep Playing", "继续游戏", lang: lang), role: .cancel) {
                local.setPaused(false)
            }
            Button(L10n.t("Exit", "退出游戏", lang: lang), role: .destructive) {
                local.setPaused(false)
                local.stopLocalGame()
                isPlayingLocal = false
            }
        } message: {
            Text(L10n.t("Your current stage progress will be lost.", "退出后当前闯关进度将不会保留。", lang: lang))
        }
        #if DEBUG
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-shotGoldRushSolo") || args.contains("-shotGoldRushShop") {
                localStyle = .solo
                startLocal()
            } else if args.contains("-shotGoldRushDuel") {
                localStyle = .shared
                startLocal()
            }
        }
        #endif
    }

    // MARK: - Setup Page (Matches Single-Phone GameSetupPage 1:1)

    private var setupView: some View {
        GameSetupView(
            game: .goldRush,
            deviceMode: deviceMode,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            PlayModeSwitchBar(mode: $deviceMode, game: .goldRush)

            if deviceMode == .singlePhone {
                GameSetupOptions {
                    SetupOptionRow(icon: "person.2.fill", label: L10n.t("Players", "同屏人数", lang: lang)) {
                        Picker(L10n.t("Players", "同屏人数", lang: lang), selection: $localStyle) {
                            Text(L10n.t("Solo", "单人闯关", lang: lang)).tag(LocalPlayStyle.solo)
                            Text(L10n.t("2P Co-op", "双人同屏", lang: lang)).tag(LocalPlayStyle.shared)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 176)
                    }

                    GameSetupDivider()

                    SetupOptionRow(icon: "map.fill", label: L10n.t("Course", "关卡模式", lang: lang)) {
                        Picker(L10n.t("Course", "关卡模式", lang: lang), selection: $course) {
                            ForEach(GoldRushLocalCourse.allCases, id: \.self) { course in
                                Text(course.title(lang)).tag(course)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 176)
                    }
                    GameSetupDivider()

                    if localStyle == .solo {
                        Button {
                            SoundHapticsManager.shared.tap()
                            pickingSeat = 1
                        } label: {
                            HStack(spacing: 12) {
                                PlayerAvatarView(avatar: p1.avatar, size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L10n.t("Miner Character", "出战角色", lang: lang))
                                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                        .foregroundStyle(GameSetupPalette.text)
                                    Text(p1.name)
                                        .font(.system(.caption, design: .rounded).weight(.medium))
                                        .foregroundStyle(GameSetupPalette.secondaryText)
                                }
                                Spacer()
                                Text(L10n.t("Change", "更换", lang: lang))
                                    .font(.subheadline)
                                    .foregroundStyle(GameSetupPalette.secondaryText)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(GameSetupPalette.secondaryText)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        HStack(spacing: 10) {
                            Button {
                                SoundHapticsManager.shared.tap()
                                pickingSeat = 1
                            } label: {
                                minerSlot("1P", player: p1)
                            }
                            .buttonStyle(.plain)

                            Rectangle()
                                .fill(GameSetupPalette.divider)
                                .frame(width: 1, height: 32)

                            Button {
                                SoundHapticsManager.shared.tap()
                                pickingSeat = 2
                            } label: {
                                minerSlot("2P", player: p2)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                    }
                }
            } else {
                LANInlineSetupStrip { lanLaunchIntent = .finder }
            }
        } action: {
            Button {
                SoundHapticsManager.shared.tap()
                if deviceMode == .multiPhoneLAN {
                    lanLaunchIntent = .directHostGoldRush
                } else {
                    startLocal()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(actionButtonTitle)
                    Image(systemName: deviceMode == .multiPhoneLAN ? "dot.radiowaves.left.and.right" : "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
        }
    }

    private func minerSlot(_ seat: String, player: Player) -> some View {
        HStack(spacing: 8) {
            PlayerAvatarView(avatar: player.avatar, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(seat)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(GameSetupPalette.secondaryText)
                Text(player.name)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(GameSetupPalette.text)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(GameSetupPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var actionButtonTitle: String {
        if deviceMode == .multiPhoneLAN {
            return L10n.t("Host LAN Room", "创建联机房", lang: lang)
        }
        return L10n.t("Start Run", "开始闯关", lang: lang)
    }

    private func startLocal() {
        local.startLocal(players: localStyle == .solo ? [p1] : [p1, p2],
                         course: course, lang: lang)
        isPlayingLocal = true
    }
}

// MARK: - Embedded MIT Open-Source Gold Miner WKWebView (100% Offline + LAN Bridge)

private struct GoldRushHostCanvas: View {
    @ObservedObject var engine: GoldRushEngine
    var onLANRestart: ((String, Int) -> Void)? = nil
    let onExit: () -> Void

    var body: some View {
        GoldRushWebView(
            state: engine.buildStateDTO(forPlayerID: engine.hostPlayerID),
            onAction: { action, attempt, cast, angle, seat in
                guard let host = engine.hostPlayerID else { return }
                let second = seat == 1 && engine.miners.count == 2 && engine.miners[1].id == "p2"
                let pid = second ? engine.miners[1].id : host
                if action == "lobby" {
                    if engine.phase == .shop || engine.phase == .result { engine.returnToLobby() }
                    return
                }
                if action == "advance", engine.needsLANRestart {
                    onLANRestart?(pid, attempt)
                    return
                }
                engine.applyAction(action, playerID: pid, attempt: attempt, cast: cast, angle: angle)
            },
            onExit: onExit,
            localBlastID: engine.effects.last(where: { $0.kind == "blast" })?.id
        )
        .ignoresSafeArea()
    }
}

struct GoldRushWebView: UIViewRepresentable {
    @Environment(\.scenePhase) private var scenePhase

    let state: GoldRushStateDTO
    let onAction: (String, Int, Int, Double?, Int) -> Void
    let onExit: () -> Void
    var localBlastID: Int? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let ucc = WKUserContentController()
        ucc.add(WeakScriptMessageHandler(delegate: context.coordinator), name: "goldMiner")
        if let initJS = context.coordinator.buildInitScript() {
            let script = WKUserScript(source: initJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
            ucc.addUserScript(script)
        }
        config.userContentController = ucc

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.24, green: 0.14, blue: 0.07, alpha: 1)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsLinkPreview = false

        context.coordinator.webView = webView
        let html = GoldRushEngine.bundledClassicHTML()
        webView.loadHTMLString(html, baseURL: Bundle.main.bundleURL)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.pushLANState(state)
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stopLocalAudio()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "goldMiner")
        uiView.navigationDelegate = nil
    }

    final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
        weak var delegate: WKScriptMessageHandler?
        init(delegate: WKScriptMessageHandler) { self.delegate = delegate }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            delegate?.userContentController(userContentController, didReceive: message)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        private static let effectsKey = "goldRush.soundEffects"
        private static let musicKey = "goldRush.backgroundMusic"
        private let localAudio: GoldRushLocalAudio?
        private var effectsEnabled = UserDefaults.standard.object(forKey: effectsKey) as? Bool ?? SoundHapticsManager.shared.soundEnabled
        private var musicEnabled = UserDefaults.standard.object(forKey: musicKey) as? Bool ?? true
        var parent: GoldRushWebView
        weak var webView: WKWebView?
        private var isLoaded = false
        private var pendingLANState: GoldRushStateDTO?
        private let encoder = JSONEncoder()

        init(parent: GoldRushWebView) {
            self.parent = parent
            self.localAudio = parent.state.isLAN ? nil : GoldRushLocalAudio()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            if let pending = pendingLANState {
                pendingLANState = nil
                pushLANState(pending)
            }
        }

        func buildInitScript() -> String? {
            let avatars = GoldRushEngine.avatarBase64DataURLs()
            let keys = Set(parent.state.miners.map { $0.avatar.rawValue } + [PlayerAvatar.detective.rawValue])
            let payload: [String: Any] = [
                "lang": parent.state.lang,
                "avatars": avatars.filter { keys.contains($0.key) },
                "soundEffects": effectsEnabled,
                "music": musicEnabled,
                "usesNativeAudio": localAudio != nil
            ]
            guard let data = try? JSONSerialization.data(withJSONObject: payload),
                  let json = String(data: data, encoding: .utf8) else { return nil }
            return "if (window.initGoldMiner) { window.initGoldMiner(\(json)); }"
        }

        func pushLANState(_ state: GoldRushStateDTO) {
            guard isLoaded, let webView else {
                pendingLANState = state
                return
            }
            updateLocalAudio()
            guard let data = try? encoder.encode(state),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView.evaluateJavaScript("window.updateLANState(\(json));", completionHandler: nil)
        }

        private func updateLocalAudio() {
            localAudio?.update(
                phase: parent.state.phase,
                attempt: parent.state.attempt,
                blastID: parent.localBlastID,
                isActive: parent.scenePhase == .active,
                musicEnabled: musicEnabled,
                effectsEnabled: effectsEnabled
            )
        }

        func stopLocalAudio() {
            localAudio?.stop()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let dict = message.body as? [String: Any],
                  let type = dict["type"] as? String else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                switch type {
                case "exit":
                    if !self.parent.state.isLAN { self.stopLocalAudio() }
                    self.parent.onExit()
                case "audioPreferences":
                    if let effects = dict["effects"] as? Bool, let music = dict["music"] as? Bool {
                        UserDefaults.standard.set(effects, forKey: Self.effectsKey)
                        UserDefaults.standard.set(music, forKey: Self.musicKey)
                        self.effectsEnabled = effects
                        self.musicEnabled = music
                        self.updateLocalAudio()
                    }
                case "action":
                    if let action = dict["action"] as? String, let attempt = dict["attempt"] as? Int, let cast = dict["cast"] as? Int {
                        self.parent.onAction(action, attempt, cast, dict["angle"] as? Double, dict["seat"] as? Int ?? 0)
                    }
                case "haptic":
                    let kind = dict["kind"] as? String ?? "tap"
                    if kind == "success" {
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                    } else if kind == "boom" {
                        let gen = UIImpactFeedbackGenerator(style: .heavy)
                        gen.impactOccurred()
                    } else {
                        let gen = UIImpactFeedbackGenerator(style: .light)
                        gen.impactOccurred()
                    }
                default:
                    break
                }
            }
        }
    }
}

// Offline audio is played from the app bundle. LAN clients keep their existing Web Audio.
private final class GoldRushLocalAudio {
    private lazy var mining = Self.player("goldRush-mining", ext: "mp3", volume: 0.32, loops: -1)
    private lazy var shop = Self.player("goldRush-shop", ext: "wav", volume: 0.28, loops: -1)
    private lazy var blast = Self.player("goldRush-explosion", ext: "wav", volume: 0.88, loops: 0)
    private var currentMusic: AVAudioPlayer?
    private var attempt: Int?
    private var lastBlastID: Int?

    func update(phase: GoldRushPhase, attempt: Int, blastID: Int?, isActive: Bool,
                musicEnabled: Bool, effectsEnabled: Bool) {
        let track: AVAudioPlayer?
        switch phase {
        case .playing: track = mining
        case .shop: track = shop
        case .lobby, .result: track = nil
        }

        if currentMusic !== track {
            currentMusic?.stop()
            currentMusic = track
            currentMusic?.currentTime = 0
        }
        if isActive && musicEnabled {
            if let currentMusic, !currentMusic.isPlaying { currentMusic.play() }
        } else if currentMusic?.isPlaying == true {
            currentMusic?.pause()
        }

        if self.attempt != attempt {
            self.attempt = attempt
            lastBlastID = nil
        }
        if !isActive || !effectsEnabled, blast?.isPlaying == true {
            blast?.stop()
        }

        // A blast stays on several snapshots. Play it once, on the first snapshot that includes it.
        guard let blastID, blastID != lastBlastID else { return }
        lastBlastID = blastID
        guard isActive && effectsEnabled, let blast else { return }
        blast.currentTime = 0
        blast.play()
    }

    func stop() {
        currentMusic?.stop()
        currentMusic = nil
        blast?.stop()
    }

    private static func player(_ name: String, ext: String, volume: Float, loops: Int) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "GameSounds/GoldRush"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.numberOfLoops = loops
        player.volume = volume
        player.prepareToPlay()
        return player
    }
}

// MARK: - Multi-Phone LAN Host View (2–3 Players Real-Time Gold Rush)

struct GoldRushLANHostView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.scenePhase) private var scenePhase

    let initialHostName: String
    let onBackToHub: () -> Void

    @StateObject private var engine = GoldRushEngine()
    @State private var showExitConfirm = false
    @State private var showRules = false
    @State private var showPaywall = false
    @State private var paywallFromLimit = false
    @State private var pendingActionAfterUnlock: PendingUnlockAction = .none

    private enum PendingUnlockAction {
        case none, startFromLobby, restartFromResult(playerID: String, attempt: Int)
    }

    private var lang: AppLanguage { store.settings.language }
    private let goldStart = Color(hex: "FFD35E")
    private let goldInk = Color(hex: "1B1228")

    var body: some View {
        ZStack {
            GamePlayPalette.canvas.ignoresSafeArea()

            switch engine.phase {
            case .lobby:
                VStack(spacing: 0) {
                    topBar
                    lobbyView
                }
            case .playing, .shop, .result:
                GoldRushHostCanvas(
                    engine: engine,
                    onLANRestart: { playerID, attempt in
                        attemptRestart(playerID: playerID, attempt: attempt)
                    },
                    onExit: { showExitConfirm = true }
                )
            }
        }
        .statusBarHidden(engine.phase != .lobby)
        .onAppear {
            engine.startHosting(hostName: initialHostName, avatar: store.settings.lanAvatar, language: lang)
            #if DEBUG
            if let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-shotGoldRush=") })?
                .replacingOccurrences(of: "-shotGoldRush=", with: "") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    engine.debugSeatFakePlayers(["小美", "大鹏"])
                    if raw == "play" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            engine.startLANMatch()
                        }
                    }
                }
            }
            #endif
        }
        .onDisappear { engine.stopHosting() }
        .onChange(of: store.settings.language) { engine.updateLanguage($0) }
        .onChange(of: scenePhase) { if $0 == .active { engine.ensureServerHealthy() } }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .goldRush, showParallelLANRules: true).environmentObject(store)
        }
        .sheet(isPresented: $showPaywall, onDismiss: {
            let action = pendingActionAfterUnlock
            pendingActionAfterUnlock = .none
            guard store.isProUnlocked else { return }
            switch action {
            case .startFromLobby: attemptStartLANMatch()
            case let .restartFromResult(playerID, attempt):
                attemptRestart(playerID: playerID, attempt: attempt)
            case .none: break
            }
        }) {
            PremiumPaywallView(lanHostLimitReached: paywallFromLimit)
                .environmentObject(store)
                .presentationDetents([.large])
        }
        .alert(L10n.t("Close LAN Room?", "关闭联机房间？", lang: lang), isPresented: $showExitConfirm) {
            Button(L10n.t("Keep Open", "继续", lang: lang), role: .cancel) {}
            Button(L10n.t("Close Room", "关闭房间", lang: lang), role: .destructive) {
                engine.stopHosting()
                onBackToHub()
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                if engine.phase == .lobby && engine.miners.allSatisfy(\.isHostDevice) {
                    engine.stopHosting()
                    onBackToHub()
                } else {
                    showExitConfirm = true
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(GamePlayPalette.darkSurface, in: Circle())
            }
            .buttonStyle(PCPressButtonStyle())

            Spacer()

            Text(GameType.goldRush.localizedTitle(lang))
                .font(PCFont.display(20))
                .foregroundStyle(.white)

            Spacer()

            Button { showRules = true } label: {
                Image(systemName: "questionmark")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(GamePlayPalette.darkSurface, in: Circle())
            }
            .buttonStyle(PCPressButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var lobbyView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                LANRoomInviteCard(
                    roomCode: engine.roomCode,
                    hostName: engine.hostPlayerName,
                    joinURL: engine.joinURL,
                    errorMessage: engine.serverError,
                    lang: lang,
                    onRetry: engine.ensureServerHealthy
                )

                LANHostQuotaBanner(lang: lang) {
                    paywallFromLimit = !store.canHostLANMatch
                    pendingActionAfterUnlock = .none
                    showPaywall = true
                }

                // Seated Miners (clean borderless darkSurface)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.t("Miners", "已入座", lang: lang))
                            .font(PCFont.display(17))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(engine.miners.count) / \(GoldRushEngine.maxPlayers)")
                            .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(engine.miners.count >= 2 ? Color(hex: "38E0A8") : goldStart)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.07), in: Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 4)

                    ForEach(Array(engine.miners.enumerated()), id: \.element.id) { idx, m in
                        let online = m.isOnline(at: engine.heartbeatNow)
                        HStack(spacing: 12) {
                            ZStack(alignment: .bottomTrailing) {
                                PlayerAvatarView(avatar: m.avatar, size: 38)
                                Circle()
                                    .fill(online ? Color(hex: "38E0A8") : Color.white.opacity(0.32))
                                    .frame(width: 10, height: 10)
                                    .overlay { Circle().strokeBorder(GamePlayPalette.darkSurface, lineWidth: 2) }
                            }
                            Text(m.name)
                                .font(PCFont.heading(16))
                                .foregroundStyle(online ? .white : .white.opacity(0.45))
                                .lineLimit(1)
                            if m.isHostDevice {
                                Text(L10n.t("Host", "房主", lang: lang))
                                    .font(PCFont.title(11))
                                    .foregroundStyle(goldInk)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(goldStart, in: Capsule())
                            }
                            Spacer()
                            if m.isHostDevice {
                                LANProfileEditButton(
                                    name: m.name,
                                    roomNames: engine.miners.filter { !$0.isHostDevice }.map(\.name),
                                    avatar: m.avatar,
                                    onUpdate: engine.updateHostProfile
                                )
                            } else {
                                Button { engine.removePlayer(id: m.id) } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 19))
                                        .foregroundStyle(Color.white.opacity(0.30))
                                        .frame(width: 40, height: 40)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        if idx + 1 < engine.miners.count {
                            GameSetupDivider()
                        }
                    }
                }
                .padding(.bottom, 8)
                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("Casual Co-op", "休闲合作", lang: lang))
                        .font(PCFont.heading(16))
                        .foregroundStyle(goldStart)
                    Text(L10n.t("60s per stage · 3 shared lives", "每关 60 秒 · 全队共用 3 条命", lang: lang))
                        .font(PCFont.caption(13))
                        .foregroundStyle(.white.opacity(0.72))
                    Text(L10n.t("First goal $\(engine.stage.goal) · Shop after clearing",
                                "首关目标 $\(engine.stage.goal) · 达标后进商店", lang: lang))
                        .font(PCFont.caption(13))
                        .foregroundStyle(.white.opacity(0.72))
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                SoundHapticsManager.shared.tap()
                attemptStartLANMatch()
            } label: {
                HStack(spacing: 8) {
                    Text(engine.miners.count < 2
                         ? L10n.t("Need 2+ Players", "至少 2 人开始", lang: lang)
                         : L10n.t("Start Run", "开始闯关", lang: lang))
                    if engine.canStartLANMatch {
                        Image(systemName: store.canHostLANMatch ? "play.fill" : "crown.fill")
                    }
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(!engine.canStartLANMatch || engine.joinURL.isEmpty)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(GamePlayPalette.canvas)
        }
    }

    private func attemptRestart(playerID: String, attempt: Int) {
        guard !showPaywall, engine.canRestartLANRun(playerID: playerID, attempt: attempt) else { return }
        store.performLANStart({ engine.restartLANRun(playerID: playerID, attempt: attempt) }) {
            paywallFromLimit = true
            pendingActionAfterUnlock = .restartFromResult(playerID: playerID, attempt: attempt)
            showPaywall = true
        }
    }

    private func attemptStartLANMatch() {
        guard engine.phase == .lobby, engine.canStartLANMatch, !engine.joinURL.isEmpty else { return }
        store.performLANStart({ engine.startLANMatch() }) {
            paywallFromLimit = true
            pendingActionAfterUnlock = .startFromLobby
            showPaywall = true
        }
    }
}

// MARK: - Native iOS LAN Client View (Guest iPhones Joining a Gold Rush Room)

struct GoldRushLANClientPlayView: View {
    @ObservedObject var client: GoldRushLANClientController
    let lang: AppLanguage
    let onLeave: () -> Void

    @State private var showLeaveConfirm = false
    private let goldStart = Color(hex: "FFD35E")
    private let goldInk = Color(hex: "1B1228")

    var body: some View {
        ZStack {
            GamePlayPalette.canvas.ignoresSafeArea()

            if let st = client.state, st.phase != .lobby, !client.isDisconnected {
                GoldRushWebView(
                    state: st,
                    onAction: { action, attempt, cast, angle, _ in
                        client.sendAction(action, attempt: attempt, cast: cast, angle: angle)
                    },
                    onExit: { showLeaveConfirm = true }
                )
                .ignoresSafeArea()
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Button { showLeaveConfirm = true } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 18, weight: .black))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(GamePlayPalette.darkSurface, in: Circle())
                        }
                        .buttonStyle(PCPressButtonStyle())
                        Spacer()
                        Text("#\(client.state?.roomCode ?? "----")")
                            .font(PCFont.display(20)).monospacedDigit().foregroundStyle(.white)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 10)

                    if client.isDisconnected {
                        LANConnectionNotice(
                            reconnecting: client.isConnecting,
                            lang: lang,
                            onRetry: { Task { await client.reconnect() } },
                            onLeave: onLeave
                        )
                    }

                    if let st = client.state {
                        switch st.phase {
                        case .lobby:
                            clientLobby(st)
                        case .playing, .shop, .result:
                            EmptyView()
                        }
                    } else {
                        Spacer()
                        ProgressView().tint(.white)
                        Spacer()
                    }
                }
            }
        }
        .statusBarHidden(client.state != nil && client.state?.phase != .lobby)
        .alert(L10n.t("Leave This Room?", "退出当前房间？", lang: lang), isPresented: $showLeaveConfirm) {
            Button(L10n.t("Stay", "留下", lang: lang), role: .cancel) {}
            Button(L10n.t("Leave", "退出", lang: lang), role: .destructive) { onLeave() }
        }
    }

    private func clientLobby(_ st: GoldRushStateDTO) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    Image(decorative: "cover-goldRush")
                        .resizable().scaledToFill()
                        .frame(width: 72, height: 90)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(GameType.goldRush.localizedTitle(lang))
                            .font(PCFont.display(22))
                            .foregroundStyle(.white)
                        Text(L10n.t("Co-op", "合作闯关", lang: lang) + " · " + st.difficulty.title(lang))
                            .font(PCFont.heading(14)).foregroundStyle(.white)
                        Text(st.mapMode.title(lang) + " · \(st.duration)s")
                            .font(PCFont.heading(13.5))
                            .foregroundStyle(goldStart)
                        HStack(spacing: 6) {
                            Circle().fill(Color(hex: "38E0A8")).frame(width: 7, height: 7)
                            Text(L10n.t("Waiting for host to start", "等待房主开始闯关", lang: lang))
                                .font(PCFont.caption(12.5))
                                .foregroundStyle(.white.opacity(0.62))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.t("Miners", "已入座", lang: lang))
                            .font(PCFont.display(17))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(st.miners.count) / \(GoldRushEngine.maxPlayers)")
                            .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(Color(hex: "38E0A8"))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.07), in: Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 4)

                    ForEach(Array(st.miners.enumerated()), id: \.element.id) { idx, m in
                        HStack(spacing: 12) {
                            PlayerAvatarView(avatar: m.avatar, size: 38)
                            Text(m.id == st.playerId ? "\(m.name) \(L10n.t("(You)", "（我）", lang: lang))" : m.name)
                                .font(PCFont.heading(16))
                                .foregroundStyle(.white)
                            Spacer()
                            if m.id == st.playerId {
                                LANProfileEditButton(
                                    name: m.name,
                                    roomNames: st.miners.filter { $0.id != m.id }.map(\.name),
                                    avatar: m.avatar,
                                    saveGuest: client.updateProfile
                                )
                            } else if m.isHost {
                                Text(L10n.t("Host", "房主", lang: lang))
                                    .font(PCFont.title(11))
                                    .foregroundStyle(goldInk)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(goldStart, in: Capsule())
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        if idx + 1 < st.miners.count {
                            GameSetupDivider()
                        }
                    }
                }
                .padding(.bottom, 8)
                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .padding(.horizontal, 16)
        }
    }
}

// MARK: - Single-Phone Miner Character Picker (Direct 1-Tap Switching)

private struct GoldRushMinerPickerSheet: View {
    let title: String
    let selectedAvatar: PlayerAvatar
    let selectedName: String
    let roster: [Player]
    let lang: AppLanguage
    let onSelect: (String, PlayerAvatar) -> Void

    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if roster.count > 1 {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.t("Party Players", "玩家列表", lang: lang))
                                .font(.system(.footnote, design: .rounded).weight(.semibold))
                                .foregroundStyle(GameSetupPalette.secondaryText)
                                .padding(.horizontal, 4)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(roster) { player in
                                        let isCurrent = player.name == selectedName && player.avatar == selectedAvatar
                                        Button {
                                            SoundHapticsManager.shared.tap()
                                            onSelect(player.name, player.avatar)
                                        } label: {
                                            HStack(spacing: 8) {
                                                PlayerAvatarView(avatar: player.avatar, size: 30)
                                                Text(player.name)
                                                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                                    .foregroundStyle(GameSetupPalette.text)
                                                    .lineLimit(1)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(GameSetupPalette.panel, in: Capsule())
                                            .overlay(
                                                Capsule()
                                                    .stroke(isCurrent ? Color(hex: "F59E0B") : GameSetupPalette.outline,
                                                            lineWidth: isCurrent ? 2 : 1)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.t("Characters", "选择角色形象", lang: lang))
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(GameSetupPalette.secondaryText)
                            .padding(.horizontal, 4)

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(PlayerAvatar.allCases) { avatar in
                                let isSelected = avatar == selectedAvatar
                                Button {
                                    SoundHapticsManager.shared.tap()
                                    onSelect(selectedName, avatar)
                                } label: {
                                    ZStack(alignment: .topTrailing) {
                                        PlayerAvatarView(avatar: avatar, size: 62)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 10)
                                            .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                    .stroke(isSelected ? Color(hex: "F59E0B") : GameSetupPalette.outline,
                                                            lineWidth: isSelected ? 2.5 : 1)
                                            )
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 18))
                                                .foregroundStyle(Color(hex: "F59E0B"), .white)
                                                .offset(x: -6, y: 6)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(GameSetupPalette.canvas.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.t("Done", "完成", lang: lang)) { dismiss() }
                        .font(.system(.body, design: .rounded).weight(.semibold))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
