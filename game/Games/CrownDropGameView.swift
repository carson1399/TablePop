import SwiftUI

struct CrownDropGameView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedPlayers: Set<Player.ID>?
    @State private var players: [Player] = []
    @State private var startingPlayer = 0
    @State private var turn = 0
    @State private var boardID = UUID()
    @State private var status: CrownDropBoard.Status = .ready
    @State private var showRules = false
    @State private var showPlayers = false

    private let game = GameType.crownDrop
    private var lang: AppLanguage { store.settings.language }
    private var title: String { game.localizedTitle(lang) }
    private var roster: [Player] {
        guard let selectedPlayers else { return Array(store.players.prefix(game.maxLocalPlayers)) }
        return store.players.filter { selectedPlayers.contains($0.id) }
    }

    var body: some View {
        Group {
            if players.isEmpty {
                setup
            } else {
                round(player: players[turn])
            }
        }
        .sheet(isPresented: $showPlayers) { QuickPlayersSheet() }
        .sheet(isPresented: $showRules) { GameRulesSheet(game: game) }
    }

    private var setup: some View {
        GameSetupView(
            game: game,
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            GameSetupOptions {
                GamePlayerSetupRow(minimum: game.minPlayers) { showPlayers = true }
                if !store.players.isEmpty {
                    GameSetupDivider()
                    ForEach(store.players) { player in
                        let selected = roster.contains(player)
                        Button {
                            toggle(player)
                        } label: {
                            HStack(spacing: 10) {
                                avatar(player, size: 30)
                                Text(player.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(GameSetupPalette.text)
                                Spacer()
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(selected ? game.accentColor : GameSetupPalette.secondaryText)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .disabled(!selected && roster.count >= game.maxLocalPlayers)
                    }
                }
            }

            Text(t("\(roster.count) selected · \(game.localizedPlayerRange(lang))", "已选 \(roster.count) 位 · \(game.localizedPlayerRange(lang))"))
                .font(.footnote)
                .foregroundStyle(GameSetupPalette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)
        } action: {
            Button {
                players = roster
                startRound(at: 0)
            } label: {
                HStack(spacing: 8) {
                    Text(t("Start Game", "开始游戏"))
                    Image(systemName: "play.fill")
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(roster.count < game.minPlayers)
        }
        .background(GameSetupPalette.canvas.ignoresSafeArea())
    }

    private func round(player: Player) -> some View {
        VStack(spacing: 12) {
            GameTopBar(title: title, onBack: { players = [] }, onShowRules: { showRules = true }, immersive: true)

            HStack(spacing: 10) {
                avatar(player, size: 32)
                Text(status == .fallen ? t("\(player.name) dropped the crown", "\(player.name) 弄掉了皇冠")
                     : t("\(player.name)’s turn", "轮到 \(player.name)"))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.leading, 5)
            .padding(.trailing, 15)
            .padding(.vertical, 5)
            .foregroundStyle(Color(hex: "1A1424"))
            .background(status == .fallen ? Color(hex: "FF9C95") : game.accentColor, in: Capsule())
            .padding(.horizontal, 18)
            .accessibilityIdentifier("crown-drop-turn")

            CrownDropBoard(roundID: boardID, interactive: scenePhase == .active && !showRules) { update, id in
                guard id == boardID, !players.isEmpty else { return }
                handle(update)
            }
            .id(boardID)
            .accessibilityLabel(t("Wooden tower and crown", "木条塔与皇冠"))

            if status == .fallen {
                Button(t("Play Again", "再来一局")) { startRound(at: (startingPlayer + 1) % players.count) }
                    .buttonStyle(GameSetupActionStyle())
                    .accessibilityIdentifier("crown-drop-replay")
            } else {
                VStack(spacing: 4) {
                    Text(hint)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text(t("Swipe empty space to rotate · Pinch to zoom", "拖动空白处旋转 · 双指捏合缩放"))
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.64))
                }
                .multilineTextAlignment(.center)
                .frame(minHeight: 54)
                .padding(.horizontal, 16)
            }
        }
        .padding(.bottom, 12)
        .background(Color(hex: "10121B").ignoresSafeArea())
        .statusBarHidden()
    }

    private var hint: String {
        switch status {
        case .settling: return t("Wait for the crown…", "等皇冠稳住…")
        case .ready, .pulled, .fallen: return t("Drag a plank along its length", "沿木条方向向外拖")
        }
    }

    private func avatar(_ player: Player, size: CGFloat) -> some View {
        Image(player.avatar.assetName)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .background(player.avatar.cardColor)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }

    private func toggle(_ player: Player) {
        var selection = Set(roster.map(\.id))
        if selection.remove(player.id) == nil { selection.insert(player.id) }
        selectedPlayers = selection
        SoundHapticsManager.shared.tap()
    }

    private func startRound(at index: Int) {
        startingPlayer = index
        turn = index
        status = .ready
        boardID = UUID()
        SoundHapticsManager.shared.tap()
    }

    private func handle(_ update: CrownDropBoard.Status) {
        if update == .pulled {
            turn = (turn + 1) % players.count
            status = .ready
            SoundHapticsManager.shared.tick()
        } else {
            status = update
            if update == .fallen { SoundHapticsManager.shared.roundImpact(.crownDrop) }
        }
    }

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }
}

struct CrownDropArtwork: View {
    var body: some View {
        GeometryReader { geometry in
            let unit = min(geometry.size.width, geometry.size.height)
            ZStack {
                RadialGradient(colors: [Color(hex: "584078"), Color(hex: "1B162D"), Color(hex: "141320")],
                               center: .init(x: 0.5, y: 0.22), startRadius: 0, endRadius: unit * 0.78)
                VStack(spacing: unit * 0.018) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: unit * 0.22, weight: .semibold))
                        .foregroundStyle(LinearGradient(colors: [Color(hex: "FFF2AC"), Color(hex: "E79A35")],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                        .rotationEffect(.degrees(12))
                        .shadow(color: Color(hex: "FFA741").opacity(0.48), radius: unit * 0.10)
                    ForEach(0..<5) { row in
                        RoundedRectangle(cornerRadius: unit * 0.027)
                            .fill(LinearGradient(colors: [Color(hex: "FFC186"), Color(hex: "99512F"), Color(hex: "5D2D26")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .overlay { RoundedRectangle(cornerRadius: unit * 0.027).strokeBorder(.white.opacity(0.18)) }
                            .frame(width: unit * (row == 2 ? 0.47 : 0.57), height: unit * 0.072)
                            .offset(x: row == 2 ? unit * 0.145 : 0)
                            .shadow(color: .black.opacity(0.42), radius: 5, y: 4)
                    }
                }
                .rotationEffect(.degrees(-8))
                .offset(y: -unit * 0.07)
            }
        }
        .accessibilityHidden(true)
    }
}
