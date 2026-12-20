import SwiftUI
import CoreImage.CIFilterBuiltins

struct OneNightGameDetailView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var showRules = false

    let onLaunch: (LANRoomLaunchIntent) -> Void

    var body: some View {
        let lang = store.settings.language
        GameSetupPage(
            header: GameSetupHeader(
                title: L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang),
                titleAsset: lang.usesChineseArtwork ? "title-zh-oneNightMafia" : "title-en-oneNightMafia",
                coverAsset: "cover-oneNightMafia",
                playerRange: L10n.t("3–10 players", "3–10 人", lang: lang),
                tagline: L10n.t(
                    "Act in secret at night, then vote together at dawn.",
                    "夜里各自查看身份、发动技能，天亮后一起投票找出恶魔。",
                    lang: lang
                )
            ),
            onBack: { dismiss() },
            onShowRules: { showRules = true }
        ) {
            LANInlineSetupStrip { onLaunch(.finder) }
        } action: {
            Button {
                SoundHapticsManager.shared.tap()
                onLaunch(.directHostOneNight)
            } label: {
                HStack {
                    Text(L10n.t("Host LAN Room", "创建联机房", lang: lang))
                    Image(systemName: "dot.radiowaves.left.and.right")
                }
            }
            .buttonStyle(GameSetupActionStyle())
        }
        .background(GameSetupPalette.canvas.ignoresSafeArea())
        .sheet(isPresented: $showRules) {
            OneNightRulesSheet(lang: lang)
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Host View (Authoritative Room + Bonjour Advertiser + QR Fallback)

struct OneNightLANHostView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.scenePhase) private var scenePhase

    let initialHostName: String
    let onBackToHub: () -> Void
    let onCloseAll: () -> Void

    @StateObject private var engine = OneNightLANEngine()
    @State private var showRulesSheet = false
    @State private var showExitConfirm = false
    @State private var showForceSunriseConfirm = false
    @State private var showRevealConfirm = false
    @State private var draftVoteID = ""
    @State private var showDeckPreview = false
    @State private var showProgressList = false
    @State private var showPaywall = false
    @State private var paywallFromLimit = false
    @State private var pendingStartAfterUnlock = false

    private var lang: AppLanguage { store.settings.language }

    private let bgCanvas = GamePlayPalette.canvas
    private let panelFill = GamePlayPalette.darkSurface
    private let panelStroke = Color.white.opacity(0.10)
    private let goldStart = Color(hex: "FFD35E")
    private let goldEnd = Color(hex: "FFA928")
    private let goldInk = Color(hex: "1B1228")

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Group {
                switch engine.phase {
                case .lobby:   lobbyView
                case .night:   nightHostView
                case .discuss: discussHostView
                case .result:  resultHostView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            engine.startHosting(hostName: initialHostName, avatar: store.settings.lanAvatar, language: lang)
            #if DEBUG
            if let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-shotOneNight=") })?
                .replacingOccurrences(of: "-shotOneNight=", with: "") {
                let names = ["小美", "大鹏", "可可", "老周", "阿哲"]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    engine.debugSeatFakePlayers(names)
                    guard raw != "lobby" else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        engine.startGame()
                        if raw == "discuss" || raw == "result" {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                engine.forceStartDay()
                                engine.debugSubmitFakeVotes()
                                if raw == "result" {
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        engine.revealResults()
                                    }
                                }
                            }
                        }
                    }
                }
            }
            #endif
        }
        .onDisappear {
            engine.stopHosting()
        }
        .onChange(of: engine.phase) { _ in
            draftVoteID = engine.hostPlayer?.votedTargetID ?? ""
            showRevealConfirm = false
        }
        .onChange(of: store.settings.language) { newLang in
            engine.updateLanguage(newLang)
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                engine.ensureServerHealthy()
            }
        }
        .sheet(isPresented: $showRulesSheet) {
            OneNightRulesSheet(lang: lang)
                .preferredColorScheme(.dark)
        }
        // Keep the room mounted while StoreKit is presented.
        .sheet(isPresented: $showPaywall, onDismiss: {
            let resume = pendingStartAfterUnlock
            pendingStartAfterUnlock = false
            if resume && store.isProUnlocked { attemptStartMatch() }
        }) {
            PremiumPaywallView(lanHostLimitReached: paywallFromLimit)
                .environmentObject(store)
                .presentationDetents([.large])
        }
        .alert(L10n.t("Close LAN Room?", "关闭局域网房间？", lang: lang), isPresented: $showExitConfirm) {
            Button(L10n.t("Keep Open", "继续游戏", lang: lang), role: .cancel) {}
            Button(L10n.t("Close Room", "关闭房间", lang: lang), role: .destructive) {
                engine.stopHosting()
                onBackToHub()
            }
        } message: {
            Text(L10n.t("All connected iPhones and browser players will disconnect from this local room.", "所有已加入的苹果 App 和网页端玩家都会断开连接。", lang: lang))
        }
        .alert(L10n.t("Force Sunrise Now?", "确认强制天亮？", lang: lang), isPresented: $showForceSunriseConfirm) {
            Button(L10n.t("Wait a Bit", "再等等", lang: lang), role: .cancel) {}
            Button(L10n.t("Start Day Now", "立即天亮", lang: lang), role: .destructive) {
                engine.forceStartDay()
            }
        } message: {
            Text(L10n.t("Unfinished optional actions are skipped. A required blind swap is made at random.", "未完成的可选技能将跳过，必须盲换的牌将随机选择。", lang: lang))
        }
        .alert(L10n.t("Reveal Votes & Truth Now?", "确认立即揭晓真相？", lang: lang), isPresented: $showRevealConfirm) {
            Button(L10n.t("Cancel", "取消", lang: lang), role: .cancel) {}
            Button(L10n.t("Reveal Now", "立即揭晓", lang: lang), role: .destructive) {
                engine.revealResults()
            }
        } message: {
            let voted = engine.players.filter { $0.votedTargetID != nil }.count
            Text(L10n.t("\(voted) of \(engine.players.count) players have voted so far. Unvoted players won't count.", "当前已有 \(voted)/\(engine.players.count) 人锁定投票，未投票者将不计票。", lang: lang))
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button {
                if engine.phase == .lobby && engine.players.allSatisfy(\.isHostDevice) {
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

            if engine.phase == .lobby {
                Spacer()
                Text(L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang))
                    .font(PCFont.display(20))
                    .foregroundStyle(.white)
                Spacer()
            } else {
                LANPlayIdentity(player: engine.hostPlayer.map { ($0.name, $0.avatar) },
                                game: L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang))
            }

            Button {
                showRulesSheet = true
            } label: {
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

    // MARK: - 1. Lobby (Clean Party Invite + Seated Players + Role Strip)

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
                    pendingStartAfterUnlock = false
                    showPaywall = true
                }

                // Seated players (borderless darkSurface)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.t("Players", "已入座", lang: lang))
                            .font(PCFont.display(17))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(engine.players.count) / 10")
                            .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(engine.players.count >= 3 ? Color(hex: "38E0A8") : goldStart)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.07), in: Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 4)

                    if engine.players.isEmpty {
                        Text(L10n.t("Waiting for friends to join…", "等待朋友扫码或搜房入座…", lang: lang))
                            .font(PCFont.body(14))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 18)
                    } else {
                        ForEach(Array(engine.players.enumerated()), id: \.element.id) { idx, player in
                            let online = player.isOnline(at: engine.heartbeatNow)
                            HStack(spacing: 12) {
                                ZStack(alignment: .bottomTrailing) {
                                    PlayerAvatarView(avatar: player.avatar, size: 38)
                                    Circle()
                                        .fill(online ? Color(hex: "38E0A8") : Color.white.opacity(0.32))
                                        .frame(width: 10, height: 10)
                                        .overlay { Circle().strokeBorder(GamePlayPalette.darkSurface, lineWidth: 2) }
                                }
                                Text(player.name)
                                    .font(PCFont.heading(16))
                                    .foregroundStyle(online ? .white : Color.white.opacity(0.45))
                                    .lineLimit(1)
                                if player.isHostDevice {
                                    Text(L10n.t("Host", "房主", lang: lang))
                                        .font(PCFont.title(11))
                                        .foregroundStyle(goldInk)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(goldStart, in: Capsule())
                                } else if !online {
                                    Text(L10n.t("Offline", "离线", lang: lang))
                                        .font(PCFont.caption(11.5))
                                        .foregroundStyle(Color(hex: "FF758F"))
                                }
                                Spacer()
                                if player.isHostDevice {
                                    LANProfileEditButton(
                                        name: player.name,
                                        roomNames: engine.players.filter { !$0.isHostDevice }.map(\.name),
                                        avatar: player.avatar,
                                        onUpdate: engine.updateHostProfile
                                    )
                                } else {
                                    Button {
                                        engine.removePlayer(id: player.id)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(Color.white.opacity(0.30))
                                            .font(.system(size: 19))
                                            .frame(width: 40, height: 40)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(L10n.t("Remove \(player.name)", "移除 \(player.name)", lang: lang))
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            if idx + 1 < engine.players.count {
                                GameSetupDivider()
                            }
                        }
                    }
                }
                .padding(.bottom, 8)
                .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                // Clean Role Deck Strip
                deckPreviewCard(OneNightLANEngine.recommendedDeck(for: max(3, engine.players.count)))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                SoundHapticsManager.shared.tap()
                attemptStartMatch()
            } label: {
                HStack(spacing: 8) {
                    Text(startMatchTitle)
                    if canStartFromLobby {
                        Image(systemName: store.canHostLANMatch ? "moon.stars.fill" : "crown.fill")
                    }
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(!canStartFromLobby)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(bgCanvas)
        }
    }

    private func attemptStartMatch() {
        guard canStartFromLobby else { return }
        store.performLANStart({ engine.startGame() }) {
            paywallFromLimit = true
            pendingStartAfterUnlock = true
            showPaywall = true
        }
    }

    private var canStartFromLobby: Bool { !engine.joinURL.isEmpty && engine.canStartMatch }

    private var startMatchTitle: String {
        if engine.joinURL.isEmpty {
            return L10n.t("Opening Room…", "正在创建房间…", lang: lang)
        }
        if engine.hasOfflinePlayers {
            return L10n.t("Waiting for Reconnect", "等待玩家重连", lang: lang)
        }
        if engine.players.count < 3 {
            return L10n.t("Need 3+ Players", "至少 3 人开始", lang: lang)
        }
        return L10n.t("Deal Roles", "发牌入夜", lang: lang)
    }

    // MARK: - 2. Night Phase (Focused Tactile Secret Card + Skill Stage)

    private var nightHostView: some View {
        let doneCount = engine.players.filter(\.nightSubmitted).count
        let hideIndividualSpeed = engine.nightElapsedSeconds < 12

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // Clean status header (no heavy box!)
                HStack {
                    Label(L10n.t("Night Phase", "黑夜行动", lang: lang), systemImage: "moon.stars.fill")
                        .font(PCFont.display(20))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(L10n.t("\(doneCount)/\(engine.players.count) ready", "已完成 \(doneCount)/\(engine.players.count)", lang: lang))
                        .font(PCFont.heading(13.5).monospacedDigit())
                        .foregroundStyle(doneCount == engine.players.count ? Color(hex: "38E0A8") : goldStart)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(GamePlayPalette.darkSurface, in: Capsule())
                }

                HostPrivateHand(engine: engine, lang: lang, draftVoteID: $draftVoteID)

                // Collapsible table progress (keeps stage uncluttered!)
                if !hideIndividualSpeed {
                    collapsibleProgressBar(
                        title: L10n.t("Table Progress (\(doneCount)/\(engine.players.count))", "全桌进度（\(doneCount)/\(engine.players.count)）", lang: lang),
                        rows: engine.players.map { ($0.name, $0.avatar, $0.nightSubmitted, $0.nightSubmitted ? L10n.t("Done", "已完成", lang: lang) : L10n.t("Acting", "思考中", lang: lang)) }
                    )
                }

                collapsibleDeckBar(engine.rolesDeck)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(L10n.t("Start Day Early", "提前天亮", lang: lang)) {
                showForceSunriseConfirm = true
            }
            .font(PCFont.heading(14.5))
            .foregroundStyle(.white.opacity(0.62))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(bgCanvas)
        }
    }

    // MARK: - 3. Day Discussion & Voting (Frameless Timer + Focused Voting)

    private var discussHostView: some View {
        let votedCount = engine.players.filter { $0.votedTargetID != nil }.count
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // Frameless countdown hero (matches single-phone Imposter!)
                VStack(spacing: 10) {
                    Text(L10n.t("Sunrise · Catch the Devil", "天亮了 · 找出小恶魔", lang: lang))
                        .font(PCFont.heading(15))
                        .foregroundStyle(.white.opacity(0.68))

                    Text(formattedTime(engine.discussSecondsLeft))
                        .font(PCFont.display(54))
                        .monospacedDigit()
                        .foregroundStyle(engine.discussSecondsLeft <= 5 ? Color(hex: "FF5C77") : engine.discussSecondsLeft <= 15 ? goldStart : .white)

                    HStack(spacing: 10) {
                        Button(engine.isTimerRunning ? L10n.t("Pause", "暂停", lang: lang) : L10n.t("Resume", "继续", lang: lang)) {
                            engine.isTimerRunning.toggle()
                            SoundHapticsManager.shared.tap()
                        }
                        .font(PCFont.heading(13.5))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(GamePlayPalette.darkSurface, in: Capsule())

                        Button("+30s") {
                            engine.discussSecondsLeft += 30
                            SoundHapticsManager.shared.tap()
                        }
                        .font(PCFont.heading(13.5))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(GamePlayPalette.darkSurface, in: Capsule())

                        Text(L10n.t("\(votedCount)/\(engine.players.count) voted", "已投 \(votedCount)/\(engine.players.count)", lang: lang))
                            .font(PCFont.heading(13.5).monospacedDigit())
                            .foregroundStyle(Color(hex: "38E0A8"))
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .background(Color(hex: "38E0A8").opacity(0.14), in: Capsule())
                    }
                }
                .padding(.vertical, 6)

                HostPrivateHand(engine: engine, lang: lang, draftVoteID: $draftVoteID)

                collapsibleProgressBar(
                    title: L10n.t("Votes Locked (\(votedCount)/\(engine.players.count))", "投票进度（\(votedCount)/\(engine.players.count)）", lang: lang),
                    rows: engine.players.map { ($0.name, $0.avatar, $0.votedTargetID != nil, $0.votedTargetID != nil ? L10n.t("Voted", "已投票", lang: lang) : L10n.t("Thinking", "未投", lang: lang)) }
                )

                Button(L10n.t("Reveal Votes Early", "提前揭晓投票结果", lang: lang)) {
                    showRevealConfirm = true
                }
                .font(PCFont.heading(15))
                .foregroundStyle(.white.opacity(0.7))
                .frame(minHeight: 44)

                collapsibleDeckBar(engine.rolesDeck)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let me = engine.hostPlayer {
                hostVoteButton(me: me)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(bgCanvas)
            }
        }
    }

    private func hostVoteButton(me: LANRoomPlayer) -> some View {
        let others = engine.players.filter { $0.id != me.id }
        let pickedName = others.first(where: { $0.id == draftVoteID })?.name ?? ""
        let lockedName = others.first(where: { $0.id == me.votedTargetID })?.name ?? ""
        let isSameLocked = !draftVoteID.isEmpty && draftVoteID == me.votedTargetID

        return Button(
                isSameLocked
                    ? L10n.t("Voted · \(lockedName)", "已投给 \(lockedName)", lang: lang)
                    : (pickedName.isEmpty
                        ? L10n.t("Select a Player", "选择一名玩家", lang: lang)
                        : L10n.t("Vote \(pickedName)", "确认投给 \(pickedName)", lang: lang))
            ) {
                engine.submitVote(playerID: me.id, targetID: draftVoteID)
            }
            .buttonStyle(GameRoundButtonStyle())
            .disabled(pickedName.isEmpty || isSameLocked)
    }

    // MARK: - 4. Result + 3 Center Cards + Night Truth Timeline

    private var resultHostView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                NightResultCard(won: engine.townWon, headline: engine.resultBanner, reason: engine.resultReason)

                // 3 Final Center Cards
                if !engine.centerFinalRoles.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L10n.t("Center Cards", "桌心底牌", lang: lang))
                            .font(PCFont.display(17))
                            .foregroundStyle(.white)

                        HStack(spacing: 10) {
                            ForEach(Array(engine.centerFinalRoles.enumerated()), id: \.offset) { idx, role in
                                VStack(spacing: 6) {
                                    OneNightRoleBadge(roleID: role.id, size: 52)
                                    Text(role.shortTitle(lang))
                                        .font(PCFont.heading(13.5))
                                        .foregroundStyle(role.isEvil ? Color(hex: "FF788B") : .white)
                                        .lineLimit(1)
                                    Text("#\(idx + 1)")
                                        .font(PCFont.caption(11))
                                        .foregroundStyle(Color.white.opacity(0.45))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }
                    }
                    .padding(16)
                    .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }

                // Final Identities
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.t("Final Identities", "全员身份", lang: lang))
                        .font(PCFont.display(17))
                        .foregroundStyle(.white)

                    ForEach(Array(engine.players.enumerated()), id: \.element.id) { idx, p in
                        let isElim = engine.eliminatedIDs.contains(p.id)
                        let votes = engine.players.filter { $0.votedTargetID == p.id }.count
                        HStack(spacing: 12) {
                            PlayerAvatarView(avatar: p.avatar, size: 42)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(p.name)
                                        .font(PCFont.heading(16))
                                        .foregroundStyle(.white)
                                    if isElim {
                                        Text(L10n.t("OUT", "出局", lang: lang))
                                            .font(PCFont.title(10.5))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Color(hex: "E63956"), in: Capsule())
                                    }
                                }
                                if let initR = p.initialRole, let finR = p.finalRole {
                                    HStack(spacing: 5) {
                                        OneNightRoleBadge(roleID: finR.id, size: 20)
                                        Text(initR == finR
                                             ? finR.title(lang)
                                             : "\(initR.title(lang)) → \(finR.title(lang))")
                                            .font(PCFont.caption(13))
                                            .foregroundStyle(finR.isEvil ? Color(hex: "FF788B") : Color(hex: "6BF2C4"))
                                    }
                                }
                            }
                            Spacer()
                            Text(L10n.t("\(votes)", "\(votes) 票", lang: lang))
                                .font(PCFont.heading(14).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        .padding(.vertical, 6)
                        if idx + 1 < engine.players.count {
                            GameSetupDivider()
                        }
                    }
                }
                .padding(16)
                .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                // Night Truth Timeline
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.t("Night Timeline", "昨晚真相", lang: lang))
                        .font(PCFont.display(17))
                        .foregroundStyle(goldStart)

                    ForEach(engine.timeline) { ev in
                        HStack(spacing: 12) {
                            OneNightRoleBadge(roleID: ev.role, size: 38)
                            Text(ev.summary)
                                .font(PCFont.body(14))
                                .foregroundStyle(.white.opacity(0.90))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(16)
                .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 10) {
                Button(L10n.t("Lobby", "返回大厅", lang: lang)) {
                    engine.returnToLobby()
                }
                .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))

                Button(L10n.t("Play Again", "再来一局", lang: lang)) {
                    attemptStartMatch()
                }
                .buttonStyle(GameRoundButtonStyle())
                .disabled(!canStartFromLobby)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(bgCanvas)
        }
    }

    // MARK: - Shared Deck & Progress Helpers

    private func deckPreviewCard(_ deck: [OneNightRole]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("Role Deck", "本局身份牌", lang: lang))
                    .font(PCFont.display(17))
                    .foregroundStyle(.white)
                Spacer()
                Text(L10n.t("\(deck.count) cards", "\(deck.count) 张（含 3 底牌）", lang: lang))
                    .font(PCFont.caption(12.5))
                    .foregroundStyle(.white.opacity(0.55))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(deck.enumerated()), id: \.offset) { _, role in
                        VStack(spacing: 6) {
                            OneNightRoleBadge(roleID: role.id, size: 48)
                            Text(role.shortTitle(lang))
                                .font(PCFont.caption(11.5))
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(1)
                        }
                        .frame(width: 60)
                    }
                }
            }
        }
        .padding(16)
        .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func collapsibleProgressBar(title: String, rows: [(name: String, avatar: PlayerAvatar, done: Bool, status: String)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showProgressList.toggle() }
            } label: {
                HStack {
                    Text(title)
                        .font(PCFont.heading(14.5))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Image(systemName: showProgressList ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showProgressList {
                VStack(spacing: 6) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 10) {
                            PlayerAvatarView(avatar: row.avatar, size: 30)
                            Text(row.name)
                                .font(PCFont.heading(15))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(row.status)
                                .font(PCFont.caption(12.5))
                                .foregroundStyle(row.done ? Color(hex: "38E0A8") : .white.opacity(0.45))
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(panelFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func collapsibleDeckBar(_ deck: [OneNightRole]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showDeckPreview.toggle() }
            } label: {
                HStack {
                    Text(L10n.t("Roles in Deck (\(deck.count))", "本局角色牌堆（\(deck.count) 张）", lang: lang))
                        .font(PCFont.heading(14.5))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Image(systemName: showDeckPreview ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showDeckPreview {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(deck.enumerated()), id: \.offset) { _, role in
                            HStack(spacing: 6) {
                                OneNightRoleBadge(roleID: role.id, size: 24)
                                Text(role.shortTitle(lang))
                                    .font(PCFont.caption(12))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.07), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(panelFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func formattedTime(_ sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
    }


}

// MARK: - Shared Role Icon Badge, Tactile Secret Card & Result Views

/// Clean SF-Symbol-weight vector silhouette of a horned Little Devil (24×24 coordinate space).
private struct DevilGlyphShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }

        var path = Path()
        // Horned head silhouette
        path.move(to: pt(12.0, 6.8))
        path.addLine(to: pt(14.3, 6.8))
        path.addQuadCurve(to: pt(19.6, 2.2), control: pt(17.8, 5.2))
        path.addQuadCurve(to: pt(18.6, 9.6), control: pt(20.6, 6.4))
        path.addCurve(to: pt(16.8, 19.0), control1: pt(20.0, 12.2), control2: pt(19.4, 16.4))
        path.addQuadCurve(to: pt(12.0, 21.2), control: pt(14.5, 21.2))
        path.addQuadCurve(to: pt(7.2, 19.0), control: pt(9.5, 21.2))
        path.addCurve(to: pt(5.4, 9.6), control1: pt(4.6, 16.4), control2: pt(4.0, 12.2))
        path.addQuadCurve(to: pt(4.4, 2.2), control: pt(3.4, 6.4))
        path.addQuadCurve(to: pt(9.7, 6.8), control: pt(6.2, 5.2))
        path.closeSubpath()

        // Left slanted eye cutout
        path.move(to: pt(7.2, 11.4))
        path.addLine(to: pt(11.0, 13.0))
        path.addQuadCurve(to: pt(7.4, 13.9), control: pt(9.5, 14.9))
        path.addQuadCurve(to: pt(7.2, 11.4), control: pt(6.7, 12.7))
        path.closeSubpath()

        // Right slanted eye cutout
        path.move(to: pt(16.8, 11.4))
        path.addLine(to: pt(13.0, 13.0))
        path.addQuadCurve(to: pt(16.6, 13.9), control: pt(14.5, 14.9))
        path.addQuadCurve(to: pt(16.8, 11.4), control: pt(17.3, 12.7))
        path.closeSubpath()

        // Mischievous grin cutout
        path.move(to: pt(8.6, 16.2))
        path.addQuadCurve(to: pt(15.4, 16.2), control: pt(12.0, 18.0))
        path.addQuadCurve(to: pt(15.0, 17.5), control: pt(15.8, 16.8))
        path.addQuadCurve(to: pt(9.0, 17.5), control: pt(12.0, 19.6))
        path.addQuadCurve(to: pt(8.6, 16.2), control: pt(8.2, 16.8))
        path.closeSubpath()

        return path
    }
}

/// Clean SF-Symbol-weight vector silhouette of a dizzy "Drunk / 糊涂蛋" (24×24 coordinate space).
private struct DrunkGlyphShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }
        func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(
                x: rect.minX + (cx - r) * sx,
                y: rect.minY + (cy - r) * sy,
                width: r * 2 * sx,
                height: r * 2 * sy
            ))
        }

        var path = Path()

        // Tilted cartoon dizzy halo ring above head (outer minus inner via even-odd)
        let haloCenter = pt(12.0, 4.4)
        let angle = -10.0 * .pi / 180.0
        let tilt = CGAffineTransform(translationX: haloCenter.x, y: haloCenter.y)
            .rotated(by: angle)
            .translatedBy(x: -haloCenter.x, y: -haloCenter.y)
        let outerHalo = Path(ellipseIn: CGRect(
            x: rect.minX + (12.0 - 6.6) * sx,
            y: rect.minY + (4.4 - 2.1) * sy,
            width: 13.2 * sx,
            height: 4.2 * sy
        )).applying(tilt)
        let innerHalo = Path(ellipseIn: CGRect(
            x: rect.minX + (12.0 - 4.7) * sx,
            y: rect.minY + (4.4 - 0.95) * sy,
            width: 9.4 * sx,
            height: 1.9 * sy
        )).applying(tilt)
        path.addPath(outerHalo)
        path.addPath(innerHalo)

        // Smooth egg/round head silhouette
        path.addEllipse(in: CGRect(
            x: rect.minX + 4.6 * sx,
            y: rect.minY + 7.8 * sy,
            width: 14.8 * sx,
            height: 13.6 * sy
        ))

        // Left big woozy eye cutout + off-center solid pupil
        path.addPath(circle(9.0, 13.6, 2.05))
        path.addPath(circle(9.5, 13.2, 0.8))

        // Right smaller higher woozy eye cutout + off-center solid pupil
        path.addPath(circle(15.1, 13.0, 1.5))
        path.addPath(circle(14.7, 13.3, 0.6))

        // Goofy wavy mouth cutout
        path.move(to: pt(8.5, 17.5))
        path.addCurve(to: pt(12.0, 17.4), control1: pt(9.5, 16.1), control2: pt(10.8, 18.6))
        path.addCurve(to: pt(15.5, 17.3), control1: pt(13.2, 16.2), control2: pt(14.5, 18.5))
        path.addQuadCurve(to: pt(15.7, 18.4), control: pt(16.1, 17.8))
        path.addCurve(to: pt(12.0, 18.6), control1: pt(14.5, 19.8), control2: pt(13.2, 17.4))
        path.addCurve(to: pt(8.3, 18.5), control1: pt(10.8, 19.8), control2: pt(9.5, 17.4))
        path.addQuadCurve(to: pt(8.5, 17.5), control: pt(7.9, 18.0))
        path.closeSubpath()

        return path
    }
}

private struct OneNightRoleBadge: View {
    let roleID: String
    var size: CGFloat = 52
    var onLightCard: Bool = false

    private var accent: Color { Color(hex: OneNightRole.accentHex(for: roleID)) }
    private var symbol: String { OneNightRole.symbolName(for: roleID) }

    var body: some View {
        let corner = size * 0.28
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(accent.opacity(onLightCard ? 0.14 : 0.18))
            .overlay {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(accent.opacity(onLightCard ? 0.28 : 0.34), lineWidth: 1.2)
            }
            .overlay {
                if roleID == OneNightRole.demon.rawValue {
                    DevilGlyphShape()
                        .fill(accent, style: FillStyle(eoFill: true))
                        .frame(width: size * 0.62, height: size * 0.62)
                } else if roleID == OneNightRole.king.rawValue {
                    DrunkGlyphShape()
                        .fill(accent, style: FillStyle(eoFill: true))
                        .frame(width: size * 0.62, height: size * 0.62)
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.46, weight: .bold))
                        .foregroundStyle(accent)
                }
            }
            .frame(width: size, height: size)
    }
}

private struct NightResultCard: View {
    let won: Bool
    let headline: String
    let reason: String

    var body: some View {
        let accent = won ? PCColor.brightYellow : Color(hex: "FF4D6D")
        VStack(spacing: 14) {
            Circle()
                .fill(accent.opacity(0.16))
                .overlay {
                    Circle().strokeBorder(accent.opacity(0.35), lineWidth: 1.5)
                }
                .overlay {
                    if won {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(accent)
                    } else {
                        DevilGlyphShape()
                            .fill(accent, style: FillStyle(eoFill: true))
                            .frame(width: 50, height: 50)
                    }
                }
                .frame(width: 88, height: 88)
            Text(headline)
                .font(PCFont.display(30))
                .foregroundStyle(won ? PCColor.brightYellow : Color(hex: "FF6B81"))
            Text(reason)
                .font(PCFont.body(15.5))
                .foregroundStyle(.white.opacity(0.76))
        }
        .multilineTextAlignment(.center)
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

private struct NightSecretPeekCard: View {
    let playerName: String
    let playerAvatar: PlayerAvatar
    let roleID: String
    let roleTitle: String
    let teamName: String
    let isEvil: Bool
    let ability: String
    var original: String? = nil
    var nightNote: String? = nil
    let lang: AppLanguage
    var height: CGFloat = 350

    private let coverGradient = LinearGradient(
        colors: [Color(hex: "163733"), Color(hex: "0C1A1D")],
        startPoint: .top,
        endPoint: .bottom
    )

    var body: some View {
        SecretPeekCard(
            coverBackground: AnyShapeStyle(coverGradient),
            height: height,
            lang: lang,
            coverInk: .white
        ) {
            VStack(spacing: 14) {
                Text(playerName)
                    .font(PCFont.display(28))
                    .foregroundStyle(Color(hex: "FFD35E"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                GamePlayerAvatarHero(avatar: playerAvatar, size: 118)
                Label(L10n.t("Secret Identity", "秘密身份", lang: lang), systemImage: "moon.stars.fill")
                    .font(PCFont.caption(13))
                    .foregroundStyle(.white.opacity(0.65))
            }
        } revealContent: {
            VStack(spacing: 6) {
                OneNightRoleBadge(roleID: roleID, size: 52, onLightCard: true)

                Text(teamName)
                    .font(PCFont.title(11))
                    .foregroundStyle(isEvil ? Color(hex: "D92B4B") : Color(hex: "126E43"))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 3.5)
                    .background(
                        (isEvil ? Color(hex: "E63956") : Color(hex: "16A366")).opacity(0.12),
                        in: Capsule()
                    )

                Text(roleTitle)
                    .font(PCFont.display(26))
                    .foregroundStyle(isEvil ? Color(hex: "D92B4B") : GamePlayPalette.cardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if let original {
                    Text(original)
                        .font(PCFont.caption(12))
                        .foregroundStyle(GamePlayPalette.cardInk.opacity(0.55))
                }

                // Once a clue exists, don't show an obsolete or newly acquired night action.
                if let note = nightNote, !note.isEmpty {
                    Text(note)
                        .font(PCFont.heading(12.5))
                        .foregroundStyle(Color(hex: "8A5300"))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(hex: "FFD35E").opacity(0.28), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else if original == nil {
                    Text(ability)
                        .font(PCFont.body(13))
                        .foregroundStyle(GamePlayPalette.cardInk.opacity(0.72))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.78)
                        .lineLimit(4)
                }
            }
        }
    }
}

private struct HostPrivateHand: View {
    @ObservedObject var engine: OneNightLANEngine
    let lang: AppLanguage
    @State private var selectedTargets: [String] = []
    @State private var selectedCenters: [Int] = []
    @Binding var draftVoteID: String
    @State private var clericUsesCenter = false

    private let goldStart = Color(hex: "FFD35E")

    var body: some View {
        if let me = engine.hostPlayer, let initialRole = me.initialRole {
            let knownRole: OneNightRole = {
                if engine.phase == .discuss, initialRole == .dj, let f = me.finalRole { return f }
                if (engine.phase == .discuss || me.nightSubmitted), initialRole == .detective, let s = me.stolenRoleKnown { return s }
                return initialRole
            }()

            VStack(spacing: 14) {
                NightSecretPeekCard(
                    playerName: me.name,
                    playerAvatar: me.avatar,
                    roleID: knownRole.id,
                    roleTitle: knownRole.title(lang),
                    teamName: knownRole.teamName(lang),
                    isEvil: knownRole.isEvil,
                    ability: knownRole.abilityDescription(lang),
                    original: knownRole == initialRole ? nil : L10n.t("Started as \(initialRole.title(lang))", "初始身份：\(initialRole.title(lang))", lang: lang),
                    nightNote: me.nightSubmitted || engine.phase == .discuss ? me.nightNote : nil,
                    lang: lang,
                    height: engine.phase == .discuss ? 344 : 350
                )

                if engine.phase == .night {
                    nightControls(me: me, role: initialRole)
                } else if engine.phase == .discuss {
                    voteControls(me: me)
                }
            }

        }
    }

    @ViewBuilder
    private func nightControls(me: LANRoomPlayer, role: OneNightRole) -> some View {
        let others = engine.players.filter { $0.id != me.id }
        if me.nightSubmitted {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(Color(hex: "38E0A8"))
                Text(L10n.t("Night Action Locked", "夜晚行动已完成", lang: lang))
                    .font(PCFont.display(18))
                    .foregroundStyle(.white)
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            VStack(spacing: 12) {
                switch role {
                case .demon:
                    let fellows = others.filter { $0.initialRole == .demon }
                    if fellows.isEmpty {
                        Text(L10n.t("Lone Devil · Peek at 1 of the 3 undealt cards", "孤狼恶魔 · 可从 3 张没发给玩家的底牌中偷看 1 张", lang: lang))
                            .font(PCFont.heading(15))
                            .foregroundStyle(.white)
                        centerPicker(maxCount: 1)
                        submitButton(L10n.t("Peek Card", "确认偷看", lang: lang), enabled: selectedCenters.count == 1) {
                            engine.submitNightAction(playerID: me.id, actionType: "demon_peek", targetIds: [], centerIndices: selectedCenters)
                        }
                        ghostButton(L10n.t("Skip", "跳过不看", lang: lang)) {
                            engine.submitNightAction(playerID: me.id, actionType: "skip", targetIds: [], centerIndices: [])
                        }
                    } else {
                        Text(L10n.t("Fellow Devil: \(fellows.map(\.name).joined(separator: ", "))", "恶魔同伙：\(fellows.map(\.name).joined(separator: "、"))", lang: lang))
                            .font(PCFont.heading(16))
                            .foregroundStyle(Color(hex: "FF788B"))
                        submitButton(L10n.t("Got It", "确认入睡", lang: lang), enabled: true) {
                            engine.submitNightAction(playerID: me.id, actionType: "confirm", targetIds: [], centerIndices: [])
                        }
                    }

                case .cleric:
                    Picker("", selection: $clericUsesCenter) {
                        Text(L10n.t("1 Player", "查 1 位玩家", lang: lang)).tag(false)
                        Text(L10n.t("2 Center Cards", "查 2 张底牌", lang: lang)).tag(true)
                    }
                    .pickerStyle(.segmented)

                    if clericUsesCenter {
                        centerPicker(maxCount: 2)
                        submitButton(L10n.t("Inspect 2 Cards", "查验底牌", lang: lang), enabled: selectedCenters.count == 2) {
                            engine.submitNightAction(playerID: me.id, actionType: "peek_center", targetIds: [], centerIndices: selectedCenters)
                        }
                    } else {
                        playerPicker(others, maxCount: 1)
                        submitButton(L10n.t("Inspect Player", "查验身份", lang: lang), enabled: selectedTargets.count == 1) {
                            engine.submitNightAction(playerID: me.id, actionType: "peek_player", targetIds: selectedTargets, centerIndices: [])
                        }
                    }

                    ghostButton(L10n.t("Skip", "跳过不看", lang: lang)) {
                        engine.submitNightAction(playerID: me.id, actionType: "skip", targetIds: [], centerIndices: [])
                    }
                case .detective:
                    Text(L10n.t("Pick a player to steal from", "选择偷牌目标", lang: lang))
                        .font(PCFont.heading(15))
                        .foregroundStyle(.white)
                    playerPicker(others, maxCount: 1)
                    submitButton(L10n.t("Steal & Swap", "偷走并互换", lang: lang), enabled: selectedTargets.count == 1) {
                        engine.submitNightAction(playerID: me.id, actionType: "steal", targetIds: selectedTargets, centerIndices: [])
                    }
                    ghostButton(L10n.t("Skip", "跳过不换", lang: lang)) {
                        engine.submitNightAction(playerID: me.id, actionType: "skip", targetIds: [], centerIndices: [])
                    }

                case .magician:
                    Text(L10n.t("Pick 2 players to swap", "选 2 人悄悄互换", lang: lang))
                        .font(PCFont.heading(15))
                        .foregroundStyle(.white)
                    playerPicker(others, maxCount: 2)
                    submitButton(L10n.t("Swap Cards", "确认互换", lang: lang), enabled: selectedTargets.count == 2) {
                        engine.submitNightAction(playerID: me.id, actionType: "swap", targetIds: selectedTargets, centerIndices: [])
                    }
                    ghostButton(L10n.t("Skip", "跳过不换", lang: lang)) {
                        engine.submitNightAction(playerID: me.id, actionType: "skip", targetIds: [], centerIndices: [])
                    }

                case .king:
                    Text(L10n.t("Swap blindly with 1 center card", "盲换 1 张桌心底牌", lang: lang))
                        .font(PCFont.heading(15))
                        .foregroundStyle(.white)
                    centerPicker(maxCount: 1)
                    submitButton(L10n.t("Swap Blindly", "确认盲换", lang: lang), enabled: selectedCenters.count == 1) {
                        engine.submitNightAction(playerID: me.id, actionType: "drunk", targetIds: [], centerIndices: selectedCenters)
                    }

                case .dj, .painter, .skater:
                    submitButton(L10n.t("Confirm & Sleep", "确认入睡", lang: lang), enabled: true) {
                        engine.submitNightAction(playerID: me.id, actionType: "sleep", targetIds: [], centerIndices: [])
                    }
                }
            }
            .padding(role == .dj || role == .painter || role == .skater ? 0 : 16)
            .background(
                role == .dj || role == .painter || role == .skater ? Color.clear : GamePlayPalette.darkSurface,
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
        }
    }

    private func voteControls(me: LANRoomPlayer) -> some View {
        let others = engine.players.filter { $0.id != me.id }
        return VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("Vote for the Devil", "投出小恶魔", lang: lang))
                .font(PCFont.display(18))
                .foregroundStyle(.white)

            LazyVStack(spacing: 9) {
                ForEach(others) { p in
                    Button {
                        draftVoteID = p.id
                        SoundHapticsManager.shared.tap()
                    } label: {
                        SuspectRow(name: p.name, avatar: p.avatar,
                                   isSelected: draftVoteID.isEmpty ? me.votedTargetID == p.id : draftVoteID == p.id)
                    }
                    .buttonStyle(PCPressButtonStyle())
                }
            }
        }
    }

    private func playerPicker(_ list: [LANRoomPlayer], maxCount: Int) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(list) { p in
                let picked = selectedTargets.contains(p.id)
                Button {
                    if picked { selectedTargets.removeAll { $0 == p.id } }
                    else if maxCount == 1 { selectedTargets = [p.id] }
                    else if selectedTargets.count < maxCount { selectedTargets.append(p.id) }
                    SoundHapticsManager.shared.tap()
                } label: {
                    HStack(spacing: 10) {
                        PlayerAvatarView(avatar: p.avatar, size: 32)
                        Text(p.name)
                            .font(PCFont.heading(15))
                            .foregroundStyle(picked ? GamePlayPalette.cardInk : .white)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(picked ? p.avatar.cardColor : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PCPressButtonStyle())
            }
        }
    }

    private func centerPicker(maxCount: Int) -> some View {
        HStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { idx in
                let picked = selectedCenters.contains(idx)
                Button {
                    if picked { selectedCenters.removeAll { $0 == idx } }
                    else if maxCount == 1 { selectedCenters = [idx] }
                    else if selectedCenters.count < maxCount { selectedCenters.append(idx) }
                    SoundHapticsManager.shared.tap()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: picked ? "checkmark.circle.fill" : "questionmark.circle.fill")
                            .font(.system(size: 20, weight: .bold))
                        Text(L10n.t("Card #\(idx + 1)", "底牌 #\(idx + 1)", lang: lang))
                            .font(PCFont.heading(13.5))
                    }
                    .foregroundStyle(picked ? GamePlayPalette.cardInk : .white)
                    .frame(maxWidth: .infinity, minHeight: 68)
                    .background(picked ? goldStart : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PCPressButtonStyle())
            }
        }
    }

    private func submitButton(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GameRoundButtonStyle())
            .disabled(!enabled)
    }

    private func ghostButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GameRoundButtonStyle(fill: Color.white.opacity(0.08), foreground: .white))
    }
}

// MARK: - Native iOS LAN Client Play View (Unified Clean Party Experience)

struct OneNightLANClientPlayView: View {
    @ObservedObject var client: OneNightLANClientController
    let lang: AppLanguage
    let onLeave: () -> Void

    @State private var selectedTargets: [String] = []
    @State private var selectedCenters: [Int] = []
    @State private var draftVoteID: String = ""
    @State private var clericUsesCenter = false
    @State private var showDeck = false
    @State private var showRules = false
    @State private var showLeaveConfirm = false
    @State private var lastPhase: String = ""

    private let panelFill = GamePlayPalette.darkSurface
    private let goldStart = Color(hex: "FFD35E")
    private let goldInk = Color(hex: "1B1228")

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                Button { showLeaveConfirm = true } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(GamePlayPalette.darkSurface, in: Circle())
                }
                .buttonStyle(PCPressButtonStyle())

                if let st = client.state, st.phase != "lobby" {
                    LANPlayIdentity(player: st.players.first { $0.id == st.playerId }.map { ($0.name, $0.avatar ?? .king) },
                                    game: L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang))
                } else {
                    Spacer()
                    Text("#\(client.state?.roomCode ?? "----")")
                        .font(PCFont.display(20)).monospacedDigit().foregroundStyle(.white)
                    Spacer()
                }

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

            if client.isDisconnected {
                LANConnectionNotice(
                    reconnecting: client.isConnecting,
                    lang: lang,
                    onRetry: { Task { await client.reconnect() } },
                    onLeave: onLeave
                )
            }

            if let st = client.state {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        switch st.phase {
                        case "lobby":   clientLobby(st)
                        case "night":   clientNight(st)
                        case "discuss": clientDiscuss(st)
                        case "result":  clientResult(st)
                        default:        ProgressView().padding(40)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .disabled(client.isDisconnected)
                .onChange(of: st.phase) { newPhase in
                    if newPhase != lastPhase {
                        selectedTargets = []
                        selectedCenters = []
                        draftVoteID = st.myVoteTargetId ?? ""
                        clericUsesCenter = false
                        lastPhase = newPhase
                    }
                }
            } else {
                Spacer()
                ProgressView()
                Spacer()
            }
        }
        .sheet(isPresented: $showRules) {
            OneNightRulesSheet(lang: lang)
                .preferredColorScheme(.dark)
        }
        .alert(L10n.t("Leave This Room?", "退出当前房间？", lang: lang), isPresented: $showLeaveConfirm) {
            Button(L10n.t("Stay", "留下", lang: lang), role: .cancel) {}
            Button(L10n.t("Leave", "退出房间", lang: lang), role: .destructive) { onLeave() }
        }
    }

    // MARK: Client Phases

    private func clientLobby(_ st: PlayerClientStateDTO) -> some View {
        VStack(spacing: 14) {
            // Hero header
            HStack(spacing: 14) {
                Image(decorative: "cover-oneNightMafia")
                    .resizable().scaledToFill()
                    .frame(width: 72, height: 90)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang))
                        .font(PCFont.display(22))
                        .foregroundStyle(.white)
                    HStack(spacing: 6) {
                        Circle().fill(Color(hex: "38E0A8")).frame(width: 7, height: 7)
                        Text(L10n.t("Waiting for host to deal", "等待房主发牌开局", lang: lang))
                            .font(PCFont.caption(12.5))
                            .foregroundStyle(.white.opacity(0.62))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            // Seated players
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L10n.t("Players", "已入座", lang: lang))
                        .font(PCFont.display(17))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(st.players.count) / 10")
                        .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(hex: "38E0A8"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.07), in: Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 4)

                ForEach(Array(st.players.enumerated()), id: \.element.id) { idx, p in
                    HStack(spacing: 12) {
                        ZStack(alignment: .bottomTrailing) {
                            PlayerAvatarView(avatar: p.avatar ?? .king, size: 38)
                            Circle()
                                .fill(p.isOnline ? Color(hex: "38E0A8") : Color.white.opacity(0.32))
                                .frame(width: 10, height: 10)
                                .overlay { Circle().strokeBorder(GamePlayPalette.darkSurface, lineWidth: 2) }
                        }
                        Text(p.id == st.playerId ? "\(p.name) \(L10n.t("(You)", "（我）", lang: lang))" : p.name)
                            .font(PCFont.heading(16))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        if p.id == st.playerId {
                            LANProfileEditButton(name: p.name,
                                                 roomNames: st.players.filter { $0.id != p.id }.map(\.name),
                                                 avatar: p.avatar, saveGuest: client.updateProfile)
                        } else if p.isHost {
                            badge(L10n.t("Host", "房主", lang: lang), color: goldStart, ink: goldInk)
                        } else if !p.isOnline {
                            Text(L10n.t("Offline", "离线", lang: lang))
                                .font(PCFont.caption(11.5))
                                .foregroundStyle(Color(hex: "FF758F"))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    if idx + 1 < st.players.count {
                        GameSetupDivider()
                    }
                }
            }
            .padding(.bottom, 8)
            .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            clientDeckCard(st.rolesInPlay)
        }
    }

    private func clientNight(_ st: PlayerClientStateDTO) -> some View {
        let others = st.players.filter { $0.id != st.playerId }
        let me = st.players.first { $0.id == st.playerId }
        let doneCount = st.players.filter(\.nightDone).count

        return VStack(spacing: 16) {
            HStack {
                Label(L10n.t("Night Phase", "黑夜行动", lang: lang), systemImage: "moon.stars.fill")
                    .font(PCFont.display(20))
                    .foregroundStyle(.white)
                Spacer()
                Text(L10n.t("\(doneCount)/\(st.players.count) ready", "已完成 \(doneCount)/\(st.players.count)", lang: lang))
                    .font(PCFont.heading(13.5).monospacedDigit())
                    .foregroundStyle(goldStart)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(panelFill, in: Capsule())
            }

            if let r = st.myInitialRole {
                let displayRole = st.myFinalRoleIfKnown ?? r
                NightSecretPeekCard(
                    playerName: me?.name ?? L10n.t("You", "你", lang: lang),
                    playerAvatar: me?.avatar ?? .king,
                    roleID: displayRole.id,
                    roleTitle: displayRole.title,
                    teamName: displayRole.team,
                    isEvil: displayRole.isEvil,
                    ability: displayRole.ability,
                    original: displayRole.id == r.id ? nil : L10n.t("Started as \(r.title)", "初始身份：\(r.title)", lang: lang),
                    nightNote: st.nightSubmitted ? st.nightNote : nil,
                    lang: lang,
                    height: 350
                )

                if st.nightSubmitted {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(Color(hex: "38E0A8"))
                        Text(L10n.t("Night Action Locked", "夜晚行动已完成", lang: lang))
                            .font(PCFont.display(18))
                            .foregroundStyle(.white)
                        Text(L10n.t("Waiting for others… (\(doneCount)/\(st.players.count))", "等待其他玩家（\(doneCount)/\(st.players.count)）", lang: lang))
                            .font(PCFont.caption(13))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    clientNightSkillCard(st: st, roleID: r.id, others: others)
                }
            }

            if let err = client.errorMessage {
                Text(err)
                    .font(PCFont.caption(13))
                    .foregroundStyle(Color(hex: "FF758F"))
            }

            clientDeckCard(st.rolesInPlay)
        }
    }

    @ViewBuilder
    private func clientNightSkillCard(st: PlayerClientStateDTO, roleID: String, others: [PublicPlayerDTO]) -> some View {
        VStack(spacing: 12) {
            switch roleID {
            case "demon":
                if st.isLoneDemon {
                    Text(L10n.t("Lone Devil · Peek at 1 of the 3 undealt cards", "孤狼恶魔 · 可从 3 张没发给玩家的底牌中偷看 1 张", lang: lang))
                        .font(PCFont.heading(15))
                        .foregroundStyle(.white)
                    clientCenterPicker(maxCount: 1)
                    primaryBtn(L10n.t("Peek Card", "确认偷看", lang: lang), enabled: selectedCenters.count == 1) {
                        Task { await client.submitNightAction(actionType: "demon_peek", targetIds: [], centerIndices: selectedCenters) }
                    }
                    secondaryBtn(L10n.t("Skip", "跳过不看", lang: lang)) {
                        Task { await client.submitNightAction(actionType: "skip", targetIds: [], centerIndices: []) }
                    }
                } else {
                    Text(L10n.t("Fellow Devil: \(st.fellowDemons.joined(separator: ", "))", "恶魔同伙：\(st.fellowDemons.joined(separator: "、"))", lang: lang))
                        .font(PCFont.heading(16))
                        .foregroundStyle(Color(hex: "FF788B"))
                    primaryBtn(L10n.t("Got It", "确认入睡", lang: lang), enabled: true) {
                        Task { await client.submitNightAction(actionType: "confirm", targetIds: [], centerIndices: []) }
                    }
                }

            case "cleric":
                Picker("", selection: $clericUsesCenter) {
                    Text(L10n.t("1 Player", "查 1 位玩家", lang: lang)).tag(false)
                    Text(L10n.t("2 Center Cards", "查 2 张底牌", lang: lang)).tag(true)
                }
                .pickerStyle(.segmented)

                if clericUsesCenter {
                    clientCenterPicker(maxCount: 2)
                    primaryBtn(L10n.t("Inspect 2 Cards", "查验底牌", lang: lang), enabled: selectedCenters.count == 2) {
                        Task { await client.submitNightAction(actionType: "peek_center", targetIds: [], centerIndices: selectedCenters) }
                    }
                } else {
                    clientPlayerPicker(others, maxCount: 1)
                    primaryBtn(L10n.t("Inspect Player", "查验身份", lang: lang), enabled: selectedTargets.count == 1) {
                        Task { await client.submitNightAction(actionType: "peek_player", targetIds: selectedTargets, centerIndices: []) }
                    }
                }

                secondaryBtn(L10n.t("Skip", "跳过不看", lang: lang)) {
                    Task { await client.submitNightAction(actionType: "skip", targetIds: [], centerIndices: []) }
                }
            case "detective":
                Text(L10n.t("Pick a player to steal from", "选择偷牌目标", lang: lang))
                    .font(PCFont.heading(15))
                    .foregroundStyle(.white)
                clientPlayerPicker(others, maxCount: 1)
                primaryBtn(L10n.t("Steal & Swap", "偷走并互换", lang: lang), enabled: selectedTargets.count == 1) {
                    Task { await client.submitNightAction(actionType: "steal", targetIds: selectedTargets, centerIndices: []) }
                }
                secondaryBtn(L10n.t("Skip", "跳过不换", lang: lang)) {
                    Task { await client.submitNightAction(actionType: "skip", targetIds: [], centerIndices: []) }
                }

            case "magician":
                Text(L10n.t("Pick 2 players to swap", "选 2 人悄悄互换", lang: lang))
                    .font(PCFont.heading(15))
                    .foregroundStyle(.white)
                clientPlayerPicker(others, maxCount: 2)
                primaryBtn(L10n.t("Swap Cards", "确认互换", lang: lang), enabled: selectedTargets.count == 2) {
                    Task { await client.submitNightAction(actionType: "swap", targetIds: selectedTargets, centerIndices: []) }
                }
                secondaryBtn(L10n.t("Skip", "跳过不换", lang: lang)) {
                    Task { await client.submitNightAction(actionType: "skip", targetIds: [], centerIndices: []) }
                }

            case "king":
                Text(L10n.t("Swap blindly with 1 center card", "盲换 1 张桌心底牌", lang: lang))
                    .font(PCFont.heading(15))
                    .foregroundStyle(.white)
                clientCenterPicker(maxCount: 1)
                primaryBtn(L10n.t("Swap Blindly", "确认盲换", lang: lang), enabled: selectedCenters.count == 1) {
                    Task { await client.submitNightAction(actionType: "drunk", targetIds: [], centerIndices: selectedCenters) }
                }

            default:
                primaryBtn(L10n.t("Confirm & Sleep", "确认入睡", lang: lang), enabled: true) {
                    Task { await client.submitNightAction(actionType: "sleep", targetIds: [], centerIndices: []) }
                }
            }
        }
        .padding(["demon", "cleric", "detective", "magician", "king"].contains(roleID) ? 16 : 0)
        .background(
            ["demon", "cleric", "detective", "magician", "king"].contains(roleID) ? panelFill : Color.clear,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
    }

    private func clientDiscuss(_ st: PlayerClientStateDTO) -> some View {
        let others = st.players.filter { $0.id != st.playerId }
        let me = st.players.first { $0.id == st.playerId }
        let votedCount = st.players.filter(\.hasVoted).count
        let pickedName = others.first(where: { $0.id == draftVoteID })?.name ?? ""
        let lockedName = others.first(where: { $0.id == st.myVoteTargetId })?.name ?? ""
        let isSameLocked = !draftVoteID.isEmpty && draftVoteID == st.myVoteTargetId
        let displayRole = st.myFinalRoleIfKnown ?? st.myInitialRole

        return VStack(spacing: 16) {
            // Frameless big countdown
            VStack(spacing: 8) {
                Text(L10n.t("Sunrise · Catch the Devil", "天亮了 · 找出小恶魔", lang: lang))
                    .font(PCFont.heading(15))
                    .foregroundStyle(.white.opacity(0.68))
                Text(String(format: "%02d:%02d", st.discussSecondsLeft / 60, st.discussSecondsLeft % 60))
                    .font(PCFont.display(54))
                    .monospacedDigit()
                    .foregroundStyle(st.discussSecondsLeft <= 5 ? Color(hex: "FF5C77") : st.discussSecondsLeft <= 15 ? goldStart : .white)
                Text(L10n.t("\(votedCount)/\(st.players.count) voted", "已投 \(votedCount)/\(st.players.count)", lang: lang))
                    .font(PCFont.heading(13.5).monospacedDigit())
                    .foregroundStyle(Color(hex: "38E0A8"))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color(hex: "38E0A8").opacity(0.14), in: Capsule())
            }
            .padding(.vertical, 6)

            // Tactile Secret Peek Card (same as Host!)
            if let dr = displayRole {
                NightSecretPeekCard(
                    playerName: me?.name ?? L10n.t("You", "你", lang: lang),
                    playerAvatar: me?.avatar ?? .king,
                    roleID: dr.id,
                    roleTitle: dr.title,
                    teamName: dr.team,
                    isEvil: dr.isEvil,
                    ability: dr.ability,
                    original: (st.myFinalRoleIfKnown != nil && st.myFinalRoleIfKnown?.id != st.myInitialRole?.id)
                        ? L10n.t("Started as \(st.myInitialRole?.title ?? "")", "初始身份：\(st.myInitialRole?.title ?? "")", lang: lang)
                        : nil,
                    nightNote: st.nightNote,
                    lang: lang,
                    height: 344
                )
            }

            // Clean Voting Section
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("Vote for the Devil", "投出小恶魔", lang: lang))
                    .font(PCFont.display(18))
                    .foregroundStyle(.white)

                LazyVStack(spacing: 9) {
                    ForEach(others) { p in
                        Button {
                            draftVoteID = p.id
                            SoundHapticsManager.shared.tap()
                        } label: {
                            SuspectRow(name: p.name, avatar: p.avatar ?? .king,
                                       isSelected: draftVoteID.isEmpty ? st.myVoteTargetId == p.id : draftVoteID == p.id)
                        }
                        .buttonStyle(PCPressButtonStyle())
                    }
                }

                primaryBtn(
                    isSameLocked
                        ? L10n.t("Voted · \(lockedName)", "已投给 \(lockedName)", lang: lang)
                        : (pickedName.isEmpty
                            ? L10n.t("Select a Player", "选择一名玩家", lang: lang)
                            : L10n.t("Vote \(pickedName)", "确认投给 \(pickedName)", lang: lang)),
                    enabled: !draftVoteID.isEmpty && !isSameLocked
                ) {
                    Task { await client.submitVote(targetId: draftVoteID) }
                }
            }

            clientDeckCard(st.rolesInPlay)
        }
    }

    private func clientResult(_ st: PlayerClientStateDTO) -> some View {
        let won = st.townWon ?? true
        return VStack(spacing: 16) {
            NightResultCard(won: won, headline: st.resultBanner ?? "", reason: st.resultReason ?? "")
            if !st.eliminatedNames.isEmpty {
                Text(L10n.t("Eliminated: \(st.eliminatedNames.joined(separator: ", "))", "被投出局：\(st.eliminatedNames.joined(separator: "、"))", lang: lang))
                    .font(PCFont.heading(15.5))
                    .foregroundStyle(goldStart)
            }

            if !st.centerFinalRoles.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.t("Center Cards", "桌心底牌", lang: lang))
                        .font(PCFont.display(17))
                        .foregroundStyle(.white)
                    HStack(spacing: 10) {
                        ForEach(Array(st.centerFinalRoles.enumerated()), id: \.offset) { idx, c in
                            VStack(spacing: 6) {
                                OneNightRoleBadge(roleID: c.id, size: 50)
                                Text(c.title)
                                    .font(PCFont.heading(13))
                                    .foregroundStyle(c.isEvil ? Color(hex: "FF788B") : .white)
                                    .lineLimit(1)
                                Text("#\(idx + 1)")
                                    .font(PCFont.caption(11))
                                    .foregroundStyle(Color.white.opacity(0.45))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }
                }
                .padding(16)
                .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("Final Identities", "全员身份", lang: lang))
                    .font(PCFont.display(17))
                    .foregroundStyle(.white)
                ForEach(Array(st.players.enumerated()), id: \.element.id) { idx, p in
                    HStack(spacing: 12) {
                        PlayerAvatarView(avatar: p.avatar ?? .king, size: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(p.name)
                                .font(PCFont.heading(16))
                                .foregroundStyle(.white)
                            HStack(spacing: 5) {
                                if let fr = p.finalRole {
                                    OneNightRoleBadge(roleID: fr, size: 20)
                                }
                                Text(p.initialRoleTitle == p.finalRoleTitle
                                     ? (p.finalRoleTitle ?? "")
                                     : "\(p.initialRoleTitle ?? "") → \(p.finalRoleTitle ?? "")")
                                    .font(PCFont.caption(13))
                                    .foregroundStyle((p.finalIsEvil ?? false) ? Color(hex: "FF788B") : Color(hex: "6BF2C4"))
                            }
                        }
                        Spacer()
                        Text(L10n.t("\(p.votesReceived)", "\(p.votesReceived) 票", lang: lang))
                            .font(PCFont.heading(14).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .padding(.vertical, 6)
                    if idx + 1 < st.players.count {
                        GameSetupDivider()
                    }
                }
            }
            .padding(16)
            .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("Night Timeline", "昨晚真相", lang: lang))
                    .font(PCFont.display(17))
                    .foregroundStyle(goldStart)
                ForEach(st.timeline) { ev in
                    HStack(spacing: 12) {
                        OneNightRoleBadge(roleID: ev.role, size: 38)
                        Text(ev.summary)
                            .font(PCFont.body(14))
                            .foregroundStyle(.white.opacity(0.90))
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(16)
            .background(panelFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    // MARK: Client UI Components

    private func clientDeckCard(_ roles: [RoleSummaryDTO]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showDeck.toggle() }
            } label: {
                HStack {
                    Text(L10n.t("Roles in Deck (\(roles.count))", "本局角色牌堆（\(roles.count) 张）", lang: lang))
                        .font(PCFont.heading(14.5))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Image(systemName: showDeck ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showDeck {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(roles.enumerated()), id: \.offset) { _, role in
                            HStack(spacing: 6) {
                                OneNightRoleBadge(roleID: role.id, size: 24)
                                Text(role.title)
                                    .font(PCFont.caption(12))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.07), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(panelFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func clientPlayerPicker(_ list: [PublicPlayerDTO], maxCount: Int) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(list) { p in
                let picked = selectedTargets.contains(p.id)
                let av = p.avatar ?? .king
                Button {
                    if picked { selectedTargets.removeAll { $0 == p.id } }
                    else if maxCount == 1 { selectedTargets = [p.id] }
                    else if selectedTargets.count < maxCount { selectedTargets.append(p.id) }
                    SoundHapticsManager.shared.tap()
                } label: {
                    HStack(spacing: 10) {
                        PlayerAvatarView(avatar: av, size: 32)
                        Text(p.name)
                            .font(PCFont.heading(15))
                            .foregroundStyle(picked ? GamePlayPalette.cardInk : .white)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(picked ? av.cardColor : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PCPressButtonStyle())
            }
        }
    }

    private func clientCenterPicker(maxCount: Int) -> some View {
        HStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { idx in
                let picked = selectedCenters.contains(idx)
                Button {
                    if picked { selectedCenters.removeAll { $0 == idx } }
                    else if maxCount == 1 { selectedCenters = [idx] }
                    else if selectedCenters.count < maxCount { selectedCenters.append(idx) }
                    SoundHapticsManager.shared.tap()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: picked ? "checkmark.circle.fill" : "questionmark.circle.fill")
                            .font(.system(size: 20, weight: .bold))
                        Text(L10n.t("Card #\(idx + 1)", "底牌 #\(idx + 1)", lang: lang))
                            .font(PCFont.heading(13.5))
                    }
                    .foregroundStyle(picked ? GamePlayPalette.cardInk : .white)
                    .frame(maxWidth: .infinity, minHeight: 68)
                    .background(picked ? goldStart : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PCPressButtonStyle())
            }
        }
    }

    private func primaryBtn(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GameRoundButtonStyle())
            .disabled(!enabled)
    }

    private func secondaryBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GameRoundButtonStyle(fill: Color.white.opacity(0.08), foreground: .white))
    }

    private func badge(_ text: String, color: Color, ink: Color) -> some View {
        Text(text)
            .font(PCFont.title(11))
            .foregroundStyle(ink)
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(color, in: Capsule())
    }
}

// MARK: - Complete Rules Sheet (Covers Native iOS + QR Mixed Play, Night Order & Voting Edge Cases)

struct OneNightRulesSheet: View {
    let lang: AppLanguage

    var body: some View {
        RulesSheet(lang: lang) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.t("Zero-Login Local Multi-Phone Play", "零登录局域网多手机规则详解", lang: lang))
                        .font(PCFont.display(22))
                        .foregroundStyle(.white)

                    ForEach([
                        L10n.t("1. Mixed iOS App + Browser Play: Friends on iPhone with TablePop auto-discover the room over same Wi-Fi or Hotspot and join in 1 tap. Android or no-app friends scan the Host's QR code to join the exact same table!", "1. 苹果 App 秒连 + 安卓扫码混玩：同一 Wi-Fi 或热点下，装了 App 的苹果手机自动搜到房间一键加入；安卓或未装 App 的朋友扫房主二维码进网页，全部同桌联机！", lang: lang),
                        L10n.t("2. Dealing & 3 Center Cards: Every player gets 1 secret role + 3 mystery center cards remain face down. Only 1 night — nobody sits out eliminated!", "2. 发牌与 3 张底牌：每人发 1 张秘密身份牌，另留 3 张桌心底牌。全场只有一夜，绝无人中途出局干坐！", lang: lang),
                        L10n.t("3. Night Resolution Order: Everyone submits simultaneously, then resolves strictly in order: Little Devils → Seer → Robber → Swapper → Drunk → Insomniac.", "3. 夜晚严格结算顺序：全员同时在手机上操作，服务端按经典顺序结算：小恶魔相认/孤狼看底牌 → 预言家查验 → 窃贼偷牌 → 换牌师互换 → 糊涂蛋盲换底牌 → 失眠者黎明验最终身份。", lang: lang),
                        L10n.t("4. Voting & Elimination: Select a player and confirm your vote. Whoever gets the most votes (at least 2) is eliminated — if tied for highest, ALL tied players are eliminated! If everyone gets at most 1 vote (e.g. circle vote), NOBODY is eliminated.", "4. 投票与出局规则：点选目标并确认锁定投票。得票最高且 ≥2 票者出局；若多人同为最高票则全部出局！若每人最多得 1 票（如顺时针轮投）= 无人出局。", lang: lang),
                        L10n.t("5. Victory Conditions (by FINAL role): If ≥1 Little Devil is in play, Town wins if ANY Devil is eliminated (even in a tie). If ALL Devils are in the 3 center cards, Town wins ONLY if nobody is eliminated!", "5. 胜负判定（按最终身份）：若场上有小恶魔，只要至少投出 1 名小恶魔即好人胜（平票顺带投死好人也算好人胜）；若所有恶魔都在底牌里，则只有无人出局时全体好人胜！", lang: lang)
                    ], id: \.self) { line in
                        Text(line)
                            .font(PCFont.body(14.5))
                            .foregroundStyle(.white.opacity(0.86))
                    }

                    Text(L10n.t("Roles & Powers", "身份与技能一览", lang: lang))
                        .font(PCFont.display(18))
                        .foregroundStyle(Color(hex: "FFD35E"))
                        .padding(.top, 8)

                    ForEach(OneNightRole.distinctRoles) { role in
                        HStack(spacing: 12) {
                            OneNightRoleBadge(roleID: role.id, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(role.title(lang))
                                    .font(PCFont.heading(15))
                                    .foregroundStyle(.white)
                                Text(role.abilityDescription(lang))
                                    .font(PCFont.caption(12.5))
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(18)
            }
            .background(GamePlayPalette.canvas.ignoresSafeArea())
        }
    }
}
