import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @State private var selectedFilter: GameFilter = .all
    @State private var featuredSlot: Int = 1
    @State private var scrollSlot: Int? = 1
    @State private var isFeaturedRotationPaused = false
    @State private var isFeaturedInView = true

    let nearbyRooms: [DiscoveredLANRoom]
    let isForeground: Bool
    let onSelectGame: (GameType, Bool) -> Void
    let onOpenLANHub: () -> Void
    let onFindRooms: () -> Void
    let onSelectOneNight: () -> Void
    let onQuickJoinRoom: (DiscoveredLANRoom) -> Void
    let onOpenPaywall: () -> Void
    let onOpenSettings: () -> Void
    let onOpenPlayers: () -> Void

    private var lang: AppLanguage { store.settings.language }
    private var usesSingleColumn: Bool { typeSize >= .xxLarge }
    private var isDark: Bool { colorScheme == .dark }
    private let headerControlSize: CGFloat = 44
    private let headerTopInset: CGFloat = 6
    private static let featuredItems: [HomeCatalogItem] = [
        .oneNightMafia,
        .game(.goldRush),
        .game(.crocBite),
        .game(.imposter),
        .game(.truthOrDare)
    ]

    private var activeFeaturedIndex: Int {
        let count = Self.featuredItems.count
        guard count > 0 else { return 0 }
        return ((featuredSlot - 1) % count + count) % count
    }

    private func featuredItem(forSlot slot: Int) -> HomeCatalogItem {
        let count = Self.featuredItems.count
        let idx = ((slot - 1) % count + count) % count
        return Self.featuredItems[idx]
    }
    private static let scrollCoordinateSpace = "home-scroll"

    private enum HomeCatalogItem: Hashable, Identifiable {
        case oneNightMafia
        case game(GameType)

        var id: String {
            switch self {
            case .oneNightMafia: return "oneNightMafia"
            case .game(let game): return game.rawValue
            }
        }

        var coverAssetName: String {
            switch self {
            case .oneNightMafia: return "cover-oneNightMafia"
            case .game(let game): return game.coverAssetName
            }
        }

        func titleAssetName(for lang: AppLanguage) -> String {
            switch self {
            case .oneNightMafia:
                return lang.usesChineseArtwork ? "title-zh-oneNightMafia" : "title-en-oneNightMafia"
            case .game(let game):
                return game.titleAssetName(for: lang)
            }
        }

        func localizedTitle(_ lang: AppLanguage) -> String {
            switch self {
            case .oneNightMafia:
                return L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang)
            case .game(let game):
                return game.localizedTitle(lang)
            }
        }

        var rimColor: Color {
            switch self {
            case .oneNightMafia: return Color(hex: "FF4D6D")
            case .game(let game): return HomePalette.rimColor(for: game)
            }
        }

        func titleHeightFactor(_ lang: AppLanguage) -> CGFloat {
            if lang.usesChineseArtwork {
                switch self {
                case .game(.clueLimit), .game(.roomSync), .game(.flashMemory),
                     .game(.factDash), .game(.orderUp), .game(.closestCall):
                    return 0.40
                case .game(.truthOrDare), .game(.neverHaveIEver), .game(.mostLikelyTo):
                    return 0.35
                default:
                    return 0.265
                }
            }
            switch self {
            case .oneNightMafia: return 0.33
            case .game(let game): return (game != .imposter && game != .soundOff && game != .charades) ? 0.33 : 0.265
            }
        }
    }

    private enum GameFilter: String, CaseIterable, Identifiable {
        case all, multiplayer, guessing, conversation, timed, creative

        var id: Self { self }

        func title(_ lang: AppLanguage) -> String {
            switch self {
            case .all: return L10n.t("All", "全部", lang: lang)
            case .multiplayer: return L10n.t("Multiplayer", "联机", lang: lang)
            case .guessing: return L10n.t("Guess & Bluff", "猜词推理", lang: lang)
            case .conversation: return L10n.t("Talk & Vote", "破冰话题", lang: lang)
            case .timed: return L10n.t("Timed", "限时挑战", lang: lang)
            case .creative: return L10n.t("Create & Perform", "创意表演", lang: lang)
            }
        }

        func includes(_ item: HomeCatalogItem) -> Bool {
            switch item {
            case .oneNightMafia:
                return self == .all || self == .multiplayer || self == .guessing
            case .game(let game):
                switch self {
                case .all:
                    return true
                case .multiplayer:
                    return game.supportsLAN
                case .guessing:
                    return [.imposter, .clueLimit, .orderUp, .closestCall].contains(game)
                case .conversation:
                    return [.mostLikelyTo, .neverHaveIEver, .truthOrDare, .wouldYouRather, .roomSync].contains(game)
                case .timed:
                    return [.goldRush, .fiveSecondChallenge, .hotPotato, .crocBite, .balloonPop, .crownDrop, .flashMemory, .factDash].contains(game)
                case .creative:
                    return [.charades, .sketchRelay, .soundOff, .drawAndGuess].contains(game)
                }
            }
        }
    }

    /// Source order for category filters and the multiplayer tail.
    private static let catalogItems: [HomeCatalogItem] = [
        .oneNightMafia,
        .game(.goldRush),
        .game(.crocBite),
        .game(.balloonPop),
        .game(.crownDrop),
        .game(.truthOrDare),
        .game(.drawAndGuess),
        .game(.soundOff),
        .game(.fiveSecondChallenge),
        .game(.mostLikelyTo),
        .game(.charades),
        .game(.neverHaveIEver),
        .game(.wouldYouRather),
        .game(.hotPotato),
        .game(.imposter),
        .game(.sketchRelay),
        .game(.clueLimit),
        .game(.roomSync),
        .game(.flashMemory),
        .game(.factDash),
        .game(.orderUp),
        .game(.closestCall)
    ]

    /// Stable rows for All. Separate each play style by at least three slots
    /// so it never repeats beside or below itself, even in single-column mode.
    private static let allItems: [HomeCatalogItem] = {
        let rows: [HomeCatalogItem] = [
            .game(.goldRush), .game(.imposter),
            .game(.drawAndGuess), .game(.crocBite),
            .game(.truthOrDare), .oneNightMafia,
            .game(.fiveSecondChallenge), .game(.charades),
            .game(.mostLikelyTo), .game(.balloonPop),
            .game(.closestCall), .game(.roomSync),
            .game(.crownDrop), .game(.sketchRelay),
            .game(.clueLimit), .game(.flashMemory),
            .game(.neverHaveIEver), .game(.soundOff),
            .game(.hotPotato), .game(.orderUp),
            .game(.wouldYouRather), .game(.factDash)
        ]
        return rows + catalogItems.filter { !rows.contains($0) }
    }()

    /// Multiplayer tab ordering: LAN-native & best multi-phone hits first
    private static let multiplayerItems: [HomeCatalogItem] = {
        let priority: [HomeCatalogItem] = [
            .oneNightMafia,
            .game(.goldRush),
            .game(.sketchRelay),
            .game(.roomSync),
            .game(.imposter),
            .game(.drawAndGuess)
        ]
        let rest = catalogItems.filter { item in
            guard !priority.contains(item) else { return false }
            if case .game(let g) = item { return g.supportsLAN }
            return false
        }
        return priority + rest
    }()

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: usesSingleColumn ? 1 : 2)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            GameSetupPalette.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    featuredCarousel

                    oneNightLANBanner
                        .padding(.horizontal, 16)
                    allGamesSection
                }
                .frame(maxWidth: 660)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 92)
            }
            .coordinateSpace(name: Self.scrollCoordinateSpace)

            floatingBottomControls
                .padding(.trailing, 18)
                .padding(.bottom, 14)
        }
        .overlay(alignment: .top) {
            HStack(spacing: 8) {
                proTopButton
                settingsButton
            }
            .padding(.horizontal, 16)
            .padding(.top, headerTopInset)
            .frame(maxWidth: 660, alignment: .trailing)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Top Brand Header

    private var brandHeader: some View {
        HStack(spacing: 6) {
            SparkleBurst(color: HomePalette.sparkle, size: 17)
                .rotationEffect(.degrees(-24))
                .accessibilityHidden(true)

            HStack(spacing: 0) {
                Text("Table")
                    .foregroundStyle(Color.white)
                Text("Pop")
                    .foregroundStyle(HomePalette.sparkle)
            }
            .font(PCFont.display(30))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .rotationEffect(.degrees(-1.5))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("TablePop")
        .padding(.leading, 16)
        .padding(.trailing, headerControlSize + 114)
        .frame(maxWidth: .infinity, minHeight: headerControlSize, alignment: .leading)
        .padding(.top, headerTopInset)
    }

    private var proTopButton: some View {
        Button(action: onOpenPaywall) {
            HStack(spacing: 5) {
                Image(systemName: store.isProUnlocked ? "checkmark.seal.fill" : "crown.fill")
                    .font(.system(size: 13.5, weight: .bold))
                Text(store.isProUnlocked ? "PRO" : L10n.t("Pro", "会员", lang: lang))
                    .font(PCFont.display(13.5))
            }
            .foregroundStyle(store.isProUnlocked ? Color(hex: "0D2B22") : HomePalette.proInk)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background(
                LinearGradient(
                    colors: store.isProUnlocked
                        ? [Color(hex: "38E0A8"), Color(hex: "23C68E")]
                        : HomePalette.proGold,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Capsule()
            )
            .overlay {
                Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
            }
            .shadow(color: (store.isProUnlocked ? Color(hex: "38E0A8") : Color(hex: "FFA928")).opacity(0.35), radius: 8, y: 3)
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(L10n.t("TablePop Pro", "TablePop 会员", lang: lang))
        .accessibilityIdentifier("home-pro")
    }

    private var settingsButton: some View {
        Button(action: onOpenSettings) {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(isDark ? .white.opacity(0.92) : HomePalette.text)
                .frame(width: headerControlSize, height: headerControlSize)
                .background(
                    (isDark ? Color.black.opacity(0.32) : HomePalette.control.opacity(0.85)),
                    in: Circle()
                )
                .background(.thinMaterial, in: Circle())
                .overlay {
                    Circle().strokeBorder(
                        isDark ? Color.white.opacity(0.16) : HomePalette.controlStroke,
                        lineWidth: 1
                    )
                }
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(L10n.t("Settings", "设置", lang: lang))
        .accessibilityIdentifier("home-settings")
    }

    // MARK: - Featured Games

    private var canRotateFeatures: Bool { !reduceMotion && !voiceOverEnabled }

    private var shouldRotateFeatures: Bool {
        canRotateFeatures && !isFeaturedRotationPaused && isFeaturedInView && isForeground && scenePhase == .active
    }

    private var featuredCarousel: some View {
        let isPad = horizontalSizeClass == .regular
        let baseHeight: CGFloat = isPad ? 720 : 530
        let pageHeight: CGFloat = baseHeight + (typeSize.isAccessibilitySize ? 110 : 0)
        let hasCard = !isDark || isPad
        let shape = RoundedRectangle(cornerRadius: hasCard ? 28 : 0, style: .continuous)

        let slotCount = Self.featuredItems.count

        return VStack(spacing: 0) {
            GeometryReader { proxy in
                let slideWidth = max(1, proxy.size.width)
                featuredPager(slotCount: slotCount, width: slideWidth, height: pageHeight)
            }
            .frame(height: pageHeight)
            .overlay(alignment: .top) {
                brandHeader
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .bottom) {
                featuredPagination
                    .padding(.bottom, 6)
            }
        }
        .background(HomePalette.heroCanvas)
        .clipShape(shape)
        .overlay {
            if !isDark {
                shape.strokeBorder(.white.opacity(0.12), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, !isDark ? 14 : 0)
        .background {
            GeometryReader { geometry in
                Color.clear.preference(
                    key: FeaturedVisibilityKey.self,
                    value: geometry.frame(in: .named(Self.scrollCoordinateSpace)).minY > -120
                )
            }
        }
        .onPreferenceChange(FeaturedVisibilityKey.self) { isFeaturedInView = $0 }
        .task(id: featuredSlot) {
            guard featuredSlot == 0 || featuredSlot == slotCount + 1 else { return }
            try? await Task.sleep(nanoseconds: 340_000_000)
            guard !Task.isCancelled else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                featuredSlot = (featuredSlot == 0) ? slotCount : 1
            }
        }
        .task(id: shouldRotateFeatures) {
            guard shouldRotateFeatures else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 7_000_000_000)
                guard !Task.isCancelled else { return }
                advanceFeaturedItem()
            }
        }
    }

    @ViewBuilder
    private func featuredPager(slotCount: Int, width: CGFloat, height: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(0...(slotCount + 1), id: \.self) { slot in
                            featuredPage(featuredItem(forSlot: slot), width: width, height: height)
                                .id(slot)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $scrollSlot, anchor: .leading)
                .onAppear {
                    scrollSlot = featuredSlot
                    scrollProxy.scrollTo(featuredSlot, anchor: .leading)
                }
                .onChange(of: scrollSlot) { newSlot in
                    if let newSlot, newSlot != featuredSlot {
                        featuredSlot = newSlot
                    }
                }
                .onChange(of: featuredSlot) { newSlot in
                    if scrollSlot != newSlot {
                        scrollSlot = newSlot
                    }
                }
                .frame(width: width, height: height)
            }
        } else {
            TabView(selection: Binding(get: { featuredSlot }, set: selectFeaturedSlot)) {
                ForEach(0...(slotCount + 1), id: \.self) { slot in
                    featuredPage(featuredItem(forSlot: slot), width: width, height: height)
                        .tag(slot)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: width, height: height)
        }
    }

    private func featuredPage(_ item: HomeCatalogItem, width: CGFloat, height: CGFloat) -> some View {
        let heroAsset: String
        switch item {
        case .game(.imposter): heroAsset = "home-hero-imposter"
        default:               heroAsset = item.coverAssetName
        }
        let artHeight = height * (horizontalSizeClass == .regular ? 0.94 : 0.90)

        return ZStack(alignment: .top) {
            Image(decorative: heroAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: width, height: artHeight, alignment: .top)
                .clipped()
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: HomePalette.heroCanvas.opacity(0.52), location: 0),
                            .init(color: .clear, location: 0.20),
                            .init(color: .clear, location: 0.58),
                            .init(color: HomePalette.heroCanvas.opacity(0.55), location: 0.80),
                            .init(color: HomePalette.heroCanvas, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }

            VStack(spacing: 10) {
                Spacer(minLength: 0)

                Image(item.titleAssetName(for: lang))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: 292, maxHeight: 86)
                    .shadow(color: .black.opacity(0.54), radius: 12, y: 5)
                    .accessibilityLabel(item.localizedTitle(lang))
                    .accessibilityAddTraits(.isHeader)

                Text(featuredSubtitle(for: item))
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.90))
                    .frame(maxWidth: 340)
                    .fixedSize(horizontal: false, vertical: true)

                featuredPlayButton(for: item)
                    .padding(.top, 6)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 40)
            .frame(width: width, height: height)
        }
        .frame(width: width, height: height)
        .background(HomePalette.heroCanvas)
        .clipped()
    }

    private func featuredSubtitle(for item: HomeCatalogItem) -> String {
        switch item {
        case .oneNightMafia:
            return L10n.t("Swap roles in one secret night, then catch the Little Devil.", "一夜潜伏秘密换牌，天亮抓出隐藏的小恶魔。", lang: lang)
        case .game(.goldRush):
            return L10n.t("Drop the claw, haul huge gold, solo or with friends.", "瞄准下钩挖大金，单人双人联机都能玩。", lang: lang)
        case .game(.crocBite):
            return L10n.t("Press a tooth and hope the jaws don't snap shut.", "轮流按鳄鱼牙齿，猜猜哪颗会一口咬下。", lang: lang)
        case .game(.truthOrDare):
            return L10n.t("Spill a secret or take a bold dare on the spot.", "老实回答还是现场挑战，聚会气氛直接拉满。", lang: lang)
        default:
            return L10n.t("Give a clue and find the friend who's bluffing.", "轮流给线索，找出混在朋友里的卧底。", lang: lang)
        }
    }

    private func featuredPlayButton(for item: HomeCatalogItem) -> some View {
        let isMultiplayerPrimary: Bool
        switch item {
        case .oneNightMafia: isMultiplayerPrimary = true
        default:             isMultiplayerPrimary = false
        }
        let title = isMultiplayerPrimary
            ? L10n.t("Play Together", "联机开玩", lang: lang)
            : L10n.t("Play", "开始游戏", lang: lang)

        return Button {
            switch item {
            case .oneNightMafia:
                onSelectOneNight()
            case .game(let game):
                onSelectGame(game, false)
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "play.fill")
                    .font(.system(size: 16, weight: .black))
                Text(title)
                    .font(PCFont.display(20))
            }
            .foregroundStyle(HomePalette.playIcon)
            .frame(maxWidth: 246, minHeight: 54)
            .background(HomePalette.playGradient, in: Capsule())
            .overlay {
                Capsule().strokeBorder(.white.opacity(0.32), lineWidth: 1)
            }
            .shadow(color: HomePalette.play.opacity(0.32), radius: 13, y: 5)
        }
        .buttonStyle(HomeCardPressStyle())
        .accessibilityLabel("\(title) · \(item.localizedTitle(lang))")
        .accessibilityIdentifier(item == .game(.imposter) ? "home-featured-game" : "home-featured-\(item.id)")
    }

    private var featuredPagination: some View {
        HStack(spacing: 0) {
            ForEach(Array(Self.featuredItems.enumerated()), id: \.element.id) { index, item in
                let isSelected = activeFeaturedIndex == index
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                        selectFeaturedSlot(index + 1)
                    }
                } label: {
                    Capsule()
                        .fill(isSelected ? Color.white : .white.opacity(0.36))
                        .frame(width: isSelected ? 20 : 6, height: 6)
                        .animation(.easeInOut(duration: 0.2), value: isSelected)
                        .frame(width: isSelected ? 28 : 14, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.localizedTitle(lang))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("home-featured-page-\(item.id)")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func selectFeaturedSlot(_ slot: Int) {
        isFeaturedRotationPaused = true
        featuredSlot = slot
    }

    private func advanceFeaturedItem() {
        let count = Self.featuredItems.count
        guard count > 0 else { return }
        if featuredSlot >= count + 1 {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { featuredSlot = 1 }
        }
        withAnimation(.easeInOut(duration: 0.28)) {
            featuredSlot += 1
        }
    }

    private struct FeaturedVisibilityKey: PreferenceKey {
        static let defaultValue = false

        static func reduce(value: inout Bool, nextValue: () -> Bool) {
            value = value || nextValue()
        }
    }

    // MARK: - Smart Party LAN Hub Banner (Auto-lights up when nearby room found + All supported rooms)

    private var oneNightLANBanner: some View {
        VStack(spacing: 10) {
            // LIVE Nearby Room Auto-Detection Card (1 room = 1-tap instant join; 2+ rooms = explicit room selector with #code!)
            if nearbyRooms.count == 1, let liveRoom = nearbyRooms.first {
                Button {
                    onQuickJoinRoom(liveRoom)
                } label: {
                    HStack(spacing: 12) {
                        Image(decorative: nearbyRoomCoverAsset(liveRoom.gameKey))
                            .resizable()
                            .scaledToFill()
                            .frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(Color(hex: "38E0A8").opacity(0.65), lineWidth: 1.2)
                            }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: "38E0A8"))
                                    .frame(width: 7, height: 7)
                                Text(L10n.t("Nearby Room", "发现附近房间", lang: lang))
                                    .font(PCFont.title(11))
                                    .foregroundStyle(Color(hex: "6BF2C4"))
                                Text("#\(liveRoom.roomCode)")
                                    .font(.system(size: 11, weight: .black, design: .monospaced))
                                    .foregroundStyle(Color(hex: "FFD35E"))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Color(hex: "FFD35E").opacity(0.18), in: Capsule())
                            }
                            Text(L10n.t("\(liveRoom.hostName)'s Room · \(nearbyGameName(liveRoom.gameKey)) (\(liveRoom.playerCount)/\(liveRoom.maxPlayers))", "\(liveRoom.hostName) 的房间 · \(nearbyGameName(liveRoom.gameKey))（\(liveRoom.playerCount)/\(liveRoom.maxPlayers)人）", lang: lang))
                                .font(PCFont.display(14.5))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Text(liveRoom.canResume ? L10n.t("Rejoin", "重连", lang: lang) : liveRoom.isJoinable ? L10n.t("Join", "加入", lang: lang) : L10n.t("Playing", "进行中", lang: lang))
                            .font(PCFont.display(13))
                            .foregroundStyle(liveRoom.isJoinable ? Color(hex: "0D2B22") : Color.white.opacity(0.75))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(liveRoom.isJoinable ? Color(hex: "38E0A8") : Color.white.opacity(0.14), in: Capsule())
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "143235"), Color(hex: "152032")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color(hex: "38E0A8").opacity(0.65), lineWidth: 1.5)
                    }
                    .shadow(color: Color(hex: "38E0A8").opacity(0.22), radius: 12, y: 4)
                }
                .buttonStyle(HomeCardPressStyle())
                .disabled(!liveRoom.isJoinable)
            } else if nearbyRooms.count >= 2 {
                // Multi-Room Disambiguation Card: shows ALL nearby rooms with Host + #RoomCode + Game + Join button!
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: "38E0A8"))
                            .frame(width: 8, height: 8)
                        Text(L10n.t("\(nearbyRooms.count) Nearby Rooms", "附近有 \(nearbyRooms.count) 个房间", lang: lang))
                            .font(PCFont.heading(13.5))
                            .foregroundStyle(Color(hex: "6BF2C4"))
                            .lineLimit(1)
                        Spacer()
                    }

                    ForEach(nearbyRooms.prefix(3)) { room in
                        HStack(spacing: 10) {
                            Image(decorative: nearbyRoomCoverAsset(room.gameKey))
                                .resizable()
                                .scaledToFill()
                                .frame(width: 42, height: 42)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(L10n.t("\(room.hostName)'s Room", "\(room.hostName) 的房间", lang: lang))
                                        .font(PCFont.heading(14.5))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("#\(room.roomCode)")
                                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                                        .foregroundStyle(HomePalette.proInk)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Color(hex: "FFD35E"), in: Capsule())
                                }
                                Text("\(nearbyGameName(room.gameKey)) · \(room.playerCount)/\(room.maxPlayers) · " + (room.canResume ? L10n.t("Seat saved", "已保留座位", lang: lang) : room.isJoinable ? L10n.t("Waiting", "等待入座", lang: lang) : L10n.t("Playing", "进行中", lang: lang)))
                                    .font(PCFont.caption(12))
                                    .foregroundStyle(room.isJoinable ? Color(hex: "6BF2C4").opacity(0.92) : Color.white.opacity(0.55))
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            Button {
                                onQuickJoinRoom(room)
                            } label: {
                                Text(room.canResume ? L10n.t("Rejoin", "重连", lang: lang) : room.isJoinable ? L10n.t("Join", "加入", lang: lang) : L10n.t("Playing", "进行中", lang: lang))
                                    .font(PCFont.display(13))
                                    .foregroundStyle(room.isJoinable ? Color(hex: "0D2B22") : Color.white.opacity(0.70))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(room.isJoinable ? Color(hex: "38E0A8") : Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(HomeCardPressStyle())
                            .disabled(!room.isJoinable)
                        }
                        .padding(10)
                        .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(room.isJoinable ? Color(hex: "38E0A8").opacity(0.32) : Color.white.opacity(0.08), lineWidth: 1)
                        }
                    }

                    if nearbyRooms.count > 3 {
                        Button(action: onFindRooms) {
                            HStack(spacing: 5) {
                                Text(L10n.t("View All \(nearbyRooms.count) Rooms", "查看全部 \(nearbyRooms.count) 个房间", lang: lang))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .font(PCFont.title(12.5))
                            .foregroundStyle(Color(hex: "FFD35E"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(13)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "143235"), Color(hex: "152032")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color(hex: "38E0A8").opacity(0.65), lineWidth: 1.5)
                }
                .shadow(color: Color(hex: "38E0A8").opacity(0.22), radius: 12, y: 4)
            }

            // Clean Unified Multi-Phone Party Hub Card (1-tap open LAN Hub — no mixed game buttons!)
            Button(action: onOpenLANHub) {
                HStack(spacing: 12) {
                    HStack(spacing: -14) {
                        Image(decorative: "role-demon")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(Circle())
                            .overlay { Circle().strokeBorder(Color(hex: "FF4D6D"), lineWidth: 2) }
                        Image(decorative: "role-cleric")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(Circle())
                            .overlay { Circle().strokeBorder(Color(hex: "A68BFF"), lineWidth: 2) }
                        Image(decorative: "role-king")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(Circle())
                            .overlay { Circle().strokeBorder(Color(hex: "FFD35E"), lineWidth: 2) }
                    }

                    Text(L10n.t("Multiplayer", "联机大厅", lang: lang))
                        .font(PCFont.display(17))
                        .foregroundStyle(.white)

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(HomePalette.play)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "2B183B"), Color(hex: "191D2E")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color(hex: "FF4D6D").opacity(0.70), Color(hex: "FFD35E").opacity(0.50)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.3
                        )
                }
                .shadow(color: Color(hex: "FF4D6D").opacity(0.18), radius: 10, y: 4)
            }
            .buttonStyle(HomeCardPressStyle())
        }
        .accessibilityIdentifier("home-onenight-lan")
    }

    private func nearbyGameName(_ key: String) -> String {
        if key == "onenight" { return L10n.t("One-Night Mafia", "一夜恶魔局", lang: lang) }
        if let gt = GameType(rawValue: key) { return gt.localizedTitle(lang) }
        return key
    }

    private func nearbyRoomCoverAsset(_ key: String) -> String {
        if key == "onenight" { return "cover-oneNightMafia" }
        if let gt = GameType(rawValue: key) { return gt.coverAssetName }
        return "cover-imposter"
    }

    // MARK: - All Games Section

    private var allGamesSection: some View {
        let items: [HomeCatalogItem]
        switch selectedFilter {
        case .all: items = Self.allItems
        case .multiplayer: items = Self.multiplayerItems
        default: items = Self.catalogItems.filter { selectedFilter.includes($0) }
        }

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("All Games", "全部游戏", lang: lang))
                    .font(PCFont.display(23))
                    .foregroundStyle(HomePalette.text)
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                Text(L10n.t("\(items.count) games", "\(items.count) 款游戏", lang: lang))
                    .font(PCFont.body(14))
                    .foregroundStyle(HomePalette.secondaryText)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(GameFilter.allCases, content: filterButton)
                }
                .padding(.vertical, 2)
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(items, content: catalogCoverCard)
            }
        }
        .padding(.horizontal, 16)
    }

    private func filterButton(_ filter: GameFilter) -> some View {
        let isSelected = filter == selectedFilter
        let activeFill = isDark ? Color.white : Color(hex: "111114")
        let activeText = isDark ? Color(hex: "111114") : Color.white
        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                selectedFilter = filter
            }
        } label: {
            Text(filter.title(lang))
                .font(PCFont.title(13.5))
                .foregroundStyle(isSelected ? activeText : HomePalette.text)
                .padding(.horizontal, 14)
                .frame(minHeight: 38)
                .background(
                    isSelected ? activeFill : HomePalette.control,
                    in: Capsule()
                )
                .overlay {
                    Capsule().strokeBorder(
                        HomePalette.controlStroke.opacity(isSelected ? 0 : 1),
                        lineWidth: 1
                    )
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("game-filter-\(filter.rawValue)")
    }

    /// Composite game cover card: tall 1:1.24 close-up 3D poster illustration + bold overlapping localized stylized title PNG
    private func catalogCoverCard(_ item: HomeCatalogItem) -> some View {
        let rim = item.rimColor
        let cornerRadius: CGFloat = 24
        let heightFactor = item.titleHeightFactor(lang)

        return Button {
            switch item {
            case .oneNightMafia:
                onSelectOneNight()
            case .game(let game):
                onSelectGame(game, selectedFilter == .multiplayer)
            }
        } label: {
            Color.clear
                .aspectRatio(1.0 / 1.24, contentMode: .fit)
                .overlay {
                    ZStack(alignment: .bottom) {
                        // Layer 1: Pure text-free tall 3D close-up poster art (1:1.24)
                        Image(decorative: item.coverAssetName)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        // Layer 2: Soft bottom vignette anchoring the bold overlapping title cleanly
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.60),
                                .init(color: Color(hex: "090A16").opacity(0.32), location: 0.82),
                                .init(color: Color(hex: "090A16").opacity(0.58), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        // Layer 3: Separate localized stylized 3D title PNG sized boldly like Splash posters
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Image(decorative: item.titleAssetName(for: lang))
                                    .resizable()
                                    .interpolation(.high)
                                    .scaledToFit()
                                    .frame(
                                        maxWidth: geo.size.width * 0.90,
                                        maxHeight: geo.size.height * heightFactor
                                    )
                                    .shadow(color: .black.opacity(0.45), radius: 8, y: 3)
                                    .padding(.bottom, geo.size.height * 0.042)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                rim.opacity(0.62),
                                rim.opacity(0.24),
                                rim.opacity(0.48)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.4
                    )
            }
            .shadow(color: rim.opacity(isDark ? 0.16 : 0.12), radius: 10, y: 5)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(HomeCardPressStyle())
        .accessibilityLabel(item.localizedTitle(lang))
        .accessibilityIdentifier("home-game-\(item.id)")
    }

    // MARK: - Floating Liquid Glass Controls (Share + Players)

    private static let appStoreShareURL = URL(string: "https://apps.apple.com/app/id6846277806")!

    private var floatingBottomControls: some View {
        HStack(spacing: 12) {
            shareButton
            playersButton
        }
    }

    private var shareButton: some View {
        ShareLink(
            item: Self.appStoreShareURL,
            subject: Text("TablePop: Party Games"),
            message: Text(L10n.t(
                "Join me on TablePop — 22 party games for game night!",
                "一起来玩 TablePop 吧！22 款聚会小游戏，单机联机都能玩！",
                lang: lang
            ))
        ) {
            Image(systemName: "arrowshape.turn.up.right.fill")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(Color(hex: "369BFF"))
                .frame(width: 56, height: 56)
                .homeGlassCircle(isDark: isDark)
                .contentShape(Circle())
        }
        .buttonStyle(HomeCardPressStyle())
        .accessibilityLabel(L10n.t("Share TablePop", "分享 TablePop", lang: lang))
        .accessibilityIdentifier("home-share")
    }

    private var playersButton: some View {
        Button(action: onOpenPlayers) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(isDark ? .white : HomePalette.playersText)
                .frame(width: 56, height: 56)
                .homeGlassCircle(isDark: isDark)
                .contentShape(Circle())
        }
        .buttonStyle(HomeCardPressStyle())
        .accessibilityLabel(L10n.t("Players", "玩家", lang: lang))
        .accessibilityValue("\(store.players.count)")
        .accessibilityIdentifier("home-players")
    }
}

private extension View {
    @ViewBuilder
    func homeGlassCircle(isDark: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(.regular.interactive(), in: .circle)
                .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.14), radius: 12, y: 5)
        } else {
            self
                .background(.ultraThinMaterial, in: Circle())
                .background(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.18 : 0.55),
                            Color.white.opacity(isDark ? 0.04 : 0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Circle()
                )
                .overlay {
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.45 : 0.85),
                                Color.white.opacity(isDark ? 0.12 : 0.30),
                                Color.white.opacity(isDark ? 0.28 : 0.60)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.1
                    )
                }
                .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.16), radius: 12, y: 5)
        }
    }
}

private struct HomeCardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}
