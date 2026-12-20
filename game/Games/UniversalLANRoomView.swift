import SwiftUI
import CoreImage.CIFilterBuiltins

// MARK: - Universal Multi-Phone LAN Entry (Discovery and hosting)

enum LANRoomLaunchIntent: Equatable {
    case hub
    case finder
    case directHostUniversal
    case directHostOneNight
    case directHostGoldRush
    case directJoin(DiscoveredLANRoom)
}

struct LANProfileEditButton: View {
    @EnvironmentObject private var store: AppStore
    @State private var editing = false
    @State private var saving = false
    @State private var saveError: String?
    let name: String
    let roomNames: [String]
    var avatar: PlayerAvatar? = nil
    var onUpdate: ((String, PlayerAvatar) -> Void)? = nil
    var saveGuest: ((String, PlayerAvatar) async throws -> Void)? = nil

    var body: some View {
        Button { editing = true } label: {
            Image(systemName: saving ? "ellipsis" : "pencil")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color(hex: "FFD35E"))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t("Edit Player", "编辑玩家", lang: store.settings.language))
        .disabled(saving)
        .alert(L10n.t("Couldn’t save player", "未能保存玩家", lang: store.settings.language),
               isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button(L10n.t("OK", "知道了", lang: store.settings.language), role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
        .sheet(isPresented: $editing) {
            PlayerAvatarEditorSheet(
                player: Player(name: name, avatar: avatar ?? store.settings.lanAvatar),
                lang: store.settings.language,
                roomNames: roomNames
            ) { player in
                let clean = player.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if let saveGuest {
                    saving = true
                    Task {
                        defer { saving = false }
                        do {
                            try await saveGuest(clean, player.avatar)
                            store.settings.saveLANProfile(name: clean, previousName: name, avatar: player.avatar)
                        } catch is CancellationError {
                            return
                        } catch {
                            saveError = error.localizedDescription
                        }
                    }
                } else {
                    store.settings.saveLANProfile(name: clean, previousName: name, avatar: player.avatar)
                    onUpdate?(clean, player.avatar)
                }
            }
        }
    }
}

struct UniversalLANRoomView: View {
    private enum Mode {
        case hub
        case hostUniversal
        case hostOneNight
        case hostGoldRush
        case clientUniversal
        case clientOneNight
        case clientGoldRush
    }

    private enum RoomEngineKind {
        case universal
        case oneNight
        case goldRush
    }

    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let initialGame: GameType?
    let initialPackID: String?
    let launchIntent: LANRoomLaunchIntent

    @State private var mode: Mode = .hub
    @StateObject private var browser = LANRoomBrowser()
    @StateObject private var universalClient = UniversalLANClientController()
    @StateObject private var oneNightClient = OneNightLANClientController()
    @StateObject private var goldRushClient = GoldRushLANClientController()

    @State private var hubGameKey = GameType.imposter.rawValue
    @State private var showHubPicker = false
    @State private var findingRooms = false
    @State private var manualAddress: String = ""
    @State private var showManualJoin = false
    @State private var joinErrorMessage: String?
    @State private var joinTask: Task<Void, Never>?

    private var lang: AppLanguage { store.settings.language }

    private let bgCanvas = GamePlayPalette.canvas
    private let panelFill = GameSetupPalette.panel
    private let panelStroke = Color.white.opacity(0.10)
    private let goldStart = Color(hex: "FFD35E")
    private let goldEnd = Color(hex: "FFA928")
    private let goldInk = Color(hex: "1B1228")

    init(
        initialGame: GameType? = nil,
        initialPackID: String? = nil,
        launchIntent: LANRoomLaunchIntent = .hub
    ) {
        self.initialGame = initialGame
        self.initialPackID = initialPackID
        self.launchIntent = launchIntent
    }

    var body: some View {
        ZStack {
            bgCanvas.ignoresSafeArea()
            switch mode {
            case .hub:
                if launchIntent == .hub && !findingRooms {
                    roomSetup
                } else {
                    hubView
                }
            case .hostUniversal:
                UniversalLANHostView(
                    initialHostName: effectiveNickname,
                    initialGame: initialGame ?? GameType(rawValue: hubGameKey) ?? .imposter,
                    initialPackID: initialPackID,
                    allowGameSwitching: initialGame == nil,
                    onBackToHub: {
                        if launchIntent == .directHostUniversal {
                            dismiss()
                        } else {
                            mode = .hub
                            browser.startSearching()
                        }
                    }
                )
                .environmentObject(store)
            case .hostOneNight:
                OneNightLANHostView(
                    initialHostName: effectiveNickname,
                    onBackToHub: {
                        if launchIntent == .directHostOneNight {
                            dismiss()
                        } else {
                            mode = .hub
                            browser.startSearching()
                        }
                    },
                    onCloseAll: { dismiss() }
                )
                .environmentObject(store)
            case .hostGoldRush:
                GoldRushLANHostView(
                    initialHostName: effectiveNickname,
                    onBackToHub: {
                        if launchIntent == .directHostGoldRush {
                            dismiss()
                        } else {
                            mode = .hub
                            browser.startSearching()
                        }
                    }
                )
                .environmentObject(store)
            case .clientUniversal:
                UniversalLANClientPlayView(
                    client: universalClient,
                    lang: lang,
                    onLeave: {
                        universalClient.leaveRoom()
                        mode = .hub
                        browser.startSearching()
                    }
                )
            case .clientOneNight:
                OneNightLANClientPlayView(
                    client: oneNightClient,
                    lang: lang,
                    onLeave: {
                        oneNightClient.leaveRoom()
                        mode = .hub
                        browser.startSearching()
                    }
                )
            case .clientGoldRush:
                GoldRushLANClientPlayView(
                    client: goldRushClient,
                    lang: lang,
                    onLeave: {
                        goldRushClient.leaveRoom()
                        mode = .hub
                        browser.startSearching()
                    }
                )
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            guard mode == .hub else { return }
            if effectiveNickname.isEmpty {
                let names = lang.usesChineseArtwork ? LANProfiles.nicknamesZH : LANProfiles.nicknamesEN
                store.settings.lanNickname = names.randomElement() ?? "PartyFox"
                store.settings.lanAvatar = PlayerAvatar.allCases.randomElement() ?? .king
            }
            switch launchIntent {
            case .hub, .finder:
                browser.startSearching()
            case .directHostUniversal:
                host(kind: .universal)
            case .directHostOneNight:
                host(kind: .oneNight)
            case .directHostGoldRush:
                host(kind: .goldRush)
            case .directJoin(let room):
                browser.startSearching()
                let kind: RoomEngineKind = room.gameKey == "onenight" ? .oneNight : (room.gameKey == GameType.goldRush.rawValue ? .goldRush : .universal)
                connect(to: room.baseURL, kind: kind, code: room.roomCode)
            }
        }
        .onDisappear {
            cancelJoining()
            browser.stopSearching()
            universalClient.disconnect()
            oneNightClient.disconnect()
            goldRushClient.disconnect()
        }
    }

    private func host(kind: RoomEngineKind) {
        guard joinTask == nil else { return }
        browser.stopSearching()
        switch kind {
        case .oneNight:  mode = .hostOneNight
        case .goldRush:  mode = .hostGoldRush
        case .universal: mode = .hostUniversal
        }
    }

    private var effectiveNickname: String {
        store.settings.localizedLANNickname
    }

    // MARK: - Unified Discovery Hub (Full-bleed Hero Setup + Clean Nearby Finder)

    private var roomSetup: some View {
        let game = GameType(rawValue: hubGameKey)
        let coverAsset = game?.coverAssetName ?? "cover-oneNightMafia"
        let titleAsset = game?.titleAssetName(for: lang) ?? (lang.usesChineseArtwork ? "title-zh-oneNightMafia" : "title-en-oneNightMafia")
        let titleText = game?.localizedTitle(lang) ?? L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang)
        let playerRange = game?.localizedPlayerRange(lang, deviceMode: .multiPhoneLAN) ?? L10n.t("3–10 players", "3–10 人", lang: lang)
        let tagline = game?.localizedTagline(lang) ?? L10n.t(
            "Act in secret at night, then catch the Little Devil.",
            "夜里各自发动技能，天亮投票找出小恶魔。",
            lang: lang
        )
        let nearbyTitle: String = {
            if browser.browserError != nil {
                return L10n.t("Nearby Rooms", "附近联机房", lang: lang)
            }
            switch browser.rooms.count {
            case 0: return L10n.t("Searching…", "搜索中…", lang: lang)
            case 1: return L10n.t("1 room nearby", "发现 1 个房间", lang: lang)
            case let count: return L10n.t("\(count) rooms nearby", "发现 \(count) 个房间", lang: lang)
            }
        }()

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                // Full-bleed 3D Hero (matches single-phone GameSetupPage!)
                VStack(alignment: .leading, spacing: 10) {
                    Color.clear
                        .aspectRatio(1.55, contentMode: .fit)
                        .accessibilityHidden(true)

                    Label(playerRange, systemImage: "person.2.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.black.opacity(0.60), in: Capsule())
                        .overlay { Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1) }

                    Image(titleAsset)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(maxWidth: 252, maxHeight: 78, alignment: .leading)
                        .accessibilityLabel(titleText)
                        .accessibilityAddTraits(.isHeader)

                    Text(tagline)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.76))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    GeometryReader { geometry in
                        Image(decorative: coverAsset)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                            .clipped()
                            .id(hubGameKey)
                            .overlay {
                                LinearGradient(
                                    stops: [
                                        .init(color: bgCanvas.opacity(0.45), location: 0),
                                        .init(color: .clear, location: 0.22),
                                        .init(color: .clear, location: 0.44),
                                        .init(color: bgCanvas.opacity(0.72), location: 0.74),
                                        .init(color: bgCanvas, location: 0.99)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                    }
                    .allowsHitTesting(false)
                }

                VStack(spacing: 14) {
                    // Clean grouped options panel (matches single-phone GameSetupOptions!)
                    VStack(spacing: 0) {
                        LANGameFilter(gameKey: hubGameKey, lang: lang, includesOneNight: true, presented: $showHubPicker) {
                            hubGameKey = $0
                        }

                        GameSetupDivider()

                        // My Player Card row
                        HStack(spacing: 12) {
                            PlayerAvatarView(avatar: store.settings.lanAvatar, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(effectiveNickname)
                                    .font(PCFont.heading(16))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(L10n.t("Host profile", "我的联机名片", lang: lang))
                                    .font(PCFont.caption(12))
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            Spacer()
                            LANProfileEditButton(name: effectiveNickname, roomNames: [])
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .frame(minHeight: 58)

                        GameSetupDivider()

                        // Nearby rooms finder row
                        Button {
                            SoundHapticsManager.shared.tap()
                            findingRooms = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: browser.rooms.isEmpty ? "dot.radiowaves.left.and.right" : "wifi")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Color(hex: "38E0A8"))
                                    .frame(width: 36, height: 36)
                                    .background(Color(hex: "38E0A8").opacity(0.14), in: Circle())
                                Text(L10n.t("Join Nearby Room", "加入附近房间", lang: lang))
                                    .font(PCFont.heading(15.5))
                                    .foregroundStyle(.white)
                                Spacer(minLength: 4)
                                Text(nearbyTitle)
                                    .font(PCFont.caption(13))
                                    .foregroundStyle(browser.rooms.isEmpty ? .white.opacity(0.55) : Color(hex: "38E0A8"))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 58)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("lan-find-rooms")
                    }
                    .padding(.vertical, 4)
                    .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .ignoresSafeArea(.container, edges: .top)
        .gameActionFooter { hostActions }
        .overlay(alignment: .topLeading) {
            Button {
                SoundHapticsManager.shared.tap()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Back", "返回", lang: lang))
            .padding(.horizontal, 16)
            .padding(.top, 6)
        }
    }

    private var hubView: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    SoundHapticsManager.shared.tap()
                    if launchIntent == .hub {
                        cancelJoining()
                        findingRooms = false
                    } else {
                        browser.stopSearching()
                        dismiss()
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

                Text(L10n.t("Nearby Rooms", "附近联机房", lang: lang))
                    .font(PCFont.display(20))
                    .foregroundStyle(.white)

                Spacer()

                Button {
                    joinErrorMessage = nil
                    browser.startSearching()
                    SoundHapticsManager.shared.tap()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(goldStart)
                        .frame(width: 44, height: 44)
                        .background(GamePlayPalette.darkSurface, in: Circle())
                }
                .buttonStyle(PCPressButtonStyle())
                .accessibilityLabel(L10n.t("Refresh", "刷新", lang: lang))
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Compact player identity strip
                    HStack(spacing: 12) {
                        PlayerAvatarView(avatar: store.settings.lanAvatar, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(effectiveNickname)
                                .font(PCFont.heading(16))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(L10n.t("Joining as", "以该身份加入", lang: lang))
                                .font(PCFont.caption(12))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        Spacer()
                        LANProfileEditButton(name: effectiveNickname, roomNames: [])
                            .disabled(joinTask != nil)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                    // Discovered Rooms
                    if browser.rooms.isEmpty {
                        VStack(spacing: 14) {
                            HStack(spacing: -12) {
                                ForEach([PlayerAvatar.king, .demon, .detective], id: \.self) { av in
                                    PlayerAvatarView(avatar: av, size: 50)
                                        .overlay { Circle().strokeBorder(GamePlayPalette.darkSurface, lineWidth: 3) }
                                }
                            }
                            .padding(.top, 6)

                            Text(browser.browserError == nil
                                 ? L10n.t("Looking for rooms on this Wi-Fi…", "正在寻找同 Wi-Fi 下的房间…", lang: lang)
                                 : L10n.t("Local Network access needed", "需要开启「本地网络」权限", lang: lang))
                                .font(PCFont.display(18))
                                .foregroundStyle(.white)

                            Text(browser.browserError == nil
                                 ? L10n.t("Ask a friend to tap Host LAN Room.", "让朋友先点「创建联机房」，房间会自动出现在这里。", lang: lang)
                                 : L10n.t("Allow Local Network in iOS Settings, then refresh.", "请在系统设置中允许本地网络权限，再点右上角刷新。", lang: lang))
                                .font(PCFont.body(14))
                                .foregroundStyle(.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 34)
                        .padding(.horizontal, 20)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    } else {
                        VStack(spacing: 10) {
                            ForEach(browser.rooms) { room in
                                HStack(spacing: 12) {
                                    Image(decorative: roomCoverAsset(for: room.gameKey))
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 52, height: 62)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(L10n.t("\(room.hostName)’s Room", "\(room.hostName) 的房间", lang: lang))
                                                .font(PCFont.heading(16))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text("#\(room.roomCode)")
                                                .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                                                .foregroundStyle(goldStart)
                                        }
                                        Text("\(roomGameTitle(for: room.gameKey)) · \(room.playerCount)/\(room.maxPlayers) · " + roomStatus(room))
                                            .font(PCFont.caption(12.5))
                                            .foregroundStyle(room.isJoinable ? Color(hex: "38E0A8") : Color.white.opacity(0.5))
                                            .lineLimit(1)
                                    }

                                    Spacer(minLength: 4)

                                    Button {
                                        let kind: RoomEngineKind = room.gameKey == "onenight" ? .oneNight : (room.gameKey == GameType.goldRush.rawValue ? .goldRush : .universal)
                                        connect(to: room.baseURL, kind: kind, code: room.roomCode)
                                    } label: {
                                        Text(room.canResume ? L10n.t("Rejoin", "重连", lang: lang) : L10n.t("Join", "加入", lang: lang))
                                            .font(PCFont.display(14.5))
                                            .foregroundStyle(GamePlayPalette.cardInk)
                                            .padding(.horizontal, 18)
                                            .frame(height: 40)
                                            .background(.white, in: Capsule())
                                    }
                                    .buttonStyle(PCPressButtonStyle())
                                    .disabled(!room.isJoinable || joinTask != nil)
                                    .opacity(room.isJoinable ? 1.0 : 0.35)
                                    .accessibilityIdentifier("lan-join-nearby")
                                }
                                .padding(12)
                                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            }
                        }
                    }

                    if joinTask != nil {
                        HStack(spacing: 10) {
                            ProgressView().tint(.white)
                            Text(L10n.t("Joining room…", "正在加入房间…", lang: lang))
                                .font(PCFont.heading(14))
                                .foregroundStyle(.white)
                            Spacer()
                            Button(L10n.t("Cancel", "取消", lang: lang), action: cancelJoining)
                                .font(PCFont.heading(14))
                                .foregroundStyle(goldStart)
                        }
                        .padding(16)
                        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }

                    if let err = joinErrorMessage {
                        Text(err)
                            .font(PCFont.caption(13))
                            .foregroundStyle(Color(hex: "FF758F"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }

                    // Clean subtle manual-link disclosure
                    VStack(spacing: 10) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { showManualJoin.toggle() }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "link")
                                    .font(.system(size: 13, weight: .semibold))
                                Text(L10n.t("Join with a room link", "手动输入房间链接", lang: lang))
                                    .font(PCFont.heading(13.5))
                                Image(systemName: showManualJoin ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(minHeight: 40)
                        }
                        .buttonStyle(.plain)

                        if showManualJoin {
                            HStack(spacing: 8) {
                                TextField(L10n.t("Paste room link", "粘贴房间链接", lang: lang), text: $manualAddress)
                                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .keyboardType(.URL)
                                    .submitLabel(.join)
                                    .onSubmit { joinByManualAddress(manualAddress) }
                                    .padding(.horizontal, 14)
                                    .frame(height: 46)
                                    .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                                Button {
                                    joinByManualAddress(manualAddress)
                                } label: {
                                    Text(L10n.t("Go", "加入", lang: lang))
                                        .font(PCFont.display(15))
                                        .foregroundStyle(GamePlayPalette.cardInk)
                                        .padding(.horizontal, 18)
                                        .frame(height: 46)
                                        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                }
                                .buttonStyle(PCPressButtonStyle())
                                .disabled(joinTask != nil || manualAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
    }

    private func roomCoverAsset(for gameKey: String) -> String {
        if gameKey == "onenight" { return "cover-oneNightMafia" }
        if let gt = GameType(rawValue: gameKey) { return gt.coverAssetName }
        return "cover-imposter"
    }

    private func roomGameTitle(for gameKey: String) -> String {
        if gameKey == "onenight" { return L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang) }
        if let gt = GameType(rawValue: gameKey) { return gt.localizedTitle(lang) }
        return gameKey
    }

    private var hostActions: some View {
        Button {
            SoundHapticsManager.shared.tap()
            let kind: RoomEngineKind = hubGameKey == "onenight" ? .oneNight : (hubGameKey == GameType.goldRush.rawValue ? .goldRush : .universal)
            host(kind: kind)
        } label: {
            HStack(spacing: 8) {
                Text(L10n.t("Host LAN Room", "创建联机房", lang: lang))
                Image(systemName: "dot.radiowaves.left.and.right")
            }
        }
        .buttonStyle(GameSetupActionStyle())
        .disabled(joinTask != nil)
        .accessibilityIdentifier("lan-create-room")
    }

    private func roomStatus(_ room: DiscoveredLANRoom) -> String {
        if room.canResume { return L10n.t("Seat saved", "已保留座位", lang: lang) }
        if room.phase != "lobby" { return L10n.t("Playing", "进行中", lang: lang) }
        if !room.isJoinable { return L10n.t("Full", "已满", lang: lang) }
        return L10n.t("Open", "可加入", lang: lang)
    }

    private func joinByManualAddress(_ raw: String) {
        guard joinTask == nil else { return }
        let address = OneNightLANClientController.normalizeBaseURL(raw)
        guard !address.isEmpty else {
            joinErrorMessage = L10n.t("Enter the room link shown on the host's phone.", "请输入房主手机上显示的房间链接。", lang: lang)
            return
        }
        joinErrorMessage = nil
        connect(to: address, kind: nil)
    }

    private func connect(to address: String, kind: RoomEngineKind?, code: String? = nil) {
        guard joinTask == nil else { return }
        joinErrorMessage = nil
        let name = effectiveNickname
        let avatar = store.settings.lanAvatar
        joinTask = Task {
            defer { if !Task.isCancelled { joinTask = nil } }
            var roomCode = code
            let resolvedKind: RoomEngineKind
            do {
                if let kind {
                    resolvedKind = kind
                } else {
                    guard let url = URL(string: "\(address)/api/state") else { throw URLError(.badURL) }
                    let request = URLRequest(url: url, timeoutInterval: 4)
                    let (data, response) = try await URLSession.shared.data(for: request)
                    guard (response as? HTTPURLResponse)?.statusCode == 200,
                          let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                          object["rolesInPlay"] != nil || object["gameId"] != nil || object["gameKey"] != nil else {
                        throw URLError(.cannotParseResponse)
                    }
                    roomCode = object["roomCode"] as? String
                    if object["rolesInPlay"] != nil {
                        resolvedKind = .oneNight
                    } else if (object["gameKey"] as? String) == GameType.goldRush.rawValue {
                        resolvedKind = .goldRush
                    } else {
                        resolvedKind = .universal
                        if let key = object["gameId"] as? String, !GameType.acceptsRoom(key) {
                            joinErrorMessage = L10n.t("This game is available on one phone only.", "这款游戏仅支持一台手机玩。", lang: lang)
                            return
                        }
                    }
                }
                try Task.checkCancellation()
                let joined: Bool
                switch resolvedKind {
                case .oneNight:
                    joined = await oneNightClient.join(baseURL: address, playerName: name, avatar: avatar, roomCode: roomCode)
                case .goldRush:
                    joined = await goldRushClient.join(baseURL: address, playerName: name, avatar: avatar, roomCode: roomCode)
                case .universal:
                    joined = await universalClient.join(baseURL: address, playerName: name, avatar: avatar, roomCode: roomCode)
                }
                try Task.checkCancellation()
                if joined {
                    browser.stopSearching()
                    switch resolvedKind {
                    case .oneNight:  mode = .clientOneNight
                    case .goldRush:  mode = .clientGoldRush
                    case .universal: mode = .clientUniversal
                    }
                } else {
                    switch resolvedKind {
                    case .oneNight:  joinErrorMessage = oneNightClient.errorMessage
                    case .goldRush:  joinErrorMessage = goldRushClient.errorMessage
                    case .universal: joinErrorMessage = universalClient.errorMessage
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                joinErrorMessage = L10n.t(
                    "Couldn't reach that room. Check the link and the Wi-Fi connection.",
                    "连接不到该房间。请核对链接，并确认和房主连着同一个 Wi-Fi 或热点。",
                    lang: lang
                )
            }
        }
    }

    private func cancelJoining() {
        guard let joinTask else { return }
        joinTask.cancel()
        self.joinTask = nil
        universalClient.leaveRoom()
        oneNightClient.leaveRoom()
        goldRushClient.leaveRoom()
    }

}

// MARK: - Universal Host Dashboard (15 Games Switchable in Same Room!)

struct LANRoomInviteCard: View {
    let roomCode: String
    let hostName: String
    let joinURL: String
    let errorMessage: String?
    let lang: AppLanguage
    let onRetry: () -> Void

    @State private var qrImage: UIImage?
    @State private var copied = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let gold = Color(hex: "FFD35E")

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let errorMessage {
                HStack(spacing: 10) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color(hex: "FF758F"))
                    Text(errorMessage)
                        .font(PCFont.body(14))
                        .foregroundStyle(.white.opacity(0.84))
                }
                Button(action: onRetry) {
                    Label(L10n.t("Try Again", "重试", lang: lang), systemImage: "arrow.clockwise")
                        .font(PCFont.heading(14))
                        .foregroundStyle(GamePlayPalette.cardInk)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(PCPressButtonStyle())
            } else if let qrImage {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 14) {
                        qrCode(qrImage)
                        inviteDetails
                    }
                } else {
                    HStack(spacing: 16) {
                        qrCode(qrImage)
                        inviteDetails
                    }
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text(L10n.t("Opening room…", "正在创建房间…", lang: lang))
                        .font(PCFont.heading(15))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity, minHeight: 84)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .task(id: joinURL) {
            copied = false
            qrImage = makeQRCode()
        }
    }

    private var inviteDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: "38E0A8"))
                    .frame(width: 7, height: 7)
                Text(L10n.t("ROOM", "房间号", lang: lang))
                    .font(PCFont.title(11.5))
                    .foregroundStyle(.white.opacity(0.55))
            }

            Text("#\(roomCode)")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(gold)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(L10n.t(
                "Scan with camera or join on same Wi-Fi",
                "同 Wi-Fi 扫码或 App 搜房加入",
                lang: lang
            ))
            .font(PCFont.caption(12.5))
            .foregroundStyle(.white.opacity(0.62))
            .fixedSize(horizontal: false, vertical: true)

            Button {
                UIPasteboard.general.string = joinURL
                copied = true
                SoundHapticsManager.shared.tap()
            } label: {
                Label(
                    copied ? L10n.t("Link Copied", "已复制链接", lang: lang) : L10n.t("Copy Link", "复制链接", lang: lang),
                    systemImage: copied ? "checkmark" : "doc.on.doc"
                )
                .font(PCFont.heading(13))
                .foregroundStyle(copied ? GamePlayPalette.cardInk : .white)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(copied ? Color(hex: "38E0A8") : Color.white.opacity(0.10), in: Capsule())
            }
            .buttonStyle(PCPressButtonStyle())
            .accessibilityIdentifier("lan-room-address")
            .accessibilityValue(joinURL)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func qrCode(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(width: 112, height: 112)
            .padding(9)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityLabel(L10n.t("Room QR code", "房间二维码", lang: lang))
    }

    private func makeQRCode() -> UIImage? {
        guard !joinURL.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(joinURL.utf8)
        guard let output = filter.outputImage,
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}

struct LANConnectionNotice: View {
    let reconnecting: Bool
    let lang: AppLanguage
    let onRetry: () -> Void
    let onLeave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                reconnecting ? L10n.t("Reconnecting…", "正在重连…", lang: lang)
                             : L10n.t("Connection Lost", "连接已断开", lang: lang),
                systemImage: "wifi.exclamationmark"
            )
            .font(PCFont.heading(15.5))
            .foregroundStyle(Color(hex: "FF758F"))
            Text(L10n.t("Keep connected to the host’s Wi-Fi or hotspot.", "请保持与房主连在同一个 Wi-Fi 或热点。", lang: lang))
                .font(PCFont.caption(13))
                .foregroundStyle(.white.opacity(0.68))
            HStack(spacing: 12) {
                Button(L10n.t("Reconnect", "立即重连", lang: lang), action: onRetry)
                    .font(PCFont.heading(13.5))
                    .foregroundStyle(GamePlayPalette.cardInk)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(.white, in: Capsule())
                    .disabled(reconnecting)
                Button(L10n.t("Leave", "退出", lang: lang), action: onLeave)
                    .font(PCFont.heading(13.5))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 12)
                    .frame(height: 36)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }
}

private struct UniversalLANHostView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.scenePhase) private var scenePhase

    let initialHostName: String
    let initialGame: GameType
    let initialPackID: String?
    let allowGameSwitching: Bool
    let onBackToHub: () -> Void

    @StateObject private var engine = UniversalLANEngine()
    @State private var showExitConfirm = false
    @State private var showRevealConfirm = false
    @State private var pendingRevealID: String?
    @State private var showReturnConfirm = false
    @State private var showGamePicker = false
    @State private var showPackPicker = false
    @State private var showPaywall = false
    @State private var paywallFromLimit = false
    @State private var pendingStartAfterUnlock = false

    private var lang: AppLanguage { store.settings.language }
    private let bgCanvas = GamePlayPalette.canvas
    private let panelFill = GameSetupPalette.panel
    private let panelStroke = Color.white.opacity(0.10)
    private let goldStart = Color(hex: "FFD35E")
    private let goldEnd = Color(hex: "FFA928")
    private let goldInk = Color(hex: "1B1228")

    var body: some View {
        VStack(spacing: 0) {
            if engine.phase != .active || engine.interactionMode == "final_guess" || (engine.selectedGame != .imposter && engine.selectedGame != .mostLikelyTo) {
                topBar
            }
            Group {
                switch engine.phase {
                case .lobby:   lobbyView
                case .study:   studyHostView
                case .active:  activeHostView
                case .reveal:  revealHostView
                case .summary: summaryHostView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            engine.startHosting(
                hostName: initialHostName,
                avatar: store.settings.lanAvatar,
                language: lang,
                initialGame: initialGame,
                initialPackID: initialPackID,
                canPlayPack: store.isPackPlayable
            )
            #if DEBUG
            if let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-shotLAN=") })?
                .replacingOccurrences(of: "-shotLAN=", with: "") {
                let names = ["小美", "大鹏", "可可", "老周", "阿哲"]
                let parts = raw.split(separator: ":")
                let stage = String(parts.first ?? "")
                let gameKey = parts.count > 1 ? String(parts[1]) : ""
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    if let g = GameType(rawValue: gameKey) { engine.selectGame(g) }
                    engine.debugSeatFakePlayers(names)
                    #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-shotPackPicker") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { showPackPicker = true }
                    }
                    #endif
                    if stage == "active" || stage == "reveal" || stage == "summary" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            engine.startMatch()
                            if stage == "active" || stage == "reveal" {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                                    engine.debugSubmitFakeAnswers()
                                    engine.debugSeedDrawing()
                                    if stage == "reveal" {
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                            engine.revealRound()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            #endif
        }
        .onDisappear { engine.stopHosting() }
        .onChange(of: store.settings.language) { engine.updateLanguage($0) }
        .onChange(of: scenePhase) { if $0 == .active { engine.ensureServerHealthy() } }
        .sheet(isPresented: $showPackPicker) {
            NavigationStack {
                ScrollView {
                    PackPickerSection(
                        packs: QuestionBank.packs(for: engine.selectedGame),
                        selectedPackId: Binding(get: { engine.selectedPackID }, set: engine.selectPack),
                        showsHeading: false
                    )
                    .padding(16)
                    .frame(maxWidth: 620)
                    .frame(maxWidth: .infinity)
                }
                .background(bgCanvas.ignoresSafeArea())
                .navigationTitle(L10n.t("Question Packs", "题包", lang: lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.t("Done", "完成", lang: lang)) { showPackPicker = false }
                            .tint(goldStart)
                    }
                }
            }
            .preferredColorScheme(.dark)
            .environmentObject(store)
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
        .alert(L10n.t("Close Party LAN Room?", "关闭多手机联机房间？", lang: lang), isPresented: $showExitConfirm) {
            Button(L10n.t("Keep Open", "继续游戏", lang: lang), role: .cancel) {}
            Button(L10n.t("Close Room", "关闭房间", lang: lang), role: .destructive) {
                engine.stopHosting()
                onBackToHub()
            }
        } message: {
            Text(L10n.t("All connected phones will disconnect.", "所有已连接的苹果 App 和安卓网页玩家都会断开连接。", lang: lang))
        }
        .alert(L10n.t("End this match?", "结束本局并返回大厅？", lang: lang), isPresented: $showReturnConfirm) {
            Button(L10n.t("Cancel", "取消", lang: lang), role: .cancel) {}
            Button(L10n.t("Back to Lobby", "返回大厅", lang: lang), role: .destructive) { engine.returnToLobby() }
        }
        .alert(L10n.t("Reveal Round Early?", "提前揭晓本轮结果？", lang: lang), isPresented: $showRevealConfirm) {
            Button(L10n.t("Wait", "再等等", lang: lang), role: .cancel) {}
            Button(L10n.t("Reveal Now", "立即揭晓", lang: lang), role: .destructive) {
                if let id = pendingRevealID, id == engine.buildClientStateForHost().standardTurnID {
                    engine.revealRound()
                }
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                if engine.phase == .summary {
                    engine.returnToLobby()
                } else if engine.phase != .lobby {
                    showReturnConfirm = true
                } else if engine.players.allSatisfy(\.isHostDevice) {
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
                Text(engine.selectedGame.localizedTitle(lang))
                    .font(PCFont.display(20))
                    .foregroundStyle(.white)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            } else {
                LANPlayIdentity(player: engine.hostPlayer.map { ($0.name, $0.avatar) },
                                game: engine.selectedGame.localizedTitle(lang))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    // MARK: 1. Host Lobby (Clean Party Invite + Seated Players + Single-Phone-Style Options)

    private var lobbyView: some View {
        let packs = QuestionBank.packs(for: engine.selectedGame).filter(store.isPackVisible)
        let selectedPack = packs.first { $0.id == engine.selectedPackID }

        return ScrollView(showsIndicators: false) {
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

                // Seated Players (borderless darkSurface matching single-phone style)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.t("Players", "已入座", lang: lang))
                            .font(PCFont.display(17))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(engine.players.count) / 12")
                            .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(engine.players.count >= engine.minPlayersRequired ? Color(hex: "38E0A8") : goldStart)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.07), in: Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 4)

                    ForEach(Array(engine.players.enumerated()), id: \.element.id) { idx, p in
                        let online = p.isOnline(at: engine.heartbeatNow)
                        HStack(spacing: 12) {
                            ZStack(alignment: .bottomTrailing) {
                                PlayerAvatarView(avatar: p.avatar, size: 38)
                                Circle()
                                    .fill(online ? Color(hex: "38E0A8") : Color.white.opacity(0.32))
                                    .frame(width: 10, height: 10)
                                    .overlay { Circle().strokeBorder(GamePlayPalette.darkSurface, lineWidth: 2) }
                            }
                            Text(p.name)
                                .font(PCFont.heading(16))
                                .foregroundStyle(online ? .white : .white.opacity(0.45))
                                .lineLimit(1)
                            if p.isHostDevice {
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
                            if p.isHostDevice {
                                LANProfileEditButton(
                                    name: p.name,
                                    roomNames: engine.players.filter { !$0.isHostDevice }.map(\.name),
                                    avatar: p.avatar,
                                    onUpdate: engine.updateHostProfile
                                )
                            } else {
                                Button { engine.removePlayer(id: p.id) } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 19))
                                        .foregroundStyle(Color.white.opacity(0.30))
                                        .frame(width: 40, height: 40)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.t("Remove \(p.name)", "移除 \(p.name)", lang: lang))
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        if idx + 1 < engine.players.count {
                            GameSetupDivider()
                        }
                    }
                }
                .padding(.bottom, 8)
                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                // Room Settings (clean single-phone GameSetupOptions pattern, zero nested boxes!)
                VStack(spacing: 0) {
                    if allowGameSwitching {
                        LANGameFilter(gameKey: engine.selectedGame.rawValue, lang: lang, includesOneNight: false, presented: $showGamePicker) { key in
                            if let game = GameType(rawValue: key) { engine.selectGame(game) }
                        }
                        if !packs.isEmpty || engine.usesPlayerTurns || engine.selectedGame != .sketchRelay {
                            GameSetupDivider()
                        }
                    }

                    if !packs.isEmpty {
                        Button {
                            SoundHapticsManager.shared.tap()
                            showPackPicker = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "square.grid.2x2.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(goldStart)
                                    .frame(width: 34, height: 34)
                                    .background(goldStart.opacity(0.14), in: Circle())
                                Text(L10n.t("Pack", "题包", lang: lang))
                                    .font(PCFont.heading(15.5))
                                    .foregroundStyle(.white)
                                Spacer(minLength: 6)
                                if let selectedPack {
                                    Text(selectedPack.localizedTitle(lang))
                                        .font(PCFont.heading(14.5))
                                        .foregroundStyle(.white.opacity(0.68))
                                        .lineLimit(1)
                                }
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("lan-choose-pack")

                        if engine.usesPlayerTurns || engine.selectedGame != .sketchRelay {
                            GameSetupDivider()
                        }
                    }

                    if engine.selectedGame == .imposter {
                        imposterOptions
                    }
                    if engine.usesPlayerTurns {
                        HStack(spacing: 12) {
                            let title = L10n.t("Turns per player", "每人次数", lang: lang)
                            Image(systemName: "repeat")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white.opacity(0.75))
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.08), in: Circle())
                            Text(title)
                                .font(PCFont.heading(15.5))
                                .foregroundStyle(.white)
                            Spacer()
                            PCStepperControl(value: $engine.turnsPerPlayer, range: 1...3, label: title)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                    } else if engine.selectedGame != .sketchRelay {
                        HStack(spacing: 12) {
                            let title = L10n.t("Rounds", "游戏轮数", lang: lang)
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white.opacity(0.75))
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.08), in: Circle())
                            Text(title)
                                .font(PCFont.heading(15.5))
                                .foregroundStyle(.white)
                            Spacer()
                            PCStepperControl(value: $engine.totalRounds, range: 1...(engine.selectedGame == .imposter ? 5 : 15), label: title)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                    }
                }
                .padding(.vertical, 4)
                .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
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
                        Image(systemName: store.canHostLANMatch ? "play.fill" : "crown.fill")
                    }
                }
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(!canStartFromLobby)
            .accessibilityIdentifier("lan-start-match")
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(bgCanvas)
        }
    }

    private func attemptStartMatch() {
        guard canStartFromLobby else { return }
        store.performLANStart({ engine.startMatch() }) {
            paywallFromLimit = true
            pendingStartAfterUnlock = true
            showPaywall = true
        }
    }

    // MARK: 2. Study View (Flash Memory)

    private var studyHostView: some View {
        ScrollView {
            LANMemoryStudy(st: engine.buildClientStateForHost(), lang: lang).padding(.horizontal, 16)
        }
    }

    // MARK: 3. Active Host Dashboard

    private var imposterOptions: some View {
        VStack(spacing: 12) {
            let title = L10n.t("Imposters", "卧底人数", lang: lang)
            HStack {
                Text(title)
                Spacer()
                PCStepperControl(value: $engine.imposterCount, range: 1...PartyRules.maxImposters(engine.players.count), label: title)
            }
            HStack {
                Text(L10n.t("Discussion", "讨论时间", lang: lang))
                Spacer()
                Picker(L10n.t("Discussion", "讨论时间", lang: lang), selection: $engine.discussionSeconds) {
                    ForEach(1...3, id: \.self) { m in Text(L10n.t("\(m) min", "\(m) 分钟", lang: lang)).tag(m * 60) }
                }.labelsHidden().pickerStyle(.segmented).frame(width: 182)
            }
            Toggle(L10n.t("Category hint", "类别提示", lang: lang), isOn: $engine.imposterShowHint)
            Toggle(L10n.t("Final guess", "最后猜词", lang: lang), isOn: $engine.allowImposterGuess)
            GameSetupDivider()
        }.font(PCFont.heading(15)).foregroundStyle(.white).padding(.horizontal, 16)
    }

    @ViewBuilder
    private var activeHostView: some View {
        if engine.selectedGame == .drawAndGuess {
            let state = engine.buildClientStateForHost()
            ScrollView {
                LANDrawingTurn(st: state, lang: lang, onSubmit: { dto in
                    if let id = state.playerId { engine.submitAction(playerID: id, dto: dto) }
                }, onDraw: { dto in
                    if let id = state.playerId { engine.applyDraw(playerID: id, dto: dto) }
                })
                .padding(.horizontal, 16)
            }
            .id(state.drawTurnID)
            .scrollDismissesKeyboard(.interactively)
        } else if engine.usesPartyRounds {
            let state = engine.buildClientStateForHost()
            if let round = state.partyRound {
                ScrollView {
                    UniversalPartyActiveView(state: state, round: round, lang: lang) { submission in
                        guard let hostID = engine.hostPlayerID else { return nil }
                        return engine.submitAction(playerID: hostID, dto: submission)
                    }
                    .padding(.horizontal, 16)
                    if engine.selectedGame == .sketchRelay && engine.hasOfflinePlayers {
                        Text(L10n.t("Waiting for a player to reconnect", "有玩家掉线，正在等待重连", lang: lang))
                            .foregroundStyle(goldStart)
                    }
                    Spacer().frame(height: 20)
                }
                .id(round.id)
                .scrollDismissesKeyboard(.interactively)
            }
        } else if engine.interactionMode == "final_guess" {
            let st = engine.buildClientStateForHost()
            LANLastGuess(st: st, lang: lang) { dto in
                if let id = st.playerId { engine.submitAction(playerID: id, dto: dto) }
            }.id(st.standardTurnID)
            if st.players.contains(where: { $0.id == st.spotlightPlayerId && !$0.isOnline }) {
                Button(L10n.t("End without a guess", "结束本轮，不再等待猜词", lang: lang)) {
                    pendingRevealID = st.standardTurnID
                    showRevealConfirm = true
                }
            }
        } else if engine.selectedGame == .imposter || engine.selectedGame == .mostLikelyTo {
            let st = engine.buildClientStateForHost()
            LANBallotView(st: st, lang: lang, onBack: { showReturnConfirm = true }, revealEarly: {
                pendingRevealID = st.standardTurnID
                showRevealConfirm = true
            }) { dto in
                guard let id = st.playerId else { return nil }
                return engine.submitAction(playerID: id, dto: dto)
            }
            .id(st.standardTurnID)
        } else {
            standardActiveHostView
        }
    }

    private var standardActiveHostView: some View {
        let st = engine.buildClientStateForHost()
        return LANStandardRound(st: st, lang: lang, revealEarly: {
            pendingRevealID = st.standardTurnID
            showRevealConfirm = true
        }) { dto in
            if let host = st.playerId { engine.submitAction(playerID: host, dto: dto) }
        }
        .id(st.standardTurnID)
    }

    // MARK: 4. Reveal & 5. Summary

    private var revealHostView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                let result = engine.buildClientStateForHost()
                LANRoundResult(st: result, lang: lang)

                if let round = result.partyRound {
                    if let index = round.galleryIndex, let count = round.galleryCount {
                        HStack(spacing: 12) {
                            Button(L10n.t("Previous Chain", "上一串", lang: lang)) {
                                engine.moveRelayGallery(by: -1)
                            }
                            .disabled(index == 0)
                            Button(L10n.t("Next Chain", "下一串", lang: lang)) {
                                engine.moveRelayGallery(by: 1)
                            }
                            .disabled(index + 1 >= count)
                            .accessibilityIdentifier("party-next-chain")
                        }
                        .buttonStyle(PartyRoomButtonStyle(secondary: true))
                    }
                    UniversalPartyRevealView(round: round, lang: lang)
                }

            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if engine.selectedGame == .drawAndGuess {
                Text(L10n.t("Continuing in \(engine.secondsLeft)s", "\(engine.secondsLeft) 秒后自动继续", lang: lang))
                    .font(PCFont.heading(16))
                    .foregroundStyle(goldStart)
                    .padding()
            } else {
                Button {
                    SoundHapticsManager.shared.tap()
                    engine.nextRoundOrSummary()
                } label: {
                    Text(engine.isLastRound
                         ? (engine.usesPartyRounds || engine.selectedGame == .wouldYouRather
                            ? L10n.t("Finish", "结束本局", lang: lang)
                            : L10n.t("Final Scores", "查看总分", lang: lang))
                         : L10n.t("Next Round (\(engine.roundIndex + 2)/\(engine.totalRounds))", "下一轮（\(engine.roundIndex + 2)/\(engine.totalRounds)）", lang: lang))
                }
                .buttonStyle(GameRoundButtonStyle())
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
    }

    private var summaryHostView: some View {
        let st = engine.buildPublicClientState()
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                if let round = st.partyRound {
                    UniversalPartySummaryView(round: round, lang: lang)
                } else {
                    LANStandardSummary(st: st, lang: lang)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(L10n.t("Play Again", "再来一局", lang: lang)) {
                attemptStartMatch()
            }
            .buttonStyle(PartyRoomButtonStyle())
            .disabled(!canStartFromLobby)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
    }

    private var canStartFromLobby: Bool { !engine.joinURL.isEmpty && engine.canStartMatch }

    private var startMatchTitle: String {
        if engine.joinURL.isEmpty {
            return L10n.t("Opening Room…", "正在创建房间…", lang: lang)
        }
        if engine.hasOfflinePlayers {
            return L10n.t("Waiting for Reconnect", "等待掉线玩家重连", lang: lang)
        }
        if engine.players.count < engine.minPlayersRequired {
            return L10n.t("Need \(engine.minPlayersRequired)+ Players", "至少 \(engine.minPlayersRequired) 人开始", lang: lang)
        }
        if !engine.canPlaySelectedPack {
            return L10n.t("Choose an Available Pack", "请选择可用题包", lang: lang)
        }
        return L10n.t("Start Game", "开始游戏", lang: lang)
    }

}

// MARK: - Native iOS Universal Client View (Shared SwiftUI rounds)

struct UniversalLANClientPlayView: View {
    @ObservedObject var client: UniversalLANClientController
    let lang: AppLanguage
    let onLeave: () -> Void

    @State private var showLeaveConfirm = false

    private let panelFill = GameSetupPalette.panel
    private let panelStroke = Color.white.opacity(0.10)
    private let goldStart = Color(hex: "FFD35E")
    private let goldEnd = Color(hex: "FFA928")
    private let goldInk = Color(hex: "1B1228")

    var body: some View {
        VStack(spacing: 0) {
            if client.state?.isBallot != true { navigationHeader }

            if client.isDisconnected {
                LANConnectionNotice(
                    reconnecting: client.isConnecting,
                    lang: lang,
                    onRetry: { Task { await client.reconnect() } },
                    onLeave: onLeave
                )
            }

            if let st = client.state, st.isBallot {
                LANBallotView(st: st, lang: lang, onBack: { showLeaveConfirm = true }, revealEarly: nil) { dto in
                    await client.submit(action: dto.action, targetId: dto.targetId, partyTurnID: dto.partyTurnID)
                    return client.errorMessage
                }
                .id(st.standardTurnID)
                .disabled(client.isDisconnected)
            } else if let st = client.state, st.phase == "active", st.interactionMode == "final_guess" {
                LANLastGuess(st: st, lang: lang) { dto in
                    Task { await client.submit(action: dto.action, textValue: dto.textValue, partyTurnID: dto.partyTurnID) }
                }.id(st.standardTurnID).disabled(client.isDisconnected)
            } else if let st = client.state, st.phase == "active", !st.isDrawingGame, st.partyRound == nil {
                clientActive(st).id(st.standardTurnID).disabled(client.isDisconnected)
            } else if let st = client.state {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        switch st.phase {
                        case "lobby":   clientLobby(st)
                        case "study":   LANMemoryStudy(st: st, lang: lang)
                        case "active":
                            if st.isDrawingGame {
                                LANDrawingTurn(st: st, lang: lang, onSubmit: { dto in
                                    Task { await client.submit(action: dto.action, textValue: dto.textValue, partyTurnID: dto.partyTurnID) }
                                }, onDraw: client.enqueueDraw)
                            } else if let round = st.partyRound {
                                UniversalPartyActiveView(state: st, round: round, lang: lang) { dto in
                                    await client.submit(
                                        action: dto.action,
                                        numberValue: dto.numberValue,
                                        textValue: dto.textValue,
                                        partyTurnID: dto.partyTurnID,
                                        drawing: dto.drawing
                                    )
                                    return client.errorMessage
                                }
                                .id(round.id)
                                .disabled(client.isDisconnected)
                            }
                        case "reveal":  clientReveal(st)
                        case "summary": clientSummary(st)
                        default:        ProgressView().padding(40)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .id(st.partyRound?.id ?? st.drawTurnID ?? st.standardTurnID)
                .disabled(client.isDisconnected)
                .scrollDismissesKeyboard(.interactively)
            } else {
                Spacer(); ProgressView(); Spacer()
            }
        }
        .alert(L10n.t("Leave This Room?", "退出当前房间？", lang: lang), isPresented: $showLeaveConfirm) {
            Button(L10n.t("Stay", "留下", lang: lang), role: .cancel) {}
            Button(L10n.t("Leave", "退出", lang: lang), role: .destructive) { onLeave() }
        }
    }

    private var navigationHeader: some View {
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
                                game: st.gameTitle)
            } else {
                Spacer()
                Text("#\(client.state?.roomCode ?? "----")")
                    .font(PCFont.display(20)).monospacedDigit().foregroundStyle(.white)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private func clientLobby(_ st: UniversalClientStateDTO) -> some View {
        VStack(spacing: 14) {
            // Game hero banner card
            HStack(spacing: 14) {
                if let gt = GameType(rawValue: st.gameId) {
                    Image(decorative: gt.coverAssetName)
                        .resizable().scaledToFill()
                        .frame(width: 72, height: 90)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(st.gameTitle)
                        .font(PCFont.display(22))
                        .foregroundStyle(.white)
                    Text(st.packTitle)
                        .font(PCFont.heading(13.5))
                        .foregroundStyle(goldStart)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(hex: "38E0A8"))
                            .frame(width: 7, height: 7)
                        Text(L10n.t("Waiting for host to start", "等待房主开始游戏", lang: lang))
                            .font(PCFont.caption(12.5))
                            .foregroundStyle(.white.opacity(0.62))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            // Seated players
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L10n.t("Players", "已入座", lang: lang))
                        .font(PCFont.display(17))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(st.players.count)")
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
                            Text(L10n.t("Host", "房主", lang: lang))
                                .font(PCFont.title(11))
                                .foregroundStyle(goldInk)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(goldStart, in: Capsule())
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
            .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private func clientActive(_ st: UniversalClientStateDTO) -> some View {
        LANStandardRound(st: st, lang: lang) { dto in
            Task {
                await client.submit(action: dto.action, targetId: dto.targetId,
                                    choiceIndex: dto.choiceIndex, numberValue: dto.numberValue,
                                    orderIndices: dto.orderIndices, textValue: dto.textValue,
                                    partyTurnID: dto.partyTurnID)
            }
        }
    }

    private func clientReveal(_ st: UniversalClientStateDTO) -> some View {
        VStack(spacing: 14) {
            LANRoundResult(st: st, lang: lang)
            if let round = st.partyRound {
                UniversalPartyRevealView(round: round, lang: lang)
            }

            Text(st.isDrawingGame ? L10n.t("Continuing in \(st.secondsLeft)s", "\(st.secondsLeft) 秒后自动继续", lang: lang) : st.roundIndex >= st.totalRounds
                 ? L10n.t("Waiting for the host to finish the match…", "最后一轮结束，等待房主结算本局…", lang: lang)
                 : L10n.t("Waiting for the host to start the next round…", "等待房主进入下一轮…", lang: lang))
                .font(PCFont.caption(13))
                .foregroundStyle(Color.white.opacity(0.55))
        }
    }

    @ViewBuilder
    private func clientSummary(_ st: UniversalClientStateDTO) -> some View {
        if let round = st.partyRound {
            UniversalPartySummaryView(round: round, lang: lang)
        } else {
            LANStandardSummary(st: st, lang: lang)
            Text(L10n.t("Waiting for the host to play again or return to the lobby.", "等待房主再来一局或返回大厅。", lang: lang))
                .font(PCFont.caption(13))
                .foregroundStyle(Color.white.opacity(0.6))
        }
    }
}

struct LANPlayIdentity: View {
    let player: (String, PlayerAvatar)?
    let game: String

    var body: some View {
        VStack(spacing: 2) {
            Text(game)
                .font(PCFont.heading(17))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let (name, _) = player, !name.isEmpty {
                Text(name)
                    .font(PCFont.caption(12))
                    .foregroundStyle(.white.opacity(0.60))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct LANMemoryStudy: View {
    let st: UniversalClientStateDTO
    let lang: AppLanguage
    var body: some View {
        VStack(spacing: 16) {
            Text("\(st.secondsLeft)s").font(PCFont.display(40)).monospacedDigit()
                .foregroundStyle(st.secondsLeft <= 5 ? Color.red : .white)
            GamePromptCard(text: st.publicPrompt, fill: st.roundFill, minimumHeight: 320, textScale: 0.78) {
                GameRoundBadge(text: st.roundTitle(lang))
            } detail: {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(Array(st.studyItems.enumerated()), id: \.offset) { _, item in
                        Text(item).font(PCFont.heading(19)).padding(8)
                            .frame(maxWidth: .infinity, minHeight: 68)
                            .background(GamePlayPalette.cardTileFill, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
        }.frame(maxWidth: 600).frame(maxWidth: .infinity)
    }
}

private struct LANScoreRow: View {
    let player: UniversalPlayerDTO
    let value: String
    var detail: String? = nil
    var accent = false

    var body: some View {
        HStack(spacing: 12) {
            PlayerAvatarView(avatar: player.avatar ?? .king, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name).font(PCFont.heading(16)).lineLimit(2)
                if let detail {
                    Text(detail).font(PCFont.caption(13)).foregroundStyle(.white.opacity(0.65))
                }
            }
            Spacer(minLength: 4)
            Text(value).font(PCFont.heading(15)).monospacedDigit()
                .foregroundStyle(accent ? PCColor.brightYellow : .white.opacity(0.82))
                .multilineTextAlignment(.trailing).minimumScaleFactor(0.75)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct LANRoundResult: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var reviewing = false
    let st: UniversalClientStateDTO
    let lang: AppLanguage
    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }

    var body: some View {
        VStack(spacing: 16) {
            switch st.gameId {
            case "imposter" where st.secretWord != nil:
                ImposterResultCard(civiliansWon: st.revealPositive, reason: st.revealReason ?? "",
                                   word: st.secretWord ?? "", imposters: st.players.filter(\.isHighlighted).map(\.name), lang: lang)
                privateVote
                DisclosureGroup(t("Vote breakdown", "查看票数")) {
                    VStack(spacing: 8) {
                        ForEach(Array((st.ballotHistory ?? []).enumerated()), id: \.offset) { _, line in
                            Text(line).font(PCFont.body(14)).foregroundStyle(.white.opacity(0.7))
                        }
                        ForEach(st.players) { p in
                            LANScoreRow(player: p, value: p.id == st.caughtImposterID ? t("Out", "已出局") : votes(p),
                                        detail: p.revealDetail, accent: p.isHighlighted)
                        }
                    }.padding(.top, 10)
                }
                .font(PCFont.heading(16)).tint(.white).padding(.horizontal, 6)
            case "mostLikelyTo":
                let ranked = st.players.sorted { $0.votesReceived > $1.votesReceived }
                let winners = ranked.filter { $0.votesReceived > 0 && $0.votesReceived == ranked.first?.votesReceived }
                if let winner = winners.first, winners.count == 1 {
                    GamePlayerAvatarHero(avatar: winner.avatar ?? .king, size: 102)
                } else {
                    Image(systemName: "crown.fill").font(.system(size: 44)).foregroundStyle(PCColor.brightYellow)
                }
                Text(winners.count > 1 ? t("A tie!", "并列最高票！") : t("Most votes", "最高票")).font(PCFont.display(26))
                Text(st.revealHeadline ?? "").font(PCFont.display(28)).foregroundStyle(PCColor.brightYellow)
                Text(st.publicPrompt).font(PCFont.body(17)).foregroundStyle(.white.opacity(0.75))
                privateVote
                ForEach(ranked) { p in
                    LANScoreRow(player: p, value: votes(p), accent: winners.contains(p))
                }
            case "wouldYouRather":
                ForEach(st.choices) { choice in
                    let side = choice.id == 0 ? "A" : "B"
                    let names = st.players.filter { $0.revealDetail == side }.map(\.name)
                    GamePromptCard(text: choice.label, fill: side == "A" ? GamePlayPalette.cleanYellow : GamePlayPalette.cleanSky,
                                   minimumHeight: 175, textScale: 0.84) {
                        GameRoundBadge(text: t("\(side) · \(choice.count ?? 0) votes", "\(side) · \(choice.count ?? 0) 人"))
                    } detail: {
                        Text(names.joined(separator: lang.usesChineseArtwork ? "、" : ", ")).font(PCFont.heading(16))
                    }
                }
            default:
                GamePromptCard(text: st.revealHeadline ?? "", fill: st.roundFill, minimumHeight: 180, textScale: 0.84) {
                    GameRoundBadge(text: st.roundTitle(lang))
                } detail: {
                    Text(st.revealReason ?? "").font(PCFont.heading(17))
                }
                if st.isDrawingGame {
                    LANDrawingCanvasView(strokes: st.strokes, canDraw: false) { _ in }
                        .aspectRatio(10.0 / 7.0, contentMode: .fit)
                        .accessibilityLabel(t("Drawing", "本轮画作"))
                }
                if st.players.contains(where: { $0.revealDetail != nil }) {
                    ForEach(st.players) { p in
                        LANScoreRow(player: p, value: p.revealDetail ?? "",
                                    detail: st.gameId == "neverHaveIEver" ? t("\(p.fingers) left", "剩 \(p.fingers) 指") : nil,
                                    accent: p.revealDetail?.hasPrefix("+") == true)
                    }
                } else {
                    ForEach(Array(st.revealLines.enumerated()), id: \.offset) { _, line in
                        Text(line).font(PCFont.heading(16)).foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
        }
        .foregroundStyle(.white).multilineTextAlignment(.center)
        .frame(maxWidth: 600).frame(maxWidth: .infinity)
    }

    @ViewBuilder private var privateVote: some View {
        if st.mySubmitted, let name = st.mySelectionText {
            Button {
                reviewing.toggle()
            } label: {
                HStack(spacing: 10) {
                    if reviewing && scenePhase == .active {
                        if let p = st.players.first(where: { $0.name == name }) {
                            PlayerAvatarView(avatar: p.avatar ?? .king, size: 32)
                        }
                        Text(name).privacySensitive()
                        Image(systemName: "eye.slash")
                    } else {
                        Label(t("View my vote", "查看我的投票"), systemImage: "eye")
                    }
                }
                .font(PCFont.heading(16)).frame(minHeight: 44)
                .padding(.horizontal, 18).background(GamePlayPalette.darkSurface, in: Capsule())
            }
            .buttonStyle(PCPressButtonStyle())
            .onChange(of: scenePhase) { if $0 != .active { reviewing = false } }
            .task(id: reviewing) {
                guard reviewing else { return }
                do { try await Task.sleep(nanoseconds: 5_000_000_000) } catch { return }
                reviewing = false
            }
        }
    }

    private func votes(_ p: UniversalPlayerDTO) -> String {
        t("\(p.votesReceived) votes", "\(p.votesReceived) 票")
    }
}

private struct LANStandardSummary: View {
    let st: UniversalClientStateDTO
    let lang: AppLanguage

    private func value(_ player: UniversalPlayerDTO) -> String {
        switch st.gameId {
        case "mostLikelyTo": return L10n.t("\(player.score) votes", "\(player.score) 票", lang: lang)
        case "neverHaveIEver": return L10n.t("\(player.fingers) left", "剩 \(player.fingers) 指", lang: lang)
        default: return L10n.t("\(player.score) pts", "\(player.score) 分", lang: lang)
        }
    }

    var body: some View {
        let fingers = st.gameId == "neverHaveIEver"
        let ranked = st.players.sorted { fingers ? $0.fingers > $1.fingers : $0.score > $1.score }
        let leaders = ranked.filter { fingers ? $0.fingers == ranked.first?.fingers : $0.score == ranked.first?.score }
        VStack(spacing: 14) {
            if st.isDrawingGame && st.players.count == 2 {
                let total = st.players.reduce(0) { $0 + $1.score }
                Text(L10n.t("Team score · \(total)", "双人协作 · 共猜中 \(total) 题", lang: lang))
                    .font(PCFont.display(28))
                ForEach(st.players) { p in
                    LANScoreRow(player: p, value: String(p.score),
                                detail: L10n.t("As artist", "担任画手时", lang: lang), accent: false)
                }
            } else if st.gameId == "wouldYouRather" {
                GamePlayerAvatarHero(avatar: .king, size: 100)
                Text(L10n.t("All done!", "本轮结束", lang: lang)).font(PCFont.display(28))
                Text(L10n.t("\(st.totalRounds) dilemmas", "共完成 \(st.totalRounds) 题", lang: lang))
            } else {
                if leaders.count == 1, let winner = leaders.first {
                    GamePlayerAvatarHero(avatar: winner.avatar ?? .king, size: 104)
                } else {
                    Image(systemName: "crown.fill").font(.system(size: 46)).foregroundStyle(PCColor.brightYellow)
                }
                Text(leaders.count > 1 ? L10n.t("A tie!", "并列第一！", lang: lang) : L10n.t("Winner", "本局获胜", lang: lang))
                    .font(PCFont.display(28))
                Text(leaders.map(\.name).joined(separator: lang.usesChineseArtwork ? "、" : ", "))
                    .font(PCFont.display(24)).foregroundStyle(PCColor.brightYellow).multilineTextAlignment(.center)
                ForEach(ranked) { p in
                    LANScoreRow(player: p, value: value(p), accent: leaders.contains(p))
                }
            }
        }
        .padding(.top, 14).foregroundStyle(.white)
        .frame(maxWidth: 600).frame(maxWidth: .infinity)
    }
}

private extension UniversalClientStateDTO {
    var roundFill: Color { Color(hex: cardHex ?? "BCE2FF") }

    func roundTitle(_ lang: AppLanguage) -> String {
        L10n.t("Round \(roundIndex) / \(totalRounds)", "第 \(roundIndex) / \(totalRounds) 轮", lang: lang)
    }
}

// MARK: - The host and guests render the same personal round state.

// The room advances only after confirmed votes. Reading and picking are local to each phone.
private struct LANBallotView: View {
    let st: UniversalClientStateDTO
    let lang: AppLanguage
    let onBack: () -> Void
    let revealEarly: (() -> Void)?
    let submit: (UniversalSubmitDTO) async -> String?

    @Environment(\.scenePhase) private var scenePhase
    @State private var reviewing = false
    @State private var choosing = false
    @State private var hidden = false
    @State private var selection: String?
    @State private var sending = false
    @State private var error: String?

    private let ink = GamePlayPalette.cardInk
    private let gold = Color(hex: "FFD35E")
    private var me: UniversalPlayerDTO? { st.players.first { $0.id == st.playerId } }
    private var locked: Bool { st.mySubmitted || st.isSpectating }
    private var mask: Bool { hidden || scenePhase != .active }
    private var picked: UniversalPlayerDTO? {
        st.ballotCandidates.first { $0.id == selection }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { area in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        if choosing && !locked {
                            picker
                        } else {
                            card(height: min(480, max(312, area.size.height * 0.73)))
                            caption
                        }
                        if let error {
                            Text(error).foregroundStyle(Color(hex: "FF8599")).font(.subheadline)
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 18)
                    .frame(maxWidth: .infinity)
                }
                .id(choosing && !locked)
            }
            footer
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .onAppear { if st.interactionMode == "imposter_vote" || st.isRepeatBallot == true { hidden = true } }
        .onChange(of: scenePhase) { if $0 != .active { hidden = true; reviewing = false } }
        .task(id: reviewing) {
            guard reviewing else { return }
            do { try await Task.sleep(nanoseconds: 5_000_000_000) } catch { return }
            reviewing = false
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                if choosing && !locked {
                    choosing = false
                    error = nil
                } else {
                    onBack()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.10), in: Circle())
            }
            .disabled(sending)
            .accessibilityLabel(L10n.t("Back", "返回", lang: lang))
            if let me {
                PlayerAvatarView(avatar: me.avatar ?? .king, size: 34)
                Text(me.name).font(PCFont.heading(16)).lineLimit(1)
            }
            Spacer(minLength: 4)
            if st.interactionMode == "imposter_vote" && !locked {
                Text(String(format: "%02d:%02d", st.secondsLeft / 60, st.secondsLeft % 60))
                    .font(PCFont.display(24)).monospacedDigit()
                    .foregroundStyle(st.secondsLeft <= 5 ? Color.red : st.secondsLeft <= 15 ? gold : .white)
                    .fixedSize()
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 14)
    }

    private var roundBadge: some View {
        GameRoundBadge(text: st.roundTitle(lang))
    }

    @ViewBuilder
    private func card(height: CGFloat) -> some View {
        if !locked && st.interactionMode == "imposter_vote" {
            let myAvatar = me?.avatar ?? .king
            SecretPeekCard(
                coverBackground: AnyShapeStyle(myAvatar.cardColor),
                height: height,
                lang: lang,
                coverInk: ink,
                toggleIdentifier: "lan-toggle-secret"
            ) {
                VStack(spacing: 14) {
                    roundBadge
                    GamePlayerAvatarHero(avatar: myAvatar, size: height < 360 ? 96 : 128)
                    Text(me?.name ?? L10n.t("Your Role", "你的身份", lang: lang))
                        .font(PCFont.display(30))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            } revealContent: {
                VStack(spacing: 12) {
                    if st.privateBadgeEvil {
                        Image(systemName: "theatermasks.fill")
                            .font(.system(size: 42, weight: .bold))
                            .foregroundStyle(Color(hex: "E63956"))
                        Text(st.privateTitle ?? L10n.t("Imposter", "卧底", lang: lang))
                            .font(PCFont.display(40))
                            .foregroundStyle(Color(hex: "E63956"))
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .accessibilityIdentifier("lan-vote-question")
                        if let hint = st.privateSubtitle, !hint.isEmpty {
                            Text(hint)
                                .font(PCFont.heading(15.5))
                                .foregroundStyle(Color.black.opacity(0.55))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.06), in: Capsule())
                        }
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Color(hex: "FFA928"))
                        Text(L10n.t("Secret Word", "秘密词语", lang: lang))
                            .font(PCFont.caption(13.5))
                            .foregroundStyle(Color.black.opacity(0.45))
                        Text(st.privateTitle ?? st.publicPrompt)
                            .font(PCFont.display(42))
                            .foregroundStyle(ink)
                            .lineLimit(3)
                            .minimumScaleFactor(0.52)
                            .accessibilityIdentifier("lan-vote-question")
                        if let category = st.privateSubtitle, !category.isEmpty {
                            Text(category)
                                .font(PCFont.heading(15))
                                .foregroundStyle(ink.opacity(0.7))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.06), in: Capsule())
                        }
                    }
                }
                .multilineTextAlignment(.center)
            }
            .accessibilityIdentifier("lan-ballot-card")
        } else {
            VStack(spacing: 12) {
                roundBadge
                ZStack {
                    if locked {
                        VStack(spacing: 16) {
                            if reviewing && scenePhase == .active, let name = st.mySelectionText {
                                if let player = st.players.first(where: { $0.name == name }) {
                                    PlayerAvatarView(avatar: player.avatar ?? .king, size: height < 360 ? 52 : 84)
                                }
                                Text(name).font(PCFont.display(30)).lineLimit(2).minimumScaleFactor(0.55)
                                    .privacySensitive()
                            } else {
                                Image(systemName: st.isSpectating ? "eye.fill" : "checkmark.circle.fill")
                                    .font(.system(size: height < 360 ? 40 : 56, weight: .bold))
                                    .foregroundStyle(st.isSpectating ? ink.opacity(0.75) : Color(hex: "16A366"))
                                Text(st.isSpectating ? L10n.t("Spectating", "已出局", lang: lang)
                                     : L10n.t("Vote Locked", "已锁定投票", lang: lang))
                                    .font(PCFont.display(30))
                            }
                            let count = st.eligiblePlayers.filter(\.hasSubmitted).count
                            Text(L10n.t("\(count) / \(st.eligiblePlayers.count) voted", "已投票 \(count) / \(st.eligiblePlayers.count)", lang: lang))
                                .font(PCFont.heading(15.5)).monospacedDigit()
                                .foregroundStyle(ink.opacity(0.62))
                        }
                        .accessibilityIdentifier("lan-vote-locked")
                    } else {
                        VStack(spacing: 14) {
                            Text(st.publicPrompt)
                                .font(PCFont.display(31))
                                .lineLimit(6).minimumScaleFactor(0.55)
                                .accessibilityIdentifier("lan-vote-question")
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if locked && !st.isSpectating && st.mySelectionText != nil {
                    Button {
                        reviewing.toggle()
                        SoundHapticsManager.shared.tap()
                    } label: {
                        Label(reviewing ? L10n.t("Hide vote", "隐藏选票", lang: lang)
                              : L10n.t("View my vote", "查看我的投票", lang: lang),
                              systemImage: reviewing ? "eye.slash" : "eye")
                            .font(PCFont.heading(15))
                            .padding(.horizontal, 18).frame(height: 44)
                            .background(Color.black.opacity(0.07), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("lan-review-vote")
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .padding(22)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(locked ? GamePlayPalette.cleanWhite : st.roundFill, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .accessibilityIdentifier("lan-ballot-card")
        }
    }

    private var caption: some View {
        VStack(spacing: 6) {
            if locked {
                Text(L10n.t("Waiting for everyone else…", "等待其他玩家投票…", lang: lang))
            } else if st.interactionMode == "imposter_vote" {
                Text(st.publicSubtext)
            }
        }
        .foregroundStyle(.white.opacity(0.62))
        .font(PCFont.body(14)).multilineTextAlignment(.center).padding(.horizontal, 8)
    }

    private var picker: some View {
        VStack(spacing: 14) {
            if st.interactionMode == "imposter_vote" {
                Image(decorative: "imposter-detective-3d")
                    .resizable().scaledToFit().frame(height: 108)
                HStack(spacing: 6) {
                    Text(L10n.t("Who is the", "谁是", lang: lang))
                    Text(L10n.t("Imposter?", "卧底？", lang: lang)).foregroundStyle(gold)
                }
                .font(PCFont.display(28))
                Text(st.isRepeatBallot == true ? st.publicPrompt : st.roundTitle(lang))
                    .font(PCFont.body(15)).foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
            } else {
                GamePromptCard(text: st.publicPrompt, fill: st.roundFill, minimumHeight: 156, textScale: 0.74) {
                    roundBadge
                } detail: { EmptyView() }
            }
            LazyVStack(spacing: 10) {
                ForEach(st.ballotCandidates) { player in
                    let selected = player.id == selection
                    Button {
                        selection = player.id
                        SoundHapticsManager.shared.tap()
                    } label: {
                        SuspectRow(name: player.name, avatar: player.avatar ?? .king, isSelected: selected)
                    }
                    .buttonStyle(PCPressButtonStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .disabled(sending)
                }
            }
        }
    }

    @ViewBuilder private var footer: some View {
        VStack(spacing: 8) {
            if revealEarly != nil && st.eligiblePlayers.contains(where: { !$0.isOnline }) {
                Text(L10n.t("Waiting for a player to reconnect", "有玩家掉线，正在等待重连", lang: lang))
                    .font(.footnote).foregroundStyle(gold)
            }
            if !locked {
                Button {
                    guard choosing else {
                        hidden = true
                        choosing = true
                        SoundHapticsManager.shared.tap()
                        return
                    }
                    guard let picked, !sending else { return }
                    sending = true
                    error = nil
                    let vote = UniversalSubmitDTO(token: "", action: "vote", targetId: picked.id, choiceIndex: nil,
                                                  numberValue: nil, orderIndices: nil, textValue: nil, partyTurnID: st.standardTurnID)
                    Task {
                        error = await submit(vote)
                        sending = false
                    }
                } label: {
                    Text(!choosing ? L10n.t("Vote", "去投票", lang: lang)
                         : sending ? L10n.t("Submitting…", "提交中…", lang: lang)
                         : L10n.t("Confirm Vote", "确认投票", lang: lang))
                }
                .buttonStyle(GameRoundButtonStyle())
                .disabled(sending || (choosing && picked == nil))
                .accessibilityIdentifier(choosing ? "lan-confirm-vote" : "lan-open-vote")
            } else if let revealEarly, st.eligiblePlayers.contains(where: \.hasSubmitted) {
                Button(L10n.t("Reveal Early", "提前揭晓", lang: lang), action: revealEarly)
                    .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))
            }
        }
        .frame(minHeight: 54)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

private struct LANStandardRound: View {
    let st: UniversalClientStateDTO
    let lang: AppLanguage
    var revealEarly: (() -> Void)? = nil
    let submit: (UniversalSubmitDTO) -> Void

    @State private var draftChoice: Int?
    @State private var draftNumber = ""
    @State private var draftOrder: [Int] = []

    private func avatar(_ id: String?) -> PlayerAvatar {
        guard let index = st.players.firstIndex(where: { $0.id == id }) else { return .king }
        return st.players[index].avatar ?? PlayerAvatar.allCases[(index + 1) % PlayerAvatar.allCases.count]
    }

    private func onSubmit(_ dto: UniversalSubmitDTO) {
        var request = dto
        request.partyTurnID = st.standardTurnID
        submit(request)
    }

    private var number: Int? { Int(draftNumber.trimmingCharacters(in: .whitespaces)) }
    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }

    var body: some View {
        GameRoundLayout { height in
            VStack(spacing: 12) {
                if st.timerRunning || st.secondsLeft > 0 {
                    Text("\(st.secondsLeft)s").font(PCFont.display(24)).monospacedDigit()
                        .foregroundStyle(st.secondsLeft <= 5 ? Color.red : st.secondsLeft <= 15 ? PCColor.brightYellow : .white)
                }
                if st.interactionMode == "ab_choice" && !st.mySubmitted {
                    Text(st.roundTitle(lang)).font(PCFont.heading(16))
                    sides(height: max(158, (height - 52) / 2))
                } else {
                    prompt(height: height)
                    if !st.mySubmitted { options }
                }
            }
            .foregroundStyle(.white)
        } actions: {
            VStack(spacing: 8) {
                if st.mySubmitted {
                    let n = st.eligiblePlayers.filter(\.hasSubmitted).count
                    Text(t("\(n) of \(st.eligiblePlayers.count) submitted", "已提交 \(n) / \(st.eligiblePlayers.count)"))
                        .font(PCFont.heading(15)).foregroundStyle(.white.opacity(0.7))
                    if let revealEarly {
                        Button(t("Reveal Early", "提前揭晓"), action: revealEarly)
                            .buttonStyle(GameRoundButtonStyle(fill: GamePlayPalette.darkSurface, foreground: .white))
                    }
                } else {
                    if st.interactionMode == "order_cards" {
                        Button(t("Reset order", "重新排序")) { draftOrder = [] }
                            .font(PCFont.heading(15)).foregroundStyle(.white.opacity(0.8)).frame(minHeight: 36)
                    }
                    Button(t("Confirm", "确认提交"), action: confirm)
                        .buttonStyle(GameRoundButtonStyle()).disabled(!ready)
                }
                if revealEarly != nil && st.eligiblePlayers.contains(where: { !$0.isOnline }) {
                    Text(t("Waiting for a player to reconnect", "有玩家掉线，正在等待重连"))
                        .font(.footnote).foregroundStyle(PCColor.brightYellow)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func prompt(height: CGFloat) -> some View {
        let fingers = st.interactionMode == "yes_no"
        let big = st.mySubmitted || fingers || st.interactionMode == "number_guess"
        return GamePromptCard(text: st.mySubmitted ? (st.mySelectionText ?? "") : st.publicPrompt,
                              fill: fingers ? avatar(st.playerId).cardColor : st.roundFill,
                              minimumHeight: big ? max(250, height - (fingers && !st.mySubmitted ? 100 : 60)) : 178,
                              textScale: big ? 0.94 : 0.78) {
            if st.mySubmitted {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 48))
                GameRoundBadge(text: t("Answer locked", "已锁定"))
            } else if fingers, let me = st.players.first(where: { $0.id == st.playerId }) {
                GamePlayerAvatarHero(avatar: avatar(me.id), size: 96)
                GameRoundBadge(text: t("\(me.fingers) fingers left", "还剩 \(me.fingers) 指"))
            } else {
                GameRoundBadge(text: st.roundTitle(lang))
            }
        } detail: {
            if st.mySubmitted {
                Text(t("Waiting for everyone else…", "等待其他玩家提交…")).font(PCFont.heading(16))
            } else if st.interactionMode == "number_guess" {
                TextField(t("Your estimate", "输入估算数字"), text: $draftNumber)
                    .keyboardType(.numbersAndPunctuation).font(PCFont.display(26))
                    .multilineTextAlignment(.center).padding(16)
                    .foregroundStyle(GamePlayPalette.cardInk).tint(.black)
                    .background(GamePlayPalette.cardTileFill, in: RoundedRectangle(cornerRadius: 16))
                    .environment(\.colorScheme, .light)
            } else {
                Text(fingers ? st.roundTitle(lang) : st.publicSubtext).font(PCFont.heading(15))
            }
        }
    }

    private func sides(height: CGFloat) -> some View {
        ZStack {
            VStack(spacing: 12) {
                ForEach(st.choices) { ch in
                    let selected = draftChoice == ch.id
                    let cardColor = ch.id == 0 ? Color(hex: "F0374A") : Color(hex: "1B84F5")
                    Button {
                        draftChoice = ch.id
                        SoundHapticsManager.shared.tap()
                    } label: {
                        VStack(spacing: 12) {
                            Spacer(minLength: 4)
                            Text(ch.label)
                                .font(PCFont.display(26))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(4)
                                .minimumScaleFactor(0.65)
                            Spacer(minLength: 4)
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.white)
                                .opacity(selected ? 1 : 0)
                        }
                        .padding(.horizontal, 22)
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity, minHeight: height)
                        .background(cardColor, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                        .overlay {
                            if selected {
                                RoundedRectangle(cornerRadius: 30, style: .continuous)
                                    .strokeBorder(.white, lineWidth: 3.5)
                            }
                        }
                        .opacity(draftChoice == nil || selected ? 1 : 0.50)
                    }
                    .buttonStyle(PCPressButtonStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }

            // Splash-style central OR badge bridging the two cards
            Text(L10n.t("OR", "或", lang: lang))
                .font(PCFont.display(18))
                .foregroundStyle(GamePlayPalette.cardInk)
                .frame(width: 56, height: 56)
                .background(.white, in: Circle())
                .shadow(color: .black.opacity(0.26), radius: 10, y: 4)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder private var options: some View {
        if st.interactionMode != "number_guess" {
            let ordering = st.interactionMode == "order_cards"
            let columns = st.interactionMode == "yes_no" ? 2 : 1
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns), spacing: 10) {
                ForEach(st.choices) { choice in
                    let position = draftOrder.firstIndex(of: choice.id)
                    let selected = ordering ? position != nil : draftChoice == choice.id
                    Button {
                        if !ordering { draftChoice = choice.id }
                        else if let position { draftOrder.remove(at: position) }
                        else { draftOrder.append(choice.id) }
                        SoundHapticsManager.shared.tap()
                    } label: {
                        HStack(spacing: 12) {
                            if let position { GameRoundBadge(text: "\(position + 1)") }
                            if columns == 2 {
                                Image(systemName: choice.id == 0 ? "xmark" : "checkmark").font(.headline)
                                    .accessibilityHidden(true)
                            }
                            Text(choice.label).font(PCFont.heading(18)).multilineTextAlignment(.leading)
                            if columns == 1 {
                                Spacer()
                                if selected { Image(systemName: "checkmark.circle.fill") }
                            }
                        }
                        .foregroundStyle(selected ? GamePlayPalette.cardInk : .white)
                        .padding(.horizontal, 16).padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .background(selected ? st.roundFill : GamePlayPalette.darkSurface,
                                    in: RoundedRectangle(cornerRadius: columns == 2 ? 32 : 18))
                    }
                    .buttonStyle(PCPressButtonStyle()).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var ready: Bool {
        switch st.interactionMode {
        case "number_guess": return number != nil
        case "order_cards": return !draftOrder.isEmpty && draftOrder.count == st.choices.count
        default: return draftChoice != nil
        }
    }

    private func confirm() {
        guard ready else { return }
        let action = st.interactionMode == "number_guess" ? "number" : st.interactionMode == "order_cards" ? "order" : "choice"
        onSubmit(UniversalSubmitDTO(token: "", action: action, targetId: nil, choiceIndex: draftChoice,
                                     numberValue: number, orderIndices: action == "order" ? draftOrder : nil, textValue: nil))
    }
}

private struct LANDrawingTurn: View {
    let st: UniversalClientStateDTO
    let lang: AppLanguage
    let onSubmit: (UniversalSubmitDTO) -> Void
    let onDraw: (UniversalDrawDTO) -> Void
    @State private var ink = "#1E1630"
    @State private var guess = ""
    private let gold = Color(hex: "FFD35E")

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }

    private func send(_ action: String) {
        let text = guess.trimmingCharacters(in: .whitespacesAndNewlines)
        if action == "guess" && text.isEmpty { return }
        onSubmit(UniversalSubmitDTO(token: "", action: action, targetId: nil, choiceIndex: nil,
                                    numberValue: nil, orderIndices: nil, textValue: text, partyTurnID: st.drawTurnID))
        guess = ""
    }

    private func draw(_ op: String, stroke: LANDrawStroke? = nil) {
        guard st.canDraw, let id = st.drawTurnID else { return }
        onDraw(UniversalDrawDTO(token: "", op: op, stroke: stroke, turnID: id))
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Label(st.canDraw ? t("You draw", "轮到你画") : st.canGuess ? t("You guess", "轮到你猜") : t("Watching", "观战中"),
                      systemImage: st.canDraw ? "paintbrush.fill" : "bubble.left.fill")
                    .foregroundStyle(gold)
                Text("\(st.roundIndex) / \(st.totalRounds)").foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text("\(st.secondsLeft)s")
                    .monospacedDigit()
                    .foregroundStyle(st.secondsLeft <= 5 ? Color.red : st.secondsLeft <= 15 ? gold : .white)
            }
            .font(PCFont.heading(16))

            Text(st.canDraw ? (st.privateTitle ?? "") : st.publicPrompt)
                .font(PCFont.display(26))
                .foregroundStyle(GamePlayPalette.cardInk)
                .multilineTextAlignment(.center)
                .padding(16).frame(maxWidth: .infinity)
                .background(st.roundFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .privacySensitive(st.canDraw)
            Text(st.publicSubtext).font(PCFont.heading(14)).multilineTextAlignment(.center)
            if st.canDraw {
                Text(st.publicPrompt).font(PCFont.heading(14))
                tools
            }
            LANDrawingCanvasView(strokes: st.strokes, canDraw: st.canDraw, brushColorHex: ink, brushWidth: 0.015) {
                draw("stroke", stroke: $0)
            }
            .aspectRatio(10.0 / 7.0, contentMode: .fit)
            .overlay {
                if !st.canDraw && st.strokes.isEmpty {
                    Label(t("Waiting for the first stroke…", "等待画手落笔…"), systemImage: "pencil.tip")
                        .foregroundStyle(Color(hex: "706B7E"))
                }
            }
            .accessibilityIdentifier(st.canDraw ? "lan-draw-board" : "lan-guess-board")

            if st.canDraw {
                HStack(spacing: 12) {
                    Button(t("Skip", "跳过本题")) { send("skip") }
                        .buttonStyle(PartyRoomButtonStyle(secondary: true))
                    if st.players.count == 2 {
                        Button(t("They got it!", "对方猜对了")) { send("solved") }
                            .buttonStyle(PartyRoomButtonStyle())
                            .disabled(st.strokes.isEmpty)
                    }
                }
                if st.roundIndex < st.totalRounds {
                    Text(t("Next artist: \(st.secondaryPlayerName ?? "")", "下一位画手 · \(st.secondaryPlayerName ?? "")"))
                        .foregroundStyle(.white.opacity(0.7))
                }
            } else if st.canGuess {
                HStack(spacing: 10) {
                    TextField(t("Your guess", "输入你猜的词"), text: $guess)
                        .submitLabel(.send)
                        .onSubmit { send("guess") }
                        .padding(14)
                        .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
                    Button(t("Guess", "提交")) { send("guess") }
                        .buttonStyle(PartyRoomButtonStyle())
                        .frame(width: 88)
                        .disabled(guess.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if let last = st.mySelectionText {
                    Text(t("Try again — it’s not “\(last)”", "「\(last)」没猜对，再试试"))
                        .foregroundStyle(gold)
                }
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 580)
        .padding(.bottom, 16)
    }

    private var tools: some View {
        HStack(spacing: 3) {
            ForEach(["#1E1630", "#E53935", "#1E88E5", "#2E7D32", "#FB8C00"], id: \.self) { hex in
                Button { ink = hex } label: {
                    Circle().fill(Color(hex: String(hex.dropFirst())))
                        .frame(width: 26, height: 26)
                        .overlay { Circle().strokeBorder(.white, lineWidth: ink == hex ? 2.5 : 0) }
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
            }
            Button { draw("undo") } label: { Image(systemName: "arrow.uturn.backward").frame(maxWidth: .infinity, minHeight: 40) }
                .accessibilityLabel(t("Undo", "撤销"))
            Button { draw("clear") } label: { Image(systemName: "trash").frame(maxWidth: .infinity, minHeight: 40) }
                .accessibilityLabel(t("Clear", "清空"))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Live Multi-Phone SwiftUI Drawing Canvas (Syncs with Both iOS & Android Web!)

struct LANDrawingCanvasView: View {
    let strokes: [LANDrawStroke]
    let canDraw: Bool
    var brushColorHex: String = "#1E1630"
    var brushWidth: Double? = nil
    let onAddStroke: (LANDrawStroke) -> Void

    @State private var activePoints: [[Double]] = []

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(GamePlayPalette.cleanWhite)

                Canvas { ctx, size in
                    for st in strokes {
                        drawStroke(st.points, colorHex: st.colorHex, width: st.width, in: &ctx, size: size)
                    }
                    if activePoints.count > 1 {
                        drawStroke(activePoints, colorHex: brushColorHex, width: brushWidth, in: &ctx, size: size)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(Rectangle())
                .highPriorityGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            guard canDraw, geo.size.width > 0, geo.size.height > 0 else { return }
                            let nx = min(max(Double(val.location.x / geo.size.width), 0), 1)
                            let ny = min(max(Double(val.location.y / geo.size.height), 0), 1)
                            activePoints.append([nx, ny])
                        }
                        .onEnded { _ in
                            guard canDraw else { return }
                            if brushWidth != nil, activePoints.count == 1, let point = activePoints.first {
                                activePoints.append(point)
                            }
                            if activePoints.count >= 2 {
                                let points = brushWidth == nil ? activePoints : relaySamplePoints(activePoints)
                                onAddStroke(LANDrawStroke(
                                    id: UUID().uuidString,
                                    colorHex: brushColorHex,
                                    points: points,
                                    width: brushWidth
                                ))
                            }
                            activePoints = []
                        },
                    including: canDraw ? .all : .none
                )
            }
        }
    }

    private func relaySamplePoints(_ points: [[Double]]) -> [[Double]] {
        let count = min(points.count, 48)
        return (0..<count).map { index in
            let source = points[index * (points.count - 1) / (count - 1)]
            return source.map { ($0 * 1_000).rounded() / 1_000 }
        }
    }

    private func drawStroke(_ pts: [[Double]], colorHex: String, width: Double?, in ctx: inout GraphicsContext, size: CGSize) {
        guard pts.count >= 2, let first = pts.first else { return }
        let shorterEdge = min(size.width, size.height)
        let thickness: CGFloat = width.map { CGFloat($0) * shorterEdge } ?? 4.5
        let color = Color(hex: colorHex.replacingOccurrences(of: "#", with: ""))
        if pts.allSatisfy({ $0 == first }) {
            let x = CGFloat(first[0]) * size.width - thickness / 2
            let y = CGFloat(first[1]) * size.height - thickness / 2
            let rect = CGRect(x: x, y: y,
                              width: thickness, height: thickness)
            ctx.fill(Path(ellipseIn: rect), with: .color(color))
            return
        }
        var path = Path()
        path.move(to: CGPoint(x: pts[0][0] * size.width, y: pts[0][1] * size.height))
        for p in pts.dropFirst() {
            path.addLine(to: CGPoint(x: p[0] * size.width, y: p[1] * size.height))
        }
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: thickness, lineCap: .round, lineJoin: .round))
    }
}

// MARK: - Parallel LAN Games

private struct PartyRoomButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var secondary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(secondary ? .white : GamePlayPalette.cardInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(secondary ? GamePlayPalette.darkSurface : .white, in: Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.74 : 1) : 0.42)
    }
}

struct SketchRelayDrawingStep: View {
    let prompt: String
    let redraw: Bool
    let lang: AppLanguage
    let sending: Bool
    let onSend: ([LANDrawStroke]) -> Void

    @State private var started = false
    @State private var drawing: [LANDrawStroke] = []
    @State private var colorIndex = 0
    @State private var width = 0.014
    private let inks: [(hex: String, en: String, zh: String)] = [
        ("#252133", "Ink", "墨黑"), ("#DF3C59", "Red", "红色"),
        ("#D78800", "Gold", "金黄"), ("#26784D", "Green", "绿色"),
        ("#265AC7", "Blue", "蓝色"), ("#783AC6", "Purple", "紫色")
    ]

    var body: some View {
        VStack(spacing: 12) {
            GamePromptCard(text: prompt, fill: redraw ? GamePlayPalette.cleanSky : GamePlayPalette.cleanYellow,
                           minimumHeight: started ? 90 : 240, textScale: started ? 0.65 : 0.95) {
                GameRoundBadge(text: redraw ? t("Received guess", "收到的猜测") : t("Your prompt", "你的题目"))
            } detail: { EmptyView() }
            .privacySensitive()
            .accessibilityIdentifier("party-drawing-prompt")

            if started {
                drawingTools
                LANDrawingCanvasView(strokes: drawing, canDraw: !sending && drawing.count < 80,
                                     brushColorHex: inks[colorIndex].hex, brushWidth: width) { drawing.append($0) }
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityLabel(t("Drawing board", "画板"))
                    .accessibilityIdentifier("party-relay-canvas")
                Button(t("Send drawing", "传出画作")) { onSend(drawing) }
                    .buttonStyle(PartyRoomButtonStyle())
                    .disabled(drawing.isEmpty || sending)
                    .accessibilityIdentifier("party-send-drawing")
            } else {
                Button(redraw ? t("Draw the guess", "按猜测重画") : t("Start drawing", "开始画")) { started = true }
                    .buttonStyle(PartyRoomButtonStyle())
                    .accessibilityIdentifier("party-start-drawing")
            }
        }
    }

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }

    private var drawingTools: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(inks.indices, id: \.self) { index in
                    Button {
                        colorIndex = index
                    } label: {
                        Circle()
                            .fill(Color(hex: String(inks[index].hex.dropFirst())))
                            .frame(width: 24, height: 24)
                            .padding(3)
                            .overlay(Circle().strokeBorder(.white.opacity(index == colorIndex ? 1 : 0.23), lineWidth: 2))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t(inks[index].en, inks[index].zh))
                    .accessibilityAddTraits(index == colorIndex ? .isSelected : [])
                }
            }

            HStack {
                Menu {
                    Button(t("Fine", "细笔")) { width = 0.007 }
                    Button(t("Medium", "中笔")) { width = 0.014 }
                    Button(t("Bold", "粗笔")) { width = 0.03 }
                } label: {
                    Label(t("Size", "粗细"), systemImage: "lineweight")
                        .frame(minHeight: 44)
                }
                .accessibilityLabel(t("Brush size", "画笔粗细"))
                .accessibilityValue(width < 0.01 ? t("Fine", "细笔") : width > 0.02 ? t("Bold", "粗笔") : t("Medium", "中笔"))
                Spacer()
                Button {
                    if !drawing.isEmpty { drawing.removeLast() }
                } label: {
                    Label(t("Undo", "撤销"), systemImage: "arrow.uturn.backward")
                        .frame(minHeight: 44)
                }
                .disabled(drawing.isEmpty || sending)
            }
            .font(.subheadline.weight(.semibold))
            .tint(.white)
        }
        .padding(.horizontal, 12)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

}

private struct UniversalPartyActiveView: View {
    let state: UniversalClientStateDTO
    let round: LANPartyRoundDTO
    let lang: AppLanguage
    let onSubmit: (UniversalSubmitDTO) async -> String?

    @State private var textInput = ""
    @FocusState private var textFocused: Bool
    @State private var guess = 50.0
    @State private var sending = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 12) {
            if state.gameId == "sketchRelay" {
                HStack {
                    Text(state.packTitle).lineLimit(1)
                    Spacer()
                    progress
                }
                .font(PCFont.heading(14)).foregroundStyle(.white.opacity(0.72))
                Text(state.publicPrompt).font(PCFont.display(22)).multilineTextAlignment(.center)
                Text(state.publicSubtext).font(PCFont.body(14)).foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
            } else {
                Text("\(state.secondsLeft)s").font(PCFont.display(24)).monospacedDigit()
                    .foregroundStyle(state.secondsLeft <= 5 ? Color.red : state.secondsLeft <= 15 ? PCColor.brightYellow : .white)
                    .accessibilityIdentifier("party-timer")
                GamePromptCard(text: state.publicPrompt, fill: state.roundFill, minimumHeight: 172, textScale: 0.78) {
                    GameRoundBadge(text: state.roundTitle(lang))
                } detail: {
                    Text(state.publicSubtext).font(PCFont.heading(15))
                }
            }

            if state.playerId == nil {
                progress
            } else if state.mySubmitted {
                Label(t("Submitted · Waiting for everyone", "已提交 · 等待其他玩家"), systemImage: "checkmark.circle")
                    .modifier(PartyRoomPanel())
                if state.gameId != "sketchRelay" { progress }
            } else {
                interaction
            }

            if let error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(Color(hex: "FFAFC7"))
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var interaction: some View {
        switch round.stage {
        case .relayDraw, .relayRedraw:
            if let prompt = round.prompt, !prompt.isEmpty {
                SketchRelayDrawingStep(prompt: prompt, redraw: round.stage == .relayRedraw,
                                       lang: lang, sending: sending) {
                    submit("relay_drawing", drawing: $0)
                }
            } else {
                ProgressView(t("Receiving prompt…", "正在接收题目…"))
            }

        case .relayGuess:
            if let strokes = round.drawing, !strokes.isEmpty {
                PartyDrawingPreview(strokes: strokes, label: t("Received drawing", "收到的画"))
                    .frame(maxWidth: 320)
                textForm(label: t("What do you see?", "你看到的是什么？"), button: t("Pass the guess", "传出猜测"), action: "relay_caption")
            } else {
                ProgressView(t("Receiving drawing…", "正在接收画作…"))
            }

        case .spectrumClue:
            PartySpectrumScale(round: round, lang: lang)
                .modifier(PartyRoomPanel())
            if round.target != nil {
                textForm(label: t("Your clue", "你的线索"), button: t("Send Clue", "提交线索"), action: "spectrum_clue")
            } else {
                Text(t("Wait for the clue giver.", "等待出题人给线索。"))
                    .modifier(PartyRoomPanel())
            }

        case .spectrumGuess:
            VStack(spacing: 12) {
                if let clue = round.clue {
                    Text(clue)
                        .font(.title2.bold())
                        .foregroundStyle(PCColor.brightYellow)
                        .accessibilityIdentifier("party-spectrum-clue")
                }
                PartySpectrumScale(round: round, lang: lang)
                if state.playerId != state.spotlightPlayerId {
                    Text(t("Your guess · \(Int(guess))", "你的猜测 · \(Int(guess))"))
                        .font(.headline.monospacedDigit())
                    Slider(value: $guess, in: 0...100, step: 1)
                        .tint(PCColor.brightYellow)
                        .frame(minHeight: 44)
                        .accessibilityLabel(t("Your guess", "你的猜测"))
                        .accessibilityValue("\(Int(guess))")
                        .accessibilityIdentifier("party-spectrum-slider")
                    Button(t("Lock Guess", "锁定猜测")) { submit("spectrum_guess", number: Int(guess)) }
                        .buttonStyle(PartyRoomButtonStyle())
                        .disabled(sending)
                        .accessibilityIdentifier("party-lock-guess")
                } else {
                    progress
                }
            }
            .modifier(PartyRoomPanel())
        default:
            EmptyView()
        }
    }

    private var progress: some View {
        let guessing = round.stage == .spectrumGuess
        let total = state.players.count - (guessing ? 1 : 0)
        let submitted = state.players.filter(\.hasSubmitted).count

        return Text(t("\(submitted) of \(total) submitted", "已提交 \(submitted) / \(total)"))
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.white.opacity(0.78))
    }

    private func textForm(label: String, button: String, action: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.headline)
            TextField(label, text: $textInput)
                .font(.body)
                .focused($textFocused)
                .submitLabel(.send)
                .onSubmit { submitText(action) }
                .padding(12)
                .frame(minHeight: 46)
                .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                .onChange(of: textInput) { value in
                    if value.count > 80 { textInput = String(value.prefix(80)) }
                }
                .accessibilityIdentifier("party-text-input")
            Button(button) { submitText(action) }
                .buttonStyle(PartyRoomButtonStyle())
                .disabled(textInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending)
                .accessibilityIdentifier("party-send-text")
        }
        .modifier(PartyRoomPanel())
    }

    private func submitText(_ action: String) {
        let value = textInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        textFocused = false
        submit(action, text: value)
    }

    private func submit(_ action: String, text: String? = nil, number: Int? = nil,
                        drawing: [LANDrawStroke]? = nil) {
        guard !sending else { return }
        let dto = UniversalSubmitDTO(token: "", action: action, targetId: nil, choiceIndex: nil,
                                     numberValue: number, orderIndices: nil, textValue: text,
                                     partyTurnID: round.id, drawing: drawing)
        error = nil
        sending = true
        Task {
            error = await onSubmit(dto)
            sending = false
        }
    }

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }
}

private struct PartyRoomPanel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GamePlayPalette.darkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .foregroundStyle(.white)
    }
}

struct PartyDrawingPreview: View {
    let strokes: [LANDrawStroke]
    let label: String

    var body: some View {
        LANDrawingCanvasView(strokes: strokes, canDraw: false) { _ in }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityLabel(label)
    }
}

private struct PartySpectrumScale: View {
    let round: LANPartyRoundDTO
    let lang: AppLanguage

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(round.left ?? "")
                    .font(PCFont.heading(15))
                    .foregroundStyle(Color(hex: "9BC3FF"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(round.right ?? "")
                    .font(PCFont.heading(15))
                    .foregroundStyle(Color(hex: "FFBA94"))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            GeometryReader { geometry in
                let width = max(0, geometry.size.width - 24)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(
                            colors: [Color(hex: "3D8BFF"), Color(hex: "A884FF"), Color(hex: "FF785A")],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(height: 18)
                        .padding(.horizontal, 12)
                    if let guess = round.groupGuess {
                        marker(.white, position: guess, width: width)
                    }
                    if let target = round.target {
                        marker(PCColor.brightYellow, position: target, width: width)
                    }
                }
                .frame(height: 28)
            }
            .frame(height: 28)
            .accessibilityHidden(true)

            if let target = round.target {
                HStack(spacing: 14) {
                    Label(L10n.t("Target \(target)", "目标 \(target)", lang: lang), systemImage: "scope")
                        .foregroundStyle(PCColor.brightYellow)
                    if let guess = round.groupGuess {
                        Label(L10n.t("Team \(guess)", "团队 \(guess)", lang: lang), systemImage: "person.2")
                            .foregroundStyle(.white)
                    }
                }
                .font(PCFont.heading(14).monospacedDigit())
                .accessibilityIdentifier("party-spectrum-target")
            }
        }
    }

    private func marker(_ color: Color, position: Int, width: CGFloat) -> some View {
        Circle().fill(color)
            .frame(width: 24, height: 24)
            .overlay(Circle().strokeBorder(GamePlayPalette.canvas, lineWidth: 3))
            .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
            .offset(x: width * CGFloat(position) / 100)
    }
}

private struct UniversalPartyRevealView: View {
    let round: LANPartyRoundDTO
    let lang: AppLanguage

    var body: some View {
        if let chain = round.chain, let index = round.galleryIndex, let count = round.galleryCount {
            VStack(spacing: 14) {
                GamePromptCard(text: chain.prompt, fill: GamePlayPalette.cleanYellow, minimumHeight: 132, textScale: 0.85) {
                    GameRoundBadge(text: t("Chain \(index + 1) / \(count)", "第 \(index + 1) / \(count) 串"))
                        .accessibilityIdentifier("party-gallery-index")
                } detail: {
                    Text(t("Starting prompt", "原始题目")).font(PCFont.caption(13))
                }

                if !chain.steps.isEmpty {
                    ForEach(chain.steps) { step in
                        if step.kind == "drawing" {
                            artwork(step.drawing, author: step.author,
                                    title: step.id == 0 ? t("First drawing", "第一张画") : t("Redraw", "按猜重画"))
                        } else {
                            GamePromptCard(
                                text: step.caption ?? t("No guess", "未提交猜测"),
                                fill: GamePlayPalette.cleanSky,
                                minimumHeight: 120,
                                textScale: 0.82
                            ) {
                                GameRoundBadge(text: "\(t("Guess", "猜测")) · \(step.author)")
                            } detail: { EmptyView() }
                        }
                    }
                } else {
                    artwork(chain.firstDrawing, author: chain.firstArtist, title: t("First drawing", "第一张画"))

                    GamePromptCard(
                        text: chain.caption ?? t("No guess", "未提交猜测"),
                        fill: GamePlayPalette.cleanSky,
                        minimumHeight: 120,
                        textScale: 0.82
                    ) {
                        GameRoundBadge(text: "\(t("Guess", "猜测")) · \(chain.interpreter)")
                    } detail: { EmptyView() }

                    artwork(chain.lastDrawing, author: chain.lastArtist, title: t("Redraw", "按猜重画"))
                }
            }
        } else if round.left != nil {
            VStack(spacing: 14) {
                if let clue = round.clue {
                    GamePromptCard(text: clue, fill: GamePlayPalette.cleanLavender, minimumHeight: 118, textScale: 0.85) {
                        GameRoundBadge(text: t("Clue", "本轮线索"))
                    } detail: { EmptyView() }
                }

                VStack(spacing: 14) {
                    PartySpectrumScale(round: round, lang: lang)
                    if let score = round.teamScore {
                        Text(t("Team Score · \(score)", "团队总分 · \(score)"))
                            .font(PCFont.display(20))
                            .foregroundStyle(PCColor.brightYellow)
                    }
                    VStack(spacing: 8) {
                        ForEach(round.guesses ?? []) { guess in
                            HStack {
                                Text(guess.name).font(PCFont.heading(15.5))
                                Spacer()
                                Text("\(guess.position)")
                                    .font(PCFont.display(16))
                                    .monospacedDigit()
                                    .foregroundStyle(PCColor.brightYellow)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .modifier(PartyRoomPanel())
            }
        }
    }

    private func artwork(_ strokes: [LANDrawStroke]?, author: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(PCFont.heading(15)).foregroundStyle(.white)
                Spacer()
                Text(author).font(PCFont.caption(13)).foregroundStyle(PCColor.brightYellow)
            }
            if let strokes {
                PartyDrawingPreview(strokes: strokes, label: title)
            } else {
                Text(t("No drawing submitted", "未提交画稿"))
                    .font(PCFont.body(14))
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .modifier(PartyRoomPanel())
    }

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }
}

private struct UniversalPartySummaryView: View {
    let round: LANPartyRoundDTO
    let lang: AppLanguage

    var body: some View {
        VStack(spacing: 16) {
            GamePlayerAvatarHero(avatar: round.teamScore == nil ? .painter : .dj, size: 108)
            Text(L10n.t("Match Complete", "本局结束", lang: lang))
                .font(PCFont.display(28)).foregroundStyle(.white)
            if let score = round.teamScore {
                Text(L10n.t("Team total · \(score)", "团队总分 · \(score)", lang: lang))
                    .font(PCFont.display(24)).foregroundStyle(PCColor.brightYellow)
            }
        }
        .padding(.vertical, 36)
    }
}


private struct LANGameFilter: View {
    let gameKey: String
    let lang: AppLanguage
    let includesOneNight: Bool
    @Binding var presented: Bool
    let onPick: (String) -> Void

    private let goldStart = Color(hex: "FFD35E")
    private let bgCanvas = GamePlayPalette.canvas

    private var keys: [String] {
        (includesOneNight ? ["onenight", GameType.goldRush.rawValue] : []) + UniversalLANEngine.supportedGames.map(\.rawValue)
    }

    private func title(for key: String) -> String {
        GameType(rawValue: key)?.localizedTitle(lang) ?? L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang)
    }

    private func coverAsset(for key: String) -> String {
        GameType(rawValue: key)?.coverAssetName ?? "cover-oneNightMafia"
    }

    private func titleAsset(for key: String) -> String {
        GameType(rawValue: key)?.titleAssetName(for: lang)
            ?? (lang.usesChineseArtwork ? "title-zh-oneNightMafia" : "title-en-oneNightMafia")
    }

    var body: some View {
        Button {
            SoundHapticsManager.shared.tap()
            presented = true
        } label: {
            HStack(spacing: 12) {
                Image(decorative: coverAsset(for: gameKey))
                    .resizable()
                    .scaledToFill()
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(L10n.t("Game", "切换游戏", lang: lang))
                    .font(PCFont.heading(15.5))
                    .foregroundStyle(.white)
                Spacer(minLength: 6)
                Text(title(for: gameKey))
                    .font(PCFont.heading(14.5))
                    .foregroundStyle(goldStart)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("lan-choose-game")
        .sheet(isPresented: $presented) {
            gamePicker
                .presentationDetents([.fraction(0.82), .large])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }

    private var gamePicker: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(keys, id: \.self) { key in
                        let game = GameType(rawValue: key)
                        let picked = key == gameKey
                        Button {
                            if !picked { onPick(key) }
                            SoundHapticsManager.shared.tap()
                            presented = false
                        } label: {
                            ZStack(alignment: .bottom) {
                                Image(decorative: coverAsset(for: key))
                                    .resizable()
                                    .interpolation(.high)
                                    .scaledToFill()
                                    .frame(minWidth: 0, maxWidth: .infinity)
                                    .frame(height: 184)
                                    .clipped()

                                LinearGradient(
                                    colors: [.clear, .black.opacity(0.25), .black.opacity(0.88)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )

                                VStack(spacing: 5) {
                                    Image(titleAsset(for: key))
                                        .resizable()
                                        .interpolation(.high)
                                        .scaledToFit()
                                        .frame(maxWidth: 132, maxHeight: 40)
                                        .accessibilityHidden(true)
                                    Text(game?.localizedPlayerRange(lang, deviceMode: .multiPhoneLAN) ?? L10n.t("3–10 players", "3–10 人", lang: lang))
                                        .font(PCFont.caption(11.5))
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                                .padding(.horizontal, 10)
                                .padding(.bottom, 12)
                            }
                            .frame(height: 184)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(alignment: .topTrailing) {
                                if picked {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 24, weight: .bold))
                                        .foregroundStyle(goldStart)
                                        .background(Color.black.opacity(0.65), in: Circle())
                                        .padding(10)
                                }
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(picked ? goldStart : .white.opacity(0.10), lineWidth: picked ? 3 : 1)
                            }
                        }
                        .buttonStyle(PCPressButtonStyle())
                        .accessibilityLabel(title(for: key))
                        .accessibilityAddTraits(picked ? .isSelected : [])
                    }
                }
                .padding(16)
            }
            .background(bgCanvas.ignoresSafeArea())
            .navigationTitle(L10n.t("Choose Game", "选择联机游戏", lang: lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Close", "关闭", lang: lang)) { presented = false }
                        .tint(goldStart)
                }
            }
        }
    }
}

private struct LANLastGuess: View {
    let st: UniversalClientStateDTO
    let lang: AppLanguage
    let send: (UniversalSubmitDTO) -> Void
    @State private var answer = ""

    private func submit(_ action: String) {
        send(.init(token: "", action: action, targetId: nil, choiceIndex: nil, numberValue: nil,
                   orderIndices: nil, textValue: answer, partyTurnID: st.standardTurnID))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                GamePromptCard(text: st.publicPrompt, fill: st.roundFill, minimumHeight: 200, textScale: 0.84) {
                    GameRoundBadge(text: st.roundTitle(lang))
                } detail: {
                    Text(st.publicSubtext).font(PCFont.heading(15))
                }
                if st.playerId == st.spotlightPlayerId {
                    TextField(L10n.t("Secret word", "输入秘密词", lang: lang), text: $answer)
                        .textFieldStyle(.roundedBorder).autocorrectionDisabled().multilineTextAlignment(.center)
                    Button(L10n.t("Lock in guess", "确认猜词", lang: lang)) { submit("final_guess") }
                        .buttonStyle(PartyRoomButtonStyle())
                        .disabled(PromptTranslator.answerKey(answer).isEmpty || answer.count > 100)
                    Button(L10n.t("Skip guess", "放弃猜词", lang: lang)) { submit("pass_guess") }
                        .buttonStyle(PartyRoomButtonStyle(secondary: true))
                }
            }.padding(16)
        }
    }
}
