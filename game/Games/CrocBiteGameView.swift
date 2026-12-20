import SwiftUI

struct CrocBiteGameView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum PlayMode: String, CaseIterable {
        case turns
        case freeTap

        func title(_ lang: AppLanguage) -> String {
            switch self {
            case .turns:   return L10n.t("Turns", "轮流模式", lang: lang)
            case .freeTap: return L10n.t("Free Tap", "自由乱点", lang: lang)
            }
        }
    }

    enum Phase: Equatable {
        case setup
        case playing
        case bitten
        case won
    }

    @State private var phase: Phase = .setup
    @State private var playMode: PlayMode = .turns
    @State private var toothCount: Int = 12
    @State private var trapCount: Int = 1
    @State private var drawDareOnBite: Bool = true

    @State private var pressedTeeth: Set<Int> = []
    @State private var trapTeeth: Set<Int> = []
    @State private var triggeredTooth: Int? = nil
    @State private var currentPlayerIndex: Int = 0
    @State private var victimPlayer: Player? = nil
    @State private var winningPlayer: Player? = nil
    @State private var isCleared: Bool = false
    @State private var jawClosure: CGFloat = 0
    @State private var toothFlight: CGFloat = 0
    @State private var currentDare: TruthOrDareItem? = nil

    @State private var showRules: Bool = false
    @State private var showPlayersSheet: Bool = false

    private var lang: AppLanguage { store.settings.language }
    private var isChomped: Bool { triggeredTooth != nil }

    private var currentPlayer: Player {
        let list = store.players
        guard !list.isEmpty else { return Player(name: "Player 1", colorTheme: .yellow, avatar: .king) }
        return list[currentPlayerIndex % list.count]
    }

    /// 0.0 (start) -> 1.0 (only traps left)
    private var tension: Double {
        let safeTotal = max(1, toothCount - trapCount)
        return min(1.0, Double(pressedTeeth.count) / Double(safeTotal))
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
                        title: GameType.crocBite.localizedTitle(lang),
                        onBack: {
                            triggeredTooth = nil
                            isCleared = false
                            phase = .setup
                        },
                        onShowRules: { showRules = true },
                        immersive: true
                    )
                }

                switch phase {
                case .setup:   setupView
                case .playing: playingView
                case .bitten:  bittenView
                case .won:     wonView
                }
            }

        }
        .statusBarHidden(phase == .playing)
        .task(id: triggeredTooth) {
            guard phase == .playing, isChomped else { return }
            await animateBite()
        }
        .task(id: isCleared) {
            guard phase == .playing, isCleared else { return }
            await animateWin()
        }
        .sheet(isPresented: $showRules) {
            GameRulesSheet(game: .crocBite).environmentObject(store)
        }
        .sheet(isPresented: $showPlayersSheet) {
            QuickPlayersSheet().environmentObject(store)
        }
    }

    // MARK: - Setup

    private var setupView: some View {
        GameSetupView(
            game: .crocBite,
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
                    GamePlayerSetupRow(minimum: GameType.crocBite.minPlayers) { showPlayersSheet = true }
                }

                GameSetupDivider()
                SetupOptionRow(icon: "square.grid.3x2.fill", label: L10n.t("Teeth", "牙齿总数", lang: lang)) {
                    Picker(L10n.t("Teeth", "牙齿总数", lang: lang), selection: $toothCount) {
                        Text("10").tag(10)
                        Text("12").tag(12)
                        Text("16").tag(16)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 174)
                }

                GameSetupDivider()
                SetupOptionRow(icon: "bolt.fill", label: L10n.t("Trap Teeth", "陷阱牙数", lang: lang)) {
                    Picker(L10n.t("Trap Teeth", "陷阱牙数", lang: lang), selection: $trapCount) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                        Text("3").tag(3)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 174)
                }

                GameSetupDivider()
                SetupOptionRow(icon: "flame.fill", label: L10n.t("Draw Dare on Bite", "中招自动抽惩罚", lang: lang)) {
                    Toggle(L10n.t("Draw Dare on Bite", "中招自动抽惩罚", lang: lang), isOn: $drawDareOnBite)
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
            .disabled(playMode == .turns && store.players.count < GameType.crocBite.minPlayers)
        }
    }

    // MARK: - Playing View

    private var playingView: some View {
        VStack(spacing: 12) {
            turnHeader
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 18)

            Spacer(minLength: 4)

            crocodileStage
                .padding(.horizontal, 8)
                .layoutPriority(1)

            Spacer(minLength: 6)

            // Subtle bottom hint
            Text(isChomped
                 ? L10n.t("CHOMP!!", "咔嚓！咬住了！", lang: lang)
                 : (isCleared
                    ? L10n.t("YOU WIN!", "赢了！", lang: lang)
                    : (playMode == .turns
                       ? L10n.t("Tap a lower tooth", "点下排一颗牙", lang: lang)
                       : L10n.t("Tap a lower tooth, then pass", "点下排一颗牙，没咬到就换下一位", lang: lang))))
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(isChomped ? GamePlayPalette.cleanPink : (isCleared ? GamePlayPalette.cleanMint : .white.opacity(0.62)))
                .padding(.bottom, 18)
        }
    }

    @ViewBuilder
    private var turnHeader: some View {
        if playMode == .turns {
            GameTurnPlayerPill(player: currentPlayer, lang: lang)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: currentPlayerIndex)
                .accessibilityIdentifier("croc-current-turn")
        } else {
            Text(L10n.t("Tap a lower tooth", "轮流点下排牙齿", lang: lang))
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(GamePlayPalette.darkSurface, in: Capsule())
        }
    }

    private var tensionAccentColor: Color {
        if tension >= 0.72 { return Color(hex: "FF4D6D") }
        if tension >= 0.42 { return Color(hex: "FFC83D") }
        return Color(hex: "34E58C")
    }

    // MARK: - Crocodile Stage

    private var crocodileStage: some View {
        GeometryReader { proxy in
            // The square artwork has transparent padding around the head.
            let size = min(proxy.size.width / 0.78, proxy.size.height / 0.88)
            let teeth = CrocToothPlacement.row(count: toothCount, in: size)
            let pose = CrocJawPose(closure: jawClosure)

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                tensionAccentColor.opacity(0.18),
                                .clear
                            ],
                            center: .center,
                            startRadius: size * 0.06,
                            endRadius: size * 0.45
                        )
                    )
                    .allowsHitTesting(false)

                ZStack {
                    jawArt("croc-3d-lower", size: size)
                        .mask(alignment: .bottom) {
                            Rectangle().frame(height: size * (1 - pose.lowerTrim))
                        }
                    ForEach(teeth) { tooth in
                        lowerTooth(tooth, row: teeth)
                    }
                    jawArt("croc-3d-lower", size: size)
                        .mask { CrocLowerLipMask() }
                        .allowsHitTesting(false)
                }
                .frame(width: size, height: size)
                .scaleEffect(x: 1, y: pose.lowerScale, anchor: UnitPoint(x: 0.5, y: CrocJawPose.hingeY))
                .offset(y: pose.lowerOffset * size)
                .allowsHitTesting(!isChomped && !isCleared)

                jawArt("croc-3d-upper", size: size)
                    .mask { CrocUpperJawMask(closure: jawClosure) }
                    .offset(y: pose.upperOffset * size)
                    .allowsHitTesting(false)

                if let index = triggeredTooth, !reduceMotion, teeth.indices.contains(index) {
                    CrocFallingTooth(tooth: teeth[index], stageSize: size, progress: toothFlight)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: size, height: size)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .frame(maxWidth: 490, maxHeight: 432)
    }

    private func jawArt(_ name: String, size: CGFloat) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .allowsHitTesting(false)
    }

    private func lowerTooth(_ tooth: CrocToothPlacement, row: [CrocToothPlacement]) -> some View {
        let pressed = pressedTeeth.contains(tooth.id)
        let ejected = triggeredTooth == tooth.id && toothFlight > 0
        let hitWidth = max(48, tooth.width + 24)
        let hitHeight = max(48, tooth.height + 24)
        let neighbors = row.filter { $0.id != tooth.id }.map {
            CGPoint(x: $0.center.x - tooth.center.x, y: $0.center.y - tooth.center.y)
        }

        return Button {
            tapTooth(tooth.id)
        } label: {
            ZStack {
                if pressed || ejected {
                    Ellipse()
                        .fill(Color(hex: "2D1019").opacity(0.72))
                        .frame(width: tooth.width * 0.67, height: tooth.height * 0.22)
                        .rotationEffect(.degrees(tooth.tilt))
                        .offset(x: tooth.base.x - tooth.center.x, y: tooth.base.y - tooth.center.y)
                }

                CrocLowerFang(isRight: tooth.isRight)
                    .frame(width: tooth.width, height: tooth.height)
                    .scaleEffect(x: pressed ? 0.90 : 1, y: pressed ? 0.45 : 1, anchor: .bottom)
                    .offset(y: pressed ? tooth.height * 0.19 : 0)
                    .opacity(pressed || ejected ? 0 : 1)
                    .rotationEffect(.degrees(tooth.tilt))
            }
            .frame(width: hitWidth, height: hitHeight)
            .contentShape(CrocToothHitShape(neighbors: neighbors))
        }
        .buttonStyle(.plain)
        .position(tooth.center)
        .disabled(pressed || isChomped || isCleared)
        .animation(reduceMotion ? nil : .easeIn(duration: 0.14), value: pressed)
        .accessibilityHidden(pressed)
        .accessibilityLabel(L10n.t("Tooth \(tooth.id + 1)", "第 \(tooth.id + 1) 颗牙", lang: lang))
        .accessibilityIdentifier("croc-tooth-\(tooth.id)")
    }

    // MARK: - Bitten Result View

    private var bittenView: some View {
        let cardColor = victimPlayer?.avatar.cardColor ?? GamePlayPalette.cleanPink
        return GameRoundLayout { height in
            GamePromptCard(
                text: L10n.t("CHOMPED!", "一口咬住！", lang: lang),
                fill: cardColor,
                minimumHeight: height,
                textScale: 0.95
            ) {
                if let victim = victimPlayer {
                    GamePlayerAvatarHero(avatar: victim.avatar, size: 112)
                    GameRoundBadge(text: victim.name)
                } else {
                    Image(systemName: "bolt.circle.fill")
                        .font(.system(size: 62, weight: .bold))
                        .foregroundStyle(GamePlayPalette.dangerInk)
                }
            } detail: {
                VStack(spacing: 12) {
                    Text(L10n.t("Triggered on tooth #\(pressedTeeth.count + 1)", "第 \(pressedTeeth.count + 1) 颗牙中招", lang: lang))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(GamePlayPalette.cardSubInk)

                    if drawDareOnBite, let dare = currentDare {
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

    // MARK: - Won Result View

    private var wonView: some View {
        let cardColor = winningPlayer?.avatar.cardColor ?? GamePlayPalette.cleanMint
        return GameRoundLayout { height in
            GamePromptCard(
                text: L10n.t("YOU WIN!", "赢了！", lang: lang),
                fill: cardColor,
                minimumHeight: height,
                textScale: 0.95
            ) {
                if let winner = winningPlayer {
                    GamePlayerAvatarHero(avatar: winner.avatar, size: 112)
                    GameRoundBadge(text: winner.name)
                } else {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 62, weight: .bold))
                        .foregroundStyle(GamePlayPalette.successInk)
                }
            } detail: {
                VStack(spacing: 8) {
                    Text(L10n.t("All safe teeth cleared — no penalty!", "安全牙齿全部按完，免除惩罚！", lang: lang))
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(GamePlayPalette.cardInk)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.t("Dodged every trap tooth", "完美避开全部陷阱牙", lang: lang))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(GamePlayPalette.cardSubInk)
                }
            }
        } actions: {
            HStack(spacing: 10) {
                Button(L10n.t("Setup", "设置", lang: lang)) {
                    SoundHapticsManager.shared.tap()
                    phase = .setup
                }
                .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                Button(L10n.t("Next Round", "下一局", lang: lang)) {
                    startRound(advanceStartPlayer: true)
                }
                .buttonStyle(GameRoundButtonStyle(fill: .white))
            }
        }
    }

    // MARK: - Game Logic

    private func startRound(advanceStartPlayer: Bool) {
        if playMode == .turns && store.players.count < GameType.crocBite.minPlayers { return }
        SoundHapticsManager.shared.tap()
        pressedTeeth = []
        triggeredTooth = nil
        isCleared = false
        jawClosure = 0
        toothFlight = 0
        victimPlayer = nil
        winningPlayer = nil
        currentDare = nil

        let clampedTraps = min(trapCount, max(1, toothCount - 1))
        trapTeeth = Set(Array(0..<toothCount).shuffled().prefix(clampedTraps))

        if advanceStartPlayer && playMode == .turns && !store.players.isEmpty {
            currentPlayerIndex = (currentPlayerIndex + 1) % store.players.count
        } else {
            currentPlayerIndex = 0
        }
        phase = .playing
    }

    private func tapTooth(_ index: Int) {
        guard phase == .playing, !isChomped, !isCleared, !pressedTeeth.contains(index) else { return }

        if trapTeeth.contains(index) {
            triggeredTooth = index
            victimPlayer = playMode == .turns ? currentPlayer : nil
            currentDare = drawDareOnBite ? drawRandomDare() : nil
        } else {
            pressedTeeth.insert(index)
            SoundHapticsManager.shared.toothClick(tension: tension)

            let safeGoal = max(1, toothCount - trapTeeth.count)
            if pressedTeeth.count >= safeGoal {
                winningPlayer = playMode == .turns ? currentPlayer : nil
                isCleared = true
                return
            }

            if playMode == .turns && !store.players.isEmpty {
                currentPlayerIndex = (currentPlayerIndex + 1) % store.players.count
            }
        }
    }

    @MainActor
    private func animateWin() async {
        do {
            try await Task.sleep(for: .milliseconds(reduceMotion ? 160 : 320))
            guard phase == .playing, isCleared else { return }
            SoundHapticsManager.shared.success()
            phase = .won
        } catch {
            return
        }
    }

    @MainActor
    private func animateBite() async {
        do {
            if reduceMotion {
                jawClosure = 1
            } else {
                withAnimation(.easeOut(duration: 0.06)) { jawClosure = -0.06 }
                try await Task.sleep(for: .milliseconds(60))
                withAnimation(.easeIn(duration: 0.11)) { jawClosure = 1 }
                try await Task.sleep(for: .milliseconds(110))
            }

            SoundHapticsManager.shared.chomp()
            if !reduceMotion {
                withAnimation(.linear(duration: 0.46)) { toothFlight = 1 }
                withAnimation(.easeOut(duration: 0.09)) { jawClosure = 0.92 }
                try await Task.sleep(for: .milliseconds(90))
                withAnimation(.easeInOut(duration: 0.15)) { jawClosure = 1 }
            }
            try await Task.sleep(for: .milliseconds(reduceMotion ? 280 : 480))
            phase = .bitten
        } catch {
            return
        }
    }

    private func drawRandomDare() -> TruthOrDareItem? {
        store.drawPlayableDare(replacing: currentDare?.id)
    }
}

private struct CrocJawPose {
    static let hingeY: CGFloat = 0.47
    let closure: CGFloat

    var lowerScale: CGFloat { 1 - closure * 0.45 }
    var lowerOffset: CGFloat { -closure * 0.078 }
    var upperOffset: CGFloat { closure * 0.018 }
    // The padded lower sprite also contains the original upper fangs and cheek edges.
    var lowerTrim: CGFloat { 0.41 + max(0, closure) * 0.17 }

    func lowerY(_ y: CGFloat, in size: CGFloat) -> CGFloat {
        let hinge = Self.hingeY * size
        return hinge + (y - hinge) * lowerScale + lowerOffset * size
    }
}

private struct CrocUpperJawMask: Shape {
    var closure: CGFloat

    var animatableData: CGFloat {
        get { closure }
        set { closure = newValue }
    }

    func path(in rect: CGRect) -> Path {
        func bottom(_ x: CGFloat, _ height: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x,
                    y: rect.maxY - rect.height * (1 - height) * max(0, closure))
        }

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: bottom(1, 0.43))
        path.addCurve(to: bottom(0.72, 0.55), control1: bottom(0.85, 0.43), control2: bottom(0.81, 0.55))
        path.addLine(to: bottom(0.28, 0.55))
        path.addCurve(to: bottom(0, 0.43), control1: bottom(0.19, 0.55), control2: bottom(0.15, 0.43))
        path.closeSubpath()
        return path
    }
}

private enum CrocGumEdge {
    static let artworkSize: CGFloat = 768

    // Inner edge of the lower lip, measured on the square crocodile artwork.
    static let points: [CGPoint] = {
        let left: [CGPoint] = [
            CGPoint(x: 209, y: 445), CGPoint(x: 209, y: 465), CGPoint(x: 207, y: 485),
            CGPoint(x: 202, y: 508), CGPoint(x: 199, y: 529), CGPoint(x: 202, y: 544),
            CGPoint(x: 209, y: 557), CGPoint(x: 221, y: 570), CGPoint(x: 240, y: 583),
            CGPoint(x: 268, y: 595), CGPoint(x: 300, y: 603), CGPoint(x: 340, y: 608),
            CGPoint(x: 384, y: 610)
        ]
        return left + left.dropLast().reversed().map { CGPoint(x: artworkSize - $0.x, y: $0.y) }
    }()

    private static let distances: [CGFloat] = {
        var lengths: [CGFloat] = [0]
        for (start, end) in zip(points, points.dropFirst()) {
            lengths.append(lengths[lengths.count - 1] + hypot(end.x - start.x, end.y - start.y))
        }
        return lengths
    }()

    static var length: CGFloat { distances[distances.count - 1] }

    static func point(at distance: CGFloat) -> CGPoint {
        let position = min(length, max(0, distance))
        guard let end = distances.firstIndex(where: { $0 >= position }), end > 0 else {
            return points[0]
        }

        let start = end - 1
        let t = (position - distances[start]) / (distances[end] - distances[start])
        return CGPoint(x: points[start].x + (points[end].x - points[start].x) * t,
                       y: points[start].y + (points[end].y - points[start].y) * t)
    }
}

private struct CrocLowerLipMask: Shape {
    func path(in rect: CGRect) -> Path {
        let rim = CrocGumEdge.points.map {
            CGPoint(x: rect.minX + $0.x * rect.width / CrocGumEdge.artworkSize,
                    y: rect.minY + $0.y * rect.height / CrocGumEdge.artworkSize)
        }
        let sideY = rim[0].y

        var path = Path()
        path.addLines([CGPoint(x: rect.minX, y: sideY)] + rim + [
            CGPoint(x: rect.maxX, y: sideY), CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY)
        ])
        path.closeSubpath()
        return path
    }
}

private struct CrocToothPlacement: Identifiable {
    let id: Int
    let base: CGPoint
    let center: CGPoint
    let width: CGFloat
    let height: CGFloat
    let tilt: Double
    let isRight: Bool

    static func row(count: Int, in size: CGFloat) -> [Self] {
        let scale = size / CrocGumEdge.artworkSize
        let endMargin: CGFloat = 26
        let spacing = (CrocGumEdge.length - 2 * endMargin) / CGFloat(max(count - 1, 1))

        return (0..<count).map { index in
            let distance = endMargin + CGFloat(index) * spacing
            let root = CrocGumEdge.point(at: distance)
            let before = CrocGumEdge.point(at: distance - 14)
            let after = CrocGumEdge.point(at: distance + 14)
            let tilt = atan2(after.y - before.y, after.x - before.x)
            let front = sin(.pi * distance / CrocGumEdge.length)
            let width = scale * min(55, spacing * 0.99) * (0.79 + front * 0.21)
            let height = width * (1.06 + front * 0.10)
            func inward(_ fraction: CGFloat) -> CGPoint {
                CGPoint(x: root.x * scale + sin(tilt) * height * fraction,
                        y: root.y * scale - cos(tilt) * height * fraction)
            }
            // Keep the socket just inside the rim and hide 24% of the fang behind it.
            let base = inward(0.06)
            let center = inward(0.26)

            return Self(id: index, base: base, center: center, width: width, height: height,
                        tilt: Double(tilt * 180 / .pi), isRight: root.x > CrocGumEdge.artworkSize / 2)
        }
    }
}

private struct CrocLowerFang: View {
    let isRight: Bool

    var body: some View {
        GeometryReader { proxy in
            let crop = CGRect(x: isRight ? 389 : 317, y: 331, width: isRight ? 62 : 61, height: 48)
            let xScale = proxy.size.width / crop.width
            let yScale = proxy.size.height / crop.height

            // Use the rendered enamel from the upper jaw as a texture atlas.
            Image(decorative: "croc-3d-upper")
                .resizable()
                .interpolation(.high)
                .frame(width: CrocGumEdge.artworkSize * xScale, height: CrocGumEdge.artworkSize * yScale)
                .offset(x: -crop.minX * xScale, y: -crop.minY * yScale)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .mask {
                    CrocFangContour()
                        .scaleEffect(x: isRight ? -1 : 1, y: 1)
                }
                .scaleEffect(x: 1, y: -1)
        }
        .shadow(color: Color(hex: "18080B").opacity(0.39), radius: 1.7, y: 1)
    }
}

private struct CrocFangContour: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }

        var path = Path()
        path.move(to: point(0.020, 0.205))
        path.addCurve(to: point(0.973, 0.065), control1: point(0.30, 0.09), control2: point(0.78, 0.008))
        path.addCurve(to: point(0.930, 0.340), control1: point(1.005, 0.10), control2: point(0.985, 0.22))
        path.addCurve(to: point(0.515, 0.979), control1: point(0.841, 0.63), control2: point(0.708, 0.976))
        path.addCurve(to: point(0.144, 0.570), control1: point(0.363, 1.015), control2: point(0.219, 0.78))
        path.addQuadCurve(to: point(0.020, 0.205), control: point(0.057, 0.396))
        path.closeSubpath()
        return path
    }
}

private struct CrocFallingTooth: View, Animatable {
    let tooth: CrocToothPlacement
    let stageSize: CGFloat
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let direction: CGFloat = tooth.center.x < stageSize / 2 ? -1 : 1
        let originY = CrocJawPose(closure: 1).lowerY(tooth.center.y, in: stageSize)

        CrocLowerFang(isRight: tooth.isRight)
            .frame(width: tooth.width, height: tooth.height)
            .rotationEffect(.degrees(tooth.tilt + Double(direction * progress) * 115))
            .position(x: tooth.center.x + direction * stageSize * progress * 0.16,
                      y: originY + stageSize * progress * (0.42 * progress - 0.10))
            .opacity(Double(max(0, min(1, progress * 22, (1 - progress) * 4))))
    }
}

private struct CrocToothHitShape: Shape {
    let neighbors: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]

        // Shared space goes to the nearest tooth, including sockets already pressed.
        for offset in neighbors {
            guard var previous = corners.last else { break }
            let midpoint = (offset.x * offset.x + offset.y * offset.y) / 2
            func distance(_ point: CGPoint) -> CGFloat {
                (point.x - rect.midX) * offset.x + (point.y - rect.midY) * offset.y - midpoint
            }

            var previousDistance = distance(previous)
            var clipped: [CGPoint] = []
            for corner in corners {
                let currentDistance = distance(corner)
                if (previousDistance <= 0) != (currentDistance <= 0) {
                    let t = previousDistance / (previousDistance - currentDistance)
                    clipped.append(CGPoint(x: previous.x + (corner.x - previous.x) * t,
                                           y: previous.y + (corner.y - previous.y) * t))
                }
                if currentDistance <= 0 { clipped.append(corner) }
                previous = corner
                previousDistance = currentDistance
            }
            corners = clipped
        }

        var path = Path()
        if corners.count >= 3 {
            path.addLines(corners)
            path.closeSubpath()
        }
        return path
    }
}
