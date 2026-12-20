import SwiftUI

struct BalloonPopGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum PlayMode: String, CaseIterable {
        case turns
        case freePass

        func title(_ lang: AppLanguage) -> String {
            switch self {
            case .turns:    return L10n.t("Turns", "轮流模式", lang: lang)
            case .freePass: return L10n.t("Free Pass", "自由传玩", lang: lang)
            }
        }
    }

    enum RiskLevel: String, CaseIterable {
        case chill
        case classic
        case spicy

        func title(_ lang: AppLanguage) -> String {
            switch self {
            case .chill:   return L10n.t("Chill", "轻松", lang: lang)
            case .classic: return L10n.t("Classic", "经典", lang: lang)
            case .spicy:   return L10n.t("Spicy", "高危", lang: lang)
            }
        }

        /// Weighted random pop threshold:
        /// mostly lets the balloon grow huge (including 50-60+ pump nail-biters),
        /// while still keeping early surprise pops possible.
        func rollPopLimit() -> Int {
            let roll = Double.random(in: 0..<1)
            switch self {
            case .chill:
                if roll < 0.08 { return Int.random(in: 16...24) }      // Early surprise
                if roll < 0.25 { return Int.random(in: 25...36) }      // Medium
                if roll < 0.70 { return Int.random(in: 37...52) }      // Huge suspense
                return Int.random(in: 53...68)                         // Extreme 50-60+ nail-biter
            case .classic:
                if roll < 0.10 { return Int.random(in: 12...18) }      // Early surprise
                if roll < 0.30 { return Int.random(in: 19...30) }      // Medium
                if roll < 0.75 { return Int.random(in: 31...49) }      // Huge suspense
                return Int.random(in: 50...62)                         // Extreme 50-60+ nail-biter
            case .spicy:
                if roll < 0.15 { return Int.random(in: 8...13) }       // Early surprise
                if roll < 0.45 { return Int.random(in: 14...24) }      // Medium
                if roll < 0.85 { return Int.random(in: 25...38) }      // Huge suspense
                return Int.random(in: 39...52)                         // Rare miracle tension
            }
        }

        /// Reference ceiling for visual stress progression (keeps exact burst threshold secret).
        var visualCeiling: Double {
            switch self {
            case .chill:   return 44.0
            case .classic: return 34.0
            case .spicy:   return 24.0
            }
        }
    }

    enum Phase: Equatable {
        case setup
        case playing
        case popped
    }

    @State private var phase: Phase = .setup
    @State private var playMode: PlayMode = .turns
    @State private var riskLevel: RiskLevel = .classic
    @State private var minPumpsPerTurn: Int = 1
    @State private var drawDareOnPop: Bool = true

    @State private var totalPumps: Int = 0
    @State private var turnPumps: Int = 0
    @State private var hiddenPopLimit: Int = 15
    @State private var currentPlayerIndex: Int = 0
    @State private var victimPlayer: Player? = nil
    @State private var currentDare: TruthOrDareItem? = nil

    @State private var isPopped: Bool = false
    @State private var pumpBounce: CGFloat = 0
    @State private var puffRingScale: CGFloat = 0.7
    @State private var puffRingOpacity: Double = 0
    @State private var burstProgress: CGFloat = 0
    @State private var popFlashOpacity: Double = 0
    @State private var tremblePhase: Bool = false

    @State private var showRules: Bool = false
    @State private var showPlayersSheet: Bool = false

    private var lang: AppLanguage { store.settings.language }

    private var currentPlayer: Player {
        let list = store.players
        guard !list.isEmpty else { return Player(name: "Player 1", colorTheme: .pink, avatar: .skater) }
        return list[currentPlayerIndex % list.count]
    }

    private var nextPlayerName: String {
        let list = store.players
        guard list.count > 1 else { return L10n.t("Next", "下一位", lang: lang) }
        return list[(currentPlayerIndex + 1) % list.count].name
    }

    /// Organic perceived stress curve (0.0 -> 1.0) without exposing exact secret pop limit
    private var perceivedStress: Double {
        min(1.0, Double(totalPumps) / riskLevel.visualCeiling)
    }

    private var canPass: Bool {
        turnPumps >= minPumpsPerTurn && !isPopped
    }

    var body: some View {
        ZStack {
            if phase == .setup {
                GameSetupPalette.canvas.ignoresSafeArea()
            } else {
                GamePlayPalette.canvas.ignoresSafeArea()
            }

            VStack(spacing: 12) {
                if phase != .setup {
                    GameTopBar(
                        title: GameType.balloonPop.localizedTitle(lang),
                        onBack: { phase = .setup },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:   setupView
                case .playing: playingView
                case .popped:  poppedView
                }
            }

            Color(hex: "FF5C9E")
                .opacity(popFlashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .statusBarHidden(phase == .playing)
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .balloonPop).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet().environmentObject(store)
        }
    }

    // MARK: - Setup

    private var setupView: some View {
        GameSetupView(
            game: .balloonPop,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            GameSetupOptions {
                SetupOptionRow(icon: "person.2.fill", label: L10n.t("Mode", "玩法模式", lang: lang)) {
                    Picker(L10n.t("Mode", "玩法模式", lang: lang), selection: $playMode) {
                        ForEach(PlayMode.allCases, id: \.self) { m in
                            Text(m.title(lang)).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 174)
                }

                if playMode == .turns {
                    GameSetupDivider()
                    GamePlayerSetupRow(minimum: GameType.balloonPop.minPlayers) { showPlayersSheet = true }
                }

                GameSetupDivider()
                SetupOptionRow(icon: "gauge.with.needle.fill", label: L10n.t("Risk Level", "爆裂风险", lang: lang)) {
                    Picker(L10n.t("Risk Level", "爆裂风险", lang: lang), selection: $riskLevel) {
                        ForEach(RiskLevel.allCases, id: \.self) { level in
                            Text(level.title(lang)).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 174)
                }

                GameSetupDivider()
                SetupOptionRow(icon: "wind", label: L10n.t("Min Pumps", "每轮最少", lang: lang)) {
                    Picker(L10n.t("Min Pumps", "每轮最少", lang: lang), selection: $minPumpsPerTurn) {
                        Text(L10n.t("1x", "1 下", lang: lang)).tag(1)
                        Text(L10n.t("2x", "2 下", lang: lang)).tag(2)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 152)
                }

                GameSetupDivider()
                SetupOptionRow(icon: "flame.fill", label: L10n.t("Draw Dare on Pop", "炸了自动抽惩罚", lang: lang)) {
                    Toggle(L10n.t("Draw Dare on Pop", "炸了自动抽惩罚", lang: lang), isOn: $drawDareOnPop)
                        .labelsHidden()
                        .tint(GameSetupPalette.toggle)
                }
            }
        } action: {
            Button {
                startRound(advanceStartPlayer: false)
            } label: {
                HStack(spacing: 8) {
                    Text(L10n.t("Start Game", "开始游戏", lang: lang))
                    Image(systemName: "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(playMode == .turns && store.players.count < GameType.balloonPop.minPlayers)
        }
    }

    // MARK: - Playing View

    private var playingView: some View {
        VStack(spacing: 12) {
            turnHeader
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 18)

            GeometryReader { stage in
                let width: CGFloat = 438
                let height: CGFloat = 522
                let scale = min(1, stage.size.width / width, stage.size.height / height)

                balloonStage
                    .frame(width: width, height: height)
                    .scaleEffect(scale)
                    .position(x: stage.size.width / 2, y: stage.size.height / 2)
            }
        }
        .gameActionFooter {
            let remaining = max(0, minPumpsPerTurn - turnPumps)
            Button(action: passTurn) {
                Label(canPass
                      ? L10n.t("Pass", "传给下一位", lang: lang)
                      : L10n.t("Pump \(remaining) more to pass", "再打 \(remaining) 下才能交接", lang: lang),
                      systemImage: canPass ? "arrow.right" : "wind")
            }
            .buttonStyle(GameRoundButtonStyle())
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .disabled(!canPass)
            .opacity(isPopped ? 0 : 1)
            .accessibilityHidden(isPopped)
            .accessibilityLabel(playMode == .turns
                                ? L10n.t("Pass to \(nextPlayerName)", "传给 \(nextPlayerName)", lang: lang)
                                : L10n.t("Pass to the next player", "传给下一位", lang: lang))
            .accessibilityIdentifier("balloon-pass")
        }
    }

    @ViewBuilder
    private var turnHeader: some View {
        if playMode == .turns {
            GameTurnPlayerPill(player: currentPlayer, lang: lang)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: currentPlayerIndex)
                .accessibilityIdentifier("balloon-current-turn")
        } else {
            Text(L10n.t("Pump & Pass", "打气并传给下一位", lang: lang))
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(GamePlayPalette.darkSurface, in: Capsule())
        }
    }

    // MARK: - 3D Balloon Visual Stage (Clean Glossy Toy Balloon + Expressive 4-Stage Face)

    private var balloonColors: (highlight: Color, mid: Color, deep: Color, rim: Color) {
        if perceivedStress >= 0.78 {
            return (Color(hex: "FFB3C6"), Color(hex: "FF2E63"), Color(hex: "960B36"), Color(hex: "FF85A1"))
        } else if perceivedStress >= 0.52 {
            return (Color(hex: "FFD0A8"), Color(hex: "FF6B6B"), Color(hex: "B82446"), Color(hex: "FFB580"))
        } else if perceivedStress >= 0.26 {
            return (Color(hex: "FFC2E5"), Color(hex: "FF5C9E"), Color(hex: "A81E68"), Color(hex: "FF99CC"))
        } else {
            return (Color(hex: "B8F2FF"), Color(hex: "3CC4FF"), Color(hex: "1B65D6"), Color(hex: "99EAFF"))
        }
    }

    private var balloonScale: CGFloat {
        let base: CGFloat = 0.54
        let primaryGrowth = CGFloat(min(1.0, perceivedStress)) * 0.88
        // Keep creeping slightly bigger even past 50-60+ pumps for extreme late-game tension
        let extraPumps = max(0.0, Double(totalPumps) - riskLevel.visualCeiling)
        let overStretch = CGFloat(min(0.18, extraPumps * 0.007))
        return base + primaryGrowth + overStretch + pumpBounce
    }

    private var balloonStage: some View {
        let palette = balloonColors
        let tremorX: CGFloat = (!reduceMotion && perceivedStress >= 0.55 && !isPopped)
            ? (tremblePhase ? CGFloat(perceivedStress * 5.2) : -CGFloat(perceivedStress * 5.2))
            : 0
        let stretchX: CGFloat = 1.0 + CGFloat(max(0.0, perceivedStress - 0.45)) * 0.12

        return ZStack {
            // Expanding air-puff ring on every pump
            Circle()
                .stroke(palette.mid.opacity(puffRingOpacity), lineWidth: 5)
                .frame(width: 240, height: 240)
                .scaleEffect(puffRingScale)

            // Pulsing ambient aura behind balloon
            if !isPopped {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [palette.mid.opacity(perceivedStress >= 0.65 ? 0.36 : 0.16), .clear],
                            center: .center,
                            startRadius: 30,
                            endRadius: 175
                        )
                    )
                    .frame(width: 340, height: 340)
                    .scaleEffect(tremblePhase && perceivedStress >= 0.65 ? 1.08 : 0.96)
            }

            if !isPopped {
                Button {
                    pumpBalloon()
                } label: {
                    VStack(spacing: -6) {
                        // Plump Glossy 3D Latex Balloon Body
                        ZStack {
                            Ellipse()
                                .fill(
                                    RadialGradient(
                                        colors: [palette.highlight, palette.mid, palette.deep],
                                        center: UnitPoint(x: 0.34, y: 0.26),
                                        startRadius: 10,
                                        endRadius: 158
                                    )
                                )
                                .frame(width: 228, height: 244)
                                .shadow(color: palette.mid.opacity(0.45), radius: 26, y: 10)
                                .overlay {
                                    // Crisp curved studio highlight
                                    Ellipse()
                                        .fill(
                                            LinearGradient(
                                                colors: [.white.opacity(0.62), .white.opacity(0.08)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(width: 58, height: 24)
                                        .rotationEffect(.degrees(-34))
                                        .offset(x: -54, y: -68)
                                }
                                .overlay {
                                    Circle()
                                        .fill(.white.opacity(0.42))
                                        .frame(width: 14, height: 14)
                                        .offset(x: -76, y: -36)
                                }
                                .overlay {
                                    Ellipse()
                                        .strokeBorder(palette.rim.opacity(0.45), lineWidth: 2.5)
                                }

                            // Expressive 4-Stage Toy Character Face
                            balloonFace
                                .offset(y: 6)

                            // Sweat drops appear at mid & high stress
                            if perceivedStress >= 0.36 {
                                Image(systemName: "drop.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(Color(hex: "8AEFFF"))
                                    .shadow(color: Color(hex: "63E2FF").opacity(0.8), radius: 6)
                                    .offset(x: 78, y: -52)
                                    .transition(.scale.combined(with: .opacity))
                            }
                            if perceivedStress >= 0.78 {
                                Image(systemName: "drop.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color(hex: "8AEFFF"))
                                    .shadow(color: Color(hex: "63E2FF").opacity(0.8), radius: 5)
                                    .offset(x: -82, y: -34)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }

                        // Knotted Balloon Neck
                        BalloonKnotShape()
                            .fill(palette.deep)
                            .frame(width: 28, height: 18)

                        // Wavy Golden String
                        BalloonStringShape()
                            .stroke(Color(hex: "FFD66B").opacity(0.88), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 26, height: 56)
                    }
                    .scaleEffect(x: balloonScale * stretchX, y: balloonScale)
                    .offset(x: tremorX)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t("Pump balloon", "给气球打气", lang: lang))
            } else {
                // POP! Radial rubber shard burst + comic POP badge
                ZStack {
                    ForEach(0..<12, id: \.self) { i in
                        let angle = Double(i) * (.pi * 2 / 12)
                        let distance = burstProgress * (i.isMultiple(of: 2) ? 145 : 112)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(shardColor(i))
                            .frame(width: i.isMultiple(of: 2) ? 20 : 12, height: i.isMultiple(of: 2) ? 10 : 12)
                            .rotationEffect(.degrees(Double(i * 38) + Double(burstProgress) * 140))
                            .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                            .opacity(Double(max(0, 1.15 - burstProgress)))
                    }

                    Text(L10n.t("POP!!", "砰！炸了！", lang: lang))
                        .font(PCFont.display(42))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(Color(hex: "FF2E63"), in: Capsule())
                        .shadow(color: Color(hex: "FF2E63").opacity(0.7), radius: 20, y: 4)
                        .scaleEffect(0.85 + min(0.2, burstProgress * 0.25))
                }
            }
        }
    }

    private func shardColor(_ index: Int) -> Color {
        let colors: [Color] = [
            Color(hex: "FF4D8D"), Color(hex: "FFE066"),
            Color(hex: "63E2FF"), Color(hex: "6CE8A7"),
            Color(hex: "FF9436"), Color(hex: "C9A8FF")
        ]
        return colors[index % colors.count]
    }

    // 4-Stage Expressive Cartoon Toy Face (matches PartyClub's bold-outlined character style!)
    @ViewBuilder
    private var balloonFace: some View {
        let ink = Color(hex: "1B0E24")
        let isPumpingNow = pumpBounce > 0.02

        VStack(spacing: 10) {
            if perceivedStress >= 0.78 || (isPumpingNow && perceivedStress >= 0.55) {
                // Stage 4: Full Panic > < eyes + gritting clenched teeth!
                HStack(spacing: 24) {
                    Text(">")
                    Text("<")
                }
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(ink)

                // Clenched white teeth grimace
                ZStack {
                    Capsule()
                        .fill(.white)
                        .frame(width: 58, height: 22)
                        .overlay(Capsule().strokeBorder(ink, lineWidth: 4))
                    Rectangle()
                        .fill(ink)
                        .frame(width: 50, height: 2.5)
                    HStack(spacing: 13) {
                        Rectangle().fill(ink).frame(width: 2.5, height: 18)
                        Rectangle().fill(ink).frame(width: 2.5, height: 18)
                    }
                }
            } else if perceivedStress >= 0.52 {
                // Stage 3: Holding-breath nervous face (wide eyes, tiny trembling pupils, puffed cheeks, tight wavy mouth)
                HStack(spacing: 20) {
                    toyEye(pupilSize: 12, pupilOffset: CGPoint(x: 2, y: -2), halfLid: false, browAngle: -16)
                    toyEye(pupilSize: 12, pupilOffset: CGPoint(x: -2, y: -2), halfLid: false, browAngle: 16)
                }

                HStack(spacing: 12) {
                    // Puffed cheeks
                    Circle().fill(Color.white.opacity(0.28)).frame(width: 22, height: 22)
                    // Tight squiggly worried mouth
                    BalloonWavyMouth()
                        .stroke(ink, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                        .frame(width: 40, height: 14)
                    Circle().fill(Color.white.opacity(0.28)).frame(width: 22, height: 22)
                }
            } else if perceivedStress >= 0.24 {
                // Stage 2: Cheeky suspicious side-eye (iconic PartyClub half-lid expression!)
                HStack(spacing: 18) {
                    toyEye(pupilSize: 17, pupilOffset: CGPoint(x: 7, y: 2), halfLid: true, browAngle: 0)
                    toyEye(pupilSize: 17, pupilOffset: CGPoint(x: 7, y: 2), halfLid: true, browAngle: 0)
                }

                // Deadpan sideways smirk / flat line
                Capsule()
                    .fill(ink)
                    .frame(width: 28, height: 5.5)
                    .rotationEffect(.degrees(-6))
                    .offset(y: 4)
            } else {
                // Stage 1: Confident carefree grin (^ ^ happy eyes + cute open smile + rosy blush)
                HStack(spacing: 26) {
                    HappyArcEye()
                        .stroke(ink, style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                        .frame(width: 30, height: 18)
                    HappyArcEye()
                        .stroke(ink, style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                        .frame(width: 30, height: 18)
                }

                HStack(spacing: 14) {
                    Ellipse().fill(Color(hex: "FF78A8").opacity(0.55)).frame(width: 22, height: 13)
                    // Cute happy D-shaped mouth with pink tongue
                    ZStack(alignment: .bottom) {
                        HappySmileMouth()
                            .fill(ink)
                            .frame(width: 38, height: 22)
                        Ellipse()
                            .fill(Color(hex: "FF6B8B"))
                            .frame(width: 22, height: 11)
                            .offset(y: -2)
                    }
                    .clipShape(HappySmileMouth())
                    Ellipse().fill(Color(hex: "FF78A8").opacity(0.55)).frame(width: 22, height: 13)
                }
            }
        }
    }

    private func toyEye(pupilSize: CGFloat, pupilOffset: CGPoint, halfLid: Bool, browAngle: Double) -> some View {
        let ink = Color(hex: "1B0E24")
        return ZStack {
            Circle()
                .fill(.white)
                .frame(width: 42, height: 42)
                .overlay {
                    Circle()
                        .fill(ink)
                        .frame(width: pupilSize, height: pupilSize)
                        .overlay(alignment: .topLeading) {
                            Circle()
                                .fill(.white)
                                .frame(width: pupilSize * 0.34, height: pupilSize * 0.34)
                                .offset(x: 2.5, y: 2.5)
                        }
                        .offset(x: pupilOffset.x, y: pupilOffset.y)
                }
                .overlay(alignment: .top) {
                    if halfLid {
                        Rectangle()
                            .fill(balloonColors.mid)
                            .frame(height: 15)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(ink).frame(height: 4)
                            }
                    }
                }
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(ink, lineWidth: 4))

            if browAngle != 0 {
                Capsule()
                    .fill(ink)
                    .frame(width: 30, height: 5.5)
                    .rotationEffect(.degrees(browAngle))
                    .offset(y: -26)
            }
        }
    }

    // MARK: - Popped Result View

    private var poppedView: some View {
        let cardColor = victimPlayer?.avatar.cardColor ?? GamePlayPalette.cleanPink
        return GameRoundLayout { height in
            GamePromptCard(
                text: L10n.t("POPPED!", "砰！炸了！", lang: lang),
                fill: cardColor,
                minimumHeight: height,
                textScale: 0.95
            ) {
                if let victim = victimPlayer {
                    GamePlayerAvatarHero(avatar: victim.avatar, size: 112)
                    GameRoundBadge(text: victim.name)
                } else {
                    Image(systemName: "burst.fill")
                        .font(.system(size: 62, weight: .bold))
                        .foregroundStyle(GamePlayPalette.dangerInk)
                }
            } detail: {
                VStack(spacing: 12) {
                    Text(L10n.t("Burst on pump #\(totalPumps)", "第 \(totalPumps) 下打爆气球", lang: lang))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(GamePlayPalette.cardSubInk)

                    if drawDareOnPop, let dare = currentDare {
                        VStack(spacing: 8) {
                            Text(L10n.t("PENALTY DARE", "中招惩罚", lang: lang))
                                .font(.system(.caption, design: .rounded).weight(.black))
                                .foregroundStyle(GamePlayPalette.dangerInk)

                            Text(PromptTranslator.truthOrDare(dare, lang: lang))
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .foregroundStyle(GamePlayPalette.cardInk)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)

                            Button {
                                SoundHapticsManager.shared.tap()
                                currentDare = drawRandomDare()
                            } label: {
                                Label(L10n.t("Reroll", "换一条", lang: lang), systemImage: "arrow.triangle.2.circlepath")
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                    .foregroundStyle(GamePlayPalette.cardInk)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(GamePlayPalette.cardTileFill, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(GamePlayPalette.cardTileFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        } actions: {
            HStack(spacing: 10) {
                Button(L10n.t("Setup", "设置", lang: lang)) {
                    SoundHapticsManager.shared.tap()
                    phase = .setup
                }
                .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                Button(L10n.t("Play Again", "再来一局", lang: lang)) {
                    startRound(advanceStartPlayer: true)
                }
                .buttonStyle(GameRoundButtonStyle(fill: .white))
            }
        }
    }

    // MARK: - Game Logic

    private func startRound(advanceStartPlayer: Bool) {
        if playMode == .turns && store.players.count < GameType.balloonPop.minPlayers { return }
        SoundHapticsManager.shared.tap()
        totalPumps = 0
        turnPumps = 0
        isPopped = false
        pumpBounce = 0
        burstProgress = 0
        popFlashOpacity = 0
        victimPlayer = nil
        currentDare = nil
        hiddenPopLimit = riskLevel.rollPopLimit()

        if advanceStartPlayer && playMode == .turns && !store.players.isEmpty {
            currentPlayerIndex = (currentPlayerIndex + 1) % store.players.count
        } else {
            currentPlayerIndex = 0
        }
        phase = .playing
    }

    private func pumpBalloon() {
        guard phase == .playing, !isPopped else { return }
        totalPumps += 1
        turnPumps += 1

        if totalPumps >= hiddenPopLimit {
            triggerPop()
        } else {
            SoundHapticsManager.shared.balloonPump(pressure: perceivedStress)
            if !reduceMotion {
                withAnimation(.spring(response: 0.14, dampingFraction: 0.45)) {
                    pumpBounce = 0.11
                    tremblePhase.toggle()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.58)) {
                        pumpBounce = 0
                    }
                }

                // Air puff ripple
                puffRingScale = 0.72
                puffRingOpacity = 0.65
                withAnimation(.easeOut(duration: 0.36)) {
                    puffRingScale = 1.48
                    puffRingOpacity = 0
                }
            }
        }
    }

    private func passTurn() {
        guard phase == .playing, canPass else { return }
        SoundHapticsManager.shared.tap()
        turnPumps = 0
        if playMode == .turns && !store.players.isEmpty {
            currentPlayerIndex = (currentPlayerIndex + 1) % store.players.count
        }
    }

    private func triggerPop() {
        victimPlayer = playMode == .turns ? currentPlayer : nil
        currentDare = drawDareOnPop ? drawRandomDare() : nil
        SoundHapticsManager.shared.balloonPop()

        isPopped = true
        if !reduceMotion {
            burstProgress = 0.1
            withAnimation(.easeOut(duration: 0.55)) {
                burstProgress = 1.15
            }
            withAnimation(.easeIn(duration: 0.05)) { popFlashOpacity = 0.36 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeOut(duration: 0.26)) { popFlashOpacity = 0 }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.68) {
            guard phase == .playing, isPopped else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                phase = .popped
            }
        }
    }

    private func drawRandomDare() -> TruthOrDareItem? {
        store.drawPlayableDare(replacing: currentDare?.id)
    }
}

private struct BalloonKnotShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct BalloonStringShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: rect.midX - 4, y: rect.maxY),
            control1: CGPoint(x: rect.maxX, y: rect.height * 0.36),
            control2: CGPoint(x: rect.minX, y: rect.height * 0.68)
        )
        return path
    }
}

private struct HappyArcEye: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.35)
        )
        return path
    }
}

private struct HappySmileMouth: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.maxY * 1.45)
        )
        path.closeSubpath()
        return path
    }
}

private struct BalloonWavyMouth: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addQuadCurve(to: CGPoint(x: rect.minX + rect.width * 0.25, y: midY),
                          control: CGPoint(x: rect.minX + rect.width * 0.125, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX + rect.width * 0.50, y: midY),
                          control: CGPoint(x: rect.minX + rect.width * 0.375, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX + rect.width * 0.75, y: midY),
                          control: CGPoint(x: rect.minX + rect.width * 0.625, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: midY),
                          control: CGPoint(x: rect.minX + rect.width * 0.875, y: rect.maxY))
        return path
    }
}
