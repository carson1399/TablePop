import SwiftUI

extension View {
    func gameActionFooter<Footer: View>(@ViewBuilder content: () -> Footer) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            content()
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 12)
        }
    }
}

// MARK: - In-round cards and controls

struct GameRoundLayout<Content: View, Actions: View>: View {
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let content: (CGFloat) -> Content
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        if verticalSize == .compact && typeSize.isAccessibilitySize {
            ScrollView {
                VStack(spacing: 12) {
                    content(0)
                    actions()
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
            }
        } else {
            VStack(spacing: 10) {
                GeometryReader { cardArea in
                    ScrollView {
                        content(cardArea.size.height)
                            .frame(maxWidth: 640)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 12)
                    }
                }

                actions()
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
            }
            .padding(.bottom, verticalSize == .compact ? 5 : 9)
        }
    }
}

struct GamePromptCard<Context: View, Detail: View>: View {
    @Environment(\.verticalSizeClass) private var verticalSize
    @ScaledMetric(relativeTo: .largeTitle) private var scaledText = 34.0
    let text: String
    let fill: Color
    let minimumHeight: CGFloat
    var textScale: CGFloat = 1
    @ViewBuilder let context: () -> Context
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        VStack(spacing: verticalSize == .compact ? 10 : 18) {
            context()
            if !text.isEmpty {
                Text(text)
                    .font(PCFont.display(scaledText * textScale))
                    .foregroundStyle(GamePlayPalette.cardInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("game-prompt")
            }
            detail()
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(GamePlayPalette.cardInk)
        .padding(.horizontal, 22)
        .padding(.vertical, verticalSize == .compact ? 14 : 26)
        .frame(maxWidth: .infinity, minHeight: minimumHeight)
        .background(fill, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .animation(.easeInOut(duration: 0.24), value: fill)
    }
}

struct GamePlayerAvatarHero: View {
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.dynamicTypeSize) private var typeSize
    let avatar: PlayerAvatar
    var size: CGFloat = 116

    var body: some View {
        if verticalSize != .compact && !typeSize.isAccessibilitySize {
            Image(decorative: avatar.assetName)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.92), lineWidth: 3)
                }
                .shadow(color: Color.black.opacity(0.18), radius: 14, y: 6)
                .accessibilityHidden(true)
        }
    }
}

struct GamePlayerPill: View {
    let player: Player
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(decorative: player.avatar.assetName)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.5))

            Text(detail.map { "\(player.name) · \($0)" } ?? player.name)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.leading, 5)
        .padding(.trailing, 14)
        .padding(.vertical, 5)
        .background(GamePlayPalette.cardInk, in: Capsule())
    }
}

struct GameTurnPlayerPill: View {
    let player: Player
    let lang: AppLanguage

    var body: some View {
        HStack(spacing: 10) {
            Image(decorative: player.avatar.assetName)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: 46, height: 46)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))

            Text(L10n.t("\(player.name)’s turn", "轮到 \(player.name)", lang: lang))
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(GamePlayPalette.cardInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.leading, 6)
        .padding(.trailing, 18)
        .padding(.vertical, 6)
        .background(player.avatar.cardColor, in: Capsule())
    }
}

struct GameRoundMascot<Artwork: View>: View {
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.dynamicTypeSize) private var typeSize
    var height: CGFloat = 128
    @ViewBuilder let artwork: () -> Artwork

    var body: some View {
        if verticalSize != .compact && !typeSize.isAccessibilitySize {
            artwork()
                .frame(width: height * 1.3, height: height)
                .accessibilityHidden(true)
        }
    }
}

struct GameRoundBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(GamePlayPalette.cardInk, in: Capsule())
    }
}

struct GameRoundButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.verticalSizeClass) private var verticalSize
    var fill: Color = .white
    var foreground: Color = GamePlayPalette.cardInk

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: verticalSize == .compact ? 44 : 56)
            .background(fill, in: Capsule())
            .overlay {
                if foreground == .white {
                    Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.42)
            .contentShape(Capsule())
    }
}

// MARK: - Shared Top Bar for All Games

struct GameTopBar: View {
    @EnvironmentObject private var store: AppStore
    let title: String
    var subtitle: String? = nil
    let onBack: () -> Void
    let onShowRules: () -> Void
    var immersive = false
    var isSetup = false

    private var foreground: Color {
        if isSetup { return GameSetupPalette.text }
        return immersive ? .white : PCColor.ink
    }

    private var buttonFill: Color {
        return immersive ? Color.white.opacity(0.12) : PCColor.cardSurface
    }

    private var buttonStroke: Color {
        return immersive ? Color.white.opacity(0.10) : PCColor.ink.opacity(0.12)
    }

    private func icon(_ systemImage: String, size: CGFloat) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: size, weight: .black))
            .foregroundStyle(foreground)
            .frame(width: 44, height: 44)
            .background {
                if isSetup {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay { Circle().strokeBorder(.white.opacity(0.23), lineWidth: 1) }
                } else {
                    Circle()
                        .fill(buttonFill)
                        .overlay { Circle().strokeBorder(buttonStroke, lineWidth: 1.5) }
                }
            }
            .shadow(color: PCColor.ink.opacity(0.06), radius: 6, y: 2)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Button(action: {
                SoundHapticsManager.shared.tap()
                onBack()
            }) {
                icon("chevron.left", size: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Back", "返回", lang: store.settings.language))

            Spacer()

            if !isSetup {
                VStack(spacing: 2) {
                    Text(title)
                        .font(PCFont.display(immersive ? 19 : 22))
                        .foregroundStyle(foreground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(PCFont.caption(13))
                            .foregroundStyle(immersive ? .white.opacity(0.8) : PCColor.secondaryInk)
                            .multilineTextAlignment(.center)
                    }
                }

                Spacer()
            }

            Button(action: {
                SoundHapticsManager.shared.tap()
                onShowRules()
            }) {
                icon("questionmark", size: 17)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("How to Play", "玩法说明", lang: store.settings.language))
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .frame(maxWidth: isSetup ? 640 : .infinity)
    }
}

// MARK: - Segmented Progress Bar

struct GameProgressBar: View {
    let current: Int
    let total: Int
    var activeColor: Color = PCColor.primaryPurple

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<max(total, 1), id: \.self) { index in
                Capsule()
                    .fill(index < current ? activeColor : PCColor.ink.opacity(0.12))
                    .frame(height: 7)
            }
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Game Setup

struct GameSetupView<Content: View, Action: View>: View {
    @EnvironmentObject private var store: AppStore
    let game: GameType
    var deviceMode: GameDeviceMode = .singlePhone
    let onBack: () -> Void
    let onShowRules: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let action: Action

    var body: some View {
        let lang = store.settings.language
        GameSetupPage(
            header: GameSetupHeader(
                title: game.localizedTitle(lang),
                titleAsset: game.titleAssetName(for: lang),
                coverAsset: game.coverAssetName,
                playerRange: game.localizedPlayerRange(lang, deviceMode: deviceMode),
                tagline: deviceMode == .multiPhoneLAN && game == .drawAndGuess
                    ? L10n.t("Take turns drawing. Everyone else guesses on their phone.", "每人轮流画一题，其他人在手机上抢答。", lang: lang)
                    : game.localizedTagline(lang)
            ),
            onBack: onBack,
            onShowRules: onShowRules
        ) {
            content
        } action: {
            action
        }
    }
}

struct GameSetupHeader {
    let title: String
    let titleAsset: String
    let coverAsset: String
    let playerRange: String
    let tagline: String
}

struct GameSetupPage<Content: View, Action: View>: View {
    let header: GameSetupHeader
    let onBack: () -> Void
    let onShowRules: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let action: Action

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                GameSetupHero(header: header)

                VStack(spacing: 16) {
                    content
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 14)
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .ignoresSafeArea(.container, edges: .top)
        .gameActionFooter { action }
        .overlay(alignment: .top) {
            GameTopBar(
                title: header.title,
                onBack: onBack,
                onShowRules: onShowRules,
                isSetup: true
            )
        }
    }
}

private struct GameSetupHero: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSize
    let header: GameSetupHeader

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Color.clear
                .aspectRatio(verticalSize == .compact ? 2.6 : 1.48, contentMode: .fit)
                .accessibilityHidden(true)

            Label(header.playerRange, systemImage: "person.2.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.black.opacity(0.60), in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1) }

            Image(header.titleAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(maxWidth: 252, maxHeight: verticalSize == .compact ? 68 : 78, alignment: .leading)
                .accessibilityLabel(header.title)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("game-setup-title")

            Text(header.tagline)
                .font(.subheadline)
                .foregroundStyle(GameSetupPalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
        .background {
            GeometryReader { geometry in
                Image(decorative: header.coverAsset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: GameSetupPalette.canvas.opacity(colorScheme == .light ? 0.82 : 0.50), location: 0),
                                .init(color: .clear, location: 0.20),
                                .init(color: .clear, location: 0.44),
                                .init(color: GameSetupPalette.canvas.opacity(0.66), location: 0.72),
                                .init(color: GameSetupPalette.canvas, location: 0.98)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            }
            .allowsHitTesting(false)
        }
    }
}

struct GameSetupOptions<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct GameSetupDivider: View {
    var body: some View {
        Rectangle()
            .fill(GameSetupPalette.divider)
            .frame(height: 1)
            .padding(.leading, 51)
            .padding(.trailing, 16)
            .accessibilityHidden(true)
    }
}

struct GameSetupActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? HomePalette.playIcon : GameSetupPalette.secondaryText)
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .frame(minWidth: 166, minHeight: 54)
            .background {
                if isEnabled {
                    Capsule().fill(HomePalette.playGradient)
                } else {
                    Capsule().fill(GameSetupPalette.control)
                }
            }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.78 : 1)
            .frame(maxWidth: 330)
    }
}

struct SetupOptionRow<Trailing: View>: View {
    let icon: String
    let label: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                rowLabel.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 8)
                trailing
            }
            VStack(alignment: .leading, spacing: 10) {
                rowLabel
                trailing
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .foregroundStyle(GameSetupPalette.secondaryText)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(minHeight: 56)
    }

    private var rowLabel: some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(GameSetupPalette.secondaryText)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(label)
                .font(.body.weight(.medium))
                .foregroundStyle(GameSetupPalette.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Stepper Pill

struct GamePlayerSetupRow: View {
    @EnvironmentObject private var store: AppStore
    let minimum: Int
    let onEdit: () -> Void

    var body: some View {
        let lang = store.settings.language
        let count = store.players.count
        Button(action: onEdit) {
            SetupOptionRow(icon: "person.2.fill", label: L10n.t("Players", "玩家", lang: lang)) {
                HStack(spacing: 8) {
                    Text(count < minimum
                         ? L10n.t("\(count) added · Need \(minimum)", "已添加 \(count) 位 · 至少 \(minimum) 位", lang: lang)
                         : L10n.t("\(count) players", "\(count) 位玩家", lang: lang))
                        .font(.subheadline)
                        .foregroundStyle(count < minimum ? PCColor.errorInk : GameSetupPalette.secondaryText)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(L10n.t("Edit Players", "编辑玩家", lang: lang))
        .accessibilityValue(L10n.t("\(count) players", "\(count) 位玩家", lang: lang))
    }
}

struct PCStepperControl: View {
    @EnvironmentObject private var store: AppStore
    @Binding var value: Int
    let range: ClosedRange<Int>
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Button {
                if value > range.lowerBound {
                    value -= 1
                    SoundHapticsManager.shared.tap()
                }
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(GameSetupPalette.text.opacity(value > range.lowerBound ? 1 : 0.35))
                    .frame(width: 32, height: 32)
                    .background(GameSetupPalette.control, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(value <= range.lowerBound)
            .accessibilityLabel(L10n.t("Decrease \(label)", "减少\(label)", lang: store.settings.language))

            Text("\(value)")
                .font(.body.monospacedDigit())
                .foregroundStyle(GameSetupPalette.secondaryText)
                .frame(minWidth: 24)

            Button {
                if value < range.upperBound {
                    value += 1
                    SoundHapticsManager.shared.tap()
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(GameSetupPalette.text.opacity(value < range.upperBound ? 1 : 0.35))
                    .frame(width: 32, height: 32)
                    .background(GameSetupPalette.control, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(value >= range.upperBound)
            .accessibilityLabel(L10n.t("Increase \(label)", "增加\(label)", lang: store.settings.language))
        }
        .onAppear(perform: clampValue)
        .onChange(of: range) { _ in clampValue() }
    }

    private func clampValue() {
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        if value != clamped { value = clamped }
    }
}

// MARK: - Illustrated Question Packs

struct PackPickerSection: View {
    let packs: [GamePack]
    @Binding var selectedPackId: String
    var showsHeading = true

    @EnvironmentObject private var store: AppStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pendingPack: GamePack?

    private var lang: AppLanguage { store.settings.language }
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        let visible = packs.filter(store.isPackVisible)
        let ordered = visible.filter(store.isPackPlayable) + visible.filter { !store.isPackPlayable($0) }

        if !ordered.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                if showsHeading {
                    Text(packs.first?.game == .imposter
                         ? L10n.t("Word Packs", "词语题包", lang: lang)
                         : L10n.t("Question Packs", "题包", lang: lang))
                        .font(PCFont.display(22))
                        .foregroundStyle(PCColor.ink)
                        .accessibilityAddTraits(.isHeader)
                }

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(ordered) { pack in
                        let isLocked = pack.isPremium && !store.isProUnlocked
                        PackChoiceCard(
                            pack: pack,
                            lang: lang,
                            isSelected: selectedPackId == pack.id && store.isPackPlayable(pack),
                            isLocked: isLocked
                        ) {
                            SoundHapticsManager.shared.tap()
                            if isLocked {
                                pendingPack = pack
                            } else {
                                select(pack)
                            }
                        }
                        .disabled(pack.count == 0)
                    }
                }
            }
            .fullScreenCover(item: $pendingPack) { pack in
                PremiumPaywallView(featuredPack: pack) { select(pack) }
                    .environmentObject(store)
            }
        }
    }

    private func select(_ pack: GamePack) {
        guard store.isPackPlayable(pack) else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
            selectedPackId = pack.id
        }
    }
}

private struct PackChoiceCard: View {
    let pack: GamePack
    let lang: AppLanguage
    let isSelected: Bool
    let isLocked: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var titleSize = 16.0
    @ScaledMetric(relativeTo: .caption) private var countSize = 12.0

    private static let selectionFill = Color(hex: "204B91")
    private static let cardFill = Color(hex: "3A3A3B")
    private static let countInk = Color(hex: "E1E4EB")

    private var countLabel: String {
        pack.game == .imposter
        ? L10n.t("\(pack.count) words", "\(pack.count) 个词", lang: lang)
        : L10n.t("\(pack.count) cards", "\(pack.count) 题", lang: lang)
    }

    private var stateLabel: String {
        if isLocked { return L10n.t("Locked Pro pack", "未解锁的专业版题包", lang: lang) }
        if isSelected { return L10n.t("Selected", "已选中", lang: lang) }
        return ""
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        Button(action: action) {
            VStack(spacing: 6) {
                Image(decorative: pack.illustrationAssetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: 124, maxHeight: 102)
                    .frame(maxWidth: .infinity)
                    .frame(height: 102)
                    .padding(.top, 24)

                Text(pack.localizedTitle(lang))
                    .font(PCFont.heading(titleSize))
                    .foregroundStyle(.white)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: titleSize * 2.28)

                Text(countLabel)
                    .font(PCFont.title(countSize))
                    .foregroundStyle(Self.countInk)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Self.selectionFill : Self.cardFill, in: shape)
            .overlay(alignment: .topTrailing) {
                if isSelected || isLocked {
                    Image(systemName: isSelected ? "checkmark" : "lock.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(isSelected ? Self.selectionFill : .white)
                        .frame(width: 26, height: 26)
                        .background(isSelected ? Color.white : Color.black.opacity(0.32), in: Circle())
                        .padding(9)
                        .accessibilityHidden(true)
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? Color(hex: "BFD5FF") : Color(hex: "77777D"),
                    lineWidth: isSelected ? 2 : 1
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(pack.localizedTitle(lang))
        .accessibilityValue(stateLabel.isEmpty ? countLabel : "\(stateLabel), \(countLabel)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("pack-card-\(pack.id)")
    }
}

// MARK: - Rules Sheet

struct RulesSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSize
    let lang: AppLanguage
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(L10n.t("How to Play", "玩法说明", lang: lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if verticalSize == .compact {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { dismiss() } label: {
                                Image(systemName: "xmark")
                            }
                            .accessibilityLabel(L10n.t("Close", "关闭", lang: lang))
                        }
                    }
                }
        }
        .presentationDragIndicator(.visible)
        .accessibilityAction(.escape) { dismiss() }
    }
}

struct GameRulesSheet: View {
    let game: GameType
    var showParallelLANRules = false
    @EnvironmentObject var store: AppStore
    private var lang: AppLanguage { store.settings.language }

    var body: some View {
        RulesSheet(lang: lang) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        GameArtwork(game: game)
                            .frame(width: 54, height: 54)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(game.localizedTitle(lang))
                                .font(PCFont.display(24))
                                .foregroundStyle(PCColor.ink)
                            Text(game.localizedPlayerRange(lang, deviceMode: showParallelLANRules ? .multiPhoneLAN : .singlePhone))
                                .font(PCFont.caption(14))
                                .foregroundStyle(PCColor.secondaryInk)
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        let steps = showParallelLANRules ? game.parallelLANRules(lang) : game.localizedHowToPlay(lang)
                        ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(idx + 1)")
                                    .font(PCFont.heading(14))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(Circle().fill(PCColor.primaryPurple))

                                Text(step)
                                    .font(PCFont.body(15))
                                    .foregroundStyle(PCColor.bodyInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(18)
                    .pcCard(fill: PCColor.cardSurface, cornerRadius: 22)
                }
                .padding(20)
            }
            .background(PCColor.warmBackground.ignoresSafeArea())
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Inline Quick Player Editor Sheet

struct QuickPlayersSheet: View {
    var body: some View {
        PlayersView()
    }
}

// MARK: - Legal Document Sheet (Privacy Policy & Terms of Use)

enum LegalDocumentType: String, Identifiable {
    case privacy
    case terms

    var id: String { rawValue }
}

struct LegalDocumentSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let docType: LegalDocumentType

    private var lang: AppLanguage { store.settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L10n.t("Updated December 14, 2026", "更新于 2026 年 12 月 14 日", lang: lang))
                        .foregroundStyle(.secondary)
                    let items = sections
                    ForEach(items.indices, id: \.self) { index in
                        legalSection(title: items[index].0, body: items[index].1)
                    }
                    Group {
                        if let url = LegalConfig.webURL(docType, lang) {
                            Link(L10n.t("Read online", "查看网页版", lang: lang), destination: url)
                        }
                        if docType == .terms {
                            Link(L10n.t("Apple Standard EULA", "Apple 标准最终用户许可协议", lang: lang), destination: LegalConfig.appleStandardEULA)
                            Link(L10n.t("Manage subscriptions", "管理订阅", lang: lang), destination: LegalConfig.appleSubscriptions)
                        }
                        if let mail = URL(string: "mailto:" + LegalConfig.supportEmail) {
                            Link(LegalConfig.supportEmail, destination: mail)
                        }
                    }
                    .tint(Color(hex: "FFD35E"))
                }
                .padding(20)
            }
            .background(Color(hex: "0E101C").ignoresSafeArea())
            .navigationTitle(
                docType == .privacy
                    ? L10n.t("Privacy Policy", "隐私政策", lang: lang)
                    : L10n.t("Terms of Use", "用户协议", lang: lang)
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.t("Done", "完成", lang: lang)) { dismiss() }
                        .font(PCFont.body(15))
                        .foregroundStyle(Color(hex: "FFD35E"))
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // Generated from Website/legal.txt by Website/build.py
    private var sections: [(String, String)] {
        switch docType {
        case .privacy:
            return [
                (L10n.t("Who this covers", "适用范围", lang: lang),
                 L10n.t("This policy covers TablePop: Party Games, its local room pages and our support site. You can play without a TablePop account. We do not sell personal information, run third-party ads or track you across apps.", "本政策适用于 TablePop: Party Games、扫码加入的房间网页及技术支持网站。游玩无需注册 TablePop 账号。我们不出售个人信息，不接入第三方广告，也不进行跨应用追踪。", lang: lang)),
                (L10n.t("On your device", "保存在设备上的内容", lang: lang),
                 L10n.t("TablePop remembers player names, avatar choices, settings and previously played prompt IDs on this device to set up future games and reduce repeats. Anyone using the same device may see saved names. Use nicknames, especially on a shared phone.", "为了方便下次开局和减少重复出题，TablePop 在本机保存玩家名称、所选头像、偏好设置和已玩题目标识。共用手机的人可能看到保存的名称，建议使用昵称。", lang: lang)),
                (L10n.t("Who sees your game", "联机时谁能看到你的内容", lang: lang),
                 L10n.t("Local network access lets devices find and join rooms. The host’s device runs the room and processes local network addresses, player identifiers, reconnect tokens, names, avatars and game actions. Depending on the game and round, other players may see drawings, guesses, answers, votes, roles and scores. We do not send room play to a TablePop cloud server.", "本地网络权限用于发现和加入房间。房主设备运行房间，处理局域网地址、玩家标识、重连凭证、昵称、头像和游戏操作。根据玩法和回合，其他玩家可能看到画作、猜词、回答、投票、身份和分数。对局内容不会上传到 TablePop 云端服务器。", lang: lang)),
                (L10n.t("Joining by QR code", "扫码与浏览器存储", lang: lang),
                 L10n.t("The code opens an HTTP page served by the host. Traffic is unencrypted. Use a trusted network and keep invitations private. Your browser may keep your nickname, avatar and reconnect token after you leave. Some games temporarily save a draft in the tab. Clear site data for the host address to remove these records. This may prevent reconnection.", "二维码打开房主设备提供的 HTTP 网页，传输未经加密。请使用可信网络，勿公开房间邀请。离开后，浏览器仍可能保存昵称、头像及重连凭证。部分游戏还会在当前标签页暂存草稿。清除房主地址对应的网站数据即可移除这些记录，清除后可能无法重连。", lang: lang)),
                (L10n.t("Motion and permissions", "体感与权限", lang: lang),
                 L10n.t("Tilt controls use motion readings on the device to detect gestures. TablePop does not record your voice for imitation games. You can decline local network access and play on one phone. Review permissions in iOS Settings. Disabling access may limit the corresponding features.", "体感玩法在设备上读取运动数据来判断翻转动作。声音模仿玩法不会录制你的声音。你可以拒绝本地网络权限，继续单机游玩。可在 iOS 设置中查看和调整授权，关闭后相关功能可能受限。", lang: lang)),
                (L10n.t("Purchases and website visits", "购买与网站访问", lang: lang),
                 L10n.t("Apple handles billing. We use StoreKit product identifiers and verified transaction status to unlock or restore Pro. We do not receive your card number. When you open our public site, Tencent Cloud may process your IP address, request time, browser details and requested path for delivery and security. These pages include no advertising or analytics scripts.", "Apple 负责结算。我们通过 StoreKit 提供的商品标识和已验证的交易状态开通或恢复会员，不会收到你的银行卡号。访问公开网站时，腾讯云可能为加载页面和保障安全处理 IP 地址、访问时间、浏览器信息和请求路径。协议页面不含广告或统计脚本。", lang: lang)),
                (L10n.t("Retention and deletion", "保存与删除", lang: lang),
                 L10n.t("Room state is used during play and reconnection. Leaving cannot erase copies or screenshots held by others. Edit your players in the app or reset played card history in Settings. Local preferences persist until changed or deleted. Deleting the app removes its local data. Device backups, browser storage and Apple purchase records are managed separately.", "房间状态用于对局和断线重连。离开房间无法清除其他人保存的副本或截图。你可以在应用内编辑玩家，在设置中重置已玩题目记录。本地偏好保留至修改或删除。删除 App 会移除本机应用数据。设备备份、浏览器存储及 Apple 购买记录需分别管理。", lang: lang)),
                (L10n.t("Children and personal information", "未成年人保护", lang: lang),
                 L10n.t("This service is not directed at young children. Minors should play with a guardian’s guidance. Do not share a child’s personal information in a room or support request. A guardian may contact us about information submitted by a child.", "本服务不专门面向低龄儿童。未成年人应在监护人指导下游玩。请勿在房间或反馈中披露儿童个人信息。监护人如发现儿童向我们提供了个人信息，可联系我们处理。", lang: lang)),
                (L10n.t("Your choices and contact", "你的权利与联系", lang: lang),
                 L10n.t("If you email carsonstudio.apps@gmail.com, we use your address, message and attachments to respond and keep them only as necessary for support or legal obligations. You may ask to access, correct or delete information we hold or withdraw consent where applicable. We cannot remotely access local game data. We will date revisions here and request consent where required.", "如向 carsonstudio.apps@gmail.com 发送邮件，我们使用邮箱地址、正文和附件处理反馈，仅在解决问题或履行法定义务所需期间保留。你可联系申请查阅、更正、删除我们持有的信息，或在适用时撤回同意。我们无法远程读取本地游戏数据。政策修订时会更新日期，并在需要时征求同意。", lang: lang)),
            ]
        case .terms:
            return [
                (L10n.t("About TablePop", "服务与适用范围", lang: lang),
                 L10n.t("These terms cover TablePop: Party Games and its local room pages. Please read them before playing or joining by QR code. If you disagree, do not use the service. The Apple Standard EULA governs the App Store software license. These terms supplement it for gameplay and membership.", "本协议适用于 TablePop: Party Games 和局域网房间网页。开始游戏或扫码加入前请阅读，如不同意请勿使用。通过 App Store 获取的软件许可适用 Apple 标准最终用户许可协议，本协议补充说明游戏和会员服务。", lang: lang)),
                (L10n.t("Play by choice", "自愿参与与安全", lang: lang),
                 L10n.t("Anyone may skip a question, decline a challenge or stop playing. Never pressure anyone to drink, disclose private facts or take risks. Keep a secure grip during motion games. Minors should play with guardian guidance and obtain any required permission before purchasing.", "每位玩家都可以跳过问题、拒绝挑战或随时退出。不要强迫他人饮酒、透露隐私或做危险动作。体感游戏时请握稳设备。未成年人应在监护人指导下参与，购买前应取得所需的监护人同意。", lang: lang)),
                (L10n.t("Local rooms", "局域网房间", lang: lang),
                 L10n.t("The host’s device runs the session. Invite only trusted people and use a trusted network. A network change, host exit or browser cleanup may interrupt play or prevent reconnection. Scores and virtual items are for play only, have no cash value and may not be used for betting.", "房间由房主设备运行。请仅邀请可信玩家，使用可信网络。切换网络、房主退出或清理浏览器数据可能中断游戏或导致无法重连。分数和虚拟道具仅供娱乐，不能兑换现金或用于赌博。", lang: lang)),
                (L10n.t("Drawings, names and answers", "玩家内容与行为", lang: lang),
                 L10n.t("You keep your rights in what you create. Only submit content you may share. Allow room devices to transmit and display it as needed for play. Do not harass others, impersonate anyone, disclose private information or disrupt rooms. Ask before recording or sharing another player’s content.", "你保留对原创内容的权利。请仅提交有权分享的内容，并允许房间设备在游戏所需范围内传输和展示。不得骚扰、冒充他人、泄露隐私或干扰房间。录制或转发其他玩家的内容前，请先获得同意。", lang: lang)),
                (L10n.t("Pro and billing", "会员与计费", lang: lang),
                 L10n.t("Free games and Pro content are identified in the app. Weekly and annual subscriptions renew automatically. If offered, a lifetime unlock is a one-time purchase with no renewal. Check Apple’s confirmation sheet for price, currency, period and trial eligibility. Apple charges your Apple Account when you confirm a paid purchase.", "免费玩法和会员内容以应用内标识为准。周订阅和年订阅会自动续费。如提供终身解锁，该选项为一次性购买，不会自动续费。价格、币种、周期和试用资格以 Apple 确认页为准。确认付费购买时，由 Apple 通过你的 Apple 账户扣款。", lang: lang)),
                (L10n.t("Trials, renewal and cancellation", "试用、续费与取消", lang: lang),
                 L10n.t("Unless canceled, a trial converts to the paid plan shown at sign-up. Cancel at least 24 hours before the trial or current period ends to avoid the next charge. Apple may charge during the final 24 hours. Use iOS Settings → your name → Subscriptions. Deleting TablePop does not cancel a subscription. Check Apple for your access end date.", "如未取消，试用结束后将按开通时展示的方案转为付费订阅。为避免下次扣费，请至少在试用或当期结束前 24 小时取消。Apple 可能在最后 24 小时内扣款。可前往 iOS「设置 → 你的姓名 → 订阅」管理。删除 App 不会取消订阅。权益截止时间以 Apple 显示为准。", lang: lang)),
                (L10n.t("Restores and refunds", "恢复购买与退款", lang: lang),
                 L10n.t("Use Restore Purchases in Settings with the original Apple Account to recover eligible purchases. Request refunds through Apple at reportaproblem.apple.com. Eligibility depends on Apple’s process and applicable law.", "使用原购买时的 Apple 账户，在设置中选择「恢复购买」以恢复符合条件的权益。退款可通过 reportaproblem.apple.com 向 Apple 申请，处理结果依 Apple 流程和适用法律确定。", lang: lang)),
                (L10n.t("Content and software", "知识产权", lang: lang),
                 L10n.t("The software, artwork, audio and prompt packs belong to their respective rights holders. Do not redistribute or resell them without permission. Applicable third-party licenses and rights granted by law remain in effect.", "软件、美术、音频和题包归各自权利人所有。未经许可不得擅自分发或转售。第三方许可及法律赋予你的权利继续有效。", lang: lang)),
                (L10n.t("Updates and support", "变更与联系", lang: lang),
                 L10n.t("Features and prompts may change. We will identify revisions by date and give notice when required. Nothing here limits mandatory consumer rights. For help with a room or membership, email carsonstudio.apps@gmail.com.", "玩法和题目可能调整。协议修订会标明日期，必要时另行通知。本协议不限制消费者依法享有的强制性权利。遇到房间或会员问题，请联系 carsonstudio.apps@gmail.com。", lang: lang)),
            ]
        }
    }

    private func legalSection(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(PCFont.heading(16))
                .foregroundStyle(.white)
            Text(body)
                .font(PCFont.body(14))
                .foregroundStyle(Color.white.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "191D2E"), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        }
    }
}

// MARK: - TablePop Pro

struct PremiumPaywallView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var featuredPack: GamePack? = nil
    var lanHostLimitReached: Bool = false
    var onUnlocked: () -> Void = {}

    @State private var selectedPlan: ProProductID = .yearly
    @State private var legalDoc: LegalDocumentType?

    // Pixel-exact match to paywall-hero-3d.jpg (#070709) for a seamless OLED hero blend.
    private let canvas = Color(hex: "070709")
    private let cardFill = Color(hex: "14131B")
    private let cardSelectedFill = Color(hex: "1D192B")
    private let cardStroke = Color.white.opacity(0.15)
    private let accentLilac = Color(hex: "DFB8FF")
    private let accentLilacInk = Color(hex: "190B29")
    private let ctaTop = Color(hex: "FFE135")
    private let ctaBottom = Color(hex: "FFBD00")
    private let ctaInk = Color(hex: "0A0A0D")
    private let trialGreen = Color(hex: "34C759")
    private let secondaryInk = Color.white.opacity(0.62)

    private var lang: AppLanguage { store.settings.language }
    private var storeKit: StoreKitManager { store.storeKit }
    private var selectedPrice: String? { storeKit.product(for: selectedPlan)?.displayPrice }
    private var selectedTrial: String? { storeKit.introOfferBadge(for: selectedPlan, lang: lang) }
    private var busy: Bool {
        storeKit.isPurchasing || storeKit.isRestoring || storeKit.isManagingSubscriptions
    }
    private var pinsPurchase: Bool { verticalSizeClass != .compact && !typeSize.isAccessibilitySize }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            PaywallAtmosphereBackground(canvas: canvas)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    heroSection

                    VStack(spacing: 9) {
                        if store.isProUnlocked {
                            activeProSection
                            feedback
                            if !pinsPurchase {
                                activeProFooter
                                    .padding(.top, 4)
                            }
                        } else {
                            trialNotice
                            planPicker
                            if !pinsPurchase {
                                purchaseFooter
                                    .padding(.top, 4)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, typeSize.isAccessibilitySize ? 10 : -14)
                    .padding(.bottom, 20)
                }
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if pinsPurchase {
                    Group {
                        if store.isProUnlocked {
                            activeProFooter
                        } else {
                            purchaseFooter
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 2)
                    .frame(maxWidth: 460)
                    .frame(maxWidth: .infinity)
                    .background {
                        LinearGradient(
                            stops: [
                                .init(color: Color(hex: "140B24").opacity(0.0), location: 0.0),
                                .init(color: Color(hex: "140B24").opacity(0.94), location: 0.16),
                                .init(color: Color(hex: "120921").opacity(0.99), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea(edges: .bottom)
                    }
                }
            }

            closeButton
                .padding(.top, 6)
                .padding(.trailing, 14)
        }
        .accessibilityAction(.escape) { dismiss() }
        .task {
            await storeKit.refreshEntitlements()
            if storeKit.productsByID.isEmpty {
                await storeKit.loadProducts()
            }
        }
        .sheet(item: $legalDoc) { doc in
            LegalDocumentSheet(docType: doc)
                .environmentObject(store)
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Top Close Button

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white.opacity(0.88))
                .frame(width: 34, height: 34)
                .background(.white.opacity(0.12), in: Circle())
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1)
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t("Close", "关闭"))
        .accessibilityIdentifier("pro-close")
    }

    // MARK: - Editorial 3D Hero

    private var heroSection: some View {
        ZStack(alignment: .top) {
            if !typeSize.isAccessibilitySize {
                PaywallCurvedWatermark(
                    text: "UNLIMITED FUN  •  TABLEPOP PRO  •  UNLIMITED FUN  •  ",
                    radius: 146
                )
                .offset(y: 4)
                .accessibilityHidden(true)
            }

            if !typeSize.isAccessibilitySize {
                Image(decorative: "paywall-hero-3d")
                    .resizable()
                    .scaledToFill()
                    .frame(height: 334, alignment: .bottom)
                    .frame(maxWidth: 420)
                    .clipped()
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .white, location: 0.0),
                                .init(color: .white, location: 0.78),
                                .init(color: .white.opacity(0.32), location: 0.93),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .accessibilityHidden(true)
            }

            VStack(spacing: 6) {
                heroTitle

                if let pack = featuredPack, !store.isProUnlocked {
                    Label(pack.localizedTitle(lang), systemImage: "lock.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accentLilac)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.10), in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(accentLilac.opacity(0.35), lineWidth: 1)
                        }
                } else if lanHostLimitReached, !store.isProUnlocked {
                    Label(
                        t("Daily free LAN limit reached · Host unlocks whole table",
                          "今日免费联机次数已用完 · 房主开通全桌无限玩"),
                        systemImage: "dot.radiowaves.left.and.right"
                    )
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ctaTop)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.10), in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(ctaTop.opacity(0.42), lineWidth: 1)
                    }
                }

                if store.isPreviewingFreeMembership {
                    Label(t("Free Membership Preview", "未开通会员预览"), systemImage: "eye")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ctaTop)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .accessibilityIdentifier("pro-free-preview")
                }
            }
            .padding(.top, 10)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var heroTitle: some View {
        if store.isProUnlocked {
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(trialGreen)
                        .frame(width: 7, height: 7)
                    Text("TABLEPOP PRO")
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(accentLilac)
                }
                Text(t("PRO ACTIVE", "专业版已开通"))
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.65), radius: 14, y: 6)
                Text(t("Unlimited LAN hosting · All \(store.totalProPacksCount) Pro packs",
                       "无限创建联机房 · 全部 \(store.totalProPacksCount) 套专业题包已就绪"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(t("TablePop Pro Active", "TablePop Pro 专业版已开通"))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("pro-title")
        } else if lang == .english {
            VStack(spacing: -6) {
                Text("GET")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .tracking(1.6)
                Text("FULL")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .tracking(-0.8)
                Text("ACCESS")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .tracking(-0.6)
                Text(t("Unlimited LAN hosting · All \(store.totalProPacksCount) Pro packs · Friends join free",
                       "无限建房联机 · 全套 \(store.totalProPacksCount) 个题包 · 好友免费同房"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.70))
                    .padding(.top, 10)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.65), radius: 14, y: 6)
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(t("Get Full Access", "解锁全部玩法"))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("pro-title")
        } else {
            VStack(spacing: 3) {
                Text("TABLEPOP PRO")
                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(accentLilac)

                Text(t("Unlock Everything", "解锁全部玩法"))
                    .font(.system(size: 35, weight: .black, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.72)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.65), radius: 14, y: 6)

                Text(t("Unlimited LAN hosting · All \(store.totalProPacksCount) Pro packs · Friends join free",
                       "无限建房联机 · 全套 \(store.totalProPacksCount) 个题包 · 好友免费同房"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("TablePop Pro \(t("Unlock Everything", "解锁全部玩法"))")
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("pro-title")
        }
    }

    // MARK: - Free Trial Toggle Card

    @ViewBuilder
    private var trialNotice: some View {
        let plan = selectedTrial == nil
            ? ProProductID.allCases.first { storeKit.introOfferBadge(for: $0, lang: lang) != nil }
            : selectedPlan

        if let plan, let trial = storeKit.introOfferBadge(for: plan, lang: lang) {
            let included = selectedPlan == plan
            let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

            Button {
                SoundHapticsManager.shared.tap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    selectedPlan = plan
                }
            } label: {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        if included {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(trialGreen)
                                .accessibilityHidden(true)
                        } else {
                            Circle()
                                .strokeBorder(.white.opacity(0.55), lineWidth: 1.8)
                                .frame(width: 22, height: 22)
                                .accessibilityHidden(true)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(included
                                 ? t("Free access enabled", "免费试用已开启")
                                 : t("Not sure yet?", "还在犹豫？"))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            Text(included
                                 ? t("No commitment. Cancel anytime.", "随时可取消，试用期内不扣费")
                                 : t("Enable \(trial)", "开启\(trial)"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(secondaryInk)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    if included {
                        let zeroPrice = storeKit.zeroPriceDisplay(for: plan)
                        Rectangle()
                            .fill(.white.opacity(0.13))
                            .frame(height: 1)

                        Text(t("\(zeroPrice) due today  •  \(trial)", "今日支付 \(zeroPrice)  •  \(trial)"))
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                }
                .background(
                    (included ? Color(hex: "0F0F14").opacity(0.92) : cardFill.opacity(0.84)),
                    in: shape
                )
                .overlay {
                    shape.strokeBorder(
                        included ? Color.white.opacity(0.92) : cardStroke,
                        lineWidth: included ? 1.6 : 1
                    )
                }
                .contentShape(shape)
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("pro-trial-notice")
        }
    }

    // MARK: - Plan Cards Stack

    private var planPicker: some View {
        VStack(spacing: 10) {
            ForEach(ProProductID.allCases.sorted { $0.displayOrder < $1.displayOrder }) { plan in
                planRow(plan)
            }
        }
        .padding(.top, 4)
    }

    private func planRow(_ plan: ProProductID) -> some View {
        let selected = selectedPlan == plan
        let product = storeKit.product(for: plan)
        let savings = plan == .yearly ? storeKit.yearlySavingsPercent() : nil
        let perWeek = plan == .yearly ? storeKit.yearlyPerWeekDisplay(lang: lang) : nil
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let infoLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))

        return Button {
            SoundHapticsManager.shared.tap()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                selectedPlan = plan
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                radioIndicator(selected: selected)

                infoLayout {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(plan.fallbackTitle(lang))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)

                        Text(planRowSubtitle(plan, price: product?.displayPrice))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(secondaryInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let price = product?.displayPrice {
                        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 1) {
                            Text(price)
                                .font(.system(size: 17, weight: .black, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)

                            if let perWeek {
                                Text(perWeek)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(selected ? accentLilac : secondaryInk)
                            } else {
                                Text(plan.periodLabel(lang))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(secondaryInk)
                            }
                        }
                    } else if storeKit.isLoadingProducts {
                        ProgressView()
                            .tint(accentLilac)
                            .accessibilityLabel(t("Loading price", "正在获取价格"))
                    } else {
                        Text(t("Unavailable", "暂不可用"))
                            .font(.caption)
                            .foregroundStyle(secondaryInk)
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .background {
                shape.fill(selected ? cardSelectedFill.opacity(0.92) : cardFill.opacity(0.76))
            }
            .overlay {
                shape.strokeBorder(
                    selected ? Color.white : cardStroke,
                    lineWidth: selected ? 1.8 : 1
                )
            }
            .overlay(alignment: .topTrailing) {
                if plan == .yearly {
                    let badgeText = savings.map {
                        t("POPULAR · SAVE \($0)%", "最划算 · 省 \($0)%")
                    } ?? t("BEST VALUE", "最受欢迎")

                    Text(badgeText)
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .foregroundStyle(accentLilacInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(accentLilac, in: Capsule())
                        .shadow(color: Color(hex: "A855F7").opacity(0.42), radius: 8, y: 2)
                        .offset(x: -14, y: -11)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(PCPressButtonStyle())
        .disabled(busy)
        .padding(.top, plan == .yearly ? 6 : 0)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("pro-plan-\(plan.rawValue.split(separator: ".").last ?? "")")
    }

    private func radioIndicator(selected: Bool) -> some View {
        ZStack {
            if selected {
                Circle()
                    .fill(.white)
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(ctaInk)
            } else {
                Circle()
                    .strokeBorder(.white.opacity(0.32), lineWidth: 1.6)
                    .frame(width: 22, height: 22)
            }
        }
        .accessibilityHidden(true)
    }

    private func planRowSubtitle(_ plan: ProProductID, price: String?) -> String {
        switch plan {
        case .yearly:
            if let price {
                return t("Just \(price) billed yearly", "按年计费，仅 \(price)/年")
            }
            return plan.subtitle(lang)
        case .weekly:
            return t("Cancel anytime", "按周订阅，随时可取消")
        case .lifetime:
            return t("Pay once, own forever", "一次付清，永久畅玩")
        }
    }

    // MARK: - Feedback & Purchase CTA Footer

    @ViewBuilder
    private var feedback: some View {
        if let message = storeKit.errorMessage ?? storeKit.statusMessage {
            Label(message, systemImage: storeKit.errorMessage == nil ? "info.circle.fill" : "exclamationmark.circle.fill")
                .font(.footnote)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(cardFill.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                }
        }
    }

    private var purchaseFooter: some View {
        VStack(spacing: 6) {
            purchaseSection
            accountLinks
        }
    }

    private var purchaseSection: some View {
        VStack(spacing: 8) {
            feedback
            if let price = selectedPrice {
                Button {
                    let plan = selectedPlan
                    SoundHapticsManager.shared.tap()
                    Task {
                        if await storeKit.purchase(plan: plan, lang: lang) { completeUnlock() }
                    }
                } label: {
                    ZStack {
                        if storeKit.isPurchasing {
                            ProgressView(t("Connecting to App Store…", "正在连接 App Store…"))
                                .tint(ctaInk)
                                .foregroundStyle(ctaInk)
                        } else {
                            Text(ctaTitle(price: price))
                                .font(.system(size: 17, weight: .black, design: .rounded))
                                .tracking(lang.usesChineseArtwork ? 0.2 : 0.6)
                                .foregroundStyle(ctaInk)

                            HStack {
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 16, weight: .black))
                                    .foregroundStyle(ctaInk)
                            }
                            .padding(.horizontal, 22)
                            .accessibilityHidden(true)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        LinearGradient(
                            colors: [ctaTop, ctaBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
                    .shadow(color: ctaTop.opacity(0.32), radius: 16, y: 5)
                }
                .buttonStyle(PCPressButtonStyle())
                .disabled(busy || store.isPreviewingFreeMembership)
                .opacity((busy || store.isPreviewingFreeMembership) ? 0.55 : 1)
                .accessibilityIdentifier("pro-purchase")

                Text(store.isPreviewingFreeMembership
                     ? t("Purchases are paused during preview.", "预览期间暂停购买。")
                     : purchaseTerms(price))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pro-purchase-terms")
            } else if storeKit.isLoadingProducts {
                ProgressView(t("Getting prices from the App Store…", "正在获取 App Store 价格…"))
                    .tint(accentLilac)
                    .foregroundStyle(secondaryInk)
                    .frame(minHeight: 54)
            } else {
                Text(t("The App Store price is unavailable.", "暂时无法获取 App Store 价格。"))
                    .font(.footnote)
                    .foregroundStyle(secondaryInk)
                    .multilineTextAlignment(.center)
                Button {
                    Task { await storeKit.loadProducts() }
                } label: {
                    Text(t("Reload prices", "重新获取价格"))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(.white.opacity(0.12), in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1)
                        }
                }
                .buttonStyle(PCPressButtonStyle())
                .accessibilityIdentifier("pro-reload-prices")
            }
        }
    }

    private func ctaTitle(price: String) -> String {
        if selectedTrial != nil {
            return t("TRY IT FOR FREE", "免费开启试用")
        }
        return selectedPlan.isSubscription
            ? t("CONTINUE", "立即开通 · \(price)")
            : t("UNLOCK LIFETIME", "终身买断 · \(price)")
    }

    private func purchaseTerms(_ price: String) -> String {
        guard selectedPlan.isSubscription else {
            return t("One-time payment of \(price). No renewal.", "一次性支付 \(price)，无需续订。")
        }
        let rate = "\(price) \(selectedPlan.periodLabel(lang))"
        if let trial = selectedTrial {
            return t("\(trial), then \(rate). Cancel anytime in Settings.",
                     "\(trial)，到期后按 \(rate) 自动续订，随时可在设置中取消。")
        }
        return t("Then \(rate), auto-renews. Cancel anytime in Settings.",
                 "按 \(rate) 自动续订，随时可在系统设置中取消。")
    }

    private var accountLinks: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) { accountButtons }
            VStack(spacing: 0) { accountButtons }
        }
        .font(.system(size: 12.5, weight: .medium))
        .tint(.white.opacity(0.56))
    }

    @ViewBuilder
    private var accountButtons: some View {
        Button { legalDoc = .terms } label: {
            Text(t("Terms", "用户协议")).frame(minHeight: 36)
        }
        .accessibilityIdentifier("pro-terms")

        Button { legalDoc = .privacy } label: {
            Text(t("Privacy", "隐私政策")).frame(minHeight: 36)
        }
        .accessibilityIdentifier("pro-privacy")

        Button {
            Task {
                if await storeKit.restorePurchases(lang: lang), featuredPack != nil || lanHostLimitReached {
                    completeUnlock()
                }
            }
        } label: {
            HStack(spacing: 5) {
                if storeKit.isRestoring { ProgressView().tint(accentLilac) }
                Text(t("Restore", "恢复购买"))
            }
            .frame(minHeight: 36)
        }
        .disabled(busy || store.isPreviewingFreeMembership)
        .accessibilityIdentifier("pro-restore")
    }

    // MARK: - Active Pro State

    private var activeProSection: some View {
        let plan = storeKit.activePlan
        let cardShape = RoundedRectangle(cornerRadius: 22, style: .continuous)

        return VStack(spacing: 0) {
            // Top VIP pass status header
            HStack(spacing: 13) {
                ZStack {
                    Circle()
                        .fill(trialGreen.opacity(0.18))
                        .frame(width: 44, height: 44)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(trialGreen)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(plan?.activePlanName(lang) ?? t("TablePop Pro Active", "TablePop 专业版已开通"))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .accessibilityIdentifier("pro-active-plan")

                    if plan == .lifetime {
                        Text(t("Paid once. No renewal needed.", "一次付清，永久有效，无需续费"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(secondaryInk)
                            .accessibilityIdentifier("pro-lifetime-description")
                    } else if plan?.isSubscription == true {
                        Text(t("Billed via Apple · Cancel anytime", "由 Apple 账户管理 · 随时可调整或取消"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(secondaryInk)
                    } else {
                        Text(t("Full Pro access enabled on this device", "当前设备已开启全站专业版特权"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(secondaryInk)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(plan == .lifetime ? t("LIFETIME", "永久") : t("ACTIVE", "生效中"))
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(trialGreen)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(trialGreen.opacity(0.16), in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(trialGreen.opacity(0.35), lineWidth: 1)
                    }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)

            Rectangle()
                .fill(.white.opacity(0.11))
                .frame(height: 1)
                .padding(.horizontal, 16)

            // Unlocked Pro perks checklist
            VStack(spacing: 13) {
                activePerkRow(
                    icon: "sparkles",
                    title: t("All \(store.totalProPacksCount) Pro question packs", "全部 \(store.totalProPacksCount) 套专业题包已解锁"),
                    subtitle: t("Every party theme across all games ready now", "全站所有游戏主题题库均可直接开玩")
                )
                activePerkRow(
                    icon: "dot.radiowaves.left.and.right",
                    title: t("Unlimited LAN hosting · Friends join free", "无限创建联机房 · 好友免费同房"),
                    subtitle: t("Only the host needs Pro — everyone scans and plays free", "只需房主开通 Pro，全桌扫码或搜房零门槛畅玩")
                )
                activePerkRow(
                    icon: "infinity",
                    title: t("Future pack updates included", "后续新题包与玩法持续同步"),
                    subtitle: t("New themes unlock automatically with Pro", "新上线派对主题包自动归入会员权益")
                )
            }
            .padding(16)
        }
        .background {
            cardShape.fill(
                LinearGradient(
                    colors: [cardSelectedFill.opacity(0.94), cardFill.opacity(0.88)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        .overlay {
            cardShape.strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.45), accentLilac.opacity(0.28), .white.opacity(0.12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.3
            )
        }
        .shadow(color: Color(hex: "7E22CE").opacity(0.22), radius: 22, y: 10)
    }

    private func activePerkRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(accentLilac)
                .frame(width: 32, height: 32)
                .background(accentLilac.opacity(0.14), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(secondaryInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .black))
                .foregroundStyle(trialGreen)
                .accessibilityHidden(true)
        }
    }

    private var activeProFooter: some View {
        let plan = storeKit.activePlan
        let isRecurring = plan?.isSubscription == true

        return VStack(spacing: 8) {
            if let pack = featuredPack {
                Button(action: completeUnlock) {
                    ZStack {
                        Text(t("PLAY \(pack.localizedTitle(lang).uppercased())", "立即玩「\(pack.localizedTitle(lang))」"))
                            .font(.system(size: 16.5, weight: .black, design: .rounded))
                            .foregroundStyle(ctaInk)
                            .lineLimit(1)
                            .padding(.horizontal, 44)
                        HStack {
                            Spacer()
                            Image(systemName: "arrow.right")
                                .font(.system(size: 16, weight: .black))
                                .foregroundStyle(ctaInk)
                        }
                        .padding(.horizontal, 22)
                        .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        LinearGradient(colors: [ctaTop, ctaBottom], startPoint: .top, endPoint: .bottom),
                        in: Capsule()
                    )
                    .shadow(color: ctaTop.opacity(0.30), radius: 16, y: 5)
                }
                .buttonStyle(PCPressButtonStyle())
            }

            if isRecurring {
                Button {
                    SoundHapticsManager.shared.tap()
                    Task { await storeKit.showManageSubscriptions(lang: lang) }
                } label: {
                    ZStack {
                        if storeKit.isManagingSubscriptions {
                            ProgressView(t("Opening subscription settings…", "正在打开订阅管理…"))
                                .tint(featuredPack == nil ? ctaInk : .white)
                                .foregroundStyle(featuredPack == nil ? ctaInk : .white)
                        } else {
                            Label(t("Manage Renewal", "管理续费"), systemImage: "arrow.clockwise")
                                .font(.system(size: 16.5, weight: .black, design: .rounded))
                                .foregroundStyle(featuredPack == nil ? ctaInk : .white)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: featuredPack == nil ? 56 : 50)
                    .background(
                        featuredPack == nil
                        ? AnyShapeStyle(LinearGradient(colors: [ctaTop, ctaBottom], startPoint: .top, endPoint: .bottom))
                        : AnyShapeStyle(Color.white.opacity(0.11)),
                        in: Capsule()
                    )
                    .overlay {
                        if featuredPack != nil {
                            Capsule().strokeBorder(.white.opacity(0.20), lineWidth: 1)
                        }
                    }
                    .shadow(color: featuredPack == nil ? ctaTop.opacity(0.30) : .clear, radius: 16, y: 5)
                }
                .buttonStyle(PCPressButtonStyle())
                .disabled(busy)
                .accessibilityIdentifier("pro-manage-renewal")

                Text(t("View your renewal status, change plans, or cancel in the App Store.",
                       "在 App Store 查看续费状态、更改方案或取消续订。"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.60))
                    .multilineTextAlignment(.center)
            } else {
                if featuredPack == nil {
                    Button {
                        SoundHapticsManager.shared.tap()
                        dismiss()
                    } label: {
                        ZStack {
                            Text(t("START PLAYING", "开始畅玩"))
                                .font(.system(size: 17, weight: .black, design: .rounded))
                                .tracking(lang.usesChineseArtwork ? 0.4 : 0.6)
                                .foregroundStyle(ctaInk)
                            HStack {
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 16, weight: .black))
                                    .foregroundStyle(ctaInk)
                            }
                            .padding(.horizontal, 22)
                            .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            LinearGradient(colors: [ctaTop, ctaBottom], startPoint: .top, endPoint: .bottom),
                            in: Capsule()
                        )
                        .shadow(color: ctaTop.opacity(0.30), radius: 16, y: 5)
                    }
                    .buttonStyle(PCPressButtonStyle())
                }

                if storeKit.hasActiveSubscription {
                    Button(t("Manage Existing Subscription", "管理现有订阅")) {
                        Task { await storeKit.showManageSubscriptions(lang: lang) }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .frame(minHeight: 36)
                    .tint(accentLilac)
                    .disabled(busy)
                }
            }

            accountLinks
        }
    }

    private func completeUnlock() {
        onUnlocked()
        dismiss()
    }

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }

}

private struct PaywallAtmosphereBackground: View {
    let canvas: Color

    var body: some View {
        ZStack {
            canvas

            // Soft atmospheric violet glow rising from the bottom behind the dark-glass stack.
            RadialGradient(
                stops: [
                    .init(color: Color(hex: "9333EA").opacity(0.56), location: 0.0),
                    .init(color: Color(hex: "7E22CE").opacity(0.34), location: 0.36),
                    .init(color: Color(hex: "3B0764").opacity(0.16), location: 0.64),
                    .init(color: .clear, location: 0.90)
                ],
                center: UnitPoint(x: 0.5, y: 0.92),
                startRadius: 20,
                endRadius: 460
            )

            RadialGradient(
                stops: [
                    .init(color: Color(hex: "C084FC").opacity(0.22), location: 0.0),
                    .init(color: .clear, location: 0.68)
                ],
                center: UnitPoint(x: 0.5, y: 1.02),
                startRadius: 10,
                endRadius: 260
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PaywallCurvedWatermark: View {
    let text: String
    let radius: CGFloat

    var body: some View {
        let chars = Array(text)
        let angleStep = 360.0 / Double(max(chars.count, 1))

        ZStack {
            ForEach(chars.indices, id: \.self) { idx in
                let angle = Double(idx) * angleStep - 90.0
                Text(String(chars[idx]))
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: "E9D5FF").opacity(0.18))
                    .offset(y: -radius)
                    .rotationEffect(.degrees(angle))
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .white, location: 0.0),
                    .init(color: .white.opacity(0.65), location: 0.45),
                    .init(color: .clear, location: 0.72)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .allowsHitTesting(false)
    }
}

struct GameArtwork: View {
    let game: GameType

    var body: some View {
        if let mode = game.expansion {
            GeometryReader { geometry in
                let size = min(geometry.size.width, geometry.size.height)
                Image(systemName: mode.symbol)
                    .font(.system(size: size * 0.56, weight: .bold, design: .rounded))
                    .foregroundStyle(mode.tint)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(mode.fill, in: RoundedRectangle(cornerRadius: size * 0.28))
                    .padding(size * 0.08)
            }
            .accessibilityHidden(true)
        } else if game.menuArtwork.isEmpty {
            GeometryReader { geometry in
                let size = min(geometry.size.width, geometry.size.height)
                Image(decorative: game.coverAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            }
            .accessibilityHidden(true)
        } else {
            CharacterArt(game.menuArtwork)
        }
    }
}

enum GameDeviceMode: String, CaseIterable, Identifiable {
    case singlePhone
    case multiPhoneLAN
    var id: Self { self }
}

struct PlayModeSwitchBar: View {
    @EnvironmentObject var store: AppStore
    @Binding var mode: GameDeviceMode
    let game: GameType

    private var lang: AppLanguage { store.settings.language }

    var body: some View {
        if game.supportsLAN {
            HStack(spacing: 5) {
                segmentButton(
                    target: .singlePhone,
                    icon: "iphone",
                    title: L10n.t("1 Phone", "一台手机玩", lang: lang),
                    showBadge: false
                )
                segmentButton(
                    target: .multiPhoneLAN,
                    icon: "dot.radiowaves.left.and.right",
                    title: L10n.t("Multi-Phone", "多手机联机", lang: lang),
                    showBadge: game.recommendsLAN
                )
            }
            .padding(4)
            .background(
                GameSetupPalette.panel,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
    }

    private func segmentButton(target: GameDeviceMode, icon: String, title: String, showBadge: Bool) -> some View {
        let selected = (mode == target)
        return Button {
            guard mode != target else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                mode = target
            }
            SoundHapticsManager.shared.tap()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .bold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if showBadge {
                    Text(L10n.t("HOT", "推荐", lang: lang))
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .overlay { Capsule().strokeBorder(GameSetupPalette.outline, lineWidth: 1) }
                        .fixedSize()
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(selected ? GameSetupPalette.text : GameSetupPalette.secondaryText)
            .padding(.horizontal, 4)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                selected ? GameSetupPalette.control : .clear,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("game-device-\(target.rawValue)")
    }
}

struct LANInlineSetupStrip: View {
    @StateObject private var browser = LANRoomBrowser()
    let onJoinNearby: () -> Void

    var body: some View {
        LANRoomSearchButton(browser: browser, onJoinNearby: onJoinNearby)
            .onAppear { browser.startSearching() }
            .onDisappear { browser.stopSearching() }
    }
}

struct LANRoomSearchButton: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject var browser: LANRoomBrowser
    let onJoinNearby: () -> Void

    private var title: String {
        let lang = store.settings.language
        if browser.browserError != nil {
            return L10n.t("Nearby rooms", "附近联机房", lang: lang)
        }
        switch browser.rooms.count {
        case 0: return L10n.t("Searching for nearby rooms…", "附近联机房搜索中…", lang: lang)
        case 1: return L10n.t("1 nearby room", "附近有 1 个联机房", lang: lang)
        case let count: return L10n.t("\(count) nearby rooms", "附近有 \(count) 个联机房", lang: lang)
        }
    }

    var body: some View {
        Button(action: onJoinNearby) {
            HStack(spacing: 10) {
                Image(systemName: browser.rooms.isEmpty ? "dot.radiowaves.left.and.right" : "wifi")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(PCColor.successInk)
                    .frame(width: 32, height: 32)
                    .background(Color(hex: "38E0A8").opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GameSetupPalette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(GameSetupPalette.secondaryText)
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityIdentifier("lan-find-rooms")
    }
}

/// Tactile "Slide up & hold to peek" secret card (Splash-style physical card lift):
/// - Always rests closed covering the secret underneath; never locks open.
/// - Drag upward to lift the cover card smoothly (capped so the bottom edge stays visible at top
///   while exposing the crisp pure-white secret zone underneath).
/// - Lift finger -> springs immediately back down to cover the secret. Impossible to get stuck!
struct SecretPeekCard<CoverContent: View, RevealContent: View>: View {
    let coverBackground: AnyShapeStyle
    let height: CGFloat
    let lang: AppLanguage
    var coverInk: Color = GamePlayPalette.cardInk
    var toggleIdentifier: String? = nil
    @ViewBuilder let coverContent: () -> CoverContent
    @ViewBuilder let revealContent: () -> RevealContent

    @Environment(\.scenePhase) private var scenePhase
    @GestureState private var rawDragY: CGFloat = 0
    @State private var didHapticPeek = false
    @State private var arrowPulse = false

    /// Keeps ~84pt of the cover card's bottom edge visible at the top so it never flies completely off.
    private var maxLift: CGFloat { max(140, height - 84) }

    private var liftOffset: CGFloat {
        guard scenePhase == .active, rawDragY < 0 else { return 0 }
        let pull = -rawDragY
        if pull <= maxLift {
            return -pull
        }
        // Soft rubber-band resistance beyond maxLift
        let extra = pull - maxLift
        let damped = 22 * (1 - exp(-extra / 70))
        return -(maxLift + damped)
    }

    private var revealProgress: CGFloat {
        guard maxLift > 0 else { return 0 }
        return min(1, max(0, -liftOffset / (maxLift * 0.75)))
    }

    var body: some View {
        ZStack {
            // Underneath: crisp pure-white secret card, positioned cleanly inside the revealed lower zone
            ZStack {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(Color.white)

                if scenePhase == .active {
                    VStack(spacing: 0) {
                        Spacer()
                            .frame(height: 86)
                        Spacer(minLength: 4)
                        revealContent()
                            .accessibilityHidden(revealProgress < 0.65)
                            .opacity(0.15 + 0.85 * revealProgress)
                            .scaleEffect(0.94 + 0.06 * revealProgress)
                        Spacer(minLength: 10)
                    }
                    .padding(.horizontal, 22)
                }
            }
            .privacySensitive()

            // Sliding cover face (always springs right back down on release!)
            ZStack {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(coverBackground)

                VStack(spacing: 14) {
                    Spacer(minLength: 8)
                    coverContent()
                    Spacer(minLength: 8)

                    VStack(spacing: 4) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 17, weight: .black))
                            .offset(y: (rawDragY == 0 && arrowPulse) ? -4 : 1)
                        Text(L10n.t("Slide up to reveal", "上滑查看", lang: lang))
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                    }
                    .foregroundStyle(coverInk.opacity(0.85))
                    .padding(.bottom, 6)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1.5)
            }
            .shadow(color: Color.black.opacity(0.28), radius: 14, y: 8)
            .offset(y: liftOffset)
            .animation(
                rawDragY == 0
                    ? .spring(response: 0.34, dampingFraction: 0.80)
                    : .interactiveSpring(response: 0.14, dampingFraction: 0.92),
                value: liftOffset
            )
            .modifier(OptionalAccessibilityID(id: toggleIdentifier))
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .highPriorityGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .local)
                .updating($rawDragY) { value, state, _ in
                    state = value.translation.height
                }
        )
        .onChange(of: revealProgress > 0.65) { peeked in
            if peeked && !didHapticPeek {
                didHapticPeek = true
                SoundHapticsManager.shared.tap()
            } else if !peeked {
                didHapticPeek = false
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                arrowPulse = true
            }
        }
    }
}

private struct OptionalAccessibilityID: ViewModifier {
    let id: String?
    func body(content: Content) -> some View {
        if let id {
            content.accessibilityIdentifier(id)
        } else {
            content
        }
    }
}

/// Legacy alias kept so any older call sites still compile cleanly.
struct LANMultiplayerSetupCard: View {
    @EnvironmentObject var store: AppStore
    let game: GameType
    let packID: String
    @State private var showLANRoom = false
    var body: some View {
        EmptyView()
    }
}

/// Compact host-only daily free LAN quota indicator shown inside LAN Host lobbies for non-Pro users.
/// Joining a room is always free for guests; only the Host consumes a daily free match when starting.
struct LANHostQuotaBanner: View {
    @EnvironmentObject private var store: AppStore
    let lang: AppLanguage
    let onTapUpgrade: () -> Void

    var body: some View {
        if !store.isProUnlocked {
            let remaining = store.freeLANMatchesRemainingToday
            let limit = AppStore.dailyFreeLANMatches
            let exhausted = remaining == 0
            let accent = exhausted ? Color(hex: "FFD35E") : Color(hex: "38E0A8")

            Button {
                SoundHapticsManager.shared.tap()
                onTapUpgrade()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: exhausted ? "crown.fill" : "dot.radiowaves.left.and.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(width: 30, height: 30)
                        .background(accent.opacity(0.15), in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(exhausted
                             ? L10n.t("Daily free LAN limit reached", "今日免费联机局数已用完", lang: lang)
                             : L10n.t("Free host matches today: \(remaining) / \(limit)", "房主今日免费联机：剩余 \(remaining) / \(limit) 局", lang: lang))
                            .font(PCFont.heading(13.5))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Text(L10n.t("Friends always join free · Pro unlocks unlimited hosting",
                                    "好友加入永远免费 · 房主开通 Pro 全桌无限玩", lang: lang))
                            .font(PCFont.caption(11.5))
                            .foregroundStyle(.white.opacity(0.60))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 4)

                    Text(exhausted
                         ? L10n.t("Unlock", "去开通", lang: lang)
                         : L10n.t("Pro ∞", "无限", lang: lang))
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(exhausted ? Color(hex: "1B1228") : Color(hex: "FFD35E"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            exhausted ? Color(hex: "FFD35E") : Color(hex: "FFD35E").opacity(0.16),
                            in: Capsule()
                        )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    exhausted ? Color(hex: "FFD35E").opacity(0.10) : GamePlayPalette.darkSurface,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .overlay {
                    if exhausted {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color(hex: "FFD35E").opacity(0.35), lineWidth: 1)
                    }
                }
            }
            .buttonStyle(PCPressButtonStyle())
            .accessibilityIdentifier("lan-host-quota-banner")
        }
    }
}
